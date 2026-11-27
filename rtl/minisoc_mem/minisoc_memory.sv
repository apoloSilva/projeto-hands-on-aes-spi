
module minisoc_memory
    import minisoc_pkg::*;
(
    input  logic                      clk,
    input  logic                      wr_en,
    input  logic [MEM_ADDR_WIDTH-1:0] addr,
    input  logic [MEM_DATA_WIDTH-1:0] wdata,
    output logic [MEM_DATA_WIDTH-1:0] rdata
);

    logic [MEM_DATA_WIDTH-1:0] mem [0:(1 << MEM_ADDR_WIDTH)-1]; // 2^MEM_ADDR_WIDTH -1


    always_ff @(posedge clk) begin
        if(wr_en)
            mem[addr] <= wdata;
        else
            rdata <= mem[addr];
    end


endmodule
