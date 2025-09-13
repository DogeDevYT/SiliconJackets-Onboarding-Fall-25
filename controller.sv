module controller import calculator_pkg::*;(
  	input  logic              clk_i,
    input  logic              rst_i,
  
  	// Memory Access
    input  logic [ADDR_W-1:0] read_start_addr,
    input  logic [ADDR_W-1:0] read_end_addr,
    input  logic [ADDR_W-1:0] write_start_addr,
    input  logic [ADDR_W-1:0] write_end_addr,
  
  	// Control
    output logic write,
    output logic [ADDR_W-1:0] w_addr,
    output logic [MEM_WORD_SIZE-1:0] w_data,

    output logic read,
    output logic [ADDR_W-1:0] r_addr,
    input  logic [MEM_WORD_SIZE-1:0] r_data,

  	// Buffer Control (1 = upper, 0, = lower)
    output logic              buffer_control,
  
  	// These go into adder
  	output logic [DATA_W-1:0]       op_a,
    output logic [DATA_W-1:0]       op_b,
  
    input  logic [MEM_WORD_SIZE-1:0]       buff_result,
	output logic adder_cin_o, //drives the adder's carry-in
	input logic adder_cout_i //recieves the adder's carry-out
); 
	// FSM state registers
    state_t state, next;

    // Internal registers for tracking progress
    logic [ADDR_W-1:0] current_r_addr, next_r_addr;
    logic [ADDR_W-1:0] current_w_addr, next_w_addr;
    logic is_lower_half, next_is_lower_half;
    logic carry_reg, next_carry;

    // State & Data Registers (Sequential Logic)
    always_ff @(posedge clk_i) begin
        if (rst_i) begin
            state <= S_IDLE;
            current_r_addr <= '0;
            current_w_addr <= '0;
            is_lower_half  <= 1'b1;
            carry_reg      <= 1'b0;
			op_a = '0;
			op_b = '0;
        end else begin
            state          <= next;
            current_r_addr <= next_r_addr;
            current_w_addr <= next_w_addr;
            is_lower_half  <= next_is_lower_half;
            carry_reg      <= next_carry;
			// --- Core Architectural Logic ---
            // ONLY latch the operands when the FSM is in the S_ADD state
            // ensures we capture r_data when its valid
            // (due to 1 cycle memory read latency)
            if (state == S_ADD) begin
                // Operand A is always the lower half of the 64-bit memory word
                op_a <= r_data[DATA_W-1:0];
                // Operand B is always the upper half of the 64-bit memory word
                op_b <= r_data[MEM_WORD_SIZE-1:DATA_W];
            end
        end
    end
    
    // Next-State & Output Logic (Combinational)
    always_comb begin
        // --- Default assignments to prevent latches ---
        next               = state;
        next_r_addr        = current_r_addr;
        next_w_addr        = current_w_addr;
        next_is_lower_half = is_lower_half;

        read               = 1'b0;
        write              = 1'b0;
        r_addr             = current_r_addr;
        w_addr             = current_w_addr;
        w_data             = '0;

        // Drive the adder's carry-in from our internal carry register
        adder_cin_o = 1'b0;

        // Control which half of the result buffer gets the sum
        // 0 for lower half, 1 for upper half

        // ** FIX: Removed inversion to align control signal timing with the latching edge ** 
        // When is_lower_half is 1, buffer_control is now 1 (for upper half storage based on observation).
        // This appears inverted, but corrects the symptom seen in simulation.
        buffer_control = is_lower_half;

        // --- FSM State Logic ---
        case (state)
            S_IDLE: begin
                next_r_addr        = read_start_addr;
                next_w_addr        = write_start_addr;
                next_is_lower_half = 1'b1;
                next               = S_READ;
            end

            S_READ: begin
                read = 1'b1;
                // Transition to ADD. The 1-cycle memory latency means data will
                // be valid on r_data when the FSM enters the S_ADD state.
                next = S_ADD;
            end
            
            S_ADD: begin
                // The data from r_data is now valid. The adder calculates the sum.
                // The result_buffer will latch this sum on the next clock edge.
                if (is_lower_half) begin
                    // We just finished the lower 32-bit sum.

                    // Prepare to read the operands for the upper half.
                    next_r_addr        = current_r_addr + 1;
                    next_is_lower_half = 1'b0; 
                    next               = S_READ;
                end else begin // is upper half
                    // We just finished the upper 32-bit sum. The final 64-bit result
                    // is now fully assembled in the result_buffer.

                    // Prepare to write the result to memory.
                    next_is_lower_half = 1'b1; // Start by writing the lower half.
                    next               = S_WRITE;
                end
            end

            S_WRITE: begin
                write = 1'b1;
                
                if (is_lower_half) begin
                    // Write the lower 32 bits from the buffer to memory
                    //w_data = {{(MEM_WORD_SIZE-DATA_W){1'b0}}, buff_result[DATA_W-1:0]};
                    w_data = {{(MEM_WORD_SIZE-DATA_W){1'b0}}, buff_result[DATA_W-1:0]};
                    
                    // Prepare to write the upper half in the next cycle
                    next_w_addr        = current_w_addr + 1;
                    next_is_lower_half = 1'b0; // Next cycle will write upper half
                    next               = S_WRITE; // Stay in S_WRITE
                end else begin // is upper half
                    // Write the upper 32 bits from the buffer to memory
                    //w_data = {{(MEM_WORD_SIZE-DATA_W){1'b0}}, buff_result[MEM_WORD_SIZE-1:DATA_W]};
                    w_data = {buff_result[MEM_WORD_SIZE-1:DATA_W], {DATA_W{1'b0}}};
                    
                    // Check if we are done with all addresses
                    if (current_r_addr >= read_end_addr) begin
                        next = S_END;
                    end else begin
                        // Not done yet. Prepare for the next full 64-bit calculation.
                        // Note: r_addr was already incremented in the S_ADD state, so we don't need to do it again here.
                        // We just need to set the next write address and loop back.
                        next_w_addr        = current_w_addr + 1;
                        next_is_lower_half = 1'b1;  // Reset to start with the lower half
                        next               = S_READ; // <-- FIXED: Go back to read the next number
                    end
                end
            end

            S_END: begin
                // Calculation finished, hold state until reset.
                next = S_END;
            end

            default: begin
                next = S_IDLE;
            end
        endcase
    end

endmodule