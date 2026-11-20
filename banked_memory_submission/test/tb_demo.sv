`timescale 1ns/1ps
module tb_demo;
    reg clk=0,rst_n=0,ena=1;
    wire [7:0] uo_out,uio_out,uio_oe;
    tt_um_vinay_mem_access dut(.clk(clk),.rst_n(rst_n),.ena(ena),.ui_in(8'b0),.uio_in(8'b0),
        .uo_out(uo_out),.uio_out(uio_out),.uio_oe(uio_oe));
    always #50 clk=~clk;
    integer n;
    reg [2:0] last_phase=0;
    initial begin
        $dumpfile("build/test/memory_demo.vcd");$dumpvars(0,tb_demo);
        repeat(3)@(negedge clk);rst_n=1;
        for(n=0;n<4200;n=n+1)begin
            @(negedge clk);
            if(dut.phase!=last_phase)begin
                $display("phase %0d complete at enabled cycle %0d; entering %0d",last_phase,dut.cycles,dut.phase);
                last_phase=dut.phase;
            end
            if(dut.done)begin
                $display("DONE cycles=%0d accepted=%0d responses=%0d conflicts=%0d stalls=%0d dual=%0d errors=%02x status=%02x",
                    dut.cycles,dut.accepted,dut.responses,dut.conflicts,dut.stalls,dut.duals,dut.errors,uo_out);
                if(dut.failed || dut.accepted!=192 || dut.responses!=192)$fatal(1,"Autonomous test failed");
                $display("PASS: all traffic and expected-data checking ran inside tile RTL with only clock/reset supplied");
                $finish;
            end
        end
        $fatal(1,"timeout");
    end
endmodule
