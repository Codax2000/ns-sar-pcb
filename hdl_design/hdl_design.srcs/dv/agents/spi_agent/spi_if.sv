/**
Interface: spi_if

A master drives CS, clock, and MOSI through the *_int nets.
mon_* are the pins a passive agent watches. MISO is an input.
*/
interface spi_if (
    output logic csb,
    output logic scl,
    output logic mosi,
    input  logic miso,
    input  logic mon_csb,
    input  logic mon_scl,
    input  logic mon_mosi
);

    logic drive_csb = 0;
    logic drive_enable = 0;
    logic enable_sva;

    logic csb_int;
    logic mosi_int;
    logic scl_int;

    assign csb  = drive_csb    ? csb_int  : 1'bz;
    assign scl  = drive_enable ? scl_int  : 1'bz;
    assign mosi = drive_enable ? mosi_int : 1'bz;

    // Output ports do not read back, so the monitor uses these.
    wire csb_obs  = drive_csb    ? csb_int  : mon_csb;
    wire scl_obs  = drive_enable ? scl_int  : mon_scl;
    wire mosi_obs = drive_enable ? mosi_int : mon_mosi;

endinterface
