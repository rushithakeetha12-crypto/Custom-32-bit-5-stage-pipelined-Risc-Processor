`timescale 1ns/1ps
// Five Stage Pipeline SimpleRISC Processor - structure exactly as in the slide:
//   IF : pc, pc+4, mux(isBranchTaken), instruction memory           -> IF/ID  (pc, instruction)
//   OF : rd/rs2 mux (isSt), rs1/ra(15) mux (isRet), register file, immediate & branch target,
//        immx/op2 mux (isImmediate), control unit                    -> ID/EX  (pc, branchTarget, B, A, op2, instruction, control)
//   EX : ALU, flags, branch unit, branchPC mux (isRet)               -> EX/MA  (pc, aluResult, op2, instruction, control)
//   MA : memory unit + data memory (isLd, isSt)                      -> MA/RW  (pc, ldResult, aluResult, instruction, control)
//   RW : 3-way data mux (10: pc+4 [call], 01: ldResult, 00: aluResult), rd/ra(15) mux (isCall), isWb
// Added (required for correct pipelined execution): forwarding unit, hazard detection unit,
// flush/stall control. Self-contained: no file from single_cycle/ is needed.
module PipelinedCPU_Slide #(
    parameter BRANCH_SHIFT = 2
)(
    input clk,
    input reset,
    // ---- debug / observation ports (used by the FPGA board wrapper; leave unconnected in simulation) ----
    input  [3:0]  dbg_regAddr,
    output [31:0] dbg_regData,
    output [31:0] dbg_pc,
    output [31:0] dbg_instr,        // instruction being fetched
    output [31:0] dbg_aluResult,    // EX/MA aluResult
    output        dbg_flagE, dbg_flagGT, dbg_stall, dbg_branchTaken
);
    // ============================ IF ============================
    reg  [31:0] pc;
    wire [31:0] if_instruction;
    wire [31:0] pcPlus4 = pc + 32'd4;
    wire        pc_en, ifid_en, ifid_flush, idex_bubble, stall;
    wire        isBranchTaken;
    wire [31:0] branchPC;
    wire [31:0] nextPC = isBranchTaken ? branchPC : pcPlus4;      // mux 1 / 0

    always @(posedge clk or posedge reset)
        if (reset)      pc <= 32'b0;
        else if (pc_en) pc <= nextPC;

    InstructionMemory_Slide imem(.addr(pc), .instruction(if_instruction));

    wire [31:0] ifid_pc, ifid_instruction;
    IF_ID_Reg u_ifid(.clk(clk), .reset(reset), .en(ifid_en), .flush(ifid_flush),
                     .pc_in(pc), .instruction_in(if_instruction),
                     .pc_out(ifid_pc), .instruction_out(ifid_instruction));

    // ============================ OF / ID ============================
    wire isSt, isRet, isImmediate, isWb, isLd, isCall, isBeq, isBgt, isUBranch, isCmp, usesOp1, usesOp2;
    wire [4:0] aluOp;
    ControlUnit_Slide cu(.instruction(ifid_instruction),
        .isSt(isSt), .isRet(isRet), .isImmediate(isImmediate), .isWb(isWb), .isLd(isLd), .isCall(isCall),
        .isBeq(isBeq), .isBgt(isBgt), .isUBranch(isUBranch), .isCmp(isCmp), .aluOp(aluOp),
        .usesOp1(usesOp1), .usesOp2(usesOp2));

    wire [3:0] rd  = ifid_instruction[25:22];
    wire [3:0] rs1 = ifid_instruction[21:18];
    wire [3:0] rs2 = ifid_instruction[17:14];
    wire [3:0] op1Addr = isRet ? 4'd15 : rs1;       // "ra(15)" mux, select isRet
    wire [3:0] op2Addr = isSt  ? rd    : rs2;       // "rd / rs2" mux, select isSt

    // write-back port (driven in RW)
    wire        wb_en;
    wire [3:0]  wb_dest;
    wire [31:0] wb_data;

    wire [31:0] rf_op1, rf_op2;
    RegisterFile_Slide regfile(.clk(clk), .wrEn(wb_en), .wrAddr(wb_dest), .wrData(wb_data),
                               .rdAddr1(op1Addr), .rdAddr2(op2Addr), .op1(rf_op1), .op2(rf_op2),
                               .dbgAddr(dbg_regAddr), .dbgData(dbg_regData));

    wire [31:0] immx, branchTarget;
    ImmBranchTarget #(.SHIFT(BRANCH_SHIFT)) ibt(.pc(ifid_pc), .instruction(ifid_instruction),
                                                .immx(immx), .branchTarget(branchTarget));
    wire [31:0] B_in = isImmediate ? immx : rf_op2;                // "immx" mux, select isImmediate

    // ID/EX outputs (declared before use by the hazard unit)
    wire [31:0] idex_pc, idex_branchTarget, idex_B, idex_A, idex_op2, idex_instruction;
    wire [3:0]  idex_op1Addr, idex_op2Addr;
    wire        idex_isSt, idex_isRet, idex_isImmediate, idex_isWb, idex_isLd, idex_isCall;
    wire        idex_isBeq, idex_isBgt, idex_isUBranch, idex_isCmp;
    wire [4:0]  idex_aluOp;

    HazardDetectionUnit_Slide hdu(.idex_isLd(idex_isLd), .idex_rd(idex_instruction[25:22]),
        .id_op1Addr(op1Addr), .id_op2Addr(op2Addr), .id_usesOp1(usesOp1), .id_usesOp2(usesOp2),
        .isBranchTaken(isBranchTaken), .stall(stall), .pc_en(pc_en), .ifid_en(ifid_en),
        .ifid_flush(ifid_flush), .idex_bubble(idex_bubble));

    ID_EX_Reg_Slide u_idex(.clk(clk), .reset(reset), .bubble(idex_bubble),
        .pc_in(ifid_pc), .branchTarget_in(branchTarget), .B_in(B_in), .A_in(rf_op1), .op2_in(rf_op2),
        .instruction_in(ifid_instruction), .op1Addr_in(op1Addr), .op2Addr_in(op2Addr),
        .isSt_in(isSt), .isRet_in(isRet), .isImmediate_in(isImmediate), .isWb_in(isWb), .isLd_in(isLd),
        .isCall_in(isCall), .isBeq_in(isBeq), .isBgt_in(isBgt), .isUBranch_in(isUBranch), .isCmp_in(isCmp),
        .aluOp_in(aluOp),
        .pc_out(idex_pc), .branchTarget_out(idex_branchTarget), .B_out(idex_B), .A_out(idex_A), .op2_out(idex_op2),
        .instruction_out(idex_instruction), .op1Addr_out(idex_op1Addr), .op2Addr_out(idex_op2Addr),
        .isSt_out(idex_isSt), .isRet_out(idex_isRet), .isImmediate_out(idex_isImmediate), .isWb_out(idex_isWb),
        .isLd_out(idex_isLd), .isCall_out(idex_isCall), .isBeq_out(idex_isBeq), .isBgt_out(idex_isBgt),
        .isUBranch_out(idex_isUBranch), .isCmp_out(idex_isCmp), .aluOp_out(idex_aluOp));

    // ============================ EX ============================
    wire [31:0] exmem_pc, exmem_aluResult, exmem_op2, exmem_instruction;
    wire        exmem_isLd, exmem_isSt, exmem_isWb, exmem_isCall;
    wire [31:0] memwb_pc, memwb_ldResult, memwb_aluResult, memwb_instruction;
    wire        memwb_isLd, memwb_isWb, memwb_isCall;

    wire [3:0] exmem_dest = exmem_isCall ? 4'd15 : exmem_instruction[25:22];
    wire [3:0] memwb_dest = memwb_isCall ? 4'd15 : memwb_instruction[25:22];
    // EX/MEM forwarding value. (A call can never be forwarded from EX/MEM: its younger instructions are flushed and
    // the call target reaches EX only after the link has been written back, where the RF bypass / MEM->EX path delivers pc+4.)
    wire [31:0] exmem_result = exmem_aluResult;

    wire [1:0] fwd1, fwd2;
    ForwardingUnit_Slide fu(.idex_op1Addr(idex_op1Addr), .idex_op2Addr(idex_op2Addr),
        .exmem_isWb(exmem_isWb), .memwb_isWb(memwb_isWb), .exmem_dest(exmem_dest), .memwb_dest(memwb_dest),
        .fwd1(fwd1), .fwd2(fwd2));

    wire [31:0] A       = (fwd1 == 2'b01) ? exmem_result : (fwd1 == 2'b10) ? wb_data : idex_A;
    wire [31:0] op2_fwd = (fwd2 == 2'b01) ? exmem_result : (fwd2 == 2'b10) ? wb_data : idex_op2;
    wire [31:0] B       = idex_isImmediate ? idex_B : op2_fwd;     // B is op2 for register-format instructions

    wire [31:0] aluResult;
    wire        aluFlagE, aluFlagGT;
    ALU_Slide alu(.A(A), .B(B), .aluOp(idex_aluOp), .aluResult(aluResult), .flagE(aluFlagE), .flagGT(aluFlagGT));

    reg flagE, flagGT;                                              // "flags" (Flags.E, Flags.GT), written by cmp
    always @(posedge clk or posedge reset)
        if (reset)           begin flagE <= 1'b0; flagGT <= 1'b0; end
        else if (idex_isCmp) begin flagE <= aluFlagE; flagGT <= aluFlagGT; end

    BranchUnit_Slide bu(.isBeq(idex_isBeq), .isBgt(idex_isBgt), .isUBranch(idex_isUBranch),
                        .flagE(flagE), .flagGT(flagGT), .isBranchTaken(isBranchTaken));
    assign branchPC = idex_isRet ? A : idex_branchTarget;           // mux 1 = A (ra), 0 = branchTarget

    EX_MEM_Reg_Slide u_exmem(.clk(clk), .reset(reset),
        .pc_in(idex_pc), .aluResult_in(aluResult), .op2_in(op2_fwd), .instruction_in(idex_instruction),
        .isLd_in(idex_isLd), .isSt_in(idex_isSt), .isWb_in(idex_isWb), .isCall_in(idex_isCall),
        .pc_out(exmem_pc), .aluResult_out(exmem_aluResult), .op2_out(exmem_op2), .instruction_out(exmem_instruction),
        .isLd_out(exmem_isLd), .isSt_out(exmem_isSt), .isWb_out(exmem_isWb), .isCall_out(exmem_isCall));

    // ============================ MA ============================
    wire [31:0] ldResult;
    DataMemory_Slide dmem(.clk(clk), .memRead(exmem_isLd), .memWrite(exmem_isSt),
                    .addr(exmem_aluResult), .writeData(exmem_op2), .readData(ldResult));

    MEM_WB_Reg_Slide u_memwb(.clk(clk), .reset(reset),
        .pc_in(exmem_pc), .ldResult_in(ldResult), .aluResult_in(exmem_aluResult), .instruction_in(exmem_instruction),
        .isLd_in(exmem_isLd), .isWb_in(exmem_isWb), .isCall_in(exmem_isCall),
        .pc_out(memwb_pc), .ldResult_out(memwb_ldResult), .aluResult_out(memwb_aluResult),
        .instruction_out(memwb_instruction), .isLd_out(memwb_isLd), .isWb_out(memwb_isWb), .isCall_out(memwb_isCall));

    // ============================ RW ============================
    wire [31:0] pcPlus4_wb = memwb_pc + 32'd4;                      // "4 (+) pc"
    assign wb_data = memwb_isLd ? memwb_ldResult :                  // 01
                     memwb_isCall ? pcPlus4_wb : memwb_aluResult;   // 10 / 00
    assign wb_dest = memwb_dest;                                    // rd / ra(15) mux, select isCall
    assign wb_en   = memwb_isWb;                                    // isWb

    assign dbg_pc = pc;  assign dbg_instr = if_instruction;  assign dbg_aluResult = exmem_aluResult;
    assign dbg_flagE = flagE;  assign dbg_flagGT = flagGT;  assign dbg_stall = stall;  assign dbg_branchTaken = isBranchTaken;
endmodule
