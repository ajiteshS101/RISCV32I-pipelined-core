`ifndef RISCV_DEFINES_VH
`define RISCV_DEFINES_VH

// Opcodes (RV32I Base + SYSTEM for CSR)
`define OP_LOAD    7'b0000011
`define OP_I_ALU   7'b0010011
`define OP_AUIPC   7'b0010111
`define OP_STORE   7'b0100011
`define OP_R_TYPE  7'b0110011
`define OP_LUI     7'b0110111
`define OP_BRANCH  7'b1100011
`define OP_JALR    7'b1100111
`define OP_JAL     7'b1101111
`define OP_SYSTEM  7'b1110011

// Immediate Formats (3-bit)
`define IMM_I      3'b000
`define IMM_S      3'b001
`define IMM_B      3'b010
`define IMM_J      3'b011
`define IMM_U      3'b100

// ALU Control Codes (4-bit)
`define ALU_ADD    4'b0000
`define ALU_SUB    4'b0001
`define ALU_AND    4'b0010
`define ALU_OR     4'b0011
`define ALU_SLT    4'b0100
`define ALU_XOR    4'b0101
`define ALU_SLL    4'b0110
`define ALU_SRL    4'b0111
`define ALU_SRA    4'b1000
`define ALU_SLTU   4'b1001
`define ALU_PASS_B 4'b1010

// Writeback Result Select (2-bit)
`define RES_ALU    2'b00
`define RES_MEM    2'b01
`define RES_PC4    2'b10

// CSR Addresses (Zicntr standard + custom machine read-only counters)
`define CSR_MCYCLE   12'hB00
`define CSR_MINSTRET 12'hB02
`define CSR_CYCLE    12'hC00
`define CSR_INSTRET  12'hC02
`define CSR_MSTALL   12'hFC0
`define CSR_MBRMISP  12'hFC1

// Canonical NOP (addi x0, x0, 0)
`define INSTR_NOP  32'h0000_0013

`endif