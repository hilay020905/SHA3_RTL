module sha3_ise_wrapper import ibex_pkg::*; (
  input  logic        clk_i,
  input  logic        rst_ni,
  input  logic        sha3_instr_i,
  input  sha3_op_e    sha3_op_i,
  input  logic [31:0] rs1_data_i,
  input  logic [31:0] rs2_data_i,
  output logic [31:0] sha3_result_o,
  output logic        sha3_busy_o,
  output logic        sha3_done_o
);
  logic init_cmd, absorb_cmd, pad_cmd, permute_cmd;
  logic [31:0] squeeze_word;
  logic core_busy, core_done;
  logic done_q;
  assign init_cmd    = sha3_instr_i && (sha3_op_i == SHA3_INIT);
  assign absorb_cmd  = sha3_instr_i && (sha3_op_i == SHA3_ABSORB);
  assign pad_cmd     = sha3_instr_i && (sha3_op_i == SHA3_PAD);
  assign permute_cmd = sha3_instr_i && (sha3_op_i == SHA3_PERMUTE);
  sha3_core u_sha3_core (
    .clk_i(clk_i), .rst_ni(rst_ni), .init_i(init_cmd), .absorb_i(absorb_cmd),
    .pad_i(pad_cmd), .permute_i(permute_cmd), .absorb_word_i(rs1_data_i),
    .absorb_word_idx_i(rs2_data_i[5:0]), .msg_len_bytes_i(rs1_data_i[7:0]),
    .squeeze_word_idx_i(rs1_data_i[2:0]), .squeeze_word_o(squeeze_word),
    .busy_o(core_busy), .done_o(core_done)
  );
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) done_q <= 1'b0;
    else begin
      if (init_cmd || permute_cmd) done_q <= 1'b0;
      else if (core_done) done_q <= 1'b1;
    end
  end
  always_comb begin
    sha3_result_o = 32'h0000_0000;
    if (sha3_instr_i) begin
      unique case (sha3_op_i)
        SHA3_INIT:    sha3_result_o = 32'h1111_0000;
        SHA3_CONFIG:  sha3_result_o = 32'h0000_0256;
        SHA3_ABSORB:  sha3_result_o = rs1_data_i;
        SHA3_PAD:     sha3_result_o = {24'b0, rs1_data_i[7:0]};
        SHA3_PERMUTE: sha3_result_o = {30'b0, done_q, core_busy};
        SHA3_SQUEEZE: sha3_result_o = squeeze_word;
        SHA3_STATUS:  sha3_result_o = {30'b0, done_q, core_busy};
        default:      sha3_result_o = 32'hDEAD_BEEF;
      endcase
    end
  end
  assign sha3_busy_o = core_busy;
  assign sha3_done_o = done_q;
endmodule
