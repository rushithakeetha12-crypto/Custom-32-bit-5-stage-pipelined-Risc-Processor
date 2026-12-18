module SingleCycleCPU(
    input clk,
    input reset
);

    // IF STAGE (FETCH)

    reg [31:0] PC;
    wire [31:0] instruction;

    InstructionMemory imem(  
        .addr(PC),
        .instruction(instruction)
    );


    // ID STAGE (DECODE)
    wire [4:0] op;
    wire I;
    wire [3:0] rd, rs1, rs2;
    wire [31:0] reg_data1, reg_data2;
    wire [31:0] rd_data;
    wire [31:0] imm_ext;

    assign op  = instruction[31:27];
    assign I   = instruction[26];
    assign rd  = instruction[25:22];
    assign rs1 = instruction[21:18];
    assign rs2 = instruction[17:14];

    // Immediate extraction
    wire [17:0] imm_raw = instruction[17:0];
    assign imm_ext = {{14{imm_raw[17]}}, imm_raw}; // sign extend

    // Register File
    wire regWrite;
    wire [31:0] write_data;

    RegisterFile regfile(
        .clk(clk),
        .regWrite(regWrite),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .writeData(write_data),
        .readData1(reg_data1),
        .readData2(reg_data2),
        .readDataRd(rd_data)
    );

    // CONTROL UNIT

    wire aluSrc, memRead, memWrite, memToReg;
    wire branch_eq, jump,branch_gt;
    wire [4:0] aluOp;

    ControlUnit ctrl(
        .instruction(instruction),
        .regWrite(regWrite),
        .aluSrc(aluSrc),
        .memRead(memRead),
        .memWrite(memWrite),
        .memToReg(memToReg),
        .branch_eq(branch_eq),
        .branch_gt(branch_gt),
        .jump(jump),
        .aluOp(aluOp)
    );

    // EX STAGE (EXECUTE)
 

    // MUX: Select ALU input (register or immediate)
    wire [31:0] alu_in2;
    assign alu_in2 = (aluSrc) ? imm_ext : reg_data2;

    wire [31:0] alu_result;
    wire zero;
    wire greater;

    ALU alu(
        .a(reg_data1),
        .b(alu_in2),
        .aluOp(aluOp),
        .result(alu_result),
        .zero(zero),
        .greater(greater)
    );

    
    // MEM STAGE (MEMORY ACCESS)
    
    wire [31:0] store_data;
    wire [31:0] mem_data;
    assign store_data = rd_data;
    DataMemory dmem(
        .clk(clk),
        .memRead(memRead),
        .memWrite(memWrite),
        .addr(alu_result),
        .writeData(store_data),
        .readData(mem_data)
    );

    // WB STAGE (WRITE BACK)

    // MUX: Select ALU result or Memory data
    assign write_data = (memToReg) ? mem_data : alu_result;

    // PC UPDATE LOGIC

    wire [31:0] branch_target;
    assign branch_target = PC + imm_ext;

    always @(posedge clk or posedge reset) begin
        if (reset)
            PC <= 0;

        else if (jump)
            PC <= PC + imm_ext; // jump target

        else if (branch_eq && zero)
            PC <= branch_target;
        else if (branch_gt && greater)
            PC <= branch_target;
        else
            PC <= PC + 4;
    end

endmodule    