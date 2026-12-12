module keccak_chi (
  input  logic [1599:0] state_i,
  output logic [1599:0] state_o
);
  logic [63:0] a [5][5];
  always_comb begin
    for (int y = 0; y < 5; y++) begin
      for (int x = 0; x < 5; x++) a[x][y] = state_i[(64*(x + 5*y)) +: 64];
    end
    state_o = '0;
    for (int y = 0; y < 5; y++) begin
      for (int x = 0; x < 5; x++) begin
        state_o[(64*(x + 5*y)) +: 64] = a[x][y] ^ ((~a[(x + 1) % 5][y]) & a[(x + 2) % 5][y]);
      end
    end
  end
endmodule
