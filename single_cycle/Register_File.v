module RegisterFile(
    input clk,
    input regWrite,
    input [3:0] rs1, rs2, rd,
    input [31:0] writeData,
    output [31:0] readData1, readData2,
    output [31:0] readDataRd
);

    reg [31:0] regs [15:0];
    integer i;

    initial begin
    for (i = 0; i < 16; i = i + 1)
        regs[i] = 0;    
    end

    assign readData1 = regs[rs1];
    assign readData2 = regs[rs2];
    assign readDataRd = regs[rd];

    always @(posedge clk)
        if (regWrite)
            regs[rd] <= writeData;

endmodule  