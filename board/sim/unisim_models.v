// Behavioural models of BUFG / BUFGCE for Icarus Verilog ONLY.
// Do NOT add this file to Vivado (it already provides the real UNISIM primitives).
`timescale 1ns/1ps
module BUFG(input I, output O); assign O = I; endmodule
module BUFGCE(input I, input CE, output O);
    reg ce_l = 1'b0;
    always @(I or CE) if (!I) ce_l = CE;      // glitch-free gating: CE is latched while the clock is low
    assign O = I & ce_l;
endmodule
