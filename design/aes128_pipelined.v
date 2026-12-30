// Fully pipelined AES-128 encryption core.
//
// Pipeline organization:
//   stage 0  : initial AddRoundKey
//   stages 1-9: AES rounds 1 through 9
//   stage 10 : AES final round
//
// A block completes after ten clock intervals and a new block may be
// accepted on every clock when start is asserted.

module aes128_pipelined (
    input         clk,
    input         reset,
    input         start,
    input  [127:0] plaintext,
    input  [127:0] key,
    output reg [127:0] ciphertext,
    output        busy,
    output reg    done
);

    reg [127:0] state_pipe [0:10];
    reg [127:0] key_pipe   [0:10];
    reg [10:0]  valid_pipe;
    integer i;

    wire [127:0] round_state [0:9];
    wire [127:0] round_key   [0:9];

    genvar g;
    generate
        for (g = 0; g < 10; g = g + 1) begin : ROUND_STAGE
            aes128_round_unit #(
                .FINAL_ROUND (g == 9 ? 1 : 0)
            ) round_unit (
                .state_in     (state_pipe[g]),
                .key_in       (key_pipe[g]),
                .round_number (g + 1),
                .state_out    (round_state[g]),
                .key_out      (round_key[g])
            );
        end
    endgenerate

    assign busy = |valid_pipe;

    always @(posedge clk) begin
        if (reset) begin
            valid_pipe <= 11'b0;
            ciphertext <= 128'b0;
            done <= 1'b0;
            for (i = 0; i <= 10; i = i + 1) begin
                state_pipe[i] <= 128'b0;
                key_pipe[i] <= 128'b0;
            end
        end else begin
            // Shift the valid token through all pipeline stages.
            valid_pipe[0] <= start;
            for (i = 1; i <= 10; i = i + 1)
                valid_pipe[i] <= valid_pipe[i - 1];

            // Stage 0 performs the initial AddRoundKey operation.
            if (start) begin
                state_pipe[0] <= plaintext ^ key;
                key_pipe[0] <= key;
            end

            // Each following register captures one AES round result.
            for (i = 1; i <= 10; i = i + 1) begin
                state_pipe[i] <= round_state[i - 1];
                key_pipe[i] <= round_key[i - 1];
            end

            done <= valid_pipe[9];
            if (valid_pipe[9])
                ciphertext <= round_state[9];
        end
    end

endmodule

