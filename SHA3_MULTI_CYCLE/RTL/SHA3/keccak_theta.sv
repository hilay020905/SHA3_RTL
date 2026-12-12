module keccak_theta (
  input  logic [1599:0] state_i,
  output logic [1599:0] state_o
);
  import sha3_constants_pkg::*;
  logic [63:0] a [5][5];
  logic [63:0] c [5];
  logic [63:0] d [5];
  always_comb begin
    for (int y = 0; y < 5; y++) begin
      for (int x = 0; x < 5; x++) begin
        a[x][y] = state_i[(64*(x + 5*y)) +: 64];
      end
    end
    for (int x = 0; x < 5; x++) c[x] = a[x][0] ^ a[x][1] ^ a[x][2] ^ a[x][3] ^ a[x][4];
    for (int x = 0; x < 5; x++) d[x] = c[(x + 4) % 5] ^ rotl64(c[(x + 1) % 5], 1);
    state_o = '0;
    for (int y = 0; y < 5; y++) begin
      for (int x = 0; x < 5; x++) state_o[(64*(x + 5*y)) +: 64] = a[x][y] ^ d[x];
    end
  end
endmodule
