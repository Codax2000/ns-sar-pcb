/**
Interface: spi_if

The driver drives csb, scl, and mosi. The monitor reads miso and mon_*.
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

    logic enable_sva;

endinterface
