// Variable-batch UART benchmark wrapper for iterative AES-128.
//
// Host command format: B followed by four hexadecimal digits and newline.
// Examples: B0001 = 1 block, B0064 = 100 blocks, B03E8 = 1000 blocks.
// Response: DONE,<total_cycles_hex>,<ciphertext>\r\n

module aes_benchmark_iterative_sweep_top (
    input        CLK100MHZ,
    input        BTNU,
    input        UART_TXD_IN,
    output       UART_RXD_OUT,
    output [1:0] LED
);

    wire [127:0] demo_plaintext = 128'h00112233445566778899aabbccddeeff;
    wire [127:0] demo_key       = 128'h000102030405060708090a0b0c0d0e0f;

    wire [7:0] rx_data;
    wire       rx_valid;
    reg        tx_start;
    reg  [7:0] tx_data;
    wire       tx_busy;
    wire       tx_done;

    uart_rx #(.CLK_FREQ(100_000_000), .BAUD_RATE(115200)) uart_receiver (
        .clk(CLK100MHZ), .reset(BTNU), .rx(UART_TXD_IN),
        .data(rx_data), .valid(rx_valid)
    );

    uart_tx #(.CLK_FREQ(100_000_000), .BAUD_RATE(115200)) uart_transmitter (
        .clk(CLK100MHZ), .reset(BTNU), .start(tx_start), .data(tx_data),
        .tx(UART_RXD_OUT), .busy(tx_busy), .done(tx_done)
    );

    reg         aes_start;
    wire        aes_busy;
    wire        aes_done;
    wire [127:0] ciphertext;

    aes128_iterative aes_core (
        .clk(CLK100MHZ), .reset(BTNU), .start(aes_start),
        .plaintext(demo_plaintext), .key(demo_key),
        .ciphertext(ciphertext), .busy(aes_busy), .done(aes_done)
    );

    function [3:0] hex_value;
        input [7:0] value;
        begin
            if (value >= "0" && value <= "9")
                hex_value = value - "0";
            else if (value >= "A" && value <= "F")
                hex_value = value - "A" + 4'd10;
            else
                hex_value = value - "a" + 4'd10;
        end
    endfunction

    function hex_valid;
        input [7:0] value;
        begin
            hex_valid = ((value >= "0" && value <= "9") ||
                         (value >= "A" && value <= "F") ||
                         (value >= "a" && value <= "f"));
        end
    endfunction

    function [7:0] hex_char;
        input [3:0] value;
        begin
            if (value < 10) hex_char = "0" + value;
            else           hex_char = "A" + (value - 10);
        end
    endfunction

    function [7:0] response_byte;
        input [5:0]  index;
        input [31:0] cycles;
        input [127:0] cipher;
        begin
            case (index)
                6'd0:  response_byte = "D";
                6'd1:  response_byte = "O";
                6'd2:  response_byte = "N";
                6'd3:  response_byte = "E";
                6'd4:  response_byte = ",";
                6'd5:  response_byte = hex_char(cycles[31:28]);
                6'd6:  response_byte = hex_char(cycles[27:24]);
                6'd7:  response_byte = hex_char(cycles[23:20]);
                6'd8:  response_byte = hex_char(cycles[19:16]);
                6'd9:  response_byte = hex_char(cycles[15:12]);
                6'd10: response_byte = hex_char(cycles[11:8]);
                6'd11: response_byte = hex_char(cycles[7:4]);
                6'd12: response_byte = hex_char(cycles[3:0]);
                6'd13: response_byte = ",";
                6'd14: response_byte = hex_char(cipher[127:124]);
                6'd15: response_byte = hex_char(cipher[123:120]);
                6'd16: response_byte = hex_char(cipher[119:116]);
                6'd17: response_byte = hex_char(cipher[115:112]);
                6'd18: response_byte = hex_char(cipher[111:108]);
                6'd19: response_byte = hex_char(cipher[107:104]);
                6'd20: response_byte = hex_char(cipher[103:100]);
                6'd21: response_byte = hex_char(cipher[99:96]);
                6'd22: response_byte = hex_char(cipher[95:92]);
                6'd23: response_byte = hex_char(cipher[91:88]);
                6'd24: response_byte = hex_char(cipher[87:84]);
                6'd25: response_byte = hex_char(cipher[83:80]);
                6'd26: response_byte = hex_char(cipher[79:76]);
                6'd27: response_byte = hex_char(cipher[75:72]);
                6'd28: response_byte = hex_char(cipher[71:68]);
                6'd29: response_byte = hex_char(cipher[67:64]);
                6'd30: response_byte = hex_char(cipher[63:60]);
                6'd31: response_byte = hex_char(cipher[59:56]);
                6'd32: response_byte = hex_char(cipher[55:52]);
                6'd33: response_byte = hex_char(cipher[51:48]);
                6'd34: response_byte = hex_char(cipher[47:44]);
                6'd35: response_byte = hex_char(cipher[43:40]);
                6'd36: response_byte = hex_char(cipher[39:36]);
                6'd37: response_byte = hex_char(cipher[35:32]);
                6'd38: response_byte = hex_char(cipher[31:28]);
                6'd39: response_byte = hex_char(cipher[27:24]);
                6'd40: response_byte = hex_char(cipher[23:20]);
                6'd41: response_byte = hex_char(cipher[19:16]);
                6'd42: response_byte = hex_char(cipher[15:12]);
                6'd43: response_byte = hex_char(cipher[11:8]);
                6'd44: response_byte = hex_char(cipher[7:4]);
                6'd45: response_byte = hex_char(cipher[3:0]);
                6'd46: response_byte = 8'h0d;
                6'd47: response_byte = 8'h0a;
                default: response_byte = 8'h00;
            endcase
        end
    endfunction

    reg [2:0]  command_digits;
    reg [15:0] requested_blocks;
    reg        command_ready;
    reg        batch_active;
    reg [15:0] batch_target;
    reg [15:0] batch_issue_count;
    reg [15:0] batch_complete_count;
    reg [31:0] batch_cycles;
    reg [31:0] result_cycles;
    reg        response_pending;
    reg        response_active;
    reg        tx_waiting;
    reg [5:0]  response_index;

    assign LED[0] = aes_busy;
    assign LED[1] = batch_active | command_ready | response_pending | response_active;

    always @(posedge CLK100MHZ) begin
        if (BTNU) begin
            aes_start           <= 1'b0;
            tx_start            <= 1'b0;
            tx_data             <= 8'h00;
            command_digits      <= 3'd0;
            requested_blocks    <= 16'd0;
            command_ready       <= 1'b0;
            batch_active        <= 1'b0;
            batch_target        <= 16'd0;
            batch_issue_count   <= 16'd0;
            batch_complete_count<= 16'd0;
            batch_cycles        <= 32'd0;
            result_cycles       <= 32'd0;
            response_pending    <= 1'b0;
            response_active     <= 1'b0;
            tx_waiting          <= 1'b0;
            response_index      <= 6'd0;
        end else begin
            aes_start     <= 1'b0;
            tx_start      <= 1'b0;
            command_ready <= 1'b0;

            if (rx_valid && !batch_active && !response_active && !response_pending) begin
                if (command_digits == 0) begin
                    if (rx_data == "B" || rx_data == "b") begin
                        command_digits   <= 3'd1;
                        requested_blocks <= 16'd0;
                    end
                end else if (hex_valid(rx_data)) begin
                    requested_blocks <= {requested_blocks[11:0], hex_value(rx_data)};
                    if (command_digits == 4) begin
                        command_digits <= 3'd0;
                        command_ready  <= 1'b1;
                    end else begin
                        command_digits <= command_digits + 1'b1;
                    end
                end else if (rx_data == 8'h0a || rx_data == 8'h0d) begin
                    command_digits <= 3'd0;
                end else begin
                    command_digits <= 3'd0;
                end
            end

            if (command_ready && !batch_active && !response_active && !response_pending) begin
                batch_target         <= (requested_blocks == 0) ? 16'd1 : requested_blocks;
                batch_issue_count    <= 16'd0;
                batch_complete_count <= 16'd0;
                batch_cycles         <= 32'd0;
                batch_active         <= 1'b1;
            end else if (batch_active) begin
                batch_cycles <= batch_cycles + 1'b1;

                if ((batch_issue_count < batch_target) && !aes_busy && !aes_start) begin
                    aes_start        <= 1'b1;
                    batch_issue_count <= batch_issue_count + 1'b1;
                end

                if (aes_done) begin
                    if (batch_complete_count == batch_target - 1'b1) begin
                        result_cycles    <= batch_cycles + 1'b1;
                        batch_active     <= 1'b0;
                        response_pending <= 1'b1;
                    end else begin
                        batch_complete_count <= batch_complete_count + 1'b1;
                    end
                end
            end

            if (response_pending) begin
                response_pending <= 1'b0;
                response_active  <= 1'b1;
                response_index   <= 6'd0;
                tx_waiting       <= 1'b0;
            end

            if (response_active && !tx_waiting && !tx_busy) begin
                tx_data    <= response_byte(response_index, result_cycles, ciphertext);
                tx_start   <= 1'b1;
                tx_waiting <= 1'b1;
            end else if (response_active && tx_waiting && tx_done) begin
                if (response_index == 6'd47) begin
                    response_active <= 1'b0;
                    tx_waiting      <= 1'b0;
                end else begin
                    response_index <= response_index + 1'b1;
                    tx_waiting     <= 1'b0;
                end
            end
        end
    end
endmodule
