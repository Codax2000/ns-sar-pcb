// ADC conversion memory.
// Sysclk writes a word. The SPI register block only reads.
// The array is behavioral. A Xilinx macro can replace it later,
// the way sync_nstage wraps xpm_cdc_single.

module adc_output_mem #(
    parameter int ADDR_WIDTH = 14,
    parameter int DATA_WIDTH = 16
) (
    input  logic                      clk,
    input  logic [ADDR_WIDTH-1:0]     wr_addr,
    input  logic [DATA_WIDTH-1:0]     wr_data,
    input  logic                      wr_en,

    input  logic [ADDR_WIDTH-1:0]     rd_addr,
    output logic [DATA_WIDTH-1:0]     rd_data
);

    localparam int MEM_DEPTH = 1 << ADDR_WIDTH;
    logic [DATA_WIDTH-1:0] mem [0:MEM_DEPTH-1];

    // Word 0 and word 1 match the values simple_data_mem used to return.
    initial begin
        for (int i = 0; i < MEM_DEPTH; i++)
            mem[i] = '0;
        mem[0] = 16'hDEAF;
        mem[1] = 16'hCAFE;
    end

    always_ff @(posedge clk) begin
        if (wr_en)
            mem[wr_addr] <= wr_data;
    end

    assign rd_data = mem[rd_addr];

endmodule
