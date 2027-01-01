module active_mask_tb();
    logic [31:0] instr_in;
    logic [7:0][31:0] LSU_vec, result;
    logic clk, rst, load, mask_fault;
    integer index;

    Device_Core#(32, 8, 2) dut(
        .instr_in,
        .LSU_vec,
        .clk,
        .rst,
        .load,
        .result,
        .mask_fault
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task automatic tick;
        @(posedge clk);
        #1;
    endtask

    task automatic expect_result(input logic [7:0] enabled_lanes, input logic [31:0] value);
        integer lane;
        begin
            for (lane = 0; lane < 8; lane++) begin
                if (result[lane] !== (enabled_lanes[lane] ? value : 32'd0))
                    $fatal(1, "lane %0d result mismatch: got %0d", lane, result[lane]);
            end
        end
    endtask

    initial begin
        rst = 1;
        load = 0;
        instr_in = '0;
        LSU_vec = '0;
        for (index = 0; index < 8; index++)
            LSU_vec[index] = index;

        tick();
        rst = 0;
        load = 1;
        for (index = 0; index < 14; index++) begin
            case (index)
                0: instr_in = 32'hc002_0005; // MASK_LT LSU[i], 5
                1: instr_in = 32'h0101_2001; // ADD r1, r0, 1
                2, 4, 6, 8, 13: instr_in = 32'h0021_0000; // ADD r1, r1, 0
                3: instr_in = 32'hc002_0003; // Nested MASK_LT LSU[i], 3
                5, 9: instr_in = 32'he000_0000; // INV
                7, 11: instr_in = 32'he800_0000; // JOIN
                10, 12: instr_in = 32'h0000_0001; // ADD 1, 1
                default: instr_in = '0;
            endcase
            tick();
        end

        load = 0;
        tick(); // Fetch MASK_LT for the outer region
        tick(); // Apply the outer mask
        expect_result(8'h1f, 32'd1);
        tick(); // Read r1
        expect_result(8'h1f, 32'd1);
        tick(); // Fetch nested MASK_LT
        tick(); // Apply nested mask
        expect_result(8'h07, 32'd1);
        tick(); // Fetch INV
        tick(); // Apply INV to select lanes 3 and 4
        expect_result(8'h18, 32'd1);
        tick(); // Fetch nested JOIN
        tick(); // Restore outer mask
        expect_result(8'h1f, 32'd1);
        tick(); // Fetch outer INV
        tick(); // Select lanes 5 through 7
        expect_result(8'he0, 32'd2);
        tick(); // Fetch outer JOIN
        tick(); // Restore all lanes
        expect_result(8'hff, 32'd2);
        tick(); // Read r1 to verify inactive lanes did not write it
        expect_result(8'h1f, 32'd1);

        if (mask_fault)
            $fatal(1, "unexpected active-mask stack fault");
        $finish;
    end
endmodule
