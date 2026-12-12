module keccak_rho (
  input  logic [1599:0] state_i,
  output logic [1599:0] state_o
);
  import sha3_constants_pkg::*;
  logic [63:0] lane;
  always_comb begin
    state_o = '0;
    for (int y = 0; y < 5; y++) begin
      for (int x = 0; x < 5; x++) begin
        lane = state_i[(64*(x + 5*y)) +: 64];
        state_o[(64*(x + 5*y)) +: 64] = rotl64(lane, rho_offset(x, y));
      end
    end
  end
endmodule
