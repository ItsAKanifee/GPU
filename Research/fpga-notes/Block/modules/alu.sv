// Simple ALU: multiply-accumulate (combinational)
module alu#(parameter WIDTH = 32) (
    input  logic [WIDTH-1:0] a, b,
    input  logic [4:0] opcode,
    output logic [WIDTH-1:0] result
);

    always_comb begin

        result = '0; // Reset result

        case(opcode)
            // Arithmetic
            5'd0: result = a + b;   // ADD
            5'd1: result = a - b;   // SUB
            5'd2: result = a * b;   // MUL (lower WIDTH bits)

            // Bitwise
            5'd3: result = a & b;   // AND
            5'd4: result = a | b;   // OR
            5'd5: result = a ^ b;   // XOR
            5'd6: result = ~a;      // NOT

            // Shifts
            5'd7: result = a << b;  // SLL
            5'd8: result = (a & 32'h7FFFFFFF) >> b;  // SRL     TODO: This is wrong, change when you can
            5'd9: result = a >> b;  // SRA

            // Comparisons
            5'd10, 5'd16, 5'd22: result[0] = a == b;  // EQ / BR_EQ / MASK_EQ
            5'd11, 5'd17, 5'd23: result[0] = a != b;  // NE / BR_NE / MASK_NE
            5'd12, 5'd18, 5'd24: result[0] = a < b;   // LT / BR_LT / MASK_LT
            5'd13, 5'd19, 5'd25: result[0] = a <= b;  // LE / BR_LE / MASK_LE
            5'd14, 5'd20, 5'd26: result[0] = a > b;   // GT / BR_GT / MASK_GT
            5'd15, 5'd21, 5'd27: result[0] = a >= b;  // GE / BR_GE / MASK_GE
            default: result = '0;
        endcase

    end

endmodule
