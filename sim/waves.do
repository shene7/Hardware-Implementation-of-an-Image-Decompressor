# activate waveform simulation

view wave

# format signal names in waveform

configure wave -signalnamewidth 1
configure wave -timeline 0
configure wave -timelineunits us

# add signals to waveform

add wave -divider -height 20 {Top-level signals}
add wave -bin UUT/CLOCK_50_I
add wave -bin UUT/resetn
add wave UUT/top_state
add wave -uns UUT/UART_timer

add wave -divider -height 10 {SRAM signals}
add wave -uns UUT/SRAM_address
add wave -hex UUT/SRAM_write_data
add wave -bin UUT/SRAM_we_n
add wave -hex UUT/SRAM_read_data
if (0) {
add wave -divider -height 10 {VGA signals}
add wave -bin UUT/VGA_unit/VGA_HSYNC_O
add wave -bin UUT/VGA_unit/VGA_VSYNC_O
add wave -uns UUT/VGA_unit/pixel_X_pos
add wave -uns UUT/VGA_unit/pixel_Y_pos
add wave -hex UUT/VGA_unit/VGA_red
add wave -hex UUT/VGA_unit/VGA_green
add wave -hex UUT/VGA_unit/VGA_blue
}
# M2 Waves
#
add wave -divider {M2 control}
add wave sim:/TB/UUT/M2/m2state
add wave -uns sim:/TB/UUT/M2/s_addr_counter
add wave -uns sim:/TB/UUT/M2/c_row
add wave -uns sim:/TB/UUT/M2/c_col
add wave -uns sim:/TB/UUT/M2/t_mac_count

#add wave -divider {M2 calculation}
#add wave -hex sim:/TB/UUT/M2/Mult_result_1
#add wave -hex sim:/TB/UUT/M2/Mult_result_2
#add wave -hex sim:/TB/UUT/M2/t_accum
#add wave -hex sim:/TB/UUT/M2/t_result
#add wave -uns sim:/TB/UUT/M2/t_write_valid
#
#add wave -divider {M2 BRAM writes}
#
#add wave -uns sim:/TB/UUT/M2/bram1_read_address_a
#add wave -hex sim:/TB/UUT/M2/bram1_read_data_a
#add wave -uns sim:/TB/UUT/M2/bram1_read_address_b 	
#add wave -hex sim:/TB/UUT/M2/bram1_read_data_b
#
#add wave -uns sim:/TB/UUT/M2/bram2_read_address_a
#add wave -hex sim:/TB/UUT/M2/bram2_read_data_a
#add wave -uns sim:/TB/UUT/M2/bram2_read_address_b
#add wave -hex sim:/TB/UUT/M2/bram2_read_data_b
#
#add wave -uns sim:/TB/UUT/M2/bram3_rw_address_a
#add wave -bin sim:/TB/UUT/M2/bram3_write_enable_a
#add wave -hex sim:/TB/UUT/M2/bram3_read_data_a
#add wave -uns sim:/TB/UUT/M2/bram3_rw_address_b
#add wave -bin sim:/TB/UUT/M2/bram3_write_enable_b
#add wave -hex sim:/TB/UUT/M2/bram3_read_data_b
#
#add wave -uns sim:/TB/UUT/M2/bram4_rw_address_a
#add wave -bin sim:/TB/UUT/M2/bram4_write_enable_a
#add wave -hex sim:/TB/UUT/M2/bram4_read_data_a
#add wave -uns sim:/TB/UUT/M2/bram4_rw_address_b
#
#add wave -hex sim:/TB/UUT/M2/bram4_read_data_b
#add wave -hex sim:/TB/UUT/M2/s_write_data

add wave -divider {Milestone 3}
add wave sim:/TB/UUT/M2/M3_start sim:/TB/UUT/M2/M3_done
add wave sim:/TB/UUT/M2/M3/m3state
add wave -hex sim:/TB/UUT/M2/M3/bitstream_buffer
add wave -unsigned sim:/TB/UUT/M2/M3/valid_bits
add wave -hex sim:/TB/UUT/M2/M3/read_pipe
