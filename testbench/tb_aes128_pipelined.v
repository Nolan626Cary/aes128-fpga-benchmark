`timescale 1ns/1ps

module tb_aes128_pipelined;
    reg clk = 1'b0;
    reg reset = 1'b1;
    reg start = 1'b0;
    reg [127:0] plaintext = 128'h00112233445566778899aabbccddeeff;
    reg [127:0] key = 128'h000102030405060708090a0b0c0d0e0f;
    wire [127:0] ciphertext;
    wire busy;
    wire done;

    always #5 clk = ~clk;

    aes128_pipelined dut (
        .clk(clk), .reset(reset), .start(start),
        .plaintext(plaintext), .key(key),
        .ciphertext(ciphertext), .busy(busy), .done(done)
    );

    initial begin
        repeat (2) @(posedge clk);
        reset <= 1'b0;
        @(posedge clk);
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        wait (done);
        #1;
        if (ciphertext == 128'h69c4e0d86a7b0430d8cdb78070b4c55a)
            $display("PASS: Pipelined AES-128 known-answer test");
        else
            $display("FAIL: ciphertext = %h", ciphertext);
        $finish;
    end
endmodule

