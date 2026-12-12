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

  typedef enum logic [2:0] {
    HASH_IDLE,
    HASH_INIT,
    HASH_ABSORB,
    HASH_PAD,
    HASH_PERMUTE,
    HASH_WAIT,
    HASH_DONE
  } hash_fsm_e;

  hash_fsm_e hash_q, hash_d;

  logic [31:0] hash_word_q;
  logic [7:0]  hash_len_q;
  logic        hash_start;
  logic        hash_active;
  logic        hash_done_q;

  logic [31:0] squeeze_word;
  logic        core_busy;
  logic        core_done;

  assign hash_start  = sha3_instr_i && (sha3_op_i == SHA3_HASH) && (hash_q == HASH_IDLE);
  assign hash_active = (hash_q != HASH_IDLE) && (hash_q != HASH_DONE);

  // Legacy commands are only allowed when the single-instruction HASH FSM is idle.
  assign init_cmd    = sha3_instr_i && (sha3_op_i == SHA3_INIT)    && (hash_q == HASH_IDLE);
  assign absorb_cmd  = sha3_instr_i && (sha3_op_i == SHA3_ABSORB)  && (hash_q == HASH_IDLE);
  assign pad_cmd     = sha3_instr_i && (sha3_op_i == SHA3_PAD)     && (hash_q == HASH_IDLE);
  assign permute_cmd = sha3_instr_i && (sha3_op_i == SHA3_PERMUTE) && (hash_q == HASH_IDLE);

  logic core_init;
  logic core_absorb;
  logic core_pad;
  logic core_permute;

  assign core_init    = init_cmd    || (hash_q == HASH_INIT);
  assign core_absorb  = absorb_cmd  || (hash_q == HASH_ABSORB);
  assign core_pad     = pad_cmd     || (hash_q == HASH_PAD);
  assign core_permute = permute_cmd || (hash_q == HASH_PERMUTE);

  logic [31:0] core_absorb_word;
  logic [5:0]  core_absorb_idx;
  logic [7:0]  core_msg_len;
  logic [2:0]  core_squeeze_idx;

  assign core_absorb_word = (hash_active || hash_q == HASH_DONE) ? hash_word_q : rs1_data_i;
  assign core_absorb_idx  = (hash_active || hash_q == HASH_DONE) ? 6'd0        : rs2_data_i[5:0];
  assign core_msg_len     = (hash_active || hash_q == HASH_DONE) ? hash_len_q  : rs1_data_i[7:0];
  assign core_squeeze_idx = rs1_data_i[2:0];

  sha3_core u_sha3_core (
    .clk_i              (clk_i),
    .rst_ni             (rst_ni),
    .init_i             (core_init),
    .absorb_i           (core_absorb),
    .pad_i              (core_pad),
    .permute_i          (core_permute),
    .absorb_word_i      (core_absorb_word),
    .absorb_word_idx_i  (core_absorb_idx),
    .msg_len_bytes_i    (core_msg_len),
    .squeeze_word_idx_i (core_squeeze_idx),
    .squeeze_word_o     (squeeze_word),
    .busy_o             (core_busy),
    .done_o             (core_done)
  );

  always_comb begin
    hash_d = hash_q;
    unique case (hash_q)
      HASH_IDLE: begin
        if (hash_start) begin
          hash_d = HASH_INIT;
        end
      end

      HASH_INIT: begin
        hash_d = HASH_ABSORB;
      end

      HASH_ABSORB: begin
        hash_d = HASH_PAD;
      end

      HASH_PAD: begin
        hash_d = HASH_PERMUTE;
      end

      HASH_PERMUTE: begin
        hash_d = HASH_WAIT;
      end

      HASH_WAIT: begin
        if (core_done) begin
          hash_d = HASH_DONE;
        end
      end

      HASH_DONE: begin
        // Keep done asserted while the stalled SHA3_HASH instruction is still in ID/EX.
        // When the instruction retires, sha3_instr_i drops and we return to IDLE.
        if (!sha3_instr_i || (sha3_op_i != SHA3_HASH)) begin
          hash_d = HASH_IDLE;
        end
      end

      default: begin
        hash_d = HASH_IDLE;
      end
    endcase
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      hash_q      <= HASH_IDLE;
      hash_word_q <= 32'h0000_0000;
      hash_len_q  <= 8'h00;
      hash_done_q <= 1'b0;
    end else begin
      hash_q <= hash_d;

      if (hash_start) begin
        hash_word_q <= rs1_data_i;
        hash_len_q  <= rs2_data_i[7:0];
        hash_done_q <= 1'b0;
      end else if (hash_q == HASH_DONE) begin
        hash_done_q <= 1'b1;
      end else if (hash_q == HASH_IDLE && (!sha3_instr_i || sha3_op_i != SHA3_HASH)) begin
        hash_done_q <= 1'b0;
      end else if (init_cmd || permute_cmd) begin
        hash_done_q <= 1'b0;
      end else if (core_done) begin
        hash_done_q <= 1'b1;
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
          sha3_result_o = 32'h0000_0256;
        end

        SHA3_ABSORB: begin
          sha3_result_o = rs1_data_i;
        end

        SHA3_PAD: begin
          sha3_result_o = {24'b0, rs1_data_i[7:0]};
        end

        SHA3_PERMUTE: begin
          sha3_result_o = {30'b0, hash_done_q, core_busy};
        end

        SHA3_SQUEEZE: begin
          sha3_result_o = squeeze_word;
        end

        SHA3_STATUS: begin
          sha3_result_o = {30'b0, hash_done_q, sha3_busy_o};
        end

        SHA3_HASH: begin
          // Return digest word 0 when the stalled instruction completes.
          // Remaining words can be read through SHA3_SQUEEZE with rs1=0..7.
          sha3_result_o = squeeze_word;
        end

        default: begin
          sha3_result_o = 32'hDEAD_BEEF;
        end
      endcase
    end
  end

  // Busy is asserted immediately on the start cycle so Ibex stalls before the SHA3_HASH
  // instruction can retire. Done goes high once digest word 0 is valid.
  assign sha3_busy_o = hash_start || hash_active || core_busy;
  assign sha3_done_o = hash_done_q || (hash_q == HASH_DONE);

endmodule
