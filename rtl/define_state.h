`ifndef DEFINE_STATE

// for top state - we have more states than needed
typedef enum logic [2:0] {
	S_IDLE,
	S_UART_RX,
	S_M1, 
	S_M2,
	S_M3
} top_state_type;

typedef enum logic [1:0] {
	S_RXC_IDLE,
	S_RXC_SYNC,
	S_RXC_ASSEMBLE_DATA,
	S_RXC_STOP_BIT
} RX_Controller_state_type;

typedef enum logic [2:0] {
	S_US_IDLE,
	S_US_STRIP_FILE_HEADER_1,
	S_US_STRIP_FILE_HEADER_2,
	S_US_START_FIRST_BYTE_RECEIVE,
	S_US_WRITE_FIRST_BYTE,
	S_US_START_SECOND_BYTE_RECEIVE,
	S_US_WRITE_SECOND_BYTE
} UART_SRAM_state_type;

typedef enum logic [3:0] {
	S_VS_WAIT_NEW_PIXEL_ROW,
	S_VS_NEW_PIXEL_ROW_DELAY_1,
	S_VS_NEW_PIXEL_ROW_DELAY_2,
	S_VS_NEW_PIXEL_ROW_DELAY_3,
	S_VS_NEW_PIXEL_ROW_DELAY_4,
	S_VS_NEW_PIXEL_ROW_DELAY_5,
	S_VS_FETCH_PIXEL_DATA_0,
	S_VS_FETCH_PIXEL_DATA_1,
	S_VS_FETCH_PIXEL_DATA_2,
	S_VS_FETCH_PIXEL_DATA_3
} VGA_SRAM_state_type;

typedef enum logic [7:0] {
    S_IDLE_M1,
    S_0, S_1, S_2, S_3, S_4, S_5, S_6,
    S_7, S_8,
    CC_0, CC_1, CC_2, CC_3, CC_4, CC_5,
    CC_6,
	 LO_0, LO_1, LO_2, LO_3, LO_4, LO_5,
	 LO_6,DONE
} M1State;

typedef enum logic [7:0] {
	S_IDLE_M2, S_M2_0, S_M2_1, S_M2_2, S_M2_3, S_M2_4, S_M2_5,
	TLI_0, TLI_1, T_FIRST_CALC,
	TFW_0, TFW_1, TFW_2,
	MSA_0,
	MSA_LI0, MSA_LI1, MSA_LI2,
	MSA_LO0, MSA_LO1, MSA_LO2,
	MSB_LI0, MSB_LI1,
	MSB_LI2,
	MSB_0, MSB_LO0, MSB_LO1,
	M2_DONE
} M2State;

typedef enum logic [3:0] {
    S_IDLE_M3,
    M3_DONE,
    M3_1, M3_2, M3_3,
    M3_FILL_BUFFER, M3_MAIN,
    M3_DUMP_LI1, M3_DUMP_LI2, M3_DUMP_LI3,
    M3_DUMP,
	 M3_WAIT_START
} M3State;

typedef enum logic [1:0] {s, ne, e, sw} M3Direction;

parameter
   VIEW_AREA_LEFT = 208,
   VIEW_AREA_RIGHT = 432,
   VIEW_AREA_TOP = 156,
   VIEW_AREA_BOTTOM = 324;

`define DEFINE_STATE 1
`endif
