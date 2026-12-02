`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

`define U_BASE 18'd18816
`define Y_BASE 18'd0
`define V_BASE 18'd28224
`define RGB_BASE 18'd205696

module milestone1 (
    input  logic        CLOCK_50_I,
    input  logic        resetn,
    input  logic        start,

    input  logic [15:0] SRAM_read_data,

    output logic [17:0] SRAM_address,
    output logic [15:0] SRAM_write_data,
    output logic        SRAM_we_n,

    output logic        done
);

logic [7:0] YBuffer [1:0];
logic [7:0] UBuffer [7:0];
logic [7:0] VBuffer [7:0];

logic [7:0] UBuffer_temp;
logic [7:0] VBuffer_temp;

logic signed [31:0] Mult_op_1, Mult_op_2;
logic signed [31:0] Mult_op_3, Mult_op_4;
logic signed [31:0] Mult_op_5, Mult_op_6;

logic signed [63:0] Mult_result_long_1;
logic signed [63:0] Mult_result_long_2;
logic signed [63:0] Mult_result_long_3;

logic signed [31:0] Mult_result_1;
logic signed [31:0] Mult_result_2;
logic signed [31:0] Mult_result_3;

assign Mult_result_long_1 = Mult_op_1 * Mult_op_2;
assign Mult_result_long_2 = Mult_op_3 * Mult_op_4;
assign Mult_result_long_3 = Mult_op_5 * Mult_op_6;

assign Mult_result_1 = Mult_result_long_1[31:0];
assign Mult_result_2 = Mult_result_long_2[31:0];
assign Mult_result_3 = Mult_result_long_3[31:0];

logic [31:0] Mult_temp_result; 

logic signed [31:0] Uacc = 32'sd0;
logic signed [31:0] Vacc = 32'sd0;

logic [7:0] Uprime = 8'sd0;
logic [7:0] Vprime = 8'sd0;

logic signed [31:0] R; // for matrix multiplication
logic signed [31:0] G; // for matrix multiplication
logic signed [31:0] B; // for matrix multiplication

M1State state;

logic [17:0] y_address_count = 18'd0;
logic [17:0] u_address_count = 18'd0;
logic [17:0] v_address_count = 18'd0;

logic [17:0] rgb_address_count;

logic [7:0] pixel_counter;

logic [6:0] pixel_pair_col = 7'd0;  // 0–111, horizontal pair index
logic [7:0] pixel_row = 8'd0;       // 0–167, image row index

logic read_toggle;

function automatic logic [7:0] clip_to_byte(input int signed value);
    if (value > 255)
        return 8'd255;
    else if (value < 0)
        return 8'd0;
    else
        return value[7:0];
endfunction

always_ff @(posedge CLOCK_50_I or negedge resetn) begin
	if (~resetn) begin
		state <= S_IDLE_M1;
		y_address_count <= 18'd0;
		u_address_count <= 18'd0;
		v_address_count <= 18'd0;
		SRAM_we_n <= 1'b1;
		rgb_address_count <= 18'd0;
		pixel_counter <= 8'd0;
		read_toggle <= 1'b1;
		pixel_pair_col <= 7'd0;
		pixel_row <= 8'd0;
		done <= 1'b0;
	end
	else begin
	
		case(state)

            S_IDLE_M1: begin
                if (start == 1'b1) begin
                    SRAM_address <= `Y_BASE + y_address_count;
                    y_address_count <= y_address_count + 1'b1;
                    SRAM_we_n <= 1'b1;
                    state <= S_0;
                end
                else state <= S_IDLE_M1;
            end

            S_0: begin // Request U0 U1
                SRAM_address <= `U_BASE + u_address_count;
                u_address_count <= u_address_count + 1'b1;
                state <= S_1;
                SRAM_we_n <= 1'b1;
            end

            S_1: begin // Request V0 V1
                SRAM_address <= `V_BASE + v_address_count;
                v_address_count <= v_address_count + 1'b1;
                state <= S_2;
            end

            S_2: begin // Request U2 U3, obtain Y0 Y1
                SRAM_address <= `U_BASE + u_address_count;
                u_address_count <= u_address_count + 1'b1;

                if (pixel_row == 8'd0) begin
                    YBuffer[0] <= SRAM_read_data[15:8];
                    YBuffer[1] <= SRAM_read_data[7:0];
                end

                state <= S_3;
            end

            S_3: begin // Request V2 V3, obtain U0 U1
                SRAM_address <= `V_BASE + v_address_count;
                v_address_count <= v_address_count + 1'b1;

                UBuffer[0] <= SRAM_read_data[15:8];
                UBuffer[1] <= SRAM_read_data[7:0];

                state <= S_4;
            end

            S_4: begin // Request U4 U5, obtain V0 V1
                SRAM_address <= `U_BASE + u_address_count;
                u_address_count <= u_address_count + 1'b1;

                VBuffer[0] <= SRAM_read_data[15:8];
                VBuffer[1] <= SRAM_read_data[7:0];

                state <= S_5;
            end

            S_5: begin // Request V4 V5, obtain U2 U3
                SRAM_address <= `V_BASE + v_address_count;
                v_address_count <= v_address_count + 1'b1;

                UBuffer[2] <= SRAM_read_data[15:8];
                UBuffer[3] <= SRAM_read_data[7:0];

                state <= S_6;
            end

            S_6: begin // Obtain V2 V3, request U6 U7
                SRAM_address <= `U_BASE + u_address_count;
                u_address_count <= u_address_count + 1'b1;

                VBuffer[2] <= SRAM_read_data[15:8];
                VBuffer[3] <= SRAM_read_data[7:0];

                state <= S_7;
            end

            S_7: begin // Obtain U4 U5, request V6 V7
                SRAM_address <= `V_BASE + v_address_count;
                v_address_count <= v_address_count + 1'b1;

                UBuffer[4] <= SRAM_read_data[15:8];
                UBuffer[5] <= SRAM_read_data[7:0];

                state <= S_8;
            end

            S_8: begin // Obtain V4 V5, end Lead-In
                VBuffer[4] <= SRAM_read_data[15:8];
                VBuffer[5] <= SRAM_read_data[7:0];

                state <= CC_0;
            end

            CC_0: begin // Even RGB calculations

                Mult_op_1 <= 32'sd12083;
                Mult_op_3 <= 32'sd1352;
                Mult_op_5 <= 32'sd4678;

                if (pixel_counter == 8'd0) begin
                    // Obtain U6 U7 requested in S_6
                    UBuffer[6] <= SRAM_read_data[15:8];
                    UBuffer[7] <= SRAM_read_data[7:0];

                    // P1: Red
                    Mult_op_2 <= $signed({24'd0, VBuffer[0]}) - 32'sd128;

                    // P2: Green
                    Mult_op_4 <= $signed({24'd0, UBuffer[0]}) - 32'sd128;

                    // P3: Green
                    Mult_op_6 <= $signed({24'd0, VBuffer[0]}) - 32'sd128;
                end
                else if (pixel_counter == 8'd2) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[1]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, UBuffer[1]}) - 32'sd128;
                    Mult_op_6 <= $signed({24'd0, VBuffer[1]}) - 32'sd128;
                end
                else if (pixel_counter == 8'd4) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[2]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, UBuffer[2]}) - 32'sd128;
                    Mult_op_6 <= $signed({24'd0, VBuffer[2]}) - 32'sd128;
                end
                else begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[3]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, UBuffer[3]}) - 32'sd128;
                    Mult_op_6 <= $signed({24'd0, VBuffer[3]}) - 32'sd128;
                end

                if (pixel_counter != 8'd0) begin
                    SRAM_write_data <= {clip_to_byte(G), clip_to_byte(B)};
                    SRAM_address <= `RGB_BASE + rgb_address_count;
                    rgb_address_count <= rgb_address_count + 1'b1;
                    SRAM_we_n <= 1'b0;

                    if (pixel_counter >= 8'd8) begin
                        if (read_toggle) begin
                            VBuffer[7] <= SRAM_read_data[15:8];
                            VBuffer_temp <= SRAM_read_data[7:0];
                        end
                        else begin
                            VBuffer[7] <= VBuffer_temp;
                        end
                    end
                end

                state <= CC_1;
            end

            CC_1: begin
                // Calculate even R and G
                SRAM_we_n <= 1'b1;
                R <= (($signed({24'd0, YBuffer[0]}) <<< 13)
                    + Mult_result_1 + 32'sd4096) >>> 13;

                G <= (($signed({24'd0, YBuffer[0]}) <<< 13)
                    - Mult_result_2 - Mult_result_3 + 32'sd4096) >>> 13;

                // Even B, V Z1, V Z2
                Mult_op_1 <= 32'sd15409;
                Mult_op_3 <= -32'sd6;
                Mult_op_5 <= -32'sd21;

                if (pixel_counter == 8'd0) begin
                    // Obtain V6 V7 requested in S_7
                    VBuffer[6] <= SRAM_read_data[15:8];
                    VBuffer[7] <= SRAM_read_data[7:0];

                    Mult_op_2 <= $signed({24'd0, UBuffer[0]}) - 32'sd128;

                    // V Z1
                    Mult_op_4 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[4]});

                    // V Z2
                    Mult_op_6 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[3]});
                end
                else if (pixel_counter == 8'd2) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[1]}) - 32'sd128;

                    Mult_op_4 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[5]});

                    Mult_op_6 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[4]});
                end
                else if (pixel_counter == 8'd4) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[2]}) - 32'sd128;

                    Mult_op_4 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[6]});

                    Mult_op_6 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[5]});
                end
                else begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[3]}) - 32'sd128;

                    Mult_op_4 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[7]});

                    Mult_op_6 <= $signed({24'd0, VBuffer[1]})
                            + $signed({24'd0, VBuffer[6]});
                end

                if (pixel_counter >= 8'd8) begin
                    if (read_toggle) begin
                        UBuffer[7] <= SRAM_read_data[15:8];
                        UBuffer_temp <= SRAM_read_data[7:0];
                    end
                    else begin
                        UBuffer[7] <= UBuffer_temp;
                    end
                end

                if (pixel_counter >= 8'd8) read_toggle <= read_toggle ^ 1'b1;

                state <= CC_2;
            end

            CC_2: begin
                // Write R0 G0
                SRAM_address <= `RGB_BASE + rgb_address_count;
                SRAM_write_data <= {clip_to_byte(R), clip_to_byte(G)};
                rgb_address_count <= rgb_address_count + 1'b1;
                SRAM_we_n <= 1'b0;

                // Calculate even B
                B <= (($signed({24'd0, YBuffer[0]}) <<< 13)
                    + Mult_result_1 + 32'sd4096) >>> 13;

                // Accumulate V Z1 and Z2
                Vacc <= Mult_result_2 + Mult_result_3;

                // V Z3, V Z4, U Z1
                Mult_op_1 <= 32'sd59;
                Mult_op_3 <= 32'sd224;
                Mult_op_5 <= -32'sd6;

                if (pixel_counter == 8'd0) begin
                    // V Z3
                    Mult_op_2 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[2]});

                    // V Z4
                    Mult_op_4 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[1]});

                    // U Z1
                    Mult_op_6 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[4]});
                end
                else if (pixel_counter == 8'd2) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[0]})
                            + $signed({24'd0, VBuffer[3]});

                    Mult_op_4 <= $signed({24'd0, VBuffer[1]})
                            + $signed({24'd0, VBuffer[2]});

                    Mult_op_6 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[5]});
                end
                else if (pixel_counter == 8'd4) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[1]})
                            + $signed({24'd0, VBuffer[4]});

                    Mult_op_4 <= $signed({24'd0, VBuffer[2]})
                            + $signed({24'd0, VBuffer[3]});

                    Mult_op_6 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[6]});
                end
                else begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[2]})
                            + $signed({24'd0, VBuffer[5]});

                    Mult_op_4 <= $signed({24'd0, VBuffer[3]})
                            + $signed({24'd0, VBuffer[4]});

                    Mult_op_6 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[7]});
                end

                state <= CC_3;
            end

            CC_3: begin
                SRAM_we_n <= 1'b1;
                SRAM_address <= `Y_BASE + y_address_count;
                y_address_count <= y_address_count + 1'b1;

                // Finish V interpolation directly
                Vprime <= clip_to_byte(
                    (Vacc + Mult_result_1 + Mult_result_2) >>> 9
                );

                // Initialize U accumulation with U Z1
                Uacc <= Mult_result_3;

                // U Z2, U Z3, U Z4
                Mult_op_1 <= -32'sd21;
                Mult_op_3 <= 32'sd59;
                Mult_op_5 <= 32'sd224;

                if (pixel_counter == 8'd0) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[3]});

                    Mult_op_4 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[2]});

                    Mult_op_6 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[1]});
                end
                else if (pixel_counter == 8'd2) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[4]});

                    Mult_op_4 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[3]});

                    Mult_op_6 <= $signed({24'd0, UBuffer[1]})
                            + $signed({24'd0, UBuffer[2]});
                end
                else if (pixel_counter == 8'd4) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[0]})
                            + $signed({24'd0, UBuffer[5]});

                    Mult_op_4 <= $signed({24'd0, UBuffer[1]})
                            + $signed({24'd0, UBuffer[4]});

                    Mult_op_6 <= $signed({24'd0, UBuffer[2]})
                            + $signed({24'd0, UBuffer[3]});
                end
                else begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[1]})
                            + $signed({24'd0, UBuffer[6]});

                    Mult_op_4 <= $signed({24'd0, UBuffer[2]})
                            + $signed({24'd0, UBuffer[5]});

                    Mult_op_6 <= $signed({24'd0, UBuffer[3]})
                            + $signed({24'd0, UBuffer[4]});
                end

                if (pixel_counter > 8'd4) begin
                    if (pixel_pair_col < 7'd107) begin
                        UBuffer[0] <= UBuffer[1];
                        UBuffer[1] <= UBuffer[2];
                        UBuffer[2] <= UBuffer[3];
                        UBuffer[3] <= UBuffer[4];
                        UBuffer[4] <= UBuffer[5];
                        UBuffer[5] <= UBuffer[6];
                        UBuffer[6] <= UBuffer[7];
                        UBuffer[7] <= 0;

                        VBuffer[0] <= VBuffer[1];
                        VBuffer[1] <= VBuffer[2];
                        VBuffer[2] <= VBuffer[3];
                        VBuffer[3] <= VBuffer[4];
                        VBuffer[4] <= VBuffer[5];
                        VBuffer[5] <= VBuffer[6];
                        VBuffer[6] <= VBuffer[7];
                        VBuffer[7] <= 0;
                    end
                end

                state <= CC_4;
            end

            CC_4: begin
                if (pixel_counter > 8'd4) begin
                    if (read_toggle) begin
                        if (pixel_pair_col < 7'd107) begin
                            SRAM_address <= `V_BASE + v_address_count;
                            v_address_count <= v_address_count + 1'b1;
                        end
                    end
                end

                // Finish U interpolation
                Uprime <= clip_to_byte(
                    (Uacc + Mult_result_1 + Mult_result_2
                        + Mult_result_3) >>> 9
                );

                // P1: Odd Red from Vprime
                Mult_op_1 <= 32'sd12083;
                Mult_op_2 <= $signed({24'd0, Vprime}) - 32'sd128;

                // P3: Odd Green from Vprime
                Mult_op_3 <= 32'sd4678;
                Mult_op_4 <= $signed({24'd0, Vprime}) - 32'sd128;

                state <= CC_5;
            end

            CC_5: begin
                if (pixel_counter > 8'd4) begin
                    if (pixel_pair_col < 7'd107) begin
                        if (read_toggle) begin
                            SRAM_address <= `U_BASE + u_address_count;
                            u_address_count <= u_address_count + 1'b1;
                        end
                    end
                end

                // Partial odd G from Vprime
                G <= ($signed({24'd0, YBuffer[1]}) <<< 13)
                    - Mult_result_2 + 32'sd4096;
                // Calculate and store R1 for CC_6
                R <= (($signed({24'd0, YBuffer[1]}) <<< 13)
                    + Mult_result_1 + 32'sd4096) >>> 13;

                // P2: Odd Green from Uprime
                Mult_op_1 <= 32'sd1352;
                Mult_op_2 <= $signed({24'd0, Uprime}) - 32'sd128;

                // P4: Odd Blue from Uprime
                Mult_op_3 <= 32'sd15409;
                Mult_op_4 <= $signed({24'd0, Uprime}) - 32'sd128;

                state <= CC_6;
            end

            CC_6: begin
                // Get new Y for next pixel pair
                YBuffer[0] <= SRAM_read_data[15:8];
                YBuffer[1] <= SRAM_read_data[7:0];

                // Write Blue and R directly from sum
                SRAM_write_data <= {clip_to_byte(B), clip_to_byte(R)};
                SRAM_address <= `RGB_BASE + rgb_address_count;
                rgb_address_count <= rgb_address_count + 1'b1;
                SRAM_we_n <= 1'b0;

                G <= (G - Mult_result_1) >>> 13;
                B <= ((($signed({24'd0, YBuffer[1]}) <<< 13)+ Mult_result_2 + 32'sd4096) >>> 13);

                if (pixel_counter <= 8'd4) begin
                    state <= CC_0;
                end
                else if (pixel_pair_col == 7'd107) begin
                    state <= LO_0;
                end else state <= CC_0;
                pixel_pair_col <= pixel_pair_col + 1'b1;
                pixel_counter <= pixel_counter + 2;
            end
			
            LO_0: begin
                // Final RGB word from the last Common Case pair (214-215).
                if (pixel_counter == 8'd216) begin
                    SRAM_address <= `RGB_BASE + rgb_address_count;
                    SRAM_write_data <= {clip_to_byte(G), clip_to_byte(B)};
                    rgb_address_count <= rgb_address_count + 1'b1;
                    SRAM_we_n <= 1'b0;
                end else SRAM_we_n <= 1'b1;

                // Even RGB: R uses V, G uses U and V.
                Mult_op_1 <= 32'sd12083;
                Mult_op_3 <= 32'sd1352;
                Mult_op_5 <= 32'sd4678;
                if (pixel_counter == 8'd216) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[4]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, UBuffer[4]}) - 32'sd128;
                    Mult_op_6 <= $signed({24'd0, VBuffer[4]}) - 32'sd128;
                end
                else if (pixel_counter == 8'd218) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[5]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, UBuffer[5]}) - 32'sd128;
                    Mult_op_6 <= $signed({24'd0, VBuffer[5]}) - 32'sd128;
                end
                else if (pixel_counter == 8'd220) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[6]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, UBuffer[6]}) - 32'sd128;
                    Mult_op_6 <= $signed({24'd0, VBuffer[6]}) - 32'sd128;
                end
                else if (pixel_counter == 8'd222) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[7]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, UBuffer[7]}) - 32'sd128;
                    Mult_op_6 <= $signed({24'd0, VBuffer[7]}) - 32'sd128;
                end
                state <= LO_1;
            end

            LO_1: begin
                // Finish even R/G and prepare RGB output address.
                SRAM_we_n <= 1'b1;
                SRAM_address <= `RGB_BASE + rgb_address_count;
                R <= (($signed({24'd0, YBuffer[0]}) <<< 13)
                    + Mult_result_1 + 32'sd4096) >>> 13;
                G <= (($signed({24'd0, YBuffer[0]}) <<< 13)
                    - Mult_result_2 - Mult_result_3 + 32'sd4096) >>> 13;

                // Even B, V interpolation Z1/Z2.
                Mult_op_1 <= 32'sd15409;
                Mult_op_3 <= -32'sd6;
                Mult_op_5 <= -32'sd21;
                if (pixel_counter == 8'd216) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[4]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, VBuffer[1]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, VBuffer[2]}) + $signed({24'd0, VBuffer[7]});
                end
                else if (pixel_counter == 8'd218) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[5]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, VBuffer[2]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, VBuffer[3]}) + $signed({24'd0, VBuffer[7]});
                end
                else if (pixel_counter == 8'd220) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[6]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, VBuffer[3]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, VBuffer[4]}) + $signed({24'd0, VBuffer[7]});
                end
                else if (pixel_counter == 8'd222) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[7]}) - 32'sd128;
                    Mult_op_4 <= $signed({24'd0, VBuffer[4]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, VBuffer[5]}) + $signed({24'd0, VBuffer[7]});
                end
                state <= LO_2;
            end

            LO_2: begin
                // First RGB word of this pair, R0/G0.
                SRAM_write_data <= {clip_to_byte(R), clip_to_byte(G)};
                rgb_address_count <= rgb_address_count + 1'b1;
                SRAM_we_n <= 1'b0;

                B <= (($signed({24'd0, YBuffer[0]}) <<< 13)
                    + Mult_result_1 + 32'sd4096) >>> 13;
                Vacc <= Mult_result_2 + Mult_result_3;

                // V interpolation Z3/Z4, U interpolation Z1.
                Mult_op_1 <= 32'sd59;
                Mult_op_3 <= 32'sd224;
                Mult_op_5 <= -32'sd6;
                if (pixel_counter == 8'd216) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[3]}) + $signed({24'd0, VBuffer[6]});
                    Mult_op_4 <= $signed({24'd0, VBuffer[4]}) + $signed({24'd0, VBuffer[5]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[1]}) + $signed({24'd0, UBuffer[7]});
                end
                else if (pixel_counter == 8'd218) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[4]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_4 <= $signed({24'd0, VBuffer[5]}) + $signed({24'd0, VBuffer[6]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[2]}) + $signed({24'd0, UBuffer[7]});
                end
                else if (pixel_counter == 8'd220) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[5]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_4 <= $signed({24'd0, VBuffer[6]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[3]}) + $signed({24'd0, UBuffer[7]});
                end
                else if (pixel_counter == 8'd222) begin
                    Mult_op_2 <= $signed({24'd0, VBuffer[6]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_4 <= $signed({24'd0, VBuffer[7]}) + $signed({24'd0, VBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[4]}) + $signed({24'd0, UBuffer[7]});
                end
                state <= LO_3;
            end

            LO_3: begin
                SRAM_we_n <= 1'b1;
                if (!(pixel_counter == 8'd222 && pixel_row == 8'd167)) begin
                    SRAM_address <= `Y_BASE + y_address_count;
                    y_address_count <= y_address_count + 1'b1;
                end

                Vprime <= clip_to_byte((Vacc + Mult_result_1 + Mult_result_2) >>> 9);
                Uacc <= Mult_result_3;

                // U interpolation Z2/Z3/Z4.
                Mult_op_1 <= -32'sd21;
                Mult_op_3 <= 32'sd59;
                Mult_op_5 <= 32'sd224;
                if (pixel_counter == 8'd216) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[2]}) + $signed({24'd0, UBuffer[7]});
                    Mult_op_4 <= $signed({24'd0, UBuffer[3]}) + $signed({24'd0, UBuffer[6]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[4]}) + $signed({24'd0, UBuffer[5]});
                end
                else if (pixel_counter == 8'd218) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[3]}) + $signed({24'd0, UBuffer[7]});
                    Mult_op_4 <= $signed({24'd0, UBuffer[4]}) + $signed({24'd0, UBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[5]}) + $signed({24'd0, UBuffer[6]});
                end
                else if (pixel_counter == 8'd220) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[4]}) + $signed({24'd0, UBuffer[7]});
                    Mult_op_4 <= $signed({24'd0, UBuffer[5]}) + $signed({24'd0, UBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[6]}) + $signed({24'd0, UBuffer[7]});
                end
                else if (pixel_counter == 8'd222) begin
                    Mult_op_2 <= $signed({24'd0, UBuffer[5]}) + $signed({24'd0, UBuffer[7]});
                    Mult_op_4 <= $signed({24'd0, UBuffer[6]}) + $signed({24'd0, UBuffer[7]});
                    Mult_op_6 <= $signed({24'd0, UBuffer[7]}) + $signed({24'd0, UBuffer[7]});
                end
                state <= LO_4;
            end

            LO_4: begin
                Uprime <= clip_to_byte((Uacc + Mult_result_1 + Mult_result_2 + Mult_result_3) >>> 9);

                // Odd R and odd G contribution from Vprime.
                Mult_op_1 <= 32'sd12083;
                Mult_op_2 <= $signed({24'd0, Vprime}) - 32'sd128;
                Mult_op_3 <= 32'sd4678;
                Mult_op_4 <= $signed({24'd0, Vprime}) - 32'sd128;

                state <= LO_5;
            end

            LO_5: begin
                // Second RGB word: even B0 and odd R1.
                // The odd R result is combinationally ready from LO_4 operands.
                SRAM_address <= `RGB_BASE + rgb_address_count;
                SRAM_write_data <= {clip_to_byte(B), clip_to_byte((($signed({24'd0, YBuffer[1]}) <<< 13)+ Mult_result_1 + 32'sd4096) >>> 13)};
                rgb_address_count <= rgb_address_count + 1'b1;
                SRAM_we_n <= 1'b0;

                // Prepare odd G using existing V product; odd U terms next.
                G <= ($signed({24'd0, YBuffer[1]}) <<< 13)
                    - Mult_result_2 + 32'sd4096;
                Mult_op_1 <= 32'sd1352;
                Mult_op_2 <= $signed({24'd0, Uprime}) - 32'sd128;
                Mult_op_3 <= 32'sd15409;
                Mult_op_4 <= $signed({24'd0, Uprime}) - 32'sd128;

                state <= LO_6;
            end

            LO_6: begin
                // Third and FINAL RGB word: odd G1/B1.
                SRAM_address <= `RGB_BASE + rgb_address_count;
                SRAM_write_data <= {clip_to_byte((G - Mult_result_1) >>> 13),clip_to_byte((($signed({24'd0, YBuffer[1]}) <<< 13)+ Mult_result_2 + 32'sd4096) >>> 13)};
                rgb_address_count <= rgb_address_count + 1'b1;
                SRAM_we_n <= 1'b0;

                // Y was requested in LO_3;
                if (!(pixel_counter == 8'd222 && pixel_row == 8'd167)) begin
                    YBuffer[0] <= SRAM_read_data[15:8];
                    YBuffer[1] <= SRAM_read_data[7:0];
                end

                if (pixel_counter == 8'd222) begin
                    if (pixel_row == 8'd167) begin
                        state <= DONE;
                    end else begin
                        pixel_counter <= 8'd0;
                        pixel_pair_col <= 7'd0;
                        pixel_row <= pixel_row + 1'b1;
                        read_toggle <= 1'b1;
                        state <= S_0;
                    end
                end else begin
                    pixel_counter <= pixel_counter + 8'd2;
                    pixel_pair_col <= pixel_pair_col + 1'b1;
                    state <= LO_0;
                end
            end

            DONE: begin
                SRAM_we_n <= 1'b1;
                done <= 1'b1;
                state <= DONE;
            end

		endcase
	end
end


endmodule