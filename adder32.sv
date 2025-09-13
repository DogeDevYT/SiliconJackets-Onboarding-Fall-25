/*
* Module describing a 32-bit ripple carry adder, with no carry output or input
*/
module adder32 import calculator_pkg::*; (
    input logic cin_i, //carry in for the 32 bit adder
    input logic [DATA_W - 1 : 0] a_i,
    input logic [DATA_W - 1 : 0] b_i,
    output logic [DATA_W - 1 : 0] sum_o,
    output logic cout_o //carry out for the 32 bit adder
);
    // Internal wire array to chain the carreis 
    // 31:0 since we have to store 31 carries, plus C0
    logic [DATA_W-1:0] C;

    //First carry-in hard-wired to 0
    assign C[0] = cin_i;

    //final carry-out is the last carry in the chain
    assign cout_o = C[DATA_W];

    //Create loop control variable
    // must be declared as genvar
    genvar i;

    //TODO: use a generate block to chain together 32 full adders. 
    // Imagine you are connecting 32 single-bit adder modules together. 
    generate
        // Loop from 0 to 31 to create 32 instances of the full_adder.
        for (i = 0; i < 32; i = i + 1) begin : adder_chain
            // Instantiate the 1-bit full adder
            full_adder u_fa (
                .a    (a_i[i]),       // Connect to the i-th bit of A
                .b    (b_i[i]),       // Connect to the i-th bit of B
                .cin  (C[i]),       // carry-in is C[i]
                .s  (sum_o[i]),     // Output is the i-th bit of Sum
                .cout (C[i+1])      // carry-out is C[i+1]
            );
        end
    endgenerate

endmodule