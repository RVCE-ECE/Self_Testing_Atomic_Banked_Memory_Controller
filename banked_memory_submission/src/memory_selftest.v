`default_nettype none
// Fully synthesizable traffic generators + independent expected-data checker.
// Eight phases, eight transactions per client per phase = 192 transactions.
module memory_selftest (
    input wire clk,rst_n,enable,restart,negative_test,serial_mode,
    output wire active,done,failed,
    output reg [4:0] errors,
    output reg [2:0] phase,
    output reg [11:0] cycles,
    output wire [7:0] accepted_count,response_count,conflict_count,stall_count,dual_count
);
    reg finished,diagnostic,serialized;
    reg saw_backpressure,saw_replace;
    reg [3:0] sent [0:2];
    reg [3:0] received [0:2];
    reg [1:0] waiting [0:2];
    // Reference tickets are derived from handshakes, never from DUT memory,
    // DUT telemetry, or observed response data.
    reg [3:0] reference_ticket;
    reg [3:0] expected_ticket [0:2];
    reg [2:0] req_valid,req_write,req_atomic,rsp_ready;
    reg [8:0] req_addr;
    reg [11:0] req_data;
    wire [2:0] req_ready,rsp_valid;
    wire [11:0] rsp_data;
    wire local_reset=rst_n && !(restart && enable);
    assign active=!finished;
    assign done=finished;
    assign failed=|errors;
    function [3:0] pattern;
        input [2:0] stage;
        input [1:0] client;
        input [2:0] sequence_number;
        begin pattern={client[0],sequence_number} ^ {stage[1],stage[2],stage[0],client[1]};end
    endfunction
    function [3:0] expected;
        input [2:0] stage;
        input [1:0] client;
        input [2:0] sequence_number;
        begin
            case(stage)
                1:expected=pattern(3'd0,client,3'd7);
                3:expected=pattern(3'd2,client,3'd7);
                5:expected=pattern(3'd4,client,{2'b11,sequence_number[0]});
                7:expected=4'd8; // 24 increments of the shared 4-bit word.
                default:expected=pattern(stage,client,sequence_number);
            endcase
        end
    endfunction
    integer k,c;
    always @* begin
        req_valid=0;req_write=0;req_atomic=0;req_addr=0;req_data=0;rsp_ready=0;
        for(c=0;c<3;c=c+1)begin
            req_valid[c]=!finished && sent[c]<8;
            req_write[c]=(phase==0 || phase==2 || phase==4);
            req_atomic[c]=(phase==6);
            // Atomic increments and final readback share row 3 in bank 0.
            req_addr[3*c+:3]={c[1:0],1'b0};
            if(phase==2 || phase==3)req_addr[3*c]=1;
            if(phase==4 || phase==5)req_addr[3*c]=sent[c][0]^c[0];
            if(phase>=6)req_addr[3*c+:3]=3'd6;
            req_data[4*c+:4]=pattern(phase,c[1:0],sent[c][2:0]);
            if(phase==6)req_data[4*c+:4]=4'd1;
            rsp_ready[c]=!finished && (phase<6 || c==2 ||
                (c==0 && cycles[3]) || (c==1 && cycles[3:2]!=0));
        end
    end
    wire all_received=(received[0]==8 && received[1]==8 && received[2]==8);
    wire [2:0] grant=req_valid & req_ready;
    wire [2:0] returned=rsp_valid & rsp_ready;
    banked_memory #(.DATA_WIDTH(4)) engine (
        .clk(clk),.rst_n(local_reset),.enable(enable),.serial_mode(serialized),.clear_stats(1'b0),
        .req_valid(req_valid),.req_write(req_write),.req_atomic(req_atomic),.req_addr(req_addr),.req_data(req_data),
        .req_ready(req_ready),.rsp_ready(rsp_ready),.rsp_valid(rsp_valid),.rsp_data(rsp_data),
        .accepted_count(accepted_count),.response_count(response_count),
        .conflict_count(conflict_count),.stall_count(stall_count),.dual_count(dual_count)
    );
    always @(posedge clk)begin
        if(!rst_n || (restart && enable))begin
            finished<=0;errors<=0;phase<=0;cycles<=0;saw_backpressure<=0;saw_replace<=0;
            diagnostic<=rst_n && negative_test;serialized<=rst_n && serial_mode;
            reference_ticket<=0;
            for(k=0;k<3;k=k+1)begin sent[k]<=0;received[k]<=0;waiting[k]<=0;expected_ticket[k]<=0;end
        end else if(enable && !finished)begin
            cycles<=cycles+1'b1;
            if(|(rsp_valid & ~rsp_ready))saw_backpressure<=1;
            if(|(grant & returned))saw_replace<=1;
            // The shared address permits one atomic commit per enabled edge.
            if(phase==6 && |grant)reference_ticket<=reference_ticket+1'b1;
            for(k=0;k<3;k=k+1)begin
                if(grant[k])sent[k]<=sent[k]+1'b1;
                if(phase==6 && grant[k])expected_ticket[k]<=reference_ticket;
                if(returned[k])begin
                    received[k]<=received[k]+1'b1;
                    if(received[k]>=sent[k])errors[1]<=1;
                    // Negative diagnostic exercises the atomic response checker.
                    if((rsp_data[4*k+:4] ^ ((diagnostic && phase==6 && k==1 && received[k]==2)?4'h1:4'h0))
                        !=(phase==6?expected_ticket[k]:expected(phase,k[1:0],received[k][2:0])))errors[0]<=1;
                end
                // Any continuously eligible client must win within three
                // enabled cycles. Blocked response slots are ineligible.
                if(!req_valid[k] || (rsp_valid[k] && !rsp_ready[k]) || grant[k])waiting[k]<=0;
                else begin
                    if(waiting[k]==2)errors[2]<=1;
                    else waiting[k]<=waiting[k]+1'b1;
                end
            end
            if(all_received)begin
                if(phase==7)begin
                    finished<=1;
                    if(accepted_count!=192 || response_count!=192 || conflict_count==0 || stall_count==0 ||
                        (!serialized && dual_count==0) || (serialized && dual_count!=0) ||
                        !saw_backpressure || !saw_replace || reference_ticket!=8)errors[3]<=1;
                end else begin
                    phase<=phase+1'b1;
                    for(k=0;k<3;k=k+1)begin sent[k]<=0;received[k]<=0;waiting[k]<=0;end
                end
            end
            if(cycles==4095)begin errors[4]<=1;finished<=1;end
        end
    end
endmodule
`default_nettype wire
