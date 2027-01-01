# Block Experiments

## Purpose

The idea of this folder is to make a device that can run multiple lanes in parallel that all share the same instruction but perform operations individually

## Goals

- [x] Create and test a design that runs multiple (8) lanes at once that all share the same instruction
- [x] Integrate an active mask that can turn lanes on and off
- [x] Integrate PC and branch traversal within the block

### Branch Instructions

The opcode is 5 bits wide; existing ALU opcodes `0` through `15` are unchanged.
For 32-bit instructions it occupies bits `[31:27]`, shifting the remaining
fields down one bit and leaving a 13-bit immediate in `[12:0]`.
Opcodes `16` through `21` are `BR_EQ`, `BR_NE`, `BR_LT`, `BR_LE`, `BR_GT`, and
`BR_GE`. They compare the selected A/B operands with the ALU's existing
comparison semantics and use lane 0's result to control the shared PC. Branches
do not write a destination register. The 13-bit immediate is zero-extended for
ALU operands and interpreted as a signed PC-relative instruction offset for
branches, relative to the next sequential instruction. The registered
instruction fetch leaves one sequential instruction as a branch delay slot.

### Active Mask

Opcodes `22` through `27` (`MASK_EQ`, `MASK_NE`, `MASK_LT`, `MASK_LE`,
`MASK_GT`, `MASK_GE`) evaluate their comparison per lane and restrict execution
to matching lanes without changing the PC. `INV` (`28`) selects the other lanes
from the current branch's parent mask, and `JOIN` (`29`) restores that parent
mask. Nested masks use a stack with default depth 4, configurable through
`MASK_STACK_DEPTH`; overflow or underflow sets the sticky `mask_fault` output,
which clears on reset. Inactive lanes
produce zero results and do not write registers. A top-level `JOIN` restores
all lanes.

## How To Use 

### Simple Block Run:
- Code:
 - `verilator --binary alu.sv library.sv register.sv int_lane.sv block.sv tb/block_basic_tb --top block_tb`
- Purpose
 - Runs some random adds and shows each lane performing the operation on a different data value

### Active Mask Demo:
- Run from this folder:
  ```sh
  verilator --binary --timing --top-module active_mask_demo_tb --Mdir /tmp/block-active-mask-demo-obj modules/alu.sv modules/library.sv modules/register.sv modules/int_lane.sv modules/block.sv modules/tb/active_mask_demo_tb.sv
  /tmp/block-active-mask-demo-obj/Vactive_mask_demo_tb | tee output/active_mask_demo.txt
  ```
- The sample output is saved in [`output/active_mask_demo.txt`](./output/active_mask_demo.txt).
- Purpose:
  - Runs `*2`, `+3`, then applies `*5` to lanes with values below 10 and `+13` to the remaining lanes
