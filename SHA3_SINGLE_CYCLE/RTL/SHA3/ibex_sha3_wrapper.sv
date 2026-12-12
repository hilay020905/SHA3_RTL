module sha3_ise_wrapper import ibex_pkg::*; (
  input  logic        clk_i,
  input  logic        rst_ni,

  input  logic        sha3_instr_i,
  input  sha3_op_e    sha3_op_i,

  input  logic [31:0] rs1_data_i,
  input  logic [31:0] rs2_data_i,

  output logic [31:0] sha3_result_o,
  output logic        sha3_busy_o,
  output logic        sha3_done_o
);

  logic init_cmd;
  logic absorb_cmd;
  logic pad_cmd;
  logic permute_cmd;
  logic squeeze_cmd;
  logic status_cmd;

  logic [31:0] squeeze_word;
  logic        core_busy;
  logic        core_done;

  logic        done_q;

  assign init_cmd    = sha3_instr_i && (sha3_op_i == SHA3_INIT);
  assign absorb_cmd  = sha3_instr_i && (sha3_op_i == SHA3_ABSORB);
  assign pad_cmd     = sha3_instr_i && (sha3_op_i == SHA3_PAD);
  assign permute_cmd = sha3_instr_i && (sha3_op_i == SHA3_PERMUTE);
  assign squeeze_cmd = sha3_instr_i && (sha3_op_i == SHA3_SQUEEZE);
  assign status_cmd  = sha3_instr_i && (sha3_op_i == SHA3_STATUS);

  sha3_core u_sha3_core (
    .clk_i              (clk_i),
    .rst_ni             (rst_ni),

    .init_i             (init_cmd),
    .absorb_i           (absorb_cmd),
    .pad_i              (pad_cmd),
    .permute_i          (permute_cmd),

    .absorb_word_i      (rs1_data_i),
    .absorb_word_idx_i  (rs2_data_i[5:0]),
    .msg_len_bytes_i    (rs1_data_i[7:0]),

    .squeeze_word_idx_i (rs1_data_i[2:0]),
    .squeeze_word_o     (squeeze_word),

    .busy_o             (core_busy),
    .done_o             (core_done)
  );

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      done_q <= 1'b0;
    end else begin
      if (init_cmd || permute_cmd) begin
        done_q <= 1'b0;
      end else if (core_done) begin
        done_q <= 1'b1;
      end
    end
  end

  always_comb begin
    sha3_result_o = 32'h0000_0000;

    if (sha3_instr_i) begin
      unique case (sha3_op_i)
        SHA3_INIT: begin
          sha3_result_o = 32'h1111_0000;
        end

        SHA3_CONFIG: begin
          // Only SHA3-256 is supported in this first version.
          sha3_result_o = 32'h0000_0256;
        end

        SHA3_ABSORB: begin
          // Return absorbed word for debugging.
          sha3_result_o = rs1_data_i;
        end

        SHA3_PAD: begin
          // Return message length for debugging.
          sha3_result_o = {24'b0, rs1_data_i[7:0]};
        end

        SHA3_PERMUTE: begin
          // Return status after starting permutation.
          sha3_result_o = {30'b0, done_q, core_busy};
        end

        SHA3_SQUEEZE: begin
          sha3_result_o = squeeze_word;
        end

        SHA3_STATUS: begin
          // bit[0] = busy, bit[1] = done
          sha3_result_o = {30'b0, done_q, core_busy};
        end

        default: begin
          sha3_result_o = 32'hDEAD_BEEF;
        end
      endcase
    end
  end

  assign sha3_busy_o = core_busy;
  assign sha3_done_o = done_q;

endmodule