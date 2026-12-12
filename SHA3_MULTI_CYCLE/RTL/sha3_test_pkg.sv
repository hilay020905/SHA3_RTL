package ibex_pkg;

  typedef enum logic [2:0] {
    SHA3_INIT    = 3'b000,
    SHA3_CONFIG  = 3'b001,
    SHA3_ABSORB  = 3'b010,
    SHA3_PAD     = 3'b011,
    SHA3_PERMUTE = 3'b100,
    SHA3_SQUEEZE = 3'b101,
    SHA3_STATUS  = 3'b110
  } sha3_op_e;

endpackage

