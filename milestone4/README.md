# Milestone 4 – 5-stage pipelined RV32I MCU with branch prediction

Pipelined RISC-V processor (RV32I) written in SystemVerilog for the Computer Architecture
Laboratory course at HCMUT. The core has five stages (IF / ID / EX / MEM / WB) and is wrapped
into a small MCU with memory-mapped LEDs, 7-segment displays, switches, keys, a 64-bit timer
and 32-bit GPIO. It runs on a Terasic DE10-Standard (Cyclone V) board at 25 MHz.

## Pipeline configurations

The configuration is chosen at compile time with `+define+M4_CONFIG=n` (default 5).

| Config | Data hazards | Control hazards |
|---|---|---|
| 1 | Stall until the producer writes back (no forwarding) | Predict not-taken, flush 2 instructions in EX |
| 2 | Forwarding (EX/MEM, MEM/WB, WB→ID); stall only on load-use | Predict not-taken |
| 3 | Same as 2 | 64-entry BTB + 256 × 2-bit bimodal counters (PC[9:2]) |
| 4 | Same as 2 | 64-entry BTB + G-share (PC[9:2] XOR GHR[7:0]) |
| 5 | Same as 2 | Same as 4; final configuration used on the FPGA |

Branches and jumps resolve in EX (`bru.sv`). A misprediction (real next PC ≠ predicted PC)
flushes IF/ID and ID/EX, a 2-cycle penalty. `jalr` is not predicted.

## Modules (`00_src/`)

| File | Role |
|---|---|
| `pipeline.sv` | 5-stage core, pipeline registers with valid bits, next-PC priority: flush > stall > predict > PC+4 |
| `decoder.sv` | Instruction decode, `use_rs1/use_rs2`, BRU operation, memory read/write |
| `hazard_unit.sv` | Stall decision (all RAW hazards in config 1, load-use only in configs 2–5) |
| `forward_unit.sv` | Selects the newest value of rs1/rs2 for EX |
| `bru.sv` | Branch unit in EX: taken, target, misprediction |
| `predictor.sv` | BTB (index PC[7:2], tag PC[31:8]) + BHT/PHT, bimodal or G-share |
| `alu.sv`, `adder.sv`, `add_sub.sv`, `comparator.sv`, `shifter.sv`, `brc.sv` | Datapath: Kogge-Stone adder, prefix comparator, barrel shifter (no arithmetic operators) |
| `regfile.sv`, `imm_gen.sv` | Register file and immediate generator |
| `lsu_store.sv`, `lsu_load.sv` | Store alignment/byte mask in MEM, load extension in WB (1-cycle synchronous read) |
| `imem.sv`, `dmem.sv` | Synchronous instruction and data memories |
| `simple_bus.sv` | Address decode and read mux for DMEM and I/O |
| `led.sv`, `hex_display.sv`, `sw_btn.sv`, `timer.sv`, `gpio_ctrl.sv` | Memory-mapped devices |
| `milestone4.sv` | MCU top level (course port list) |

Memory map: LED `0x4000_0000`, HEX `0x4000_1000`, SW `0x4000_2000`, KEY `0x4000_3000`,
TIMER `0x4000_4000`, GPIO `0x4000_5000`.

The testbench (`01_bench`), test programs (`02_test`), `makefile` and `tb_device.sv` belong to
the course and are not included. Copy `tb_device.sv` from the course template into `00_src/`
before simulating or building.

## Results (course testbench, Cadence Xcelium)

All configurations pass ISA_TEST (100/100) and MCU_TEST (9/9).

| Config | MCU_TEST IPC | Mispredictions | Prediction accuracy |
|---|---|---|---|
| 1 | 0.3667 | 352,244 | 10.37% |
| 2 | 0.7523 | 352,136 | 10.35% |
| 3 | 0.9512 | 51,285 | 86.94% |
| 4 | 0.9638 | 36,456 | 90.72% |
| 5 | 0.9652 | 34,832 | 91.13% |

`03_sim/run_all_configs.sh` runs both tests for every configuration with the course makefile.

## FPGA (`04_fpga/`, DE10-Standard, config 5, 25 MHz)

| Item | Value |
|---|---|
| Fmax | 37.41 MHz |
| Setup / hold slack | +13.268 ns / +0.167 ns |
| Unconstrained paths | 0 |
| Logic | 2,542 / 41,910 ALMs (6%), 2,765 registers |
| Memory bits | 396,800 (IMEM 8192 × 32, DMEM 4096 × 32, BTB) |

Board wrappers (`de10/`, `de2/`) add reset filtering (SW9), 2-FF synchronizers and debounce for
switches and keys, and tri-state buffers for GPIO. `apps/` holds the demo program
(`apps.s`): a signed calculator (+, −, ×, ÷ with remainder) and an integer square root,
plus a Python instruction-set simulator and testbenches. See `04_fpga/HUONG_DAN_NAP_KIT.md`
and `04_fpga/apps/HUONG_DAN_APPS.md` (Vietnamese) for build and usage steps.
