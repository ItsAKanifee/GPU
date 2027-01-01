module branch_path_tb();
    logic [31:0] instr_in;
    logic [7:0][31:0] LSU_vec, result;
    logic clk, rst, load;
    logic [5:0] addr;
    logic mask_fault;

    Device_Core#(32, 8) dut(
        .instr_in,
        .LSU_vec,
        .clk,
        .rst,
        .load,
        .result,
        .mask_fault
    );

    assign addr = dut.addr;

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task automatic run_case(input logic [31:0] i_value, input logic should_branch);
        integer index;
        begin
            rst = 1;
            load = 0;
            instr_in = '0;
            LSU_vec = '0;
            LSU_vec[0] = i_value;

            @(posedge clk);
            #1 rst = 0;
            load = 1;

            for (index = 0; index < 9; index++) begin
                case (index)
                    0: instr_in = 32'h0101_2005; // ADD r1, r0, 5
                    1: instr_in = 32'h9006_4002; // BR_LT LSU[0], r1, target 4
                    3: instr_in = 32'h8000_0004; // BR_EQ 4, 4, target 8
                    default: instr_in = '0;
                endcase
                @(posedge clk);
                #1;
            end

            load = 0;
            @(posedge clk);
            #1;
            if (addr !== 6'd1)
                $fatal(1, "expected to fetch BR_LT at PC 1");

            @(posedge clk);
            #1;
            if (addr !== 6'd2 || dut.branch_taken !== should_branch)
                $fatal(1, "BR_LT result mismatch for i=%0d", i_value);

            @(posedge clk);
            #1;
            if (addr !== (should_branch ? 6'd4 : 6'd3))
                $fatal(1, "unexpected path for i=%0d: PC=%0d", i_value, addr);

            if (!should_branch) begin
                @(posedge clk);
                #1;
                if (addr !== 6'd4 || !dut.branch_taken)
                    $fatal(1, "fall-through path did not reach its branch");

                @(posedge clk);
                #1;
                if (addr !== 6'd8)
                    $fatal(1, "fall-through branch did not reach target 8");
            end
        end
    endtask

    initial begin
        run_case(32'd3, 1'b1);
        run_case(32'd7, 1'b0);
        $finish;
    end
endmodule
