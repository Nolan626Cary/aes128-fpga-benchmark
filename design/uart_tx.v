// 8-N-1 UART transmitter.
// Default configuration: 100 MHz FPGA clock, 115200 baud.

module uart_tx #(
    parameter integer CLK_FREQ  = 100_000_000,
    parameter integer BAUD_RATE = 115200
) (
    input        clk,
    input        reset,
    input        start,
    input  [7:0] data,
    output reg   tx,
    output reg   busy,
    output reg   done
);

    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    // The frame is stored as:
    //   frame[0]   = start bit
    //   frame[1:8] = data bits, least significant bit first
    //   frame[9]   = stop bit
    reg [9:0] frame;
    reg [15:0] clock_count;
    reg [3:0] bit_index;

    always @(posedge clk) begin
        if (reset) begin
            clock_count <= 16'd0;
            bit_index <= 4'd0;
            frame <= 10'b1111111111;
            tx <= 1'b1;
            busy <= 1'b0;
            done <= 1'b0;
        end else begin
            // Default: done is a one-clock pulse at the end of each byte.
            done <= 1'b0;
            if (!busy) begin
                tx <= 1'b1;
                clock_count <= 16'd0;

                if (start) begin
                    frame <= {1'b1, data, 1'b0};
                    bit_index <= 4'd0;
                    tx <= 1'b0;
                    busy <= 1'b1;
                    clock_count <= CLKS_PER_BIT - 1;
                end
            end else if (clock_count == 0) begin
                clock_count <= CLKS_PER_BIT - 1;

                if (bit_index == 4'd9) begin
                    tx <= 1'b1;
                    busy <= 1'b0;
                    done <= 1'b1;
                    bit_index <= 4'd0;
                end else begin
                    bit_index <= bit_index + 4'd1;
                    tx <= frame[bit_index + 4'd1];
                end
            end else begin
                clock_count <= clock_count - 16'd1;
            end
        end
    end

endmodule
