// Passive DAC5311 pins. syncb is active-low.
interface dac5311_if (
    input logic syncb,
    input logic sclk,
    input logic din
);
endinterface
