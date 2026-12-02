`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

`define Y_BASE 18'd37632
`define U_BASE 18'd75264
`define V_BASE 18'd94080
`define S_BASE 18'd128
`define O_BASE 18'd0

module milestone2 (
    input  logic        CLOCK_50_I,
    input  logic        resetn,
    input  logic        start,

    input  logic [15:0] SRAM_read_data,
    output logic [17:0] SRAM_address,
    output logic [15:0] SRAM_write_data,
    output logic        SRAM_we_n,

    output logic        done
);

logic [17:0] M2_SRAM_address;
logic [17:0] M3_SRAM_address;

logic [7:0] M3_bram3_rw_address_a;
logic [7:0] M2_bram3_rw_address_a;

M2State m2state;

logic M3_start;
logic M3_done;

logic M2_SRAM_we_n;
logic M3_SRAM_we_n;

logic M3_bram3_write_enable_a;
logic M2_bram3_write_enable_a;

logic signed [15:0] M2_bram3_read_data_a;
logic signed [15:0] M3_bram3_read_data_a;


milestone3 M3 (
    .CLOCK_50_I      (CLOCK_50_I),
    .resetn          (resetn),
    .start           (M3_start),
    .SRAM_read_data  (SRAM_read_data),
    .SRAM_address    (M3_SRAM_address),
    .SRAM_we_n       (M3_SRAM_we_n),
	 .bram3_address_a  		(M3_bram3_rw_address_a),
	 .bram3_wren_a          (M3_bram3_write_enable_a),
	 .bram3_data_a             (M3_bram3_read_data_a),
    .done            (M3_done),
	 .is_luma (next_y_processing)
);

logic y_processing = 1'd1, u_processing, v_processing;

logic next_y_processing, next_u_processing;


// BRAM1: C16 coefficients — both ports read only
logic [7:0] bram1_read_address_a;
logic [7:0] bram1_read_address_b;

logic signed [15:0] bram1_read_data_a;
logic signed [15:0] bram1_read_data_b;

/////
logic [2:0] t_write_valid;
/////

// BRAM2: C8 coefficients — both ports read only
logic [7:0] bram2_read_address_a;
logic [7:0] bram2_read_address_b;

logic signed [15:0] bram2_read_data_a;
logic signed [15:0] bram2_read_data_b;


// BRAM3: S' — port A reads/writes, port B reads
logic [7:0] bram3_rw_address_a;
logic [7:0] bram3_rw_address_b;

logic        bram3_write_enable_a;
logic        bram3_write_enable_b;
logic signed [15:0] bram3_read_data_a;
logic signed [15:0] bram3_read_data_b;


// BRAM4: T — port A reads/writes, port B reads
logic [7:0] bram4_rw_address_a;
logic [7:0] bram4_rw_address_b;

logic        bram4_write_enable_a;
logic signed [15:0] bram4_write_data_a;
logic signed [15:0] bram4_read_data_a;
logic signed [15:0] bram4_read_data_b;


logic [7:0] s_addr_counter; //for S'
logic [7:0] t_addr_counter;
logic [2:0] t_row;
logic [4:0] t_col; // BRAM word offset: 0, 2, 4, ... 30
logic [7:0] t_read_addr_counter;
assign t_read_addr_counter = y_processing ? ((t_row << 5) + t_col) : ((t_row << 4) + t_col);
logic [7:0] c_16_addr_counter, c_row, c_col, s_row, s_col;
logic [7:0] c_8_addr_counter;
assign c_16_addr_counter = (c_row << 4) + c_col;
logic [7:0] s_prime_addr_counter; //for S'
assign c_8_addr_counter = (c_row << 3) + c_col;
logic [17:0] yo_counter, block_row_offset, o_row, o_col, block_col_offset, uo_counter, vo_counter;
assign yo_counter = (((o_row << 7) - (o_row << 4)) + 
							(((block_row_offset << 3) << 7) - ((block_row_offset << 3) << 4))  + o_col + (block_col_offset << 3)); //shifting 7 and subtracting the shifted 4 is mult 112

assign uo_counter = 18'd18816 + (((o_row << 6) - (o_row << 3)) + 
							(((block_row_offset << 3) << 6) - ((block_row_offset << 3) << 3))  + o_col + (block_col_offset << 2));	
			
assign vo_counter = 18'd28224 + (((o_row << 6) - (o_row << 3)) + 
							(((block_row_offset << 3) << 6) - ((block_row_offset << 3) << 3))  + o_col + (block_col_offset << 2));
logic [17:0] output_address_counter;

assign output_address_counter = y_processing ? yo_counter : (u_processing ? uo_counter : vo_counter);
				
				
logic [7:0] s_prime_read_addr_counter;
assign s_prime_read_addr_counter = next_y_processing ? ((s_row << 4) + s_col) : ((s_row << 3) + s_col);

logic signed [31:0] Mult_op_1, Mult_op_2;
logic signed [31:0] Mult_op_3, Mult_op_4;

logic signed [63:0] Mult_result_long_1;
logic signed [63:0] Mult_result_long_2;

logic signed [31:0] Mult_result_1;
logic signed [31:0] Mult_result_2;

assign Mult_result_long_1 = Mult_op_1 * Mult_op_2;
assign Mult_result_long_2 = Mult_op_3 * Mult_op_4;

assign Mult_result_1 = Mult_result_long_1[31:0];
assign Mult_result_2 = Mult_result_long_2[31:0];


logic signed [31:0] t_value_joined;
assign t_value_joined = $signed({
    bram4_read_data_a,  // upper 16 bits
    bram4_read_data_b   // lower 16 bits
});


// This comb circuit and variables are used at the edge cases between Y and U blocks. 
// Previously, at the last Y block, y_processing would still be asserted, so when prepping next reads it would not 
// use correct address bases
always_comb begin
    next_y_processing = y_processing;
    next_u_processing = u_processing;

    if (block_row_offset == 18'd20 &&
        block_col_offset == 18'd13) begin
        next_y_processing = 1'b0;
        next_u_processing = y_processing;
    end
end


always_comb begin
    if (M3_start) begin
        SRAM_address = M3_SRAM_address;
		  SRAM_we_n = M3_SRAM_we_n;
		  bram3_rw_address_a = M3_bram3_rw_address_a;
		  bram3_write_enable_a = M3_bram3_write_enable_a;
		  bram3_read_data_a = M3_bram3_read_data_a;
    end else begin
        SRAM_address = M2_SRAM_address;
		  SRAM_we_n = M2_SRAM_we_n;
		  bram3_rw_address_a = M2_bram3_rw_address_a;
		  bram3_write_enable_a = M2_bram3_write_enable_a;
		  bram3_read_data_a = M2_bram3_read_data_a;
		end
end

//// for block to block
//logic [4:0] fetch_block_row;
//logic [3:0] fetch_block_col; 

// for inside block
logic [2:0] local_row;
logic [3:0] local_col;

logic [7:0] image_row;
logic [7:0] image_col;
logic [17:0] fetch_address;
logic [7:0] y_row;
logic [7:0] y_col;

//assign image_row = (fetch_block_row << 3) + local_row;
//
//assign image_col = next_y_processing ? ((fetch_block_col << 4) + local_col) : ((fetch_block_col << 3) + local_col);
//
//assign fetch_address = next_y_processing ? (`Y_BASE + (image_row << 8) - (image_row << 5) + image_col) : (next_u_processing ? (`U_BASE + (image_row << 7) - (image_row << 4) + image_col) : (`V_BASE + (image_row << 7) - (image_row << 4) + image_col));

logic signed [31:0] t_accum = 32'b0;
/////
logic signed [31:0] t_accum1, t_accum2;
logic signed [31:0] t_result1, t_result2;
/////
logic signed [31:0] t_result;
logic t_result_valid;

logic [2:0] t_mac_count;


logic [31:0] s_write_data;
logic signed [31:0] s_accum_data1, s_accum_data2, s_shifted1, s_shifted2;
logic [3:0] MSA_MAC_COUNT;
logic s_write_enable;

logic msb_t_done, msb_s_done;

enum logic [1:0] {even, odd, idle} sram_parity;
logic [15:0] so_even_buffer, so_odd_buffer;

always_comb begin
	s_write_data = '0;
	s_shifted1 = '0;
	s_shifted2 = '0;
	
	if (s_write_enable) begin
	  s_write_data= 16'd0;

	  s_shifted1 = s_accum_data1 >>> 15'd17;
	  s_shifted2 = s_accum_data2 >>> 15'd17;		  
	  
	if (s_shifted1 < 32'sd0) begin
		s_shifted1 = 8'd0;
	end else if (s_shifted1 > 32'sd255) begin
		s_shifted1 = 8'd255;
	end 

	if (s_shifted2 < 32'sd0) begin
		s_shifted2 = 8'd0;
	end else if (s_shifted2 > 32'sd255) begin
		s_shifted2 = 8'd255;
	end 

	s_write_data = {s_shifted1[7:0], s_shifted2[7:0]};

	end
end

// Initialized with the entire C16 Array (Takes up the entire BRAM)
dual_port_RAM #(.INIT_FILE("../rtl/C16.mif")) bram1(
	.clock(CLOCK_50_I),

	.address_a (bram1_read_address_a),
	.data_a (16'd0),
	.wren_a (1'd0),
	.q_a (bram1_read_data_a),

	.address_b(bram1_read_address_b),
	.data_b(16'd0),
	.wren_b(1'b0),
	.q_b(bram1_read_data_b)
);

// Initialized with the entire C8 Array (Quarter of BRAM)
dual_port_RAM #(.INIT_FILE("../rtl/C8.mif")) bram2(
	.clock(CLOCK_50_I),

	.address_a (bram2_read_address_a),
	.data_a (16'd0),
	.wren_a (1'd0),
	.q_a (bram2_read_data_a),

	.address_b(bram2_read_address_b),
	.data_b(16'd0),
	.wren_b(1'b0),
	.q_b(bram2_read_data_b)
);

//Store S' in BRAM3 and S
dual_port_RAM bram3(
	.clock(CLOCK_50_I),

	.address_a (bram3_rw_address_a),
	.data_a (bram3_read_data_a),
	.wren_a (bram3_write_enable_a),
	.q_a (M2_bram3_read_data_a),

   .address_b(bram3_rw_address_b), 
   .data_b(s_write_data),
   .wren_b(bram3_write_enable_b),
   .q_b(bram3_read_data_b)
);

//Store T in BRAM4
dual_port_RAM bram4(
	.clock(CLOCK_50_I),

	.address_a (bram4_rw_address_a),
	.data_a (bram4_write_data_a),
	.wren_a (bram4_write_enable_a),
	.q_a (bram4_read_data_a),

   .address_b(bram4_rw_address_b),
   .data_b(16'd0),
   .wren_b(1'b0),
   .q_b(bram4_read_data_b)
);


always_ff @(posedge CLOCK_50_I or negedge resetn) begin
    if (!resetn) begin
			M2_SRAM_address    <= 18'd0;
			SRAM_write_data <= 16'd0;
			M2_SRAM_we_n       <= 1'b1;
			done            <= 1'b0;
			M2_bram3_write_enable_a <= 1'b0;
			bram4_write_enable_a <= 1'b0;
			m2state             <= S_IDLE_M2;
			y_row               <= 18'd0;
			y_col               <= 18'd0;
			M2_bram3_rw_address_a <= 8'd0;
			bram3_rw_address_b <= 8'd0;
			bram1_read_address_a <= 8'd0;
			bram1_read_address_b <= 8'd0;
			bram2_read_address_a <= 8'd0;
			bram2_read_address_b <= 8'd0;
			bram4_rw_address_a <= 8'd0;
			bram4_rw_address_b <= 8'd0;
			bram4_write_data_a <= 16'd0;
			t_write_valid <= 3'd0;
			Mult_op_1 <= 32'd0;
			Mult_op_2 <= 32'd0;
			Mult_op_3 <= 32'd0;
			Mult_op_4 <= 32'd0;
			s_addr_counter <= 8'd0;
			t_addr_counter <= 1'b0;
			t_row <= 3'd0;
			t_col <= 5'd0;
			c_row <= 8'd0;
			c_col <= 8'd0;
			t_accum <= 32'd0;
			t_accum1 <= 32'sd0;
			t_accum2 <= 32'sd0;
			t_result1 <= 32'sd0;
			t_result2 <= 32'sd0;
			msb_t_done <= 1'b0;			
			t_result <= 32'd0;
			t_result_valid <= 1'b0;
			t_mac_count <= 3'd0;
			s_prime_addr_counter <= 1'b0;
			s_accum_data1 <= 32'd0;
			s_accum_data2 <= 32'd0;
			MSA_MAC_COUNT <= 4'd0;
			s_write_enable <= 1'b0;
			bram3_write_enable_b <= 1'b0;
//			fetch_block_row <= 5'd0;
//			fetch_block_col <= 4'd1;
			local_row       <= 3'd0;
			local_col       <= 4'd0;
			s_col <= 1'b0;
			s_row <= 1'b0;
			o_row            <= 18'd0;
			o_col            <= 18'd0;
			block_row_offset <= 18'd0;
			block_col_offset <= 18'd0;
			sram_parity <= idle;
			so_even_buffer <= 16'd0;
			so_odd_buffer <= 16'd0;
			y_processing <= 1'b1;
			u_processing <= 1'b0;
			v_processing <= 1'b0;
			M3_start <= 1'b0;
    end else begin
        case (m2state)

			S_IDLE_M2: begin
			 if (start == 1'b1) begin

				// Delay 1 for SRAM, read S'1
//				M2_SRAM_address <= `Y_BASE + y_row*224 + y_col;
//				y_col <= y_col + 1'd1; //37633
				
//				M2_SRAM_we_n <= 1'b1;
				M3_start <= 1'b1;

				m2state <= S_M2_0;

			 end
			 else m2state <= S_IDLE_M2;

			end

			S_M2_0: begin
				
				if (M3_done == 1'b1) begin
					M3_start <= 1'b0;
					m2state <= S_M2_5;
				end
				// Delay 2 for SRAM, read S'2
//				M2_SRAM_address <= `Y_BASE + y_row*224 + y_col;
//				y_col <= y_col + 1'd1;
//
//				m2state <= S_M2_1;
			end
//
//			S_M2_1: begin
//
//				M2_SRAM_address <= `Y_BASE + y_row*224 + y_col;
//				y_col <= y_col + 1'd1;
//
//				M2_bram3_rw_address_a <= 8'd0;
//				M2_bram3_write_enable_a <= 1'b1;
//
//				m2state <= S_M2_2;
//			end
//
//			S_M2_2: begin
//				// Get S'1 here
//				M2_SRAM_address <= `Y_BASE + y_row*224 + y_col;
//				y_col <= y_col + 1'd1;
//				M2_bram3_rw_address_a <= M2_bram3_rw_address_a + 8'd1;
//
//
//				// Enable writing into BRAM 3 to save SRAM Value
//				M2_bram3_write_enable_a <= 1'b1;
//
//				if ((y_row != 18'd7) && (y_col == 18'd15)) begin
//					y_col <= 18'd0;
//					y_row <= y_row + 18'd1;
//				end
//
//
//				// Loop in here until first S' block is received
//				if ((y_row  == 18'd7) && (y_col == 18'd15)) begin
//					y_row <= '0;
//					y_col <= '0;
//					m2state <= S_M2_3;
//				end else begin
//					m2state <= S_M2_2;
//				end
//
//			end
//			S_M2_3: begin
//				M2_bram3_rw_address_a <= M2_bram3_rw_address_a + 8'd1;
//				// delay state to let reads catch up
//				m2state <= S_M2_4;
//			end
//
//			S_M2_4: begin
//				M2_bram3_rw_address_a <= M2_bram3_rw_address_a + 8'd1;
//				// delay state to let reads catch up
//				m2state <= S_M2_5;
//			end
			S_M2_5: begin
//				// BRAM writes value 127 at this edge
//				// disable writes for the following edge
//				M2_bram3_write_enable_a <= 1'b0;
//
//				// Finish reading the first S' block
//
//				// Set BRAM Address for T calc Lead In States
//
//				//port A = 1st value, port B = 2nd value
//
				bram1_read_address_a <= c_16_addr_counter;
				bram1_read_address_b <= c_16_addr_counter + 8'd16;

				M2_bram3_rw_address_a <= s_addr_counter;
				bram3_rw_address_b <= s_addr_counter + 8'd1;

				s_addr_counter <= s_addr_counter + 8'd2;
//
				c_row <= c_row + 8'd2;
//
				m2state <= TLI_0;
			end
			TLI_0: begin

				// Allow the synchronous BRAM read from S_M2_5 to complete.

				bram1_read_address_a <= c_16_addr_counter;
				bram1_read_address_b <= c_16_addr_counter + 8'd16;

				M2_bram3_rw_address_a <= s_addr_counter; //0 
				bram3_rw_address_b <= s_addr_counter + 8'd1; // 1

				s_addr_counter <= s_addr_counter + 8'd2; 
				c_row <= c_row + 8'd2;

				m2state <= TLI_1;
			end


			TLI_1: begin // MULTIPLICATION 1

				// The first valid product pair is consumed in T_FIRST_CALC.
				t_mac_count <= 3'd0;

				Mult_op_1 <= M2_bram3_read_data_a;
				Mult_op_2 <= bram1_read_data_a;
				Mult_op_3 <= bram3_read_data_b;
				Mult_op_4 <= bram1_read_data_b;

				bram1_read_address_a <= c_16_addr_counter;
				bram1_read_address_b <= c_16_addr_counter + 8'd16;

				M2_bram3_rw_address_a <= s_addr_counter; //2
				bram3_rw_address_b <= s_addr_counter + 8'd1;//3

				s_addr_counter <= s_addr_counter + 8'd2; 
				c_row <= c_row + 8'd2;

				m2state <= T_FIRST_CALC;
			end

			T_FIRST_CALC: begin
			
				case (t_write_valid)
					2'd1: begin
					
					bram4_write_enable_a <= 1'b1;
					bram4_write_data_a <= t_result[31:16];
					bram4_rw_address_a <= t_addr_counter;
					
					t_addr_counter <= t_addr_counter + 1'b1;
					t_write_valid <= 2'd2;
					end
					
					2'd2: begin
						bram4_write_data_a <= t_result[15:0];
						bram4_rw_address_a <= t_addr_counter;
						t_addr_counter <= t_addr_counter + 1;
					
						t_write_valid <= 2'b0;
					end
					
					2'd0: begin
					
						bram4_write_enable_a <= 1'b0;
					
					end
				endcase
				

				if (t_mac_count == 3'd7) begin
					t_result <= (t_accum + Mult_result_1 + Mult_result_2 + 32'sd256) >>> 9;
					t_accum <= 32'sd0;
					t_mac_count <= 3'd0;
					
					t_write_valid <= 2'd1;
				end
				else begin
					t_accum <= t_accum + Mult_result_1 + Mult_result_2;
					t_mac_count <= t_mac_count + 3'd1;
				end
				
				if (c_row ==4'd14) begin 
					c_row <= 1'b0;
					 if (c_col == 8'd15)
						  c_col <= 8'd0;
					 else
						  c_col <= c_col + 8'd1;
				end
				else begin
					c_row <= c_row + 2'd2;
				end
				
				
				Mult_op_1 <= M2_bram3_read_data_a;
				Mult_op_2 <= bram1_read_data_a;

				Mult_op_3 <= bram3_read_data_b;
				Mult_op_4 <= bram1_read_data_b;

				bram1_read_address_a <= c_16_addr_counter;
				bram1_read_address_b <= c_16_addr_counter + 8'd16;

				M2_bram3_rw_address_a <= s_addr_counter;
				bram3_rw_address_b <= s_addr_counter + 8'd1;

				if (s_addr_counter == 8'd126 && c_row == 8'd14 && c_col == 8'd15) begin
					m2state <= TFW_0;
					s_addr_counter <= 1'b0;
					c_row <= 1'b0;
				end else if (c_col == 4'd15 && c_row == 4'd14) begin
					s_addr_counter <= + s_addr_counter + 8'd2;
				end else if (c_col != 4'd15 && c_row == 4'd14) begin
					s_addr_counter <= s_addr_counter - 4'd14;
				end else begin
					s_addr_counter <= s_addr_counter + 8'd2; // 2 + 2
				end
			
			end 

			////////////
			TFW_0: begin
				// The final read request is still in the BRAM/multiplier pipeline.
				// Consume the remaining product pairs before forming the last T.
				bram4_write_enable_a <= 1'b0;

				if (t_mac_count == 3'd7) begin
					t_result <= (t_accum + Mult_result_1 + Mult_result_2 + 32'sd256) >>> 9;
					t_accum <= 32'sd0;
					t_mac_count <= 3'd0;
					t_write_valid <= 2'd0;
					m2state <= TFW_1;
				end else begin
					t_accum <= t_accum + Mult_result_1 + Mult_result_2;
					t_mac_count <= t_mac_count + 3'd1;

					Mult_op_1 <= M2_bram3_read_data_a;
					Mult_op_2 <= bram1_read_data_a;
					Mult_op_3 <= bram3_read_data_b;
					Mult_op_4 <= bram1_read_data_b;

					m2state <= TFW_0;
				end
			end

			TFW_1: begin
				// The final t_result is now registered; prepare its upper half.
				bram4_write_enable_a <= 1'b1;
				bram4_write_data_a <= t_result[31:16];
				bram4_rw_address_a <= t_addr_counter;
				t_addr_counter <= t_addr_counter + 8'd1;
				m2state <= TFW_2;
			end

			TFW_2: begin
				// Upper half writes at this edge; prepare the lower half.
				bram4_write_enable_a <= 1'b1;
				bram4_write_data_a <= t_result[15:0];
				bram4_rw_address_a <= t_addr_counter;
				t_addr_counter <= 1'b0;
				t_row <= 3'd0;
				t_col <= 5'd0;
				c_row <= 8'd0;
				c_col <= 8'd0;
				m2state <= MSA_LI0;
			end
			////////////

			MSA_LI0: begin
			
//				M2_SRAM_we_n    <= 1'b1;
//				M2_SRAM_address <= fetch_address;
//				local_col    <= local_col + 4'd1;
				
				// The final lower half of T writes on this edge.
				bram4_write_enable_a <= 1'b0;

				// Rewrite previous rows S`, the one that was just used;

				bram2_read_address_a <= c_8_addr_counter;
				bram2_read_address_b <= c_8_addr_counter + 1'b1;

				bram4_rw_address_a <= t_read_addr_counter;
				bram4_rw_address_b <= t_read_addr_counter + 8'd1;

				t_row <= t_row + 1'b1;

				M2_bram3_write_enable_a <= 1'b0;
				M2_bram3_rw_address_a <= 1'b0; // set for next S' fetch writes
				
				bram4_write_enable_a <= 1'b0;

				c_row <= c_row + 8'd1;

				m2state <= MSA_LI1;
			end

			MSA_LI1: begin
//				M2_SRAM_address <= fetch_address;
//				local_col    <= local_col + 4'd1;
			

				bram2_read_address_a <= c_8_addr_counter;
				bram2_read_address_b <= c_8_addr_counter + 1'b1;

				bram4_rw_address_a <= t_read_addr_counter;
				bram4_rw_address_b <= t_read_addr_counter + 8'd1;

				t_row <= t_row + 1'b1;

				c_row <= c_row + 1'b1;

				m2state <= MSA_LI2;
			end

			MSA_LI2: begin
//				M2_SRAM_address <= fetch_address;
//				local_col    <= local_col + 4'd1;
				// Load the first valid operand pair for MSA_0's first addition.
				Mult_op_1 <= t_value_joined;
				Mult_op_2 <= bram2_read_data_a;
				Mult_op_3 <= t_value_joined;
				Mult_op_4 <= bram2_read_data_b;

				// Port A writes the first pending S' word on this edge.

				bram2_read_address_a <= c_8_addr_counter;
				bram2_read_address_b <= c_8_addr_counter + 8'd1;
				bram4_rw_address_a <= t_read_addr_counter;
				bram4_rw_address_b <= t_read_addr_counter + 8'd1;

				t_row <= t_row + 1'b1;
				c_row <= c_row + 1'b1;

				s_accum_data1 <= 32'd0;
				s_accum_data2 <= 32'd0;
				MSA_MAC_COUNT <= 4'd0;
				
				M2_bram3_write_enable_a <= 1'b1; // enable writes for next S' fetch
				M3_start <= 1'b1;
				
				m2state <= MSA_0;
			end

			MSA_0: begin
	//				if (M2_bram3_write_enable_a == 1'b1) begin
	//					 if (M2_bram3_rw_address_a < (next_y_processing ? 8'd125 : 8'd61)) begin
	////						  M2_SRAM_address <= fetch_address;
	//
	//						  if (local_col == (next_y_processing ? 4'd15 : 4'd7)) begin
	//								local_col <= 4'd0;
	//
	//								if (local_row == 3'd7)
	//									 local_row <= 3'd0;
	//								else
	//									 local_row <= local_row + 3'd1;
	//						  end else begin
	//								local_col <= local_col + 4'd1;
	//						  end
	//					 end
				 if (M3_done == 1'b1) M3_start <= 1'b0;

				 if (M2_bram3_rw_address_a == (next_y_processing ? 8'd127 : 8'd63)) begin
					  // Final returned sample writes at this edge.
					  M2_bram3_write_enable_a <= 1'b0;
	//
	//						  // prepare the coordinates of the following block.
	//						  if (fetch_block_col == 4'd13) begin
	//								fetch_block_col <= 4'd0;
	//
	//								if (fetch_block_row == 5'd20) begin
	//									 fetch_block_row <= 5'd0;
	//
	//								end else begin
	//									 fetch_block_row <= fetch_block_row + 5'd1;
	//								end
	//						  end else begin
	//								fetch_block_col <= fetch_block_col + 4'd1;
	//						  end
				 end else begin
					  M2_bram3_rw_address_a <= M2_bram3_rw_address_a + 8'd1;
				 end
				
				if (s_write_enable) begin 
					s_write_enable <= 1'b0;
					bram3_write_enable_b <= 1'b0; // assert because combinational write was done on this clock cycle
				end

				Mult_op_1 <= t_value_joined;
				Mult_op_2 <= bram2_read_data_a;

				Mult_op_3 <= t_value_joined;
				Mult_op_4 <= bram2_read_data_b;

				if (MSA_MAC_COUNT == 4'd0) begin
					s_accum_data1 <= Mult_result_1;
					s_accum_data2 <= Mult_result_2;
				end else begin
					s_accum_data1 <= s_accum_data1 + Mult_result_1;
					s_accum_data2 <= s_accum_data2 + Mult_result_2;
				end

				bram2_read_address_a <= c_8_addr_counter;
				bram2_read_address_b <= c_8_addr_counter + 1'b1;

				bram4_rw_address_a <= t_read_addr_counter;
				bram4_rw_address_b <= t_read_addr_counter + 8'd1;

				if (t_row == 3'd7) begin
					t_row <= 1'b0;
					c_row <= 1'b0;
					if (t_col == (y_processing ? 5'd30 : 5'd14)) begin
						// Finished all sixteen T columns for this CT row pair.
						t_col <= 5'd0;

						if (c_col == 8'd6)
							c_col <= 8'd0;
						else
							c_col <= c_col + 8'd2;
					end else begin
						t_col <= t_col + 5'd2;
					end
				end else begin
					t_row <= t_row + 1'b1;
					c_row <= c_row + 1'd1;
				end

				if (MSA_MAC_COUNT == 4'd7) begin
					MSA_MAC_COUNT <= 4'd0;
					s_write_enable <= 1'b1;
					bram3_write_enable_b <= 1'b1;
					bram3_rw_address_b <= `S_BASE + s_prime_addr_counter;
					s_prime_addr_counter <= s_prime_addr_counter + 8'd1;
				end
				else begin
					MSA_MAC_COUNT <= MSA_MAC_COUNT + 4'd1;
				end

				if (bram4_rw_address_a == (y_processing ? 8'd254 : 8'd126) && bram2_read_address_a == 8'd62) begin
					m2state <= MSA_LO0;
				end
			end
			
			
			MSA_LO0: begin
				Mult_op_1 <= t_value_joined;
				Mult_op_2 <= bram2_read_data_a;

				Mult_op_3 <= t_value_joined;
				Mult_op_4 <= bram2_read_data_b;

				s_accum_data1 <= s_accum_data1 + Mult_result_1;
				s_accum_data2 <= s_accum_data2 + Mult_result_2;

				m2state <= MSA_LO1;
			end

			MSA_LO1: begin

				s_accum_data1 <= s_accum_data1 + Mult_result_1;
				s_accum_data2 <= s_accum_data2 + Mult_result_2;
				s_write_enable <= 1'b1;
				bram3_write_enable_b <= 1'b1;
				bram3_rw_address_b <= `S_BASE + s_prime_addr_counter;
				s_prime_addr_counter <= s_prime_addr_counter + 8'd1;

				m2state <= MSA_LO2;
			end

			MSA_LO2: begin
				bram3_write_enable_b <= '0;
				s_write_enable <= 1'b0; 
				M2_bram3_rw_address_a <= 8'd0;
				s_addr_counter <= 8'd0;
				s_prime_addr_counter <= 8'd0;
				c_row <= 8'd0;
				c_col <= 8'd0;
				m2state <= MSB_LI0;

			end
			MSB_LI0: begin
				// Request word 0; wait for the synchronous BRAM read.
				M2_SRAM_we_n <= 1'b1;
				M2_bram3_write_enable_a <= 1'b0;
				bram3_write_enable_b <= 1'b0;
				bram3_rw_address_b <= `S_BASE;
				s_addr_counter <= 8'd1;
				o_row <= 18'd0;
				o_col <= 18'd0;
				sram_parity <= idle;

				M2_bram3_rw_address_a <= s_prime_read_addr_counter;
				s_col <= s_col + 8'd1;
				c_row <= c_row + 8'd1;

				if (next_y_processing) begin
					// Y uses C16 in BRAM1.
					bram1_read_address_a <= c_16_addr_counter;
					bram1_read_address_b <= c_16_addr_counter + 8'd1;
				end else begin
					// U and V use C8 in BRAM2.
					bram2_read_address_a <= c_8_addr_counter;
					bram2_read_address_b <= c_8_addr_counter + 8'd1;
				end
				
				msb_t_done <= 1'b0;
				
				m2state <= MSB_LI1;
			end
			
			MSB_LI1: begin 
				/////
				// Request word 1. Word 0 is saved in MSB_LI2 next cycle.
				/////
				M2_SRAM_we_n <= 1'b1;
				bram3_rw_address_b <= `S_BASE + s_addr_counter;
				s_addr_counter <= s_addr_counter + 8'd1;

				M2_bram3_rw_address_a <= s_prime_read_addr_counter;
				s_col <= s_col + 8'd1;
				c_row <= c_row + 8'd1;

				if (next_y_processing) begin
					// Y uses C16 in BRAM1.
					bram1_read_address_a <= c_16_addr_counter;
					bram1_read_address_b <= c_16_addr_counter + 8'd1;
				end else begin
					// U and V use C8 in BRAM2.
					bram2_read_address_a <= c_8_addr_counter;
					bram2_read_address_b <= c_8_addr_counter + 8'd1;
				end

				/////
				t_accum1 <= 32'sd0;
				t_accum2 <= 32'sd0;
				/////
				t_result_valid <= 1'b0;
				MSA_MAC_COUNT <= 4'd0;
				Mult_op_1 <= 32'sd0;
				Mult_op_2 <= 32'sd0;
				Mult_op_3 <= 32'sd0;
				Mult_op_4 <= 32'sd0;


				m2state <= MSB_LI2;
			end
			
			MSB_LI2: begin
				M2_SRAM_we_n <= 1'b1;

				// Save the first S word; the second returns for MSB_0.
				so_even_buffer <= bram3_read_data_b;
				sram_parity <= even;
				bram3_rw_address_b <= `S_BASE + s_addr_counter;
				s_addr_counter <= s_addr_counter + 8'd1;

				// Load the first operands so MSB_0 consumes a real product.
				Mult_op_1 <= M2_bram3_read_data_a;
				Mult_op_3 <= M2_bram3_read_data_a;

				if (next_y_processing) begin
					Mult_op_2 <= bram1_read_data_a;
					Mult_op_4 <= bram1_read_data_b;
					bram1_read_address_a <= c_16_addr_counter;
					bram1_read_address_b <= c_16_addr_counter + 8'd1;
				end else begin
					Mult_op_2 <= bram2_read_data_a;
					Mult_op_4 <= bram2_read_data_b;
					bram2_read_address_a <= c_8_addr_counter;
					bram2_read_address_b <= c_8_addr_counter + 8'd1;
				end

				// Continue issuing S' and C reads while the product settles.
				M2_bram3_rw_address_a <= s_prime_read_addr_counter;
				s_col <= s_col + 8'd1;
				c_row <= c_row + 8'd1;
				MSA_MAC_COUNT <= 4'd0;
				m2state <= MSB_0;
			end

		MSB_0: begin 
			// For calculating T
				case (t_write_valid)
					3'd1: begin
						bram4_write_enable_a <= 1'b1;
						bram4_write_data_a <= t_result1[31:16];
						bram4_rw_address_a <= t_addr_counter;
						t_addr_counter <= t_addr_counter + 8'd1;
						t_write_valid <= 3'd2;
					end

					3'd2: begin
						bram4_write_enable_a <= 1'b1;
						bram4_write_data_a <= t_result1[15:0];
						bram4_rw_address_a <= t_addr_counter;
						t_addr_counter <= t_addr_counter + 8'd1;
						t_write_valid <= 3'd3;
					end

					3'd3: begin
						bram4_write_enable_a <= 1'b1;
						bram4_write_data_a <= t_result2[31:16];
						bram4_rw_address_a <= t_addr_counter;
						t_addr_counter <= t_addr_counter + 8'd1;
						t_write_valid <= 3'd4;
					end

					3'd4: begin
						bram4_write_enable_a <= 1'b1;
						bram4_write_data_a <= t_result2[15:0];
						bram4_rw_address_a <= t_addr_counter;
						t_addr_counter <= t_addr_counter + 8'd1;
						t_write_valid <= 3'd0;
					end

					3'd0: begin
						bram4_write_enable_a <= 1'b0;
					end
				endcase
				
				if (MSA_MAC_COUNT == (next_y_processing ? 4'd15 : 4'd7)) begin 
					t_result1 <= (t_accum1 + Mult_result_1 + 32'sd256) >>> 9;
					t_result2 <= (t_accum2 + Mult_result_2 + 32'sd256) >>> 9;
					t_write_valid <= 3'd1;
						
					if (msb_t_done) begin
						m2state <= MSB_LO0;
					end
					
					MSA_MAC_COUNT <= 1'd0;
					
				end else begin
					MSA_MAC_COUNT <= MSA_MAC_COUNT + 1'd1;
				end
				
				if (s_addr_counter < (y_processing ? 8'd64 : 8'd32)) begin
					bram3_rw_address_b <= `S_BASE + s_addr_counter;
					s_addr_counter <= s_addr_counter + 8'd1;
				end
							
				// Setting up reading S' for T calc 
				
				M2_bram3_rw_address_a <= s_prime_read_addr_counter;

		
				// Setting up C reading for T calc
				if (next_y_processing) begin
					bram1_read_address_a <= c_16_addr_counter;
					bram1_read_address_b <= c_16_addr_counter + 8'd1;
				end else begin
					bram2_read_address_a <= c_8_addr_counter;
					bram2_read_address_b <= c_8_addr_counter + 8'd1;
				end
				
				if (c_row == (next_y_processing ? 8'd15 : 8'd7)) begin
					c_row <= 1'b0;
					s_col <= 1'b0;
				
					if (c_col == (next_y_processing ? 8'd14 : 8'd6)) begin
						 c_col <= 8'd0;
						 if (s_row == 8'd7) begin
							msb_t_done <= 1'b1;
						 end
						 else s_row <= s_row + 8'd1;
					end else begin
						 c_col <= c_col + 8'd2;
					end
				end else begin
					 c_row <= c_row + 8'd1;
					 s_col <= s_col + 8'd1;
				end
				
				Mult_op_1 <= M2_bram3_read_data_a;
				Mult_op_3 <= M2_bram3_read_data_a;
				
				if (next_y_processing) begin
					 Mult_op_2 <= bram1_read_data_a;
					 Mult_op_4 <= bram1_read_data_b;
				end else begin
					 Mult_op_2 <= bram2_read_data_a;
					 Mult_op_4 <= bram2_read_data_b;
				end
				
				if (MSA_MAC_COUNT == (next_y_processing ? 4'd15 : 4'd7)) begin
					t_accum1 <= 1'b0;
					t_accum2 <= 1'b0;
				
				end else begin
					t_accum1 <= t_accum1 + Mult_result_1;
					t_accum2 <= t_accum2 + Mult_result_2;
				end
							
				// For writing S
				M2_SRAM_address <= output_address_counter;

				case (sram_parity)
					even: begin
						M2_SRAM_we_n <= 1'b0;
						// We have word 1 and Word 2 on this cycle, SRAM W1 = BRAM W1[15:8] cat BRAM W2 [15:8]
						SRAM_write_data <= {so_even_buffer[15:8], bram3_read_data_b[15:8]};
						so_odd_buffer <= {so_even_buffer[7:0], bram3_read_data_b[7:0]};
						sram_parity <= odd;
				
						o_row <= o_row + 1;
						
					end
					
					
					odd: begin
						M2_SRAM_we_n <= 1'b0;
						// Next cycle is lower bits of the words, but write it into the same SRAM col but 1 row down
						SRAM_write_data <= so_odd_buffer;
						so_even_buffer <= bram3_read_data_b;
						
						if (o_col == (y_processing ? 18'd7 : 18'd3) && o_row != 8'd7) begin
							o_row <= o_row + 8'd1;
							sram_parity <= even;
							o_col <= '0;
						end else if (o_col == (y_processing ? 18'd7 : 18'd3) && o_row == 8'd7) begin
							
							sram_parity <= idle;
						
						end else begin
							o_row <= o_row - 1;
							o_col <= o_col + 1;
							sram_parity <= even;
						end
						
					end
					
					idle: begin
						M2_SRAM_we_n <= 1'b1;
						/////
						// Startup buffering now happens in MSB_LI2.
						/////
					end
					
				endcase
						
		end
		
		MSB_LO0: begin
			// Finish all four halves of the final T pair while S drains.
			case (t_write_valid)
				3'd1: begin
					bram4_write_enable_a <= 1'b1;
					bram4_write_data_a <= t_result1[31:16];
					bram4_rw_address_a <= t_addr_counter;
					t_addr_counter <= t_addr_counter + 8'd1;
					t_write_valid <= 3'd2;
				end

				3'd2: begin
					bram4_write_enable_a <= 1'b1;
					bram4_write_data_a <= t_result1[15:0];
					bram4_rw_address_a <= t_addr_counter;
					t_addr_counter <= t_addr_counter + 8'd1;
					t_write_valid <= 3'd3;
				end

				3'd3: begin
					bram4_write_enable_a <= 1'b1;
					bram4_write_data_a <= t_result2[31:16];
					bram4_rw_address_a <= t_addr_counter;
					t_addr_counter <= t_addr_counter + 8'd1;
					t_write_valid <= 3'd4;
				end

				3'd4: begin
					bram4_write_enable_a <= 1'b1;
					bram4_write_data_a <= t_result2[15:0];
					bram4_rw_address_a <= t_addr_counter;
					t_addr_counter <= t_addr_counter + 8'd1;
					t_write_valid <= 3'd0;
				end

				3'd0: begin
					bram4_write_enable_a <= 1'b0;
				end
			endcase

			if (sram_parity != idle) begin
				M2_SRAM_address <= output_address_counter;
				M2_SRAM_we_n <= 1'b0;

				if (s_addr_counter < (y_processing ? 8'd64 : 8'd32)) begin
					bram3_rw_address_b <= `S_BASE + s_addr_counter;
					s_addr_counter <= s_addr_counter + 8'd1;
				end
			end

			case (sram_parity)
				even: begin
					SRAM_write_data <= {so_even_buffer[15:8], bram3_read_data_b[15:8]};
					so_odd_buffer <= {so_even_buffer[7:0], bram3_read_data_b[7:0]};
					sram_parity <= odd;
					o_row <= o_row + 18'd1;
				end

				odd: begin
					SRAM_write_data <= so_odd_buffer;
					so_even_buffer <= bram3_read_data_b;

					if (o_col == (y_processing ? 18'd7 : 18'd3) && o_row != 18'd7) begin
						o_row <= o_row + 18'd1;
						o_col <= '0;
						sram_parity <= even;
					end else if (o_col == (y_processing ? 18'd7 : 18'd3) && o_row == 18'd7) begin
						sram_parity <= idle;
					end else begin
						o_row <= o_row - 18'd1;
						o_col <= o_col + 18'd1;
						sram_parity <= even;
					end
				end

				idle: begin
					M2_SRAM_we_n <= 1'b1;
				end
			endcase

			// The final lower half commits at this edge before leaving.
			if (sram_parity == idle && t_write_valid == 3'd0) begin
				m2state <= MSB_LO1;
			end
			
		end
		
		MSB_LO1: begin 
			// Both T results have committed; release the write port.
			M2_SRAM_we_n <= 1'b1;
			bram4_write_enable_a <= 1'b0;
			t_write_valid <= 3'd0;
			t_addr_counter <= 8'd0;
			t_accum <= 32'sd0;
			t_accum1 <= 32'sd0;
			t_accum2 <= 32'sd0;
			t_row <= 3'd0;
			t_col <= 5'd0;
			c_row <= 8'd0;
			c_col <= 8'd0;
			o_row <= 18'd0;
			o_col <= 18'd0;
			s_row <= 1'b0;
			s_col <= 1'b0;
			m2state <= MSA_LI0;

			// Advance the output block only after its SRAM writes finish.
			if (block_col_offset == 18'd13) begin
				block_col_offset <= 18'd0;

				if (block_row_offset == 18'd20) begin
					block_row_offset <= 18'd0;

					if (y_processing) begin
						y_processing <= 1'b0;
						u_processing <= 1'b1;
						v_processing <= 1'b0;
					end else if (u_processing) begin
						u_processing <= 1'b0;
						v_processing <= 1'b1;
					end else if (v_processing) begin
						m2state <= M2_DONE;
					end
				end else begin
					block_row_offset <= block_row_offset + 18'd1;
				end
			end else begin
				block_col_offset <= block_col_offset + 18'd1;
			end
			
		end
		M2_DONE: begin
			done <= 1'b1;
			bram4_write_enable_a <= 1'b0;
		
		end
	  endcase
    end
end

endmodule
