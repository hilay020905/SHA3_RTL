module sha3_padding (
  input  logic [1599:0] state_i,
  input  logic [7:0]    msg_len_bytes_i,
  output logic [1599:0] state_o
);
  logic [10:0] pad_start_bit;
  always_comb begin
    state_o       = state_i;
    pad_start_bit = {msg_len_bytes_i, 3'b000};
    if (msg_len_bytes_i < 8'd136) state_o[pad_start_bit +: 8] = state_o[pad_start_bit +: 8] ^ 8'h06;
    state_o[(135*8) +: 8] = state_o[(135*8) +: 8] ^ 8'h80;
  end
endmodule
