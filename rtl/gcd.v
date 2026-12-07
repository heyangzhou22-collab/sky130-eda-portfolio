// 8-bit greatest common divisor, subtractive FSM
module gcd (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire [7:0] a_in,
    input  wire [7:0] b_in,
    output reg  [7:0] result,
    output reg        done
);

    reg [7:0] a, b;
    reg       active;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a      <= 8'd0;
            b      <= 8'd0;
            result <= 8'd0;
            done   <= 1'b0;
            active <= 1'b0;
        end else begin
            done <= 1'b0;
            if (start) begin
                a      <= a_in;
                b      <= b_in;
                active <= 1'b1;
            end else if (active) begin
                if (a == 8'd0 || b == 8'd0) begin
                    result <= a | b;
                    active <= 1'b0;
                    done   <= 1'b1;
                end else if (a > b) begin
                    a <= a - b;
                end else if (b > a) begin
                    b <= b - a;
                end else begin
                    result <= a;
                    active <= 1'b0;
                    done   <= 1'b1;
                end
            end
        end
    end

endmodule
