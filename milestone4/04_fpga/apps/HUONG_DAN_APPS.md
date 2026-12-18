# M4 FPGA applications / Ứng dụng nạp kit M4

**Chosen apps / Bài đã chọn** (Milestone 3, Table 17, max 5 points):

| App | Level | Points | What it does |
|---|---|---|---|
| Full calculator | Hard | 3 | Signed + − × ÷ (quotient and remainder) on 9-bit signed numbers −256…255 |
| Square root | Medium | 2 | Integer square root of N = SW[8:0] (0…511) |
| **Total** | | **5** | Both apps are in **one program** (`app_4b.hex`). KEY3 switches between them. |

All behaviour is in software (RV32I has no MUL/DIV, so multiply, divide, square root and binary→decimal are written in assembly). The wrapper only holds clock, reset, debounce and GPIO buffers.
*Toàn bộ chức năng nằm trong phần mềm: nhân, chia, căn, đổi nhị phân→thập phân đều viết bằng assembly.*

## 1. Files

| File | Purpose |
|---|---|
| `apps.s` | Source (RV32I assembly, standard syntax: assembles in RARS or LLVM) |
| `app_4b.hex` | Ready-to-load program (326 words, one 32-bit word per line) |
| `build.sh` | Rebuild hex from `apps.s` with LLVM (`llvm-mc` + `ld.lld`) |
| `tb_apps.sv` | Board-level testbench (DE10 default, DE2 with `+define+DE2`) |
| `iss.py` | Python RV32I simulator that unit-tests every routine against Python |

## 2. Load to the board / Nạp lên kit

1. Copy `app_4b.hex` into the Quartus project folder (`04_fpga/de10/` or `04_fpga/de2/`) and **replace** the smoke-test `app_4b.hex`.
   *Chép đè `app_4b.hex` vào thư mục project Quartus (thay file của chương trình smoke).*
2. Quartus: **Processing → Start Compilation** (full compile; the IMEM content is built into the .sof).
3. **Tools → Programmer** → select the `.sof` → **Start** (same as before).
4. DE10: SW9 = 1 to run (SW9 = 0 is reset). DE2: SW17 = 1.

To go back to the smoke test, copy the old hex back and recompile.

## 3. Controls / Cách dùng

| Input | Function |
|---|---|
| SW[8:0] | Data (9-bit). LEDR[8:0] show its binary value |
| KEY0 | Confirm / next step |
| KEY1 | Division result: quotient ↔ remainder |
| KEY2 | Clear calculator (back to step A) |
| KEY3 | Change app (LEDR9 on = Square root) |

### Calculator steps (HEX5 = step letter)

| Step | HEX display | Action |
|---|---|---|
| A | `A  -12` (live signed value of SW[8:0]) | KEY0 keeps A |
| op | `Add` / `Sub` / `PrOd` / `quot` from SW[1:0] = 00/01/10/11 | KEY0 keeps the operation |
| b | `b   7` | KEY0 keeps B and computes |
| result | + − ×: `-65280` (6 digits). ÷: `q  -36`, press KEY1 → `r   -3`. B = 0 → `Err` | KEY0 starts a new calculation |

Signed input is **two's complement**: SW8 is the sign bit. Examples: 0 0000 0101 = 5, 1 1111 1111 = −1, 1 0000 0000 = −256. The display always shows the decimal value, so you can set the switches until the number is right.
*Số có dấu dạng bù 2: SW8 là bit dấu. HEX luôn hiện giá trị thập phân nên cứ gạt đến khi đúng số.*

Division follows RISC-V DIV/REM: the quotient is truncated toward zero, and the remainder has the sign of A (−255 ÷ 7 → q = −36, r = −3).

### Square root
HEX shows `N=root`, for example `511=22` and `400=20`. It updates immediately when SW changes.

## 4. Demo script for the Q&A (≈ 2 min)

1. SW9 0→1 (reset): `A    0` appears → *MCU starts correctly after reset*.
2. 123 + 45: SW = 001111011, KEY0 → SW[1:0] = 00 (`Add`), KEY0 → SW = 000101101, KEY0 → `   168`.
3. KEY0, then −256 × 255: SW = 100000000, KEY0 → `PrOd` (SW = 10), KEY0 → SW = 011111111, KEY0 → `-65280`.
4. KEY0, then −255 ÷ 7: SW = 100000001, KEY0 → `quot` (SW = 11), KEY0 → SW = 000000111, KEY0 → `q  -36`, KEY1 → `r   -3`.
5. Divide by 0 → `Err`.
6. KEY3 → square root: SW = 111111111 → `511=22`; SW = 110010000 (400) → `400=20`.
7. Clock: show `CLK_SEL` in the wrapper (25 MHz on DE10, 12.5 MHz on DE2) and the Fmax from the timing report.

## 5. Verification done / Đã kiểm tra

- **Routines (Python ISS):** isqrt 0…70000 plus 5000 random 32-bit values; udivmod/sdivmod/mul32 20000 random cases; calculator 25296 operations (all edge pairs ±256, ±255, ±128, 0, ±1 plus random); display of every value −65280…65536. **0 errors.**
- **RTL (Verilator, real wrapper + pipeline):** 37/37 PASS on DE10 and 37/37 PASS on DE2 (pipeline config 5), and also 37/37 with configs 1 and 3.
- Worst main-loop pass ≈ 1500 instructions ≈ 70 µs at 25 MHz, so the display reacts instantly.

## 6. Rebuild after editing apps.s

- **LLVM:** `bash build.sh`
- **RARS:** Assemble, then **File → Dump Memory**, segment `.text`, format **Hexadecimal Text**. Save as `app_4b.hex`. The code uses only PC-relative jumps, so the RARS text address 0x0040_0000 does not matter.

**Simulate:**

```
verilator --binary --timing -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD +define+IMEM_4B \
  --top-module tb_apps ../00_src/*.sv de10/de10_top.sv tb_apps.sv
```

Then copy `app_4b.hex` into `obj_dir/` and run `obj_dir/Vtb_apps`. On the server use xrun with the same files.
