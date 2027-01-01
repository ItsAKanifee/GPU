module block_tb();

    logic [7:0][31:0] LSU_vec, result;
    logic [31:0] Instruction, imm;
    logic [31:0] i;
    logic branch_taken;
    logic signed [12:0] branch_offset;
    logic mask_fault;
    logic clk, rst, ir_en;

    Block#(.WIDTH(32), .LANES(8)) dut(.*);

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        rst = 1;
        ir_en = 0;
        Instruction = '0;

        for(i = 0; i < 8; i++) begin
            LSU_vec[i] = i * i + i;
        end

        $display($time,, "\nVec:");
        for(i = 0; i < 8; i++) begin
            $display("%d -> %d", LSU_vec[i], result[i]);
        end

        @(posedge clk)
        #1;
        $display($time,, "\nVec:");
        for(i = 0; i < 8; i++) begin
            $display("%d -> %d", LSU_vec[i], result[i]);
        end

        rst = '0;

        ir_en = 1;
        // Instruction: ADD IDX:0 A_sel:0 B_sel:0 wr_en: 0 imm: 1
        // Should result in 2

        Instruction = 32'h00000001;
        @(posedge clk)
        #1;
        $display($time,, "\nVec:");
        for(i = 0; i < 8; i++) begin
            $display("%d -> %d", LSU_vec[i], result[i]);
        end
        // Instruction: MUL IDX:0 A_sel:0 B_sel:0 wr_en: 0 imm: 3
        // Should result in 9
        //
        Instruction = 32'h10000003;
        @(posedge clk)
        #1;
        $display($time,, "\nVec:");
        for(i = 0; i < 8; i++) begin
            $display("%d -> %d", LSU_vec[i], result[i]);

        end
        // Instruction: ADD A_sel:2 B_sel:2 wr_en: 0 imm: 0
        // Should add each lane's LSU input to itself
        Instruction = 32'h00028000;
        @(posedge clk)
        #1;
        $display($time,, "\nVec:");
        for(i = 0; i < 8; i++) begin
            $display("%d -> %d", LSU_vec[i], result[i]);
        end
        @(posedge clk)
        #1;
        $display($time,, "\nVec:");
        for(i = 0; i < 8; i++) begin
            $display("%d -> %d", LSU_vec[i], result[i]);
        end
        @(posedge clk)
        @(posedge clk)
        #1 $finish;
    end

endmodule


