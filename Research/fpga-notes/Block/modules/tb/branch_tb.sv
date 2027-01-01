module branch_tb();
    logic [31:0] instr_in;
    logic [7:0][31:0] LSU_vec, result;
    logic clk, rst, load;
    logic [5:0] addr;
    logic [2:0] i;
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

    initial begin
        rst = 1;
        load = 0;
        instr_in = '0;
        LSU_vec = '0;

        @(posedge clk);
        #1 rst = 0;

        load = 1;
        for (i = 0; i < 5; i++) begin
            case (i)
                0: instr_in = 32'h8000_0002; // BR_EQ +2
                3: instr_in = 32'h8802_1ffd; // BR_NE LSU[0], immediate, -3
                default: instr_in = '0;
            endcase
            @(posedge clk);
            #1;
        end
        #1 load = 0;

        @(posedge clk);
        #1;
        if (addr !== 6'd1 || !dut.branch_taken || dut.branch_offset !== 13'sd2)
            $fatal(1, "branch was not decoded at instruction 0");

        @(posedge clk);
        #1;
        if (addr !== 6'd3)
            $fatal(1, "expected first branch target 3, got PC %0d", addr);

        @(posedge clk);
        #1;
        if (addr !== 6'd4 || !dut.branch_taken || dut.branch_offset !== -13'sd3)
            $fatal(1, "expected signed branch at instruction 3, got PC %0d", addr);

        @(posedge clk);
        #1;
        if (addr !== 6'd1)
            $fatal(1, "expected signed PC-relative target 1, got %0d", addr);

        $finish;
    end
endmodule
