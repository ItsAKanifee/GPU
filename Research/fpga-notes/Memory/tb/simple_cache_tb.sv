module simple_cache_tb;

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic start = 1'b0;
    logic [3:0] lane_req = '0;
    logic [3:0][8:0] lane_addr = '0;
    logic [3:0][8:0] lane_data;
    logic busy;
    logic done;
    logic [15:0] transaction_count;
    logic [15:0] hit_count;
    logic [15:0] miss_count;

    logic mem_rd;
    logic [8:0] mem_addr;
    logic [8:0] mem_data_rd;
    logic init_enable = 1'b0;
    logic [8:0] init_addr = '0;
    logic [8:0] init_data = '0;
    logic [8:0] backing_addr;
    logic backing_rd;
    logic backing_wr;
    logic [8:0] backing_data_wr;

    always #5 clk = ~clk;

    assign backing_addr = init_enable ? init_addr : mem_addr;
    assign backing_rd = !init_enable && mem_rd;
    assign backing_wr = init_enable;
    assign backing_data_wr = init_data;

    simple_cache dut (
        .clk,
        .rst,
        .start,
        .lane_req,
        .lane_addr,
        .lane_data,
        .busy,
        .done,
        .transaction_count,
        .hit_count,
        .miss_count,
        .mem_rd,
        .mem_addr,
        .mem_data_rd
    );

    Memory backing_memory (
        .addr(backing_addr),
        .data_wr(backing_data_wr),
        .clk,
        .rd(backing_rd),
        .wr(backing_wr),
        .data_rd(mem_data_rd)
    );

    function automatic logic [8:0] expected_data(input integer address);
        expected_data = 9'(address) ^ 9'h155;
    endfunction

    task automatic issue_request(
        input logic [3:0] request_mask,
        input logic [3:0][8:0] addresses
    );
        @(negedge clk);
        lane_req = request_mask;
        lane_addr = addresses;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        wait (done);
        @(negedge clk);
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst = 1'b0;
        init_enable = 1'b1;
        for (integer address = 0; address < 512; address++) begin
            init_addr = 9'(address);
            init_data = expected_data(address);
            @(negedge clk);
        end
        init_enable = 1'b0;

        issue_request(4'b1111, {9'd3, 9'd2, 9'd1, 9'd0});
        if (transaction_count != 1 || miss_count != 1 || hit_count != 0)
            $fatal(1, "A single cache line was not served as one miss");
        for (integer lane = 0; lane < 4; lane++)
            if (lane_data[lane] != expected_data(lane))
                $fatal(1, "Incorrect data for contiguous lane %0d", lane);

        issue_request(4'b1111, {9'd20, 9'd20, 9'd20, 9'd20});
        if (transaction_count != 1 || miss_count != 1 || hit_count != 0)
            $fatal(1, "Identical lane addresses were not coalesced");
        for (integer lane = 0; lane < 4; lane++)
            if (lane_data[lane] != expected_data(20))
                $fatal(1, "Incorrect broadcast data for lane %0d", lane);

        issue_request(4'b1111, {9'd3, 9'd2, 9'd1, 9'd0});
        if (transaction_count != 1 || miss_count != 0 || hit_count != 1)
            $fatal(1, "Repeated line access did not hit in the cache");

        issue_request(4'b1111, {9'd12, 9'd8, 9'd4, 9'd0});
        if (transaction_count != 4 || miss_count != 3 || hit_count != 1)
            $fatal(1, "Requests spanning four lines were not counted correctly");
        for (integer lane = 0; lane < 4; lane++) begin
            if (lane_data[lane] != expected_data(lane * 4))
                $fatal(1, "Incorrect data for multi-line lane %0d", lane);
        end

        issue_request(4'b1111, {9'd12, 9'd8, 9'd4, 9'd0});
        if (transaction_count != 4 || miss_count != 0 || hit_count != 4)
            $fatal(1, "Cached multi-line request did not hit on every line");

        issue_request(4'b0011, {9'd0, 9'd0, 9'd16, 9'd0});
        if (transaction_count != 2 || miss_count != 1 || hit_count != 1)
            $fatal(1, "Direct-mapped conflict was not handled correctly");
        if (lane_data[0] != expected_data(0) || lane_data[1] != expected_data(16))
            $fatal(1, "Incorrect data after a cache conflict");

        issue_request(4'b0001, {9'd0, 9'd0, 9'd0, 9'd511});
        if (transaction_count != 1 || miss_count != 1
            || lane_data[0] != expected_data(511))
            $fatal(1, "Highest memory address was not handled correctly");

        if (busy)
            $fatal(1, "Cache remained busy after completing requests");

        $display("simple_cache_tb passed");
        $finish;
    end

endmodule
