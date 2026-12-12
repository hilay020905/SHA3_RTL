module keccak_round (
  input  logic [1599:0] state_i,
  input  logic [4:0]    round_i,
  output logic [1599:0] state_o
);
  logic [1599:0] theta_state, rho_state, pi_state, chi_state;
  keccak_theta u_theta (.state_i(state_i),     .state_o(theta_state));
  keccak_rho   u_rho   (.state_i(theta_state), .state_o(rho_state));
  keccak_pi    u_pi    (.state_i(rho_state),   .state_o(pi_state));
  keccak_chi   u_chi   (.state_i(pi_state),    .state_o(chi_state));
  keccak_iota  u_iota  (.state_i(chi_state),   .round_i(round_i), .state_o(state_o));
endmodule
