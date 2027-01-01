// Set of multiple lanes running a given instruction and reading / writing to LSR
module Block#(parameter WIDTH = 32, LANES = 8, MASK_STACK_DEPTH = 4) (
    input logic [LANES-1:0][WIDTH-1:0] LSU_vec,
    input logic [WIDTH-1:0] Instruction,
    input logic clk, rst, ir_en,
    output logic [LANES-1:0][WIDTH-1:0] result,
    output logic branch_taken,
    output logic signed [WIDTH-20:0] branch_offset,
    output logic mask_fault
);

    // TODO: Make a different constant between the Memory and Instruction Width
    logic [WIDTH-1:0] imm;
    logic [WIDTH-20:0] imm_ir;
    logic [4:0] opcode;
    logic [2:0] dst_idx, A_idx, B_idx;
    logic [1:0] A_sel, B_sel;
    logic wr_en;
    logic is_branch, is_mask_branch, is_mask_inv, is_mask_join, is_mask_control;
    logic [LANES-1:0] active_mask, lane_predicate, lane_wr_en;
    logic [LANES-1:0][WIDTH-1:0] lane_result;
    logic [LANES-1:0] parent_mask_stack [0:MASK_STACK_DEPTH-1];
    logic [LANES-1:0] predicate_stack [0:MASK_STACK_DEPTH-1];
    localparam MASK_SP_WIDTH = $clog2(MASK_STACK_DEPTH + 1);
    localparam MASK_IDX_WIDTH = (MASK_STACK_DEPTH > 1) ? $clog2(MASK_STACK_DEPTH) : 1;
    localparam logic [MASK_SP_WIDTH-1:0] MASK_STACK_DEPTH_COUNT = MASK_STACK_DEPTH;
    logic [MASK_SP_WIDTH-1:0] mask_sp;
    logic [MASK_IDX_WIDTH-1:0] mask_idx;
    integer stack_idx;

    assign imm = {{19{1'b0}}, imm_ir};
    assign branch_offset = $signed(imm_ir);
    assign is_branch = (opcode >= 5'd16) && (opcode <= 5'd21);
    assign is_mask_branch = (opcode >= 5'd22) && (opcode <= 5'd27);
    assign is_mask_inv = opcode == 5'd28;
    assign is_mask_join = opcode == 5'd29;
    assign is_mask_control = is_mask_branch || is_mask_inv || is_mask_join;
    assign branch_taken = is_branch && lane_result[0][0];
    assign mask_idx = mask_sp[MASK_IDX_WIDTH-1:0] - 1'b1;
    IR#(.WIDTH(WIDTH)) instr(.imm(imm_ir), .*);

    always_ff @(posedge clk) begin
        if (rst) begin
            active_mask <= '1;
            mask_sp <= '0;
            mask_fault <= 1'b0;
            for (stack_idx = 0; stack_idx < MASK_STACK_DEPTH; stack_idx = stack_idx + 1) begin
                parent_mask_stack[stack_idx] <= '0;
                predicate_stack[stack_idx] <= '0;
            end
        end else if (ir_en) begin
            if (is_mask_branch) begin
                if (mask_sp < MASK_STACK_DEPTH_COUNT) begin
                    parent_mask_stack[mask_sp[MASK_IDX_WIDTH-1:0]] <= active_mask;
                    predicate_stack[mask_sp[MASK_IDX_WIDTH-1:0]] <= lane_predicate;
                    active_mask <= active_mask & lane_predicate;
                    mask_sp <= mask_sp + 1'b1;
                end else begin
                    mask_fault <= 1'b1;
                end
            end else if (is_mask_inv) begin
                if (mask_sp != '0) begin
                    active_mask <= parent_mask_stack[mask_idx] &
                                   ~predicate_stack[mask_idx];
                end else begin
                    mask_fault <= 1'b1;
                end
            end else if (is_mask_join) begin
                if (mask_sp != '0) begin
                    active_mask <= parent_mask_stack[mask_idx];
                    mask_sp <= mask_sp - 1'b1;
                end else begin
                    mask_fault <= 1'b1;
                end
            end
        end
    end

    // Generate all lane instances in the block
    genvar i;

    generate // make multiple lanes accoring to LANES parameter
        for (i = 0; i < LANES; i++) begin : lanes
            assign lane_predicate[i] = lane_result[i][0];
            assign lane_wr_en[i] = wr_en && active_mask[i] && !is_branch && !is_mask_control;
            assign result[i] = active_mask[i] ? lane_result[i] : '0;

            int_path#(.WIDTH(WIDTH)) lane(
                .LSU_rd(LSU_vec[i]),
                .LSU_wr(lane_result[i]),
                .wr_en(lane_wr_en[i]),
                .*
            );
        end
    endgenerate

endmodule

// Block + extra surrounding devices (LSR, PC, Instruction Cache) to have full functioning logic
// TODO:
// Connect the Block, PC, Instruction Cache together
// Create simple inputs and outputs to test with
// Use the txt_reader to input a memory file in a testbench and run it
module Device_Core#(parameter WIDTH = 32, LANES = 8, MASK_STACK_DEPTH = 4) (
    input logic[WIDTH-1:0] instr_in, // instruction cache line
    input logic [LANES-1:0][WIDTH-1:0] LSU_vec,
    input logic clk, rst, load, // load is to load cache
    output logic [LANES-1:0][WIDTH-1:0] result,
    output logic mask_fault
);
    logic [WIDTH-1:0] instr; // Output written to IR
    logic [5:0] addr;
    logic branch_taken;
    logic signed [WIDTH-20:0] branch_offset;
    logic [5:0] branch_addr;
    logic en, ir_en;

    // enables do not activate when cache is being loaded
    assign en = ~load;
    assign ir_en = ~load;
    assign branch_addr = addr + branch_offset[5:0];

    Block#(.WIDTH(WIDTH), .LANES(LANES), .MASK_STACK_DEPTH(MASK_STACK_DEPTH)) wrap(.Instruction(instr), .*);
    PC#(6) pc(.addr(branch_addr), .load(branch_taken && en), .out_addr(addr), .*);
    Instr_Cache#(.WIDTH(WIDTH), .SIZE(64)) ic(.in(instr_in), .req(addr), .*);

endmodule
