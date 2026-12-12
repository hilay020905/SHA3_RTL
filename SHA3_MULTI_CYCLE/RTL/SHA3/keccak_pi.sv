module keccak_pi (
  input  logic [1599:0] state_i,
  output logic [1599:0] state_o
);
  int unsigned dst_x;
  int unsigned dst_y;
  always_comb begin
    state_o = '0;
    for (int y = 0; y < 5; y++) begin
      for (int x = 0; x < 5; x++) begin
        dst_x = y;
        dst_y = (2*x + 3*y) % 5;
        state_o[(64*(dst_x + 5*dst_y)) +: 64] = state_i[(64*(x + 5*y)) +: 64];
      end
    end
  end
endmodule
