module keccak_f1600 (
  input  logic          clk_i,
  input  logic          rst_ni,
  input  logic          start_i,
  input  logic [1599:0] state_i,
  output logic [1599:0] state_o,
  output logic          busy_o,
  output logic          done_o
);
  logic [1599:0] state_q;
  logic [1599:0] round_state;
  logic [4:0]    round_q;
  logic          busy_q;
  logic          done_q;
  keccak_round u_round (.state_i(state_q), .round_i(round_q), .state_o(round_state));
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      state_q <= '0; round_q <= 5'd0; busy_q <= 1'b0; done_q <= 1'b0;
    end else begin
      done_q <= 1'b0;
      if (start_i && !busy_q) begin
        state_q <= state_i; round_q <= 5'd0; busy_q <= 1'b1;
      end else if (busy_q) begin
        state_q <= round_state;
        if (round_q == 5'd23) begin
          busy_q <= 1'b0; done_q <= 1'b1; round_q <= 5'd0;
        end else begin
          round_q <= round_q + 5'd1;
        end
      end
    end
  end
  assign state_o = state_q;
  assign busy_o  = busy_q;
  assign done_o  = done_q;
endmodule
