# RISC-V Processors in SystemVerilog (RV32I)

Two RV32I processors built for the Computer Architecture Laboratory at HCMC University of
Technology (HCMUT), from a single-cycle core to a 5-stage pipeline with branch prediction that
runs on an FPGA board.

| | [milestone2](milestone2) | [milestone4](milestone4) |
|---|---|---|
| Design | Single-cycle core | 5-stage pipeline in a small MCU (timer, GPIO, LED, 7-segment, keys) |
| Hazards | none | Full forwarding, load-use stall, flush on misprediction |
| Branch prediction | none | 64-entry BTB and 256-entry G-share |
| Course tests (Cadence Xcelium) | ISA 37/37, all C benchmarks pass | ISA 100/100 and MCU 9/9 in all 5 configurations |
| IPC | 1.0 | 0.965 on the MCU benchmarks, up from 0.367 without forwarding |
| FPGA (DE10-Standard, Cyclone V) | | Runs at 25 MHz; Fmax 37.4 MHz, 2,542 ALMs |

The cores use hand-written arithmetic (Kogge-Stone adder, prefix comparator, barrel shifter) instead
of the `+ - < >> *` operators. On the board, the pipelined MCU runs a signed calculator and an
integer square root.

## Team (milestone 4)

| Member | Main work |
|---|---|
| Ngo Tran Duong Nam | Pipeline datapath and registers, synchronous memories, bus and load/store units, MCU top level, ISA and MCU test runs |
| Mai Tran Thien An | Branch predictor (BTB, bimodal, G-share), IPC and accuracy analysis |
| Nguyen Quang Thien | Hazard, forwarding and branch units, misprediction flush |

Testbenches and test programs belong to the course and are not included.
