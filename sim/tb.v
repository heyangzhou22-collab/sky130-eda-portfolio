`timescale 1ns/1ps
// 门级仿真测试台：同一激励分别跑 RTL 网表与布局布线后网表，把 tx 逐拍采样落文件后比对
module tb;
    reg  clk   = 1'b0;
    reg  rst_n = 1'b0;
    reg  en    = 1'b0;
    wire tx;

    reg  dumping = 1'b0;
    integer fd;

`ifdef USE_POWER_PINS
    counter_uart u_dut (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (en),
        .tx    (tx),
        .VPWR  (1'b1),
        .VGND  (1'b0),
        .VPB   (1'b0),
        .VNB   (1'b0)
    );
`else
    counter_uart u_dut (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (en),
        .tx    (tx)
    );
`endif

    always #5 clk = ~clk;          // 100 MHz

`ifdef SDF
    initial begin
        $sdf_annotate(`SDF_FILE, u_dut);
        $display("[TB] SDF annotated: %s", `SDF_FILE);
    end
`endif

    initial begin
        fd = $fopen(`OUT_FILE, "w");
        dumping = 1'b1;
        #100  rst_n = 1'b1;
        #100  en    = 1'b1;
        #700000;                    // 700 us，足够发 6~7 帧
        en = 1'b0;
        #2000 dumping = 1'b0;
        $fclose(fd);
        $display("[TB] done, tx samples written to %s", `OUT_FILE);
        $finish;
    end

    // 在下降沿采样：避开时钟沿上触发器输出翻转的竞争，SDF 反标后也能稳定比较
    always @(negedge clk) begin
        if (dumping) $fdisplay(fd, "%0d", tx);
    end
endmodule
