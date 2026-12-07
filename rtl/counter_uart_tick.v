// 8-bit 计数器 + UART 发送器（115200 8N1）
// v3：把「到点判断」的与结果也打进触发器（tick_r），状态机只吃寄存器输出
//     相比 v1（16 位相等比较直接驱动状态机）多两级流水：
//     stage1: hi_hit  <= (clk_cnt[15:8] == LAST[15:8])
//     stage2: tick_r  <= hi_hit & (clk_cnt[7:0] == LAST[7:0])
//     代价：一帧多 1 个时钟（868 -> 869 分频），波特率误差 0.115%，可忽略
module counter_uart_tick (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       en,
    output wire       tx
);

    reg  [7:0] cnt;
    reg        send;
    wire       busy;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt <= 8'd0;
        else if (en)
            cnt <= cnt + 8'd1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            send <= 1'b0;
        else
            send <= en && (cnt[3:0] == 4'd0) && !busy;
    end

    uart_tx_tick #(.CLKS_PER_BIT(868)) u_uart (
        .clk    (clk),
        .rst_n  (rst_n),
        .send   (send),
        .data   (cnt),
        .tx     (tx),
        .busy   (busy)
    );

endmodule


module uart_tx_tick #(
    parameter CLKS_PER_BIT = 868
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       send,
    input  wire [7:0] data,
    output reg        tx,
    output reg        busy
);

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    localparam integer LAST = CLKS_PER_BIT - 1;
    localparam [7:0]   LAST_LO = LAST[7:0];
    localparam [7:0]   LAST_HI = LAST[15:8];

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;

    reg        hi_hit;
    reg        tick_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hi_hit <= 1'b0;
            tick_r <= 1'b0;
        end else begin
            hi_hit <= (clk_cnt[15:8] == LAST_HI);
            tick_r <= hi_hit & (clk_cnt[7:0] == LAST_LO);
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state   <= IDLE;
            tx      <= 1'b1;
            busy    <= 1'b0;
            clk_cnt <= 16'd0;
            bit_idx <= 3'd0;
            shreg   <= 8'd0;
        end else begin
            case (state)
                IDLE: begin
                    tx      <= 1'b1;
                    busy    <= 1'b0;
                    clk_cnt <= 16'd0;
                    bit_idx <= 3'd0;
                    if (send) begin
                        shreg <= data;
                        busy  <= 1'b1;
                        tx    <= 1'b0;
                        state <= START;
                    end
                end

                START: begin
                    if (tick_r) begin
                        clk_cnt <= 16'd0;
                        tx      <= shreg[0];
                        state   <= DATA;
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                DATA: begin
                    if (tick_r) begin
                        clk_cnt <= 16'd0;
                        if (bit_idx == 3'd7) begin
                            tx    <= 1'b1;
                            state <= STOP;
                        end else begin
                            bit_idx <= bit_idx + 3'd1;
                            shreg   <= shreg >> 1;
                            tx      <= shreg[1];
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                STOP: begin
                    if (tick_r) begin
                        clk_cnt <= 16'd0;
                        state   <= IDLE;
                        tx      <= 1'b1;
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
