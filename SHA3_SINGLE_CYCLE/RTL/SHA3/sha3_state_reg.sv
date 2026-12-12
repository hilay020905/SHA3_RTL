module sha3_state_reg (
  input  logic          clk_i,
  input  logic          rst_ni,
  input  logic          state_we_i,
  input  logic [1599:0] state_d_i,
  output logic [1599:0] state_q_o
);
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) state_q_o <= '0;
    else if (state_we_i) state_q_o <= state_d_i;
  end
endmodule
