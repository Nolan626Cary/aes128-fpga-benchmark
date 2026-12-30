# AES-128 FPGA Benchmark

Verilog implementation and hardware performance comparison of iterative and fully pipelined AES-128 encryption architectures on a Digilent Nexys A7 FPGA.

## Project Overview

This project evaluates the trade-off between FPGA resource usage and encryption throughput by comparing two AES-128 hardware architectures:

- **Iterative AES:** Reuses a single AES round datapath across multiple clock cycles.
- **Pipelined AES:** Uses registered AES round stages to process independent AES blocks concurrently.

Both designs implement the same AES-128 encryption algorithm and were written in Verilog. The designs were simulated, synthesized, implemented, programmed onto the Nexys A7, and benchmarked through UART communication.

## Hardware and Software

- Digilent Nexys A7 FPGA
- Xilinx Artix-7 XC7A100T
- 100 MHz FPGA clock
- Verilog HDL
- Xilinx Vivado 2024.2
- Python
- `pyserial`
- UART communication

## Repository Structure

```text
design/
├── aes128_iterative.v
├── aes128_pipelined.v
├── aes128_round_unit.v
├── aes_benchmark_iterative_batch_top.v
├── aes_benchmark_iterative_sweep_top.v
├── aes_benchmark_pipelined_batch_top.v
├── aes_benchmark_pipelined_sweep_top.v
├── uart_rx.v
└── uart_tx.v

constraints/
└── Nexys-A7-AES-Benchmark.xdc

testbench/
├── tb_aes128_iterative.v
└── tb_aes128_pipelined.v

py_logger/
├── aes_batch_logger.py
└── aes_batch_sweep_logger.py
