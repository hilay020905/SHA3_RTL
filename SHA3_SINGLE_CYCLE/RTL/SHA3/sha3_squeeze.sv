module sha3_squeeze (
  input  logic [1599:0] state_i,
  input  logic [2:0]    word_idx_i,
  output logic [31:0]   word_o
);
  logic [7:0] bit_idx;
  always_comb begin
    bit_idx = {word_idx_i, 5'b0};
    word_o  = state_i[bit_idx +: 32];
  end
endmodule
