module sha3_core (
  input  logic          clk_i,
  input  logic          rst_ni,
  input  logic          init_i,
  input  logic          absorb_i,
  input  logic          pad_i,
  input  logic          permute_i,
  input  logic [31:0]   absorb_word_i,
  input  logic [5:0]    absorb_word_idx_i,
  input  logic [7:0]    msg_len_bytes_i,
  input  logic [2:0]    squeeze_word_idx_i,
  output logic [31:0]   squeeze_word_o,
  output logic          busy_o,
  output logic          done_o
);
  logic [1599:0] state_q, state_d;
  logic          state_we;
  logic [1599:0] absorb_state, padded_state, permuted_state;
  logic          perm_busy, perm_done, perm_start;
  sha3_state_reg u_state_reg (.clk_i(clk_i), .rst_ni(rst_ni), .state_we_i(state_we), .state_d_i(state_d), .state_q_o(state_q));
  sha3_absorb u_absorb (.state_i(state_q), .word_i(absorb_word_i), .word_idx_i(absorb_word_idx_i), .state_o(absorb_state));
  sha3_padding u_padding (.state_i(state_q), .msg_len_bytes_i(msg_len_bytes_i), .state_o(padded_state));
  sha3_squeeze u_squeeze (.state_i(state_q), .word_idx_i(squeeze_word_idx_i), .word_o(squeeze_word_o));
  keccak_f1600 u_keccak_f1600 (.clk_i(clk_i), .rst_ni(rst_ni), .start_i(perm_start), .state_i(state_q), .state_o(permuted_state), .busy_o(perm_busy), .done_o(perm_done));
  always_comb begin
    state_we = 1'b0; state_d = state_q; perm_start = 1'b0;
    if (perm_done) begin
      state_we = 1'b1; state_d = permuted_state;
    end else if (!perm_busy) begin
      if (init_i) begin state_we = 1'b1; state_d = '0; end
      else if (absorb_i) begin state_we = 1'b1; state_d = absorb_state; end
      else if (pad_i) begin state_we = 1'b1; state_d = padded_state; end
      else if (permute_i) begin perm_start = 1'b1; end
    end
  end
  assign busy_o = perm_busy;
  assign done_o = perm_done;
endmodule
