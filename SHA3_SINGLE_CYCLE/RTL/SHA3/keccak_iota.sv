module keccak_iota (
  input  logic [1599:0] state_i,
  input  logic [4:0]    round_i,
  output logic [1599:0] state_o
);
  import sha3_constants_pkg::*;
  always_comb begin
    state_o = state_i;
    state_o[0 +: 64] = state_i[0 +: 64] ^ keccak_rc(round_i);
  end
endmodule
