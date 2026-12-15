`ifndef RISCV_DEFINES_VH
`define RISCV_DEFINES_VH

// -----------------------------------------------------------------------------
// Opcodes (RV32I  10-Instruction Subset)
// -----------------------------------------------------------------------------
`define OP_R_TYPE    7'b0110011  // add, sub, and, or, slt
`define OP_I_ALU     7'b0010011  // addi
`define OP_LOAD      7'b0000011  // lw
`define OP_STORE     7'b0100011  // sw
`define OP_BRANCH    7'b1100011  // beq
`define OP_JAL       7'b1101111  // jal

// -----------------------------------------------------------------------------
// ALU Control Encodings (4-bit: 3-bit ops + headroom for RV32I)
// -----------------------------------------------------------------------------
`define ALU_ADD      4'b0000
`define ALU_SUB      4'b0001
`define ALU_AND      4'b0010
`define ALU_OR       4'b0011
`define ALU_SLT      4'b0101

// -----------------------------------------------------------------------------
// Immediate Generator Select (3-bit: headroom for U-type )
// -----------------------------------------------------------------------------
`define IMM_I        3'b000      // lw, addi
`define IMM_S        3'b001      // sw
`define IMM_B        3'b010      // beq
`define IMM_J        3'b011      // jal

// -----------------------------------------------------------------------------
// Writeback Result Select (2-bit)
// -----------------------------------------------------------------------------
`define RES_ALU      2'b00
`define RES_MEM      2'b01
`define RES_PC4      2'b10

// -----------------------------------------------------------------------------
// Standard RV32I NOP (addi x0, x0, 0)
// -----------------------------------------------------------------------------
`define INSTR_NOP    32'h0000_0013

`endif // RISCV_DEFINES_VH