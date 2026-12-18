`timescale 1ns/1ps
module tb_div; reg [31:0] A,B; wire [31:0] q,m; reg [4:0] op; wire [31:0] r; wire e,g;
  ALU_Slide u(.A(A),.B(B),.aluOp(op),.aluResult(r),.flagE(e),.flagGT(g));
  integer i, errs=0; reg [31:0] seed;
  task chk(input [31:0] a,b); reg [31:0] eq,em; begin A=a;B=b; op=5'b00011; #1; eq=(b==0)?0:a/b; if(r!==eq) begin errs=errs+1; $display("DIV %h/%h got %h exp %h",a,b,r,eq); end
    op=5'b00100; #1; em=(b==0)?0:a%b; if(r!==em) begin errs=errs+1; $display("MOD %h%%%h got %h exp %h",a,b,r,em); end end endtask
  initial begin
    chk(0,0); chk(5,0); chk(0,7); chk(32'hFFFFFFFF,1); chk(32'hFFFFFFFF,32'hFFFFFFFF); chk(32'h80000000,32'h80000001); chk(32'hFFFFFFFF,32'h80000000);
    chk(32'h80000000,2); chk(100,7); chk(7,100); chk(32'hDEADBEEF,32'h10000);
    seed=32'h1234567; for(i=0;i<5000;i=i+1) begin seed=seed*1664525+1013904223; A=seed; seed=seed*1664525+1013904223; B=(i%3==0)?seed:(seed>>(i%31)); chk(A,B); end
    if(errs==0) $display("[TB] divider PASS (5000 random + edge cases)"); else $display("[TB] divider FAIL %0d",errs); $finish; end
endmodule
