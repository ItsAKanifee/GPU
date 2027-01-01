# Block Notes

## Overview

This document is a place where I right down my progress and ideas as I proceed with the project.

## Notes + Log

- **7/15/26:** Ok, so I tested the current lane design with 8 instances in parallel and it can run basic vector operations, I will see test loading in vector multiplication and see if that works

- **7/24/26:** So I have been trying to figure out how to continue on with the block, more specifically, I need to start thinking about memory retrieval and instruction branching. Both require the use of caches (which I do not know much about, only that they store the reuqested peice of memory and following data points). 2 things:
  - Path traversal is actually pretty complicated once we get to branching especially when not all the lanes will follow the branch
  - Memory model is not any better, as memory calls get consolidated by LSR, and I need to figure out how to do that

  - Fortunately, I have an idea. I will approach basic instruction traversal first. I will create an instruction cache that will store 64 bytes worth of instructions (or at least a simple assembly program) inside, and the PC just has to retrieve each one send to the IR

- **8/14/26:** A bit of a late follow up, but I want to move path branching and memory retrieval into their own respective folders b/c these details are fairly complicated and require experimentation specific to those. What I have been able to achieve though is a gpu warp that can instructions into its instruction cache and run a simple program.
  - Short rundown of what is in the modules:
    - Block: A module that can run any desired number of lanes (deafuat: 8)
    - PC: Module that stores what instruction line from the instruction cache is to be read to the IR
    - Instruction Cache: Cache to store the instructions for fast retrieval
    - Device Core: Module that holds and connects the Block, PC, and Instruction Cache

  - Futhermore:
    - There is a module called txt_reader, and what this does is transform symmbols on a txt file to hexadecimal, allowing for experimentation of different programs without having to recode a testbench, meaning vcs only needs to be ran once
      - Slight caveat: This can only interpret hexadecimal code at the moment, so any code that someone would want to run, they'd have to translate into hexadecimal

- **1/1/27:** A little bit late on the update but some things I wanted to note.
  - I made a basic compiler that can interpret simple assembly code and run it through branches.
  - I extended the opcode to 5 bits to support PC-relative branching and active-mask control:
    - Opcodes 16-21 are PC-relative conditional branches. They test a condition and use lane 0's result to control the PC.
    - Opcodes 22-27 are active-mask comparisons. They evaluate the condition per lane and restrict execution to the lanes that match, without changing the PC.
    - `INV` (opcode 28) selects the lanes that did not match the current mask branch, but only within that branch's saved parent mask.
    - `JOIN` (opcode 29) ends the current mask scope and restores its saved parent mask. At the outermost level this reactivates all lanes; inside a nested branch it restores only the enclosing mask.
    - Nested mask scopes use a stack with a default depth of 4. Overflow or underflow sets the sticky `mask_fault` signal, which clears on reset.