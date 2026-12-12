package sha3_constants_pkg;

  localparam int SHA3_STATE_W     = 1600;
  localparam int SHA3_LANE_W      = 64;
  localparam int SHA3_NUM_LANES   = 25;

  localparam int SHA3_256_RATE_BITS  = 1088;
  localparam int SHA3_256_RATE_BYTES = 136;
  localparam int SHA3_256_RATE_WORDS = 34;
  localparam int SHA3_256_DIG_WORDS  = 8;

  function automatic logic [63:0] rotl64(input logic [63:0] x, input int unsigned n);
    if (n == 0) rotl64 = x;
    else        rotl64 = (x << n) | (x >> (64 - n));
  endfunction

  function automatic logic [63:0] keccak_rc(input logic [4:0] round);
    unique case (round)
      5'd0:  keccak_rc = 64'h0000_0000_0000_0001;
      5'd1:  keccak_rc = 64'h0000_0000_0000_8082;
      5'd2:  keccak_rc = 64'h8000_0000_0000_808A;
      5'd3:  keccak_rc = 64'h8000_0000_8000_8000;
      5'd4:  keccak_rc = 64'h0000_0000_0000_808B;
      5'd5:  keccak_rc = 64'h0000_0000_8000_0001;
      5'd6:  keccak_rc = 64'h8000_0000_8000_8081;
      5'd7:  keccak_rc = 64'h8000_0000_0000_8009;
      5'd8:  keccak_rc = 64'h0000_0000_0000_008A;
      5'd9:  keccak_rc = 64'h0000_0000_0000_0088;
      5'd10: keccak_rc = 64'h0000_0000_8000_8009;
      5'd11: keccak_rc = 64'h0000_0000_8000_000A;
      5'd12: keccak_rc = 64'h0000_0000_8000_808B;
      5'd13: keccak_rc = 64'h8000_0000_0000_008B;
      5'd14: keccak_rc = 64'h8000_0000_0000_8089;
      5'd15: keccak_rc = 64'h8000_0000_0000_8003;
      5'd16: keccak_rc = 64'h8000_0000_0000_8002;
      5'd17: keccak_rc = 64'h8000_0000_0000_0080;
      5'd18: keccak_rc = 64'h0000_0000_0000_800A;
      5'd19: keccak_rc = 64'h8000_0000_8000_000A;
      5'd20: keccak_rc = 64'h8000_0000_8000_8081;
      5'd21: keccak_rc = 64'h8000_0000_0000_8080;
      5'd22: keccak_rc = 64'h0000_0000_8000_0001;
      5'd23: keccak_rc = 64'h8000_0000_8000_8008;
      default: keccak_rc = 64'h0;
    endcase
  endfunction

  function automatic int unsigned rho_offset(input int unsigned x, input int unsigned y);
    unique case ({x[2:0], y[2:0]})
      {3'd0,3'd0}: rho_offset = 0;  {3'd0,3'd1}: rho_offset = 36;
      {3'd0,3'd2}: rho_offset = 3;  {3'd0,3'd3}: rho_offset = 41;
      {3'd0,3'd4}: rho_offset = 18; {3'd1,3'd0}: rho_offset = 1;
      {3'd1,3'd1}: rho_offset = 44; {3'd1,3'd2}: rho_offset = 10;
      {3'd1,3'd3}: rho_offset = 45; {3'd1,3'd4}: rho_offset = 2;
      {3'd2,3'd0}: rho_offset = 62; {3'd2,3'd1}: rho_offset = 6;
      {3'd2,3'd2}: rho_offset = 43; {3'd2,3'd3}: rho_offset = 15;
      {3'd2,3'd4}: rho_offset = 61; {3'd3,3'd0}: rho_offset = 28;
      {3'd3,3'd1}: rho_offset = 55; {3'd3,3'd2}: rho_offset = 25;
      {3'd3,3'd3}: rho_offset = 21; {3'd3,3'd4}: rho_offset = 56;
      {3'd4,3'd0}: rho_offset = 27; {3'd4,3'd1}: rho_offset = 20;
      {3'd4,3'd2}: rho_offset = 39; {3'd4,3'd3}: rho_offset = 8;
      {3'd4,3'd4}: rho_offset = 14;
      default: rho_offset = 0;
    endcase
  endfunction

endpackage
