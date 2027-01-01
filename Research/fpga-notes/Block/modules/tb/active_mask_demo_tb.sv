module active_mask_demo_tb();
    logic [7:0][31:0] LSU_vec, result;
    logic [31:0] Instruction;
    logic clk, rst, ir_en, branch_taken, mask_fault;
    logic signed [12:0] branch_offset;
    integer lane;
    integer expected;

    Block#(.WIDTH(32), .LANES(8)) dut(.*);

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task automatic run_step(input string label, input logic [31:0] instruction);
        integer lane_idx;
        begin
            Instruction = instruction;
            @(posedge clk);
            #1;
            $display("\n%s", label);
            for (lane_idx = 0; lane_idx < 8; lane_idx++) begin
                $display(
                    "lane %0d: LSU_rd=%0d result=%0d active=%0b",
                    lane_idx,
                    LSU_vec[lane_idx],
                    result[lane_idx],
                    dut.active_mask[lane_idx]
                );
            end
        end
    endtask

    initial begin
        rst = 1;
        ir_en = 0;
        Instruction = '0;
        for (lane = 0; lane < 8; lane++)
            LSU_vec[lane] = $urandom_range(1, 8);

        LSU_vec[0] = 1;
        LSU_vec[7] = 8;

        @(posedge clk);
        #1;
        rst = 0;
        ir_en = 1;

        run_step("Multiply LSU values by 2", 32'h1102_2002);
        run_step("Add 3", 32'h0121_2003);
        run_step("Evaluate MASK_LT (< 10); mask applies to the next instruction", 32'hc021_000a);
        run_step("Multiply matching lanes by 5", 32'h1121_2005);
        run_step("INV: select the other lanes for the next instruction", 32'he000_0000);
        run_step("Add 13 to the other lanes", 32'h0121_200d);
        run_step("JOIN: restore the parent mask for the next instruction", 32'he800_0000);
        run_step("Final values", 32'h0021_0000);

        for (lane = 0; lane < 8; lane++) begin
            expected = LSU_vec[lane] * 2 + 3;
            if (expected < 10)
                expected = expected * 5;
            else
                expected = expected + 13;

            if (result[lane] !== expected)
                $fatal(
                    1,
                    "lane %0d: expected %0d, got %0d",
                    lane,
                    expected,
                    result[lane]
                );
        end

        if (mask_fault)
            $fatal(1, "unexpected active-mask stack fault");
        $finish;
    end
endmodule
