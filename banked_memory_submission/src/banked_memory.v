`default_nettype none
// Three ready/valid clients, two single-access banks, four words per bank.
// Address bit 0 selects bank; bits 2:1 select row. Writes return written data.
// Atomic fetch-add returns the old word and commits word + operand modulo 2^W
// on the request handshake. Atomic takes precedence if both controls are high.
module banked_memory #(parameter DATA_WIDTH=8) (
    input wire clk,rst_n,enable,serial_mode,clear_stats,
    input wire [2:0] req_valid,req_write,req_atomic,
    input wire [8:0] req_addr,
    input wire [3*DATA_WIDTH-1:0] req_data,
    output wire [2:0] req_ready,
    input wire [2:0] rsp_ready,
    output wire [2:0] rsp_valid,
    output reg [3*DATA_WIDTH-1:0] rsp_data,
    output reg [7:0] accepted_count,response_count,conflict_count,stall_count,dual_count
);
    reg [DATA_WIDTH-1:0] memory [0:7];
    reg [1:0] turn0,turn1;
    reg [2:0] pending;
    wire [2:0] eligible=req_valid & (~pending | rsp_ready);
    wire [2:0] bank_select={req_addr[6],req_addr[3],req_addr[0]};
    wire [2:0] candidates0=eligible & (serial_mode?3'b111:~bank_select);
    wire [2:0] candidates1=eligible & bank_select & {3{!serial_mode}};
    function [2:0] pick;
        input [2:0] requests;
        input [1:0] turn;
        begin
            case(turn)
                0: pick=requests[0]?3'b001:requests[1]?3'b010:requests[2]?3'b100:3'b000;
                1: pick=requests[1]?3'b010:requests[2]?3'b100:requests[0]?3'b001:3'b000;
                default: pick=requests[2]?3'b100:requests[0]?3'b001:requests[1]?3'b010:3'b000;
            endcase
        end
    endfunction
    function [1:0] successor;
        input [2:0] winner;
        begin case(winner) 3'b001:successor=1;3'b010:successor=2;default:successor=0;endcase end
    endfunction
    function [7:0] sat_add;
        input [7:0] value;
        input [1:0] increment;
        reg [8:0] total;
        begin total={1'b0,value}+{7'b0,increment};sat_add=total[8]?8'hff:total[7:0];end
    endfunction
    wire [2:0] chosen0=pick(candidates0,turn0);
    wire [2:0] chosen1=pick(candidates1,turn1);
    assign req_ready=(chosen0 | chosen1) & {3{enable}};
    wire [2:0] grant=req_valid & req_ready;
    assign rsp_valid=pending & {3{enable}};
    wire [2:0] returned=rsp_valid & rsp_ready;
    wire [1:0] grants={1'b0,grant[0]}+{1'b0,grant[1]}+{1'b0,grant[2]};
    wire [1:0] returns={1'b0,returned[0]}+{1'b0,returned[1]}+{1'b0,returned[2]};
    wire conflict=(|(candidates0 & (candidates0-3'd1))) ||
                  (|(candidates1 & (candidates1-3'd1)));
    wire [7:0] next_accepted=sat_add(accepted_count,grants);
    wire [7:0] next_response=sat_add(response_count,returns);
    wire [7:0] next_conflict=sat_add(conflict_count,2'd1);
    wire [7:0] next_stall=sat_add(stall_count,2'd1);
    wire [7:0] next_dual=sat_add(dual_count,2'd1);
    integer i;
    always @(posedge clk) begin
        if(!rst_n) begin
            for(i=0;i<8;i=i+1)memory[i]<=0;
            pending<=0;rsp_data<=0;turn0<=0;turn1<=0;
            accepted_count<=0;response_count<=0;conflict_count<=0;stall_count<=0;dual_count<=0;
        end else if(enable) begin
            pending<=(pending & ~rsp_ready) | grant;
            if(|chosen0)turn0<=successor(chosen0);
            if(|chosen1)turn1<=successor(chosen1);
            for(i=0;i<3;i=i+1)begin
                if(grant[i])begin
                    rsp_data[DATA_WIDTH*i+:DATA_WIDTH]<=(req_write[i] && !req_atomic[i])?
                        req_data[DATA_WIDTH*i+:DATA_WIDTH]:memory[req_addr[3*i+:3]];
                    if(req_atomic[i])memory[req_addr[3*i+:3]]<=memory[req_addr[3*i+:3]]+req_data[DATA_WIDTH*i+:DATA_WIDTH];
                    else if(req_write[i])memory[req_addr[3*i+:3]]<=req_data[DATA_WIDTH*i+:DATA_WIDTH];
                end
            end
            if(clear_stats)begin
                accepted_count<=0;response_count<=0;conflict_count<=0;stall_count<=0;dual_count<=0;
            end else begin
                accepted_count<=next_accepted;
                response_count<=next_response;
                if(conflict)conflict_count<=next_conflict;
                if(|(req_valid & ~req_ready))stall_count<=next_stall;
                if(grants==2)dual_count<=next_dual;
            end
        end
    end
endmodule
`default_nettype wire
