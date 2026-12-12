module sha3_absorb (
  input  logic [1599:0] state_i,
  input  logic [31:0]   word_i,
  input  logic [5:0]    word_idx_i,
  output logic [1599:0] state_o
);
  logic [10:0] bit_idx;
  always_comb begin
    state_o = state_i;
    bit_idx = {word_idx_i, 5'b0};
    if (word_idx_i < 6'd34) state_o[bit_idx +: 32] = state_i[bit_idx +: 32] ^ word_i;
  end
endmodule
