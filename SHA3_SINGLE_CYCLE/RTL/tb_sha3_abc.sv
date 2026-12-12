`timescale 1ns/1ps

package ibex_pkg;

  typedef enum logic [2:0] {
    SHA3_INIT    = 3'b000,
    SHA3_CONFIG  = 3'b001,
    SHA3_ABSORB  = 3'b010,
    SHA3_PAD     = 3'b011,
    SHA3_PERMUTE = 3'b100,
    SHA3_SQUEEZE = 3'b101,
    SHA3_STATUS  = 3'b110
  } sha3_op_e;

endpackage


module tb_sha3_abc;

  import ibex_pkg::*;

  logic clk;
  logic rst_n;

  logic        sha3_instr;
  sha3_op_e    sha3_op;
  logic [31:0] rs1;
  logic [31:0] rs2;

  logic [31:0] result;
  logic        busy;
  logic        done;

  integer i;

  sha3_ise_wrapper dut (
    .clk_i         (clk),
    .rst_ni        (rst_n),

    .sha3_instr_i  (sha3_instr),
    .sha3_op_i     (sha3_op),

    .rs1_data_i    (rs1),
    .rs2_data_i    (rs2),

    .sha3_result_o (result),
    .sha3_busy_o   (busy),
    .sha3_done_o   (done)
  );

  always #5 clk = ~clk;


  task automatic issue_cmd;
    input sha3_op_e op;
    input logic [31:0] a;
    input logic [31:0] b;
    begin
      @(negedge clk);
      sha3_instr = 1'b1;
      sha3_op    = op;
      rs1        = a;
      rs2        = b;

      @(negedge clk);
      sha3_instr = 1'b0;
      sha3_op    = SHA3_STATUS;
      rs1        = 32'h0000_0000;
      rs2        = 32'h0000_0000;
    end
  endtask


  task automatic read_status;
    begin
      @(negedge clk);
      sha3_instr = 1'b1;
      sha3_op    = SHA3_STATUS;
      rs1        = 32'h0000_0000;
      rs2        = 32'h0000_0000;

      @(negedge clk);
      $display("STATUS result=%08x busy=%0d done=%0d", result, busy, done);

      sha3_instr = 1'b0;
      sha3_op    = SHA3_STATUS;
      rs1        = 32'h0000_0000;
      rs2        = 32'h0000_0000;
    end
  endtask


  task automatic squeeze_word;
    input integer idx;
    begin
      @(negedge clk);
      sha3_instr = 1'b1;
      sha3_op    = SHA3_SQUEEZE;
      rs1        = idx[31:0];
      rs2        = 32'h0000_0000;

      @(negedge clk);
      $display("digest[%0d] = %08x", idx, result);

      sha3_instr = 1'b0;
      sha3_op    = SHA3_STATUS;
      rs1        = 32'h0000_0000;
      rs2        = 32'h0000_0000;
    end
  endtask


  initial begin
    $dumpfile("tb_sha3_abc.vcd");
    $dumpvars(0, tb_sha3_abc);

    clk         = 1'b0;
    rst_n       = 1'b0;
    sha3_instr  = 1'b0;
    sha3_op     = SHA3_STATUS;
    rs1         = 32'h0000_0000;
    rs2         = 32'h0000_0000;

    repeat (5) @(negedge clk);
    rst_n = 1'b1;

    $display("======================================");
    $display("SHA3-256 test for message: abc");
    $display("Expected:");
    $display("3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532");
    $display("======================================");

    // 1. INIT
    issue_cmd(SHA3_INIT, 32'h0000_0000, 32'h0000_0000);

    // 2. ABSORB "abc"
    // SHA3 uses little-endian byte ordering inside the rate.
    // "abc" = bytes 61 62 63
    // 32-bit word = 0x00636261
    issue_cmd(SHA3_ABSORB, 32'h0063_6261, 32'd0);

    // 3. PAD with message length = 3 bytes
    issue_cmd(SHA3_PAD, 32'd3, 32'h0000_0000);

    // 4. START PERMUTATION
    issue_cmd(SHA3_PERMUTE, 32'h0000_0000, 32'h0000_0000);

    // 5. Wait enough cycles for 24 Keccak rounds.
    // No break statement because Icarus does not support break well.
    repeat (40) begin
      read_status();
    end

    $display("======================================");
    $display("SQUEEZE DIGEST WORDS");
    $display("======================================");

    // 6. SQUEEZE 8 words = 256-bit digest
    for (i = 0; i < 8; i = i + 1) begin
      squeeze_word(i);
    end

    $display("======================================");
    $display("Test finished.");
    $display("If word ordering is correct, bytes should match:");
    $display("3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532");
    $display("======================================");

    $finish;
  end

endmodule