`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

// update
`define M3_Y_BASE 18'd37632
`define M3_U_BASE 18'd75264
`define M3_V_BASE 18'd94080
`define M3_INPUT_BASE 18'd0 
`define M3_HEADER_OFFSET 18'd37642 

module milestone3 (
    input  logic        CLOCK_50_I,
    input  logic        resetn,
    input  logic        start,

    input  logic [15:0] SRAM_read_data,
	 input logic [15:0] is_luma,
	 output  logic [7:0]  bram3_address_a,
	 output  logic  bram3_wren_a,
	 
	 
    output logic [17:0] SRAM_address,
    output logic        SRAM_we_n,
	 output logic [15:0]      bram3_data_a,

    output logic        done
);

M3State m3state;

M3Direction last_dir;

logic y_processing, u_processing, v_processing; 
logic [4:0] last_col; 

assign last_col = y_processing ? 5'd15 : 5'd7;

logic [63:0] bitstream_buffer;

logic signed [15:0] current_word;

logic [17:0] read_address;
logic [6:0] valid_bits; // Buffered bits plus bits in outstanding reads
logic [6:0] subtracted_bits;

logic [3:0] data_ready_counter;
logic [2:0] read_pipe; 
logic [6:0] consumed_bits;

logic [1:0] quant_index;

logic[6:0] quant_shift;

logic [1:0] first_word, write_possible;

logic [1:0] tb_done_flag; // delete for integration

logic zero_fill_flag; // for when we finish a normal block, but then the next block starts with 000

logic [3:0] zero_write_counter;

logic [6:0] prev_valid_bits;


// for block to block
logic [4:0] o_row;
logic [4:0] o_col;
logic [17:0] yo_address, uo_address, vo_address, block_col_offset, block_row_offset; 
logic [17:0] dump_address; 

logic read_possible;
logic block_complete; 
assign block_complete = write_possible && (o_row == 5'd7) && (o_col == last_col); /////
assign read_possible = (m3state == M3_MAIN) && !block_complete && (valid_bits <= 7'd48); 

always_comb begin 
    consumed_bits = 7'd0; 
    if (m3state == M3_MAIN && !block_complete) begin 
        if (bitstream_buffer[63]) consumed_bits = 7'd10; 
        else if (bitstream_buffer[62] | bitstream_buffer[61]) consumed_bits = 7'd6; 
    end 
end 

assign yo_address = `M3_Y_BASE + (((o_row << 8) - (o_row << 5)) + (((block_row_offset << 8) - (block_row_offset << 5)) << 3) + o_col + (block_col_offset << 4));
assign uo_address = `M3_U_BASE + (((o_row << 7) - (o_row << 4)) + (((block_row_offset << 7) - (block_row_offset << 4)) << 3) + o_col + (block_col_offset << 3)); /////
assign vo_address = `M3_V_BASE + (((o_row << 7) - (o_row << 4)) + (((block_row_offset << 7) - (block_row_offset << 4)) << 3) + o_col + (block_col_offset << 3)); /////
assign dump_address = y_processing ? yo_address : (u_processing ? uo_address : vo_address); 

// For TB 

logic [7:0] b_address; 

assign b_address = o_col + (y_processing ? (o_row << 4) : (o_row << 3)); 

//
//logic [7:0] bram5_rw_address_b;
//logic signed [15:0] bram5_read_data_a;
//logic signed [15:0] bram5_read_data_b;
//
//dual_port_RAM bram5(
//	.clock(CLOCK_50_I),
//
//	.address_a (bram3_address_a),
//	.data_a (bram3_wren_a),
//	.wren_a (wren_a),
//	.q_a (bram5_read_data_a),
//
//   .address_b(bram5_rw_address_b),
//   .data_b(16'd0),
//   .wren_b(1'b0),
//   .q_b(bram5_read_data_b)
//);


always_comb begin
    if (quant_index == 1'b0) begin 
        if (y_processing) begin // Y Q0 
            if ((o_row + o_col) <= 7'd10) begin 
                quant_shift = 7'd4; 
            end else begin 
                quant_shift = 7'd5; 
            end 
        end else begin // U/V Q0 
            if ((o_row + o_col) <= 7'd6) begin 
                quant_shift = 7'd3; 
            end else if ((o_row + o_col) <= 7'd10) begin 
                quant_shift = 7'd4; 
            end else begin 
                quant_shift = 7'd5; 
            end 
        end 
    end else begin 
        if (y_processing) begin // Y Q1 
            if ((o_row + o_col) <= 7'd4) begin 
                quant_shift = 7'd4; 
            end else if (((o_row + o_col) >= 7'd5) && ((o_row + o_col) < 7'd16)) begin 
                quant_shift = 7'd5; 
            end else begin 
                quant_shift = 7'd6; 
            end 
        end else begin // U/V Q1 
            if ((o_row + o_col) <= 7'd2) begin 
                quant_shift = 7'd3; 
            end else if ((o_row + o_col) <= 7'd6) begin 
                quant_shift = 7'd4; 
            end else if ((o_row + o_col) <= 7'd11) begin 
                quant_shift = 7'd5; 
            end else begin 
                quant_shift = 7'd6; 
            end 
        end 
    end 
end


always_ff @(posedge CLOCK_50_I or negedge resetn) begin
    if (!resetn) begin
        m3state <= S_IDLE_M3;
        y_processing <= 1'b1; 
        u_processing <= 1'b0; 
        v_processing <= 1'b0; 
        SRAM_address <= '0;
        SRAM_we_n <= 1'b1;
        done <= 1'b0;

        bitstream_buffer <= '0;
        current_word <= '0;
        read_address <= '0;
        valid_bits <= '0;
        subtracted_bits <= '0;
        data_ready_counter <= '0;
        read_pipe <= '0; 
        quant_index <= '0;

        first_word <= '0;
        write_possible <= '0;
        tb_done_flag <= '0;
        last_dir <= s;
        o_row <= '0;
        o_col <= '0;
        block_col_offset <= '0;
        block_row_offset <= '0;
		  bram3_wren_a <= 1'b0;

//        bram3_address_a <= '0;
//        bram5_rw_address_b <= '0;
//        wren_a <= '0;
//        bram3_wren_a; <= '0;
		  zero_fill_flag <= '0;
		  prev_valid_bits <= 1'b0;
		  zero_write_counter <= 1'b0;
		  
    end else begin
	 
        read_pipe <= {read_pipe[1:0], read_possible}; 
        if (read_pipe[2] && consumed_bits == 7'd0) begin 
            bitstream_buffer <= bitstream_buffer | ({48'b0, SRAM_read_data} << (subtracted_bits - 7'd16)); 
            subtracted_bits <= subtracted_bits - 7'd16; 
        end 
		  
        case (m3state)
				S_IDLE_M3: begin
					if (start) begin
						first_word <= 1'b1;
					
						SRAM_address <= 18'd37633; // Load address for Quant Index
						SRAM_we_n <= 1'b1;
						y_processing <= is_luma;
						m3state <= M3_1;						
					end
				end
				
				// M3_1 to M3_FILL_BUFFER are lead in states to fill in the buffer
				M3_1: begin
						SRAM_address <= `M3_HEADER_OFFSET + read_address;
						read_address <= read_address + 18'd1;

						m3state <= M3_2;
				end
				
				M3_2: begin
				
						SRAM_address <= `M3_HEADER_OFFSET + read_address;
						read_address <= read_address + 18'd1;
						
						m3state <= M3_3;
				end
				
				M3_3: begin
					SRAM_address <= `M3_HEADER_OFFSET + read_address;
					read_address <= read_address + 18'd1;
					
					quant_index <= SRAM_read_data[0]; 
					
					m3state <= M3_FILL_BUFFER;
				end
				
				M3_FILL_BUFFER: begin
					
					if (data_ready_counter == '0) begin
						SRAM_address <= `M3_HEADER_OFFSET + read_address;
						read_address <= read_address + 18'd1;
					end
					
					
					data_ready_counter <= data_ready_counter + 3'd1;
					bitstream_buffer <= (bitstream_buffer << 18'd16) | SRAM_read_data;
				
					if (data_ready_counter == 3) begin
						m3state <= M3_MAIN;
						valid_bits <= 7'd64; // This indicates the buffer is full
						data_ready_counter <= '0; 
						subtracted_bits <= '0; 
					end
				end
				
				M3_MAIN: begin 
					SRAM_we_n <= 1'b1; 
					bram3_wren_a <= 1'b0;
					write_possible <= 1'b0; 

					// Processing Zag Zig for Luma
					// Zag Zig for Y
					
					// Checks if we are at end of block 
					if (block_complete) begin // End of block
						
						o_row <= '0;
						o_col <= '0;
						
						write_possible <= 1'b0;
						
						// m3state <= M3_DUMP_LI1;
						m3state <= M3_DONE;
					end
					
					valid_bits <= valid_bits - consumed_bits + (read_possible ? 7'd16 : 7'd0); 

					if (consumed_bits == 7'd10) begin // Prefix: 1
						
						current_word <= $signed(bitstream_buffer[62:54]);
						
						if (read_pipe[2]) begin
					
							bitstream_buffer <= (bitstream_buffer << 4'd10) | ({{48{1'b0}}, SRAM_read_data} << (subtracted_bits + 4'd10-5'd16)); //widen the sram_read_data word, then shift it into place
							subtracted_bits <= subtracted_bits + 4'd10 - 5'd16;

							
						end else begin
						
							subtracted_bits <= subtracted_bits + 8'd10;
							bitstream_buffer <= bitstream_buffer << 8'd10;

						end
						
						write_possible <= 1'b1;
					
					end else if (consumed_bits == 7'd6 && bitstream_buffer[62]) begin // Prefix: 01 
					
						current_word <= $signed(bitstream_buffer[61:58]);
						
						if (read_pipe[2]) begin
					
							bitstream_buffer <= (bitstream_buffer << 4'd6) | ({{48{1'b0}}, SRAM_read_data} << (subtracted_bits + 4'd6-5'd16)); //widen the sram_read_data word, then shift it into place
							subtracted_bits <= subtracted_bits + 8'd6 - 5'd16;

						end else begin
					
							subtracted_bits <= subtracted_bits + 8'd6;
							bitstream_buffer <= bitstream_buffer << 8'd6;
						
						end	
						
						write_possible <= 1'b1;
						
					end else if (consumed_bits == 7'd6) begin // Prefix: 001 
					
						if (bitstream_buffer[60:58] == '0) begin // When payload is 0, write 8 words
							current_word <= 1'sd0;
							write_possible <= 1'b1;
							
							if (!prev_valid_bits) begin // Set prev_valid_bits once to not overwrite
								
								zero_write_counter <= 7'd6;
					
								prev_valid_bits <= valid_bits + (read_possible ? 7'd16 : '0);
								valid_bits <= 7'd100; // by setting valid_bits high, we can stop requesting reads while we send the 0 packets
								
							end else begin
								// Handle # of 0 to write
								if (zero_write_counter == '0) begin
									bitstream_buffer <= bitstream_buffer << 8'd6;
									subtracted_bits <= subtracted_bits + 8'd6;
									valid_bits <= prev_valid_bits - 7'd6;
									prev_valid_bits <= '0;
								end else begin
									zero_write_counter <= zero_write_counter - 1'b1;
								end
							
							end
							
						end else if (bitstream_buffer[60:58] == 7'd1) begin
								current_word <= 1'sd0;
								write_possible <= 1'b1;
							
							
								bitstream_buffer <= bitstream_buffer << 8'd6;
								subtracted_bits <= subtracted_bits + 8'd6;	
						
						end else begin // When payload is not 0 or 1
							current_word <= 1'sd0;
							write_possible <= 1'b1;
							
							if (!prev_valid_bits) begin // Set prev_valid_bits once to not overwrite
								
								zero_write_counter <= bitstream_buffer[60:58] - 7'd2; // subtracting 2 bc 0 index and one more final run
					
								prev_valid_bits <= valid_bits + (read_possible ? 7'd16 : '0);
								valid_bits <= 7'd100; // by setting valid_bits high, we can stop requesting reads while we send the 0 packets
								
							end else begin
							
								if (zero_write_counter == '0) begin
									bitstream_buffer <= bitstream_buffer << 8'd6;
									subtracted_bits <= subtracted_bits + 8'd6;
									valid_bits <= prev_valid_bits - 7'd6;
									prev_valid_bits <= '0;
								end else begin
									zero_write_counter <= zero_write_counter - 1'b1;
								end
							end
						end
						
						if (read_pipe[2] && ((bitstream_buffer[60:58] == 3'd1) ||((prev_valid_bits != 7'd0) && (zero_write_counter == 4'd0)))) begin // if zero write counter is 0 (not on the first run) and a read is coming in

							bitstream_buffer <= bitstream_buffer << 8'd6 | ({{48{1'b0}}, SRAM_read_data} << (subtracted_bits+7'd6-5'd16)); //widen the sram_read_data word, then shift it into place
							subtracted_bits <= subtracted_bits + 7'd6 - 5'd16;
						
						end else if (read_pipe[2])  begin
						
							bitstream_buffer <= bitstream_buffer | ({{48{1'b0}}, SRAM_read_data} << (subtracted_bits-5'd16)); //widen the sram_read_data word, then shift it into place
							subtracted_bits <= subtracted_bits - 5'd16;
						
						end
						
						write_possible <= 1'b1;
					
					end else if (!block_complete) begin // Prefix: 000
						current_word <= 1'sd0;
						write_possible <= 1'b1;
						zero_fill_flag <= 1'b1;
					end
					
					// SRAM reads and BRAM writes can be issued on the same clock.
					if (read_possible) begin 
					
						SRAM_we_n <= 1'b1;
						SRAM_address <= `M3_HEADER_OFFSET + read_address;
						read_address <= read_address + 18'd1;
						
					end

					if (write_possible) begin
							if (block_complete) begin 
								first_word <= 1'b1; 
							end else if (first_word) begin
								if (y_processing) begin 
									o_row <= o_row + 1'b1; 
									last_dir <= s; 
								end else begin 
									o_col <= o_col + 1'b1; 
									last_dir <= e; 
								end 
								first_word <= 1'b0;
							end
							
							else begin
								case(last_dir)
									s: begin
										if (o_col == '0) begin
											last_dir <= ne;
											o_row <= o_row - 1'b1;
											o_col <= o_col + 1'b1;
										end else begin // At the right edge 
											last_dir <= sw;									
											o_row <= o_row + 1'b1;
											o_col <= o_col - 1'b1;
										end
									end
									
									ne: begin
										if (o_row == 1'b0 && o_col != last_col) begin // At the top edge 
											last_dir <= e;
											o_col <= o_col + 1'b1;
										end else if (o_col == last_col) begin // At the right edge 
											last_dir <= s;
											o_row <= o_row + 1'b1;
										end else begin // if not at any border, keep on going until border
											o_row <= o_row - 1'b1;
											o_col <= o_col + 1'b1;
										end
									end
									
									e: begin 
										if (o_row == '0) begin
											last_dir <= sw;
											o_col <= o_col - 1'b1;
											o_row <= o_row + 1'b1;
										end else begin
											last_dir <= ne;
											o_col <= o_col + 1'b1;
											o_row <= o_row - 1'b1;									
										end
									end
									
									sw: begin
										if (o_col == '0 && o_row != 8'd7) begin
											last_dir <= s;
											o_row <= o_row + 1'b1;	
										end else if (o_row == 8'd7) begin
											last_dir <= e;
											o_col <= o_col + 1'b1;
										end else begin
											o_row <= o_row + 1'b1;
											o_col <= o_col - 1'b1;
										end
									end					
							endcase
						end
						
						bram3_wren_a <= 1'b1;
						bram3_address_a <= b_address; //tb no, switch to yo_counter for integration
						bram3_data_a <= (current_word << quant_shift);
						
					end
					
				end
				
				
//				M3_DUMP_LI1: begin //set up SRAM DUMP
//					wren_a <= '0;
//					bram3_address_a <= '0;
//					
//					m3state <= M3_DUMP_LI2;
//				
//				end
//				
//				M3_DUMP_LI2: begin
//					// another delay state bc bram data is ready just afetr the edge the address is set
//					m3state <= M3_DUMP_LI3;
//					bram3_address_a <= bram3_address_a + 1'b1;
//					
//				end
//				
//				M3_DUMP_LI3: begin
//					SRAM_address <= dump_address; 
//					o_col <= o_col + 1'b1;
//					bram3_address_a <= bram3_address_a + 1'b1;
//					SRAM_write_data <= bram5_read_data_a;
//					SRAM_we_n <= 1'b0;
//					
//					m3state <= M3_DUMP;
//				end
//				
	
//				M3_DUMP: begin
//					first_word <= 1'b1;
//					bram3_address_a <= bram3_address_a + 1'b1;
//					SRAM_write_data <= bram5_read_data_a;
//					SRAM_address <= dump_address; 
//					
//					if ((o_row == 8'd7) && (o_col == last_col)) begin
//						o_col <= '0;
//						o_row <= '0;
//						
//						if (zero_fill_flag) begin
//							valid_bits <= valid_bits - 4'd3;
//							subtracted_bits <= subtracted_bits + 4'd3;
//							bitstream_buffer <= bitstream_buffer << 3;
//							zero_fill_flag <= 1'b0;
//						end
//						
//						if (block_col_offset < 8'd13) begin // within row
//							block_col_offset <= block_col_offset + 1'b1;
//							m3state <= M3_MAIN;
//						end else if ((block_col_offset >= 8'd13) && (block_row_offset < 20)) begin // end of row
//							block_col_offset <= '0;
//							block_row_offset <= block_row_offset + 1'b1;
//							m3state <= M3_MAIN;
//						end else if ((block_col_offset == 18'd13) && (block_row_offset == 18'd20)) begin 
//							if (v_processing) begin 
//								m3state <= M3_DONE; 
//							end else begin 
//								block_col_offset <= '0; 
//								block_row_offset <= '0; 
//								y_processing <= 1'b0; 
//								u_processing <= y_processing; 
//								v_processing <= u_processing; 
//								m3state <= M3_MAIN; 
//							end 
//						end
//						
//					end else if (o_col == last_col) begin
//						o_col <= '0;
//						o_row <= o_row + 1'b1;
//					end else begin
//						o_col <= o_col + 1'b1;
//					end
//					
//				end
		
            M3_DONE: begin
					SRAM_we_n <= 1'b1;
					
					bram3_wren_a <= 1'b0;
												
					if (read_pipe == 3'b000) begin
						if (zero_fill_flag) begin
							valid_bits <= valid_bits - 4'd3;
							subtracted_bits <= subtracted_bits + 4'd3;
							bitstream_buffer <= bitstream_buffer << 3;
							zero_fill_flag <= 1'b0;
						end
						
						if (done && !start) begin
							m3state <= M3_WAIT_START;
							done <= 1'b0;
						end else begin
							done <= 1'b1; // allow the controller to finish the final write
					end	
					end
					

            end
				
				M3_WAIT_START: begin
					if (start) begin
					
						m3state <= M3_MAIN;
						y_processing <= is_luma;
						
					end
				end

            default: begin
                m3state <= S_IDLE_M3;
                done <= 1'b0;
            end
        endcase
    end
end



endmodule
