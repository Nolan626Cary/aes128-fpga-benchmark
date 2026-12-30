// 8-N-1 UART receiver.
// Default configuration: 100 MHz FPGA clock, 115200 baud.

module uart_rx #(
    parameter integer CLK_FREQ  = 100_000_000,
    parameter integer BAUD_RATE = 115200
) (
    input        clk,
    input        reset,
    input        rx,
    output reg [7:0] data,
    output reg       valid
);

    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    localparam integer HALF_BIT = CLKS_PER_BIT / 2;

    localparam [1:0] IDLE = 2'd0;
    localparam [1:0] START = 2'd1;
    localparam [1:0] DATA = 2'd2;
    localparam [1:0] STOP = 2'd3;

    reg rx_meta;
    reg rx_sync;
    reg [1:0] state;
    reg [15:0] clock_count;
    reg [2:0] bit_index;
    reg [7:0] data_reg;

    always @(posedge clk) begin
        if (reset) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
            state <= IDLE;
            clock_count <= 16'd0;
            bit_index <= 3'd0;
            data_reg <= 8'd0;
            data <= 8'd0;
            valid <= 1'b0;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
            valid <= 1'b0;

            case (state)
                IDLE: begin
                    clock_count <= 16'd0;
                    bit_index <= 3'd0;
                    if (!rx_sync)
                        state <= START;
                end

                START: begin
                    if (clock_count == HALF_BIT - 1) begin
                        clock_count <= 16'd0;
                        if (!rx_sync)
                            state <= DATA;
                        else
                            state <= IDLE;
                    end else begin
                        clock_count <= clock_count + 16'd1;
                    end
                end

                DATA: begin
                    if (clock_count == CLKS_PER_BIT - 1) begin
                        clock_count <= 16'd0;
                        data_reg[bit_index] <= rx_sync;
                        if (bit_index == 3'd7)
                            state <= STOP;
                        else
                            bit_index <= bit_index + 3'd1;
                    end else begin
                        clock_count <= clock_count + 16'd1;
                    end
                end

                STOP: begin
                    if (clock_count == CLKS_PER_BIT - 1) begin
                        clock_count <= 16'd0;
                        data <= data_reg;
                        valid <= 1'b1;
                        state <= IDLE;
                    end else begin
                        clock_count <= clock_count + 16'd1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
