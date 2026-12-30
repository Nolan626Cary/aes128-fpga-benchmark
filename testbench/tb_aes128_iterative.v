`timescale 1ns/1ps

module tb_aes128_iterative;
    reg clk = 1'b0;
    reg reset = 1'b1;
    reg start = 1'b0;
    reg [127:0] plaintext;
    reg [127:0] key;
    wire [127:0] ciphertext;
    wire busy;
    wire done;

    aes128_iterative dut (
        .clk(clk),
        .reset(reset),
        .start(start),
        .plaintext(plaintext),
        .key(key),
        .ciphertext(ciphertext),
        .busy(busy),
        .done(done)
    );

    always #5 clk = ~clk;

    initial begin
        plaintext = 128'h00112233445566778899aabbccddeeff;
        key       = 128'h000102030405060708090a0b0c0d0e0f;

        repeat (2) @(posedge clk);
        reset <= 1'b0;
        @(posedge clk);
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        wait (done == 1'b1);
        #1;
        if (ciphertext === 128'h69c4e0d86a7b0430d8cdb78070b4c55a)
            $display("PASS: AES-128 known-answer test");
        else
            $display("FAIL: expected 69c4e0d86a7b0430d8cdb78070b4c55a, got %h", ciphertext);

        @(posedge clk);
        $finish;
    end
endmodule

