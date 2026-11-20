`timescale 1ns/1ps
module tb_engine;
    parameter W=8;
    reg clk=0,rst_n=0,enable=1,serial_mode=0,clear_stats=0;
    reg [2:0] req_valid=0,req_write=0,req_atomic=0,rsp_ready=0;
    reg [8:0] req_addr=0;
    reg [3*W-1:0] req_data=0;
    wire [2:0] req_ready,rsp_valid;
    wire [3*W-1:0] rsp_data;
    wire [7:0] accepted_count,response_count,conflict_count,stall_count,dual_count;
    banked_memory #(.DATA_WIDTH(W)) dut(.*);
    reg [W-1:0] model[0:7],expected[0:2];
    reg [2:0] pending=0,g,t;
    integer accepted=0,responses=0,conflicts=0,stalls=0,duals=0;
    integer cycles=0,i,j,n,b,count,seed=2626;
    reg [2:0] cand0,cand1,predicted;
    integer priority0=0,priority1=0,offset,index,chosen;
    function integer sat(input integer x);begin sat=x>255?255:x;end endfunction
    task step;
        begin
            clk=0;#50;
            g=req_valid & req_ready;t=rsp_valid & rsp_ready;
            if(rst_n)begin
                if(rsp_valid !== (enable?pending:3'b0))$fatal(1,"response valid mismatch cycle %0d",cycles);
                if(!enable && req_ready!=0)$fatal(1,"grant while disabled");
                for(i=0;i<3;i=i+1)if(pending[i] && rsp_data[W*i+:W]!==expected[i])
                    $fatal(1,"wrong/unstable response c%0d got%02x expected%02x cycle%0d",i,rsp_data[W*i+:W],expected[i],cycles);
                if(enable)begin
                    cand0=0;cand1=0;
                    for(i=0;i<3;i=i+1)if(req_valid[i] && (!pending[i] || rsp_ready[i]))begin
                        if(serial_mode || !req_addr[3*i])cand0[i]=1;else cand1[i]=1;
                    end
                    predicted=0;chosen=-1;
                    for(offset=0;offset<3;offset=offset+1)begin
                        index=(priority0+offset)%3;
                        if(chosen<0 && cand0[index])chosen=index;
                    end
                    if(chosen>=0)begin predicted[chosen]=1;priority0=(chosen+1)%3;end
                    chosen=-1;
                    for(offset=0;offset<3;offset=offset+1)begin
                        index=(priority1+offset)%3;
                        if(chosen<0 && cand1[index])chosen=index;
                    end
                    if(chosen>=0)begin predicted[chosen]=1;priority1=(chosen+1)%3;end
                    if(g!==predicted)$fatal(1,"wrong eligible arbiter winner cycle%0d got%b expected%b",cycles,g,predicted);
                    count=0;
                    for(i=0;i<3;i=i+1)if(g[i])begin
                        count=count+1;
                        for(j=i+1;j<3;j=j+1)if(g[j] && req_addr[3*i]==req_addr[3*j])$fatal(1,"same bank granted twice");
                    end
                    if(count>2 || (serial_mode && count>1))$fatal(1,"too many grants");
                    accepted=sat(accepted+count);duals=sat(duals+(count==2));
                    for(i=0;i<3;i=i+1)begin
                        if(t[i])responses=sat(responses+1);
                        if(g[i])begin
                            expected[i]=(req_write[i] && !req_atomic[i])?req_data[W*i+:W]:model[req_addr[3*i+:3]];
                            if(req_atomic[i])model[req_addr[3*i+:3]]=model[req_addr[3*i+:3]]+req_data[W*i+:W];
                            else if(req_write[i])model[req_addr[3*i+:3]]=req_data[W*i+:W];
                        end
                    end
                    pending=(pending & ~rsp_ready)|g;
                    conflicts=sat(conflicts+((|(cand0 & (cand0-3'd1))) || (|(cand1 & (cand1-3'd1)))));
                    stalls=sat(stalls+(|(req_valid & ~req_ready)));
                    if(clear_stats)begin accepted=0;responses=0;conflicts=0;stalls=0;duals=0;end
                end
            end
            clk=1;#50;cycles=cycles+1;
            if(rst_n && (accepted_count!==accepted[7:0] || response_count!==responses[7:0] ||
                conflict_count!==conflicts[7:0] || stall_count!==stalls[7:0] || dual_count!==duals[7:0]))
                $fatal(1,"telemetry mismatch cycle%0d got %0d %0d %0d %0d %0d expected %0d %0d %0d %0d %0d",cycles,
                accepted_count,response_count,conflict_count,stall_count,dual_count,accepted,responses,conflicts,stalls,duals);
        end
    endtask
    task reset;
        begin
            rst_n=0;enable=0;req_valid=0;req_atomic=0;req_write=0;rsp_ready=0;clear_stats=0;step();step();
            for(integer x=0;x<8;x=x+1)model[x]=0;
            for(integer x=0;x<3;x=x+1)expected[x]=0;
            pending=0;priority0=0;priority1=0;accepted=0;responses=0;conflicts=0;stalls=0;duals=0;
            rst_n=1;enable=1;
        end
    endtask
    initial begin
        reset();
        req_valid=7;req_write=0;req_addr=0;rsp_ready=7;
        for(n=0;n<30;n=n+1)begin
            step();if(g!==(3'b001<<(n%3)))$fatal(1,"round robin order violated");
        end
        reset();req_valid=3;req_addr={3'd0,3'd1,3'd0};rsp_ready=7;step();
        if(g!=3)$fatal(1,"independent banks did not operate concurrently");
        // Same-address atomics must return sequential modulo-width tickets and
        // commit each addition exactly once. Seed all ones to force wraparound.
        reset();req_valid=1;req_write=1;req_addr=0;req_data={3*W{1'b1}};rsp_ready=7;step();
        req_valid=7;req_atomic=7;req_write=7;req_data=0;
        for(j=0;j<3;j=j+1)req_data[W*j+:W]=1;
        repeat(30)step();
        // Block every response slot: no retries may update the stored word.
        rsp_ready=0;repeat(12)step();
        if(g!=0)$fatal(1,"atomic committed while response slot blocked");
        enable=0;repeat(7)step();enable=1;
        req_valid=0;rsp_ready=7;repeat(3)step();
        req_atomic=0;req_write=0;req_valid=1;step();req_valid=0;step();
        // Independent-bank atomic commits are permitted at the same edge.
        reset();req_valid=3;req_atomic=3;req_addr={3'd0,3'd1,3'd0};rsp_ready=7;step();
        if(g!=3)$fatal(1,"independent atomic banks did not operate concurrently");
        for(b=0;b<2;b=b+1)begin
            reset();serial_mode=(b!=0);
            for(n=0;n<12000;n=n+1)begin
                for(j=0;j<3;j=j+1)if(!req_valid[j] || g[j])begin
                    req_valid[j]=($random(seed)&3)!=0;
                    req_write[j]=$random(seed)&1;
                    req_atomic[j]=($random(seed)&3)==0;
                    req_addr[3*j+:3]=$random(seed)&7;
                    req_data[W*j+:W]=$random(seed);
                end
                rsp_ready=$random(seed);enable=($random(seed)&7)!=0;
                clear_stats=(n==5000);step();
            end
            clear_stats=0;enable=1;rsp_ready=7;
            // Drain held requests before checking every memory address.
            for(n=0;n<8;n=n+1)begin req_valid=req_valid & ~g;step();end
            req_valid=0;repeat(3)step();if(pending)$fatal(1,"response missing after drain");
            for(n=0;n<8;n=n+1)begin
                req_valid=1;req_write=0;req_atomic=0;req_addr[2:0]=n[2:0];step();
                req_valid=0;step();
            end
        end
        // Reset must cancel stalled responses and reinitialize storage.
        rsp_ready=0;req_valid=7;step();reset();step();
        $display("PASS: width=%0d, 24000 randomized cycles; read/write/atomic fetch-add scoreboard, shared-counter ordering, modulo wraparound, atomic precedence, independent atomic banks, blocked-slot no-commit, response stability, simultaneous consume/replace, fair arbitration, serialized mode, saturation, stats clear, reset and enable freeze (%0d total cycles)",W,cycles);
        $finish;
    end
endmodule
