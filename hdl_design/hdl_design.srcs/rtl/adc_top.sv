// ADC subsystem. Host SPI reaches the ADC registers and ADC_OUTPUT_MEM
// at the addresses in adc_registers.rdl.

module adc_top (
    input  logic sysclk,
    input  logic arst_n,

    input  logic csb,
    input  logic scl,
    input  logic mosi,
    output logic miso,
    output logic miso_en
);

    // Readback of hardware-written ADC fields. Tied here so the bits are
    // never X, including in 4-state simulation.
    localparam logic        SYNC_RESET_RB                  = 1'b1;
    localparam logic [3:0]  MAIN_STATE_RB                  = 4'h5;
    localparam logic [14:0] N_VALID_SAMPLES                = 15'h1234;
    localparam logic        PREVIOUS_CONVERSION_HWSET = 1'b1;
    localparam logic        PREVIOUS_CONVERSION_HWCLR = 1'b0;
    localparam logic        PREVIOUS_CONVERSION_NEXT  = 1'b0;
    localparam logic        START_CONVERSION_HWCLR    = 1'b0;

    logic rst;

    sync_nstage #(.N_BITS(1)) u_rst_sync (
        .src_data(~arst_n),
        .dest_data(rst),
        .src_clk(1'b0),
        .dest_clk(sysclk),
        .dest_clk_rst(1'b0)
    );

    logic        adc_if_req;
    logic        adc_if_rd_en;
    logic [14:0] adc_if_addr;
    logic [15:0] adc_if_wr_data;
    logic [15:0] adc_if_rd_data;
    logic        adc_if_rd_err;
    logic        adc_if_wr_err;

    spi u_adc_spi (
        .sysclk(sysclk),
        .rst   (rst),

        .scl    (scl),
        .mosi   (mosi),
        .csb    (csb),
        .miso   (miso),
        .miso_en(miso_en),

        .if_req    (adc_if_req),
        .if_rd_en  (adc_if_rd_en),
        .if_addr   (adc_if_addr),
        .if_wr_data(adc_if_wr_data),
        .if_rd_data(adc_if_rd_data),
        .if_rd_err (adc_if_rd_err),
        .if_wr_err (adc_if_wr_err)
    );

    adc_regs_mod_pkg::adc_regs__in_t  hwif_in;
    adc_regs_mod_pkg::adc_regs__out_t hwif_out;

    // SPI address is the upper 15 bits of the byte address.
    adc_regs_mod u_registers (
        .clk(sysclk),
        .rst(rst),

        .s_cpuif_req      (adc_if_req),
        .s_cpuif_req_is_wr(!adc_if_rd_en),
        .s_cpuif_addr     ({adc_if_addr, 1'b0}),
        .s_cpuif_wr_data  (adc_if_wr_data),
        .s_cpuif_wr_biten (16'hFFFF),
        .s_cpuif_rd_err   (adc_if_rd_err),
        .s_cpuif_rd_data  (adc_if_rd_data),
        .s_cpuif_wr_err   (adc_if_wr_err),

        .hwif_in (hwif_in),
        .hwif_out(hwif_out)
    );

    logic [15:0] mem_rd_data;

    // Write port is the sysclk side. Nothing writes it yet.
    adc_output_mem u_adc_output_mem (
        .clk    (sysclk),
        .wr_en  (1'b0),
        .wr_addr('0),
        .wr_data('0),
        .rd_addr(hwif_out.ADC_OUTPUT_MEM.addr[14:1]),
        .rd_data(mem_rd_data)
    );

    assign hwif_in.ADC_OUTPUT_MEM.rd_data = mem_rd_data;
    assign hwif_in.ADC_OUTPUT_MEM.rd_ack  = hwif_out.ADC_OUTPUT_MEM.req;
    assign hwif_in.ADC_OUTPUT_MEM.wr_ack  = 1'b0;

    assign hwif_in.ADC_CTRL.START_CONVERSION.hwclr                 = START_CONVERSION_HWCLR;
    assign hwif_in.ADC_CTRL.SYNC_RESET_RB.next                    = SYNC_RESET_RB;
    assign hwif_in.ADC_CTRL.MAIN_STATE_RB.next                    = MAIN_STATE_RB;
    assign hwif_in.CONVERSION_FLAGS.N_VALID_SAMPLES.next = N_VALID_SAMPLES;
    assign hwif_in.CONVERSION_FLAGS.PREVIOUS_CONVERSION_CORRUPTED.hwset = PREVIOUS_CONVERSION_HWSET;
    assign hwif_in.CONVERSION_FLAGS.PREVIOUS_CONVERSION_CORRUPTED.hwclr = PREVIOUS_CONVERSION_HWCLR;
    assign hwif_in.CONVERSION_FLAGS.PREVIOUS_CONVERSION_CORRUPTED.next = PREVIOUS_CONVERSION_NEXT;

endmodule
