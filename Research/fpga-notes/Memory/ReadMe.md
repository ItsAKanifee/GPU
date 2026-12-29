# Memory Layout

## Purpose

Upon realizing challenges with memory retrieval in a SIMD system, I decided to experiment with making a memory model. This directory acts as a space to experiment with memory retrival in a GPU, and test ideas such as a *memory coelescer*

## Challenges

- SIMD archtiecture can call for multiple memory calls at once
- Sometimes, the lanes may call the same points in memory, other times, calls may be distinct
- Memory calls inherintly slowdown GPU process

## Ideas

- Memory Coellecer: Gathers all memory calls within a warp and consolidates the same calls to the same cache line

## Current RTL experiment

`simple_cache.sv` models a single warp with four lanes and a small direct-mapped,
read-only cache. The cache groups active lanes by cache line, services one
unique line at a time, and returns each requested word to its lane. A miss
fetches the entire line from the synchronous backing `Memory`. Pulse `start`
while idle to submit a request; `done` pulses when all requested lane data is
ready. The transaction, hit, and miss counters describe that request.

The backing memory has 512 nine-bit words by default. Reads and writes are
mutually exclusive; if both controls are asserted, a read takes priority.
`tb/simple_cache_tb.sv` exercises coalescing, cache hits, conflicts, and the
highest memory address with Verilator:

```sh
verilator --binary --timing --top-module simple_cache_tb \
  simple_cache.sv tb/simple_cache_tb.sv
./obj_dir/Vsimple_cache_tb
```
