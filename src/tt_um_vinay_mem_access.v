`default_nettype none
// On reset starts autonomous test. Byte interface only reads diagnostics or
// restarts; no external traffic source, reference memory, or CPU is required.
module tt_um_vinay_mem_access (
    input wire [7:0] ui_in,uio_in,
    output wire [7:0] uo_out,uio_out,uio_oe,
    input wire ena,clk,rst_n
);
    reg response_valid;
    reg [7:0] response_data;
    wire [3:0] command=uio_in[3:0];
    wire output_free=!response_valid || uio_in[5];
    wire ready=ena && output_free;
    wire accept=ready && uio_in[4];
    wire active,done,failed;
    wire [4:0] errors;
    wire [2:0] phase;
    wire [11:0] cycles;
    wire [7:0] accepted,responses,conflicts,stalls,duals;
    wire restart=accept && command==0 && ui_in[7:2]==0;
    wire [7:0] status={done && !failed,failed,done,active,1'b0,phase};
    memory_selftest system_test (
        .clk(clk),.rst_n(rst_n),.enable(ena),.restart(restart),
        .negative_test(ui_in[0]),.serial_mode(ui_in[1]),
        .active(active),.done(done),.failed(failed),.errors(errors),.phase(phase),.cycles(cycles),
        .accepted_count(accepted),.response_count(responses),.conflict_count(conflicts),
        .stall_count(stalls),.dual_count(duals)
    );
    assign uio_out={response_valid && ena,ready,6'b0};
    assign uio_oe=8'hc0;
    assign uo_out=response_valid?response_data:status;
    wire _unused=&{uio_in[7:6],1'b0};
    always @(posedge clk)begin
        if(!rst_n)begin response_valid<=0;response_data<=0;end
        else if(ena)begin
            if(response_valid && uio_in[5])response_valid<=0;
            if(accept)begin
                response_valid<=1;
                case(command)
                    0:response_data<=ui_in[7:2]==0?8'h00:8'hff;
                    1:response_data<=status;
                    2:response_data<={3'b0,errors};
                    3:response_data<=accepted;
                    4:response_data<=responses;
                    5:response_data<=conflicts;
                    6:response_data<=stalls;
                    7:response_data<=duals;
                    8:response_data<=cycles[7:0];
                    9:response_data<={4'b0,cycles[11:8]};
                    15:response_data<=8'hb5;
                    default:response_data<=8'hff;
                endcase
            end
        end
    end
endmodule
`default_nettype wire
