/* 
 * This top_level module integrates the controller, memory, adder, and result buffer to form a complete calculator system.
 * It handles memory reads/writes, arithmetic operations, and result buffering.
 */
module top_lvl import calculator_pkg::*; (
    input  logic                 clk,
    input  logic                 rst,

    // Memory Config
    input  logic [ADDR_W-1:0]    read_start_addr,
    input  logic [ADDR_W-1:0]    read_end_addr,
    input  logic [ADDR_W-1:0]    write_start_addr,
    input  logic [ADDR_W-1:0]    write_end_addr
    
);
  //Put in all logic variables to put into our top level instantiation of controler
  logic [MEM_WORD_SIZE-1:0] w_data, r_data;
  logic write, read, buffer_control, c_in;
  logic [DATA_W-1:0] op_a, op_b; //2 numbers to add together
  logic [ADDR_W-1:0] w_addr, r_addr;

  //adder32 & Result Buffer
  logic [DATA_W-1:0] sum_o;
  logic [MEM_WORD_SIZE-1: 0] buffer_o;   //64-bit output of buffer

  //carry-out from 1st 32 bit addition
  logic carry_to_adder;
  logic carry_from_adder;

  //Any wires, combinational assigns, etc should go at the top for visibility
   
  //TODO: Finish instantiation of your controller module
	controller u_ctrl (
    //Clock & Reset Signals
    .clk_i (clk), // Connect Clock
    .rst_i (rst), // Connect Reset Signal

    //Memory Signals
    .read_start_addr (read_start_addr), //Read start address
    .read_end_addr (read_end_addr), //Read end address
    .write_start_addr (write_start_addr), //Write start address
    .write_end_addr (write_end_addr), //Write end address

    //Control
    .write (write),
    .w_addr (w_addr),
    .w_data (w_data),

    .read (read),
    .r_addr (r_addr),
    .r_data (r_data),

    //Buffer control (1 = upper, 0 = lower)
    .buffer_control (buffer_control),

    //operands (numbers to ad)
    .op_a (op_a),
    .op_b (op_b),

    //buffer result
    .buff_result (buffer_o), //Connect result buffer's output to the datapath correctly

    .adder_cin_o(carry_to_adder),
    .adder_cout_i(carry_from_adder)
  );

    //TODO: Look at the sky130_sram_2kbyte_1rw1r_32x512_8 module and instantiate it using variables defined above.
    // Note: This module has two ports, port 0 for read and write and port 1 for read only. We are using port 0 writing and port 1 for reading in this design.    
    // we have provided all of the input ports of SRAM_A, which you will need to connect to calculator ports inside the parentheses. 
    // Your instantiation for SRAM_A will be similar to SRAM_B. 
  	/*
     * .clk0 : sram macro clock input. Connect to same clock as controller.sv. 
     * .csb0 : chip select, active low. Set low when you want to write. Refer to sky130_sram instantiation to see what value to use for both read and write operations in port 0.
     * .web0 : write enable, active low. Set low when you want to write.  Refer to sky130_sram instantiation to see what value to use for both read and write operations in port 0.
     * .wmask0 : write mask, used to select which bits to write. For this design, we will write all bits, so use 4'hF.
     * .addr0 : address to read/write
     * .din0 : data to write
     * .dout0 : data output from memory when performing a read. Will leave blank here because we are only writing to port 0. 
     * .clk1  : sram macro clock input for port 2. Connect to same clock as controller.sv. 
     * .csb1  : chip select, active low. Set low when you want to read. Since this second port can only be used to read, there is no write enable bit (web) 
     * .addr1 : address to read from. You will supply this value. 
     * .dout1 : data output from the SRAM macro port.
     */
  	
      sky130_sram_2kbyte_1rw1r_32x512_8 sram_A (
        .clk0   (clk),  
        .csb0   (~write),
        .web0   (~write), 
        .wmask0 (4'hF), 
        .addr0  (w_addr), 
        .din0   (w_data[DATA_W-1:0]),
        .dout0  (), 
        .clk1   (clk), 
        .csb1   (~read), 
        .addr1  (r_addr), 
        .dout1  (r_data[DATA_W-1:0]) 
    );

  
    //TODO: Instantiate the second SRAM for the upper half of the memory.
    sky130_sram_2kbyte_1rw1r_32x512_8 sram_B (
      .clk0   (clk),  
      .csb0   (~write),
      .web0   (~write), 
      .wmask0 (4'hF), 
      .addr0  (w_addr), 
      .din0   (w_data[MEM_WORD_SIZE-1:DATA_W]),
      .dout0  (), 
      .clk1   (clk), 
      .csb1   (~read), 
      .addr1  (r_addr), 
      .dout1  (r_data[MEM_WORD_SIZE-1:DATA_W]) 
    );
  	
  	//TODO: Finish instantiation of your adder module
    adder32 u_adder (
      .cin_i (carry_to_adder), //connect to controller output
      .a_i (op_a), //Connect controller output to adder input
      .b_i (op_b), //Connect controler output to adder input
      .sum_o (sum_o),
      .cout_o (carry_from_adder) //connect to controller input
    );
 
    //TODO: Finish instantiation of your result buffer
    result_buffer u_resbuf (
      .clk_i (clk),
      .rst_i (rst),

      .result_i (sum_o), //Connect adder output to buffer input
      .loc_sel (buffer_control), //Directly use controller signal
      .buffer_o (buffer_o)
    );

endmodule
