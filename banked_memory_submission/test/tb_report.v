`timescale 1ns/1ps
module tb_report;
  reg clk=0,rst_n=0,ena=1;
  reg [7:0] ui_in=0,uio_in=0;
  wire [7:0] uo_out,uio_out,uio_oe;
  reg [7:0] result,held;
  integer n,mode;
  tt_um_vinay_mem_access dut(.clk(clk),.rst_n(rst_n),.ena(ena),.ui_in(ui_in),.uio_in(uio_in),
    .uo_out(uo_out),.uio_out(uio_out),.uio_oe(uio_oe));
  task tick; begin clk=0;#50;clk=1;#50; end endtask
  task check;
    input condition; input [511:0] message;
    begin if(condition!==1'b1)begin $display("FAIL: %0s",message);$finish;end end
  endtask
  task tx;
    input [3:0] command; input [7:0] argument;
    begin
      uio_in=8'h20;tick;
      ui_in=argument;uio_in={2'b00,1'b1,1'b1,command};#1;
      check(uio_out[6],"command ready");tick;
      check(uio_out[7],"response valid");result=uo_out;
      uio_in=8'h20;tick;
    end
  endtask
  task complete;
    input integer selected;
    begin
      n=0;
      while(!dut.done && n<4200)begin tick;n=n+1;end
      check(dut.done,"completion timeout");
      check(uo_out==((selected&1)?8'h67:8'ha7),"mode status");
      tx(2,0);check(result==((selected&1)?1:0),"mode errors");
      tx(3,0);check(result==192,"accepted count");
      tx(4,0);check(result==192,"response count");
      tx(7,0);check(result==((selected&2)?0:22),"dual grants");
      check(dut.cycles==((selected&2)?220:189),"enabled cycles");
      $display("PASS: mode=%0d cycles=%0d accepted=%0d responses=%0d dual=%0d errors=%02x",
        selected,dut.cycles,dut.accepted,dut.responses,dut.duals,dut.errors);
    end
  endtask
  initial begin
    tick;tick;rst_n=1;complete(0);
    $display("FINAL MEMORY addresses 0..7: %x %x %x %x %x %x %x %x",
      dut.system_test.engine.memory[0],dut.system_test.engine.memory[1],
      dut.system_test.engine.memory[2],dut.system_test.engine.memory[3],
      dut.system_test.engine.memory[4],dut.system_test.engine.memory[5],
      dut.system_test.engine.memory[6],dut.system_test.engine.memory[7]);
    check(dut.system_test.engine.memory[0]==2 && dut.system_test.engine.memory[1]==3 &&
      dut.system_test.engine.memory[2]==11 && dut.system_test.engine.memory[3]==10 &&
      dut.system_test.engine.memory[4]==3 && dut.system_test.engine.memory[5]==2 &&
      dut.system_test.engine.memory[6]==8 && dut.system_test.engine.memory[7]==0,"final logical memory");
    for(mode=1;mode<4;mode=mode+1)begin tx(0,mode);check(result==0,"restart ACK");complete(mode);end
    tx(0,0);complete(0);
    tx(15,0);check(result==8'hb5,"architecture ID");
    for(n=10;n<15;n=n+1)begin tx(n,0);check(result==255,"reserved opcode");end
    tx(0,128);check(result==255,"invalid restart");tx(1,0);check(result==8'ha7,"invalid restart retained run");
    tx(0,0);ena=0;held=dut.cycles;repeat(40)tick;check(dut.cycles==held,"enable freeze");
    check(uio_out[7:6]==0,"disabled handshake mask");ena=1;complete(0);
    // Hold an architecture response and attempt another command.
    ui_in=0;uio_in=8'h1f;tick;held=uo_out;
    ui_in=2;uio_in=8'h10;
    repeat(25)begin tick;check(uo_out==held && uio_out[7] && !uio_out[6],"response hold and command blocking");end
    ena=0;repeat(10)tick;check(uo_out==held && uio_out[7:6]==0,"held response freeze");
    // Reset overrides disabled enable and discards held response.
    rst_n=0;tick;tick;rst_n=1;ena=1;uio_in=0;complete(0);
    tx(0,2);tx(0,0);complete(0);
    check(uio_oe==8'hc0,"pin direction");
    $display("PASS: report pin checks all modes, final memory, commands, stalls, enable, reset and active restart");
    $finish;
  end
endmodule
