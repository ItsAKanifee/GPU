module simple_cache (
    input logic [8:0] addr, data_wr,
    input logic clk, rd, wr,
    output logic [8:0] data_rd
);
    
endmodule

module Memory (
    input logic [8:0] addr, data_wr,
    input logic clk, rd, wr,
    output logic [8:0] data_rd
);

    logic [8:0][8:0] bank;

    always_ff @(posedge clk) begin : Memory_Function
        if (rd) begin
            data_rd <= bank[addr];
        end else if (wr) begin
            bank[addr] <= data_wr;
        end
    end

endmodule
