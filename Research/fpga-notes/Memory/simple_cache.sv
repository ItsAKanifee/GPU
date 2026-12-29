module simple_cache #(
    parameter int LANES = 4,
    parameter int ADDR_WIDTH = 9,
    parameter int DATA_WIDTH = 9,
    parameter int LINE_WORDS = 4,
    parameter int CACHE_LINES = 4
) (
    input logic clk,
    input logic rst,
    input logic start,
    input logic [LANES-1:0] lane_req,
    input logic [LANES-1:0][ADDR_WIDTH-1:0] lane_addr,
    output logic [LANES-1:0][DATA_WIDTH-1:0] lane_data,
    output logic busy,
    output logic done,
    output logic [15:0] transaction_count,
    output logic [15:0] hit_count,
    output logic [15:0] miss_count,
    output logic mem_rd,
    output logic [ADDR_WIDTH-1:0] mem_addr,
    input logic [DATA_WIDTH-1:0] mem_data_rd
);

    typedef enum logic [2:0] {
        IDLE,
        SCAN,
        MEM_ISSUE,
        MEM_CAPTURE,
        RESPOND
    } state_t;

    state_t state;

    logic [LANES-1:0] lane_req_q;
    logic [LANES-1:0] lane_served_q;
    logic [LANES-1:0][ADDR_WIDTH-1:0] lane_addr_q;

    logic [CACHE_LINES-1:0] cache_valid;
    logic [ADDR_WIDTH-1:0] cache_tag [0:CACHE_LINES-1];
    logic [DATA_WIDTH-1:0] cache_data [0:CACHE_LINES-1][0:LINE_WORDS-1];

    logic [ADDR_WIDTH-1:0] miss_line_q;
    integer miss_index_q;
    integer fill_word_q;

    logic selected_valid;
    logic [ADDR_WIDTH-1:0] selected_line;
    integer selected_index;

    function automatic logic [ADDR_WIDTH-1:0] line_number(
        input logic [ADDR_WIDTH-1:0] address
    );
        line_number = address / ADDR_WIDTH'(LINE_WORDS);
    endfunction

    function automatic integer word_offset(input logic [ADDR_WIDTH-1:0] address);
        word_offset = int'(address) % LINE_WORDS;
    endfunction

    function automatic integer cache_index(input logic [ADDR_WIDTH-1:0] line);
        cache_index = int'(line) % CACHE_LINES;
    endfunction

    assign busy = (state != IDLE);
    assign mem_rd = (state == MEM_ISSUE);
    assign mem_addr = (miss_line_q * ADDR_WIDTH'(LINE_WORDS))
        + ADDR_WIDTH'(fill_word_q);

    always_comb begin
        selected_valid = 1'b0;
        selected_line = '0;

        for (int lane = 0; lane < LANES; lane++) begin
            if (!selected_valid && lane_req_q[lane] && !lane_served_q[lane]) begin
                selected_valid = 1'b1;
                selected_line = line_number(lane_addr_q[lane]);
            end
        end

        selected_index = cache_index(selected_line);
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            lane_req_q <= '0;
            lane_served_q <= '0;
            lane_addr_q <= '0;
            lane_data <= '0;
            cache_valid <= '0;
            miss_line_q <= '0;
            miss_index_q <= 0;
            fill_word_q <= 0;
            transaction_count <= '0;
            hit_count <= '0;
            miss_count <= '0;
            done <= 1'b0;
        end else begin
            done <= 1'b0;

            case (state)
                IDLE: begin
                    if (start) begin
                        lane_req_q <= lane_req;
                        lane_addr_q <= lane_addr;
                        lane_served_q <= '0;
                        lane_data <= '0;
                        transaction_count <= '0;
                        hit_count <= '0;
                        miss_count <= '0;
                        state <= SCAN;
                    end
                end

                SCAN: begin
                    if (!selected_valid) begin
                        state <= IDLE;
                        done <= 1'b1;
                    end else if (cache_valid[selected_index]
                                 && cache_tag[selected_index] == selected_line) begin
                        for (int lane = 0; lane < LANES; lane++) begin
                            if (lane_req_q[lane] && !lane_served_q[lane]
                                && line_number(lane_addr_q[lane]) == selected_line) begin
                                lane_data[lane] <= cache_data[selected_index]
                                    [word_offset(lane_addr_q[lane])];
                                lane_served_q[lane] <= 1'b1;
                            end
                        end
                        transaction_count <= transaction_count + 1'b1;
                        hit_count <= hit_count + 1'b1;
                    end else begin
                        miss_line_q <= selected_line;
                        miss_index_q <= selected_index;
                        fill_word_q <= 0;
                        transaction_count <= transaction_count + 1'b1;
                        miss_count <= miss_count + 1'b1;
                        state <= MEM_ISSUE;
                    end
                end

                MEM_ISSUE: begin
                    state <= MEM_CAPTURE;
                end

                MEM_CAPTURE: begin
                    cache_data[miss_index_q][fill_word_q] <= mem_data_rd;
                    if (fill_word_q == LINE_WORDS - 1) begin
                        cache_tag[miss_index_q] <= miss_line_q;
                        cache_valid[miss_index_q] <= 1'b1;
                        state <= RESPOND;
                    end else begin
                        fill_word_q <= fill_word_q + 1;
                        state <= MEM_ISSUE;
                    end
                end

                RESPOND: begin
                    for (int lane = 0; lane < LANES; lane++) begin
                        if (lane_req_q[lane] && !lane_served_q[lane]
                            && line_number(lane_addr_q[lane]) == miss_line_q) begin
                            lane_data[lane] <= cache_data[miss_index_q]
                                [word_offset(lane_addr_q[lane])];
                            lane_served_q[lane] <= 1'b1;
                        end
                    end
                    state <= SCAN;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule

module Memory #(
    parameter int ADDR_WIDTH = 9,
    parameter int DATA_WIDTH = 9,
    parameter int DEPTH = 1 << ADDR_WIDTH
) (
    input logic [ADDR_WIDTH-1:0] addr,
    input logic [DATA_WIDTH-1:0] data_wr,
    input logic clk,
    input logic rd,
    input logic wr,
    output logic [DATA_WIDTH-1:0] data_rd
);

    logic [DATA_WIDTH-1:0] bank [0:DEPTH-1];

    always_ff @(posedge clk) begin
        if (rd) begin
            data_rd <= bank[addr];
        end else if (wr) begin
            bank[addr] <= data_wr;
        end
    end

endmodule
