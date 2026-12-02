`timescale 1ns/100ps
`include "define_state.h"
module dual_port_RAM #(parameter INIT_FILE="") (input clock,input [7:0] address_a,address_b,input [15:0] data_a,data_b,input wren_a,wren_b,output reg [15:0] q_a,q_b);
reg [15:0] mem[0:255];
always @(posedge clock) begin
q_a <= mem[address_a]; q_b <= mem[address_b];
if(wren_a) mem[address_a]<=data_a;
if(wren_b) mem[address_b]<=data_b;
end
endmodule
module tb;
reg clk=0; always #10 clk=~clk;
reg resetn=0;
milestone2 dut(.CLOCK_50_I(clk),.resetn(resetn),.start(1'b0),.SRAM_read_data(16'd0),.SRAM_address(),.SRAM_write_data(),.SRAM_we_n(),.done());
integer i,j,expected,actual,cycles,writes=0;
always @(posedge clk) begin
 if(resetn && dut.bram4_write_enable_a) begin
  if(dut.bram4_rw_address_a!==writes) $fatal(1,"unexpected write address");
  writes=writes+1;
 end
end
initial begin
#25; resetn=1;
@(negedge clk);
for(i=0;i<256;i=i+1) begin
 dut.bram1.mem[i]=((i*37)%511)-255;
 dut.bram3.mem[i]=((i*73)%1023)-511;
end
dut.m2state=milestone2_states::S_5;
cycles=0;
while(dut.m2state!=milestone2_states::TCC_3 && cycles<300) begin @(negedge clk); cycles=cycles+1; end
if(cycles>=300) $fatal(1,"timeout");
@(negedge clk);
for(j=0;j<16;j=j+1) begin
 expected=0;
 for(i=0;i<16;i=i+1) expected=expected+$signed(dut.bram3.mem[i])*$signed(dut.bram1.mem[i*16+j]);
 expected=(expected+256)>>>9;
 actual={dut.bram4.mem[2*j],dut.bram4.mem[2*j+1]};
 if(actual!==expected) $fatal(1,"column %0d got %0d expected %0d",j,actual,expected);
end
if(dut.t_result_valid || dut.bram4_write_enable_a) $fatal(1,"final write not cleared");
if(writes!=32 || dut.t_addr_counter!=32) $fatal(1,"expected 32 BRAM writes");
if(dut.c_col!=0 || dut.s_addr_counter!=22 || dut.c_row!=6) $fatal(1,"next row counters incorrect");
$display("PASS: all 16 results written, final result written in CC (%0d cycles)",cycles);
$finish;
end
endmodule
