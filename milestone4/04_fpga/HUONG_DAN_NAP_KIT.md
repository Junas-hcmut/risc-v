# Milestone 4 – Programming guide / Hướng dẫn nạp kit (DE10-Standard & DE2)

## 0. Folder layout / Cấu trúc thư mục

```
m4/
├── 00_src/            RTL (pipeline + bus + devices); chép thêm tb_device.sv từ template của môn học
└── 04_fpga/
    ├── de10/          DE10-Standard (Cyclone V 5CSXFC6D6F31C6)
    │   ├── de10_top.sv  de10_top.sdc  pins.tcl  create_project.tcl
    │   ├── smoke.s  app_4b.hex          (chương trình test board)
    │   └── tb_de10_top.sv  run_sim.sh   (mô phỏng wrapper, tùy chọn)
    └── de2/           DE2 (Cyclone II EP2C35F672C6)
        ├── de2_top.sv  de2_top.sdc  pins.tcl  create_project.tcl
        ├── smoke.s  app_4b.hex
        └── tb_de2_top.sv  run_sim.sh
```

- Giữ nguyên cấu trúc: script tìm RTL ở `../../00_src`.
- Đặt thư mục ở đường dẫn **không có dấu cách, không dấu tiếng Việt** (ví dụ `D:\M4\`).

| | DE10-Standard | DE2 |
|---|---|---|
| Phần mềm | Quartus Prime **Lite 18.1+** (có device Cyclone V) | Quartus II **13.0sp1 Web Edition** (bản cuối hỗ trợ Cyclone II) |
| Reset | **SW9**: xuống = reset, lên = chạy | **SW17**: xuống = reset, lên = chạy |
| Clock MCU mặc định | `CLK_SEL = 1` → 25 MHz | `CLK_SEL = 2` → 12.5 MHz |
| IMEM / DMEM | 32 KiB / 16 KiB (block RAM M10K) | 16 KiB / 16 KiB (block RAM M4K) |
| I/O dùng được | SW[8:0], KEY[3:0], LEDR[9:0], HEX0–5, GPIO[31:0] | SW[16:0], KEY[3:0], LEDR[17:0], LEDG[7:0], LEDG8 (= LEDB), HEX0–7, GPIO_0[31:0] |

---

## 1. Create the project / Tạo project

1. Mở Quartus.
2. **View → Utility Windows → Tcl Console**, gõ (thay đường dẫn của cậu, dùng dấu `/`):
   ```tcl
   cd D:/M4/04_fpga/de10        # hoặc .../04_fpga/de2
   source create_project.tcl
   ```
3. **File → Open Project** → chọn `de10_m4.qpf` (hoặc `de2_m4.qpf`) trong cùng thư mục.

Tùy chọn trước khi compile:
- **Cấu hình pipeline**: sửa dòng `VERILOG_MACRO "M4_CONFIG=5"` trong `create_project.tcl` (1..5) rồi chạy lại bước 2,
  hoặc **Assignments → Settings → Compiler Settings → Verilog HDL Input → Macros**.
- **Clock**: sửa `parameter int CLK_SEL` trong `de10_top.sv` / `de2_top.sv` (0 = 50 MHz, 1 = 25 MHz, 2 = 12.5 MHz).

## 2. Compile / Biên dịch

**Processing → Start Compilation** (Ctrl+L). Xong sẽ có `output_files/de10_m4.sof` (hoặc `de2_m4.sof`).

## 3. Check timing and resources / Kiểm tra (ghi vào Table 4 của báo cáo)

- **Timing Analyzer → Slow ... 85C Model**: *Setup* và *Hold* slack của clock MCU
  (`clk_d2` khi CLK_SEL = 1, `clk_d4` khi CLK_SEL = 2, `CLOCK_50` khi CLK_SEL = 0) phải **dương**.
  - Âm → tăng `CLK_SEL` (chậm lại), compile lại.
  - Dương nhiều → thử giảm `CLK_SEL` (nhanh hơn).
  - Fmax xem ở mục **Fmax Summary**. **IPS = IPC × f_MCU**.
- **Fitter → Resource Usage Summary**: ALMs (DE10) hoặc Logic Elements (DE2), registers, memory bits / M10K (M4K) blocks.
- Cột "IMEM/DMEM built as" trong báo cáo: **RTL inferred block RAM** (Quartus tự suy ra từ code).

## 4. Program the board / Nạp

### DE10-Standard
1. Cắm nguồn 12 V, bật công tắc nguồn.
2. Cắm cáp mini-USB vào cổng **USB-Blaster II** của board.
3. **Tools → Programmer** → **Hardware Setup** → chọn **DE-SoC [USB-1]**.
4. Nhấn **Auto Detect** → nếu hỏi, chọn **5CSXFC6D6**. Chuỗi JTAG hiện 2 chip: `SOCVHPS` và `5CSXFC6D6F31`.
5. Click phải vào dòng **5CSXFC6D6F31** → **Change File** → `output_files/de10_m4.sof`.
6. Tick **Program/Configure** ở dòng đó → **Start** → chờ 100 %.

### DE2
1. Cắm nguồn 9 V, nhấn nút nguồn đỏ.
2. Cắm cáp USB vào cổng **USB Blaster** của board.
3. Gạt công tắc **RUN/PROG (SW19)** sang **RUN**.
4. **Tools → Programmer** → **Hardware Setup** → chọn **USB-Blaster [USB-0]**, **Mode: JTAG**.
5. **Add File** → `output_files/de2_m4.sof` → tick **Program/Configure** → **Start**.

> Nạp qua JTAG chỉ giữ tới khi tắt nguồn. Tắt máy là phải nạp lại.

## 5. Board check with smoke.s / Kiểm tra board

Gạt **SW9 lên (DE10)** hoặc **SW17 lên (DE2)** để MCU chạy.

| Thao tác | Kết quả đúng | Kiểm tra cái gì |
|---|---|---|
| Gạt các switch | LEDR sáng theo switch | SW → LED |
| Gạt SW0–SW6 | HEX0 sáng đoạn a…g tương ứng | HEX, cực tính active-low |
| Nhấn KEY0–KEY3 | HEX1 sáng đoạn a…d (DE2: LEDG0–3 cũng sáng) | KEY, debounce |
| — | HEX2 nhảy liên tục | Timer |
| — | HEX3 hiện **8** (DE2: HEX7 cũng là 8) | đủ 7 đoạn |
| SW3..0 = 0011 | HEX4 hiện **3** (DE2: HEX6 hiện chữ số của SW7..4) | đọc/ghi DMEM |
| — | HEX5 đổi liên tục | CPU đang chạy |
| DE2: gạt SW0 | LEDG8 sáng theo | thanh ghi LEDB |
| Gạt SW9 (DE10) / SW17 (DE2) xuống | LED, HEX tắt hết | reset |

## 6. Load your own application / Nạp chương trình ứng dụng của nhóm

1. Viết chương trình assembly RV32I (RARS / Venus).
   - **Không dùng `.data`**: DMEM không được nạp sẵn. Tạo bảng hằng bằng `li` + `sw` lúc khởi động.
   - Địa chỉ thiết bị dùng `li` (ví dụ `li t0, 0x40000000`). DMEM: `0x8400_0000`, stack đặt `sp = 0x84004000`.
   - Kích thước code ≤ 32 KiB (DE10) / 16 KiB (DE2).
2. Xuất file hex 4B (mỗi dòng 1 word). Với **RARS**:
   **Settings → Memory Configuration → "Compact, Text at Address 0"** → Assemble →
   **File → Dump Memory** → Segment `.text`, Format **Hexadecimal Text** → lưu tên `app_4b.hex`.
   (Branch/jal là PC-relative nên chạy đúng ở 0x8000_0000.)
3. Chép đè `app_4b.hex` vào `04_fpga/de10/` (hoặc `de2/`) → **compile lại** → nạp lại (bước 2–4).

## 7. Troubleshooting / Sự cố thường gặp

| Hiện tượng | Nguyên nhân thường gặp |
|---|---|
| Hardware Setup trống | Chưa cài driver USB-Blaster: Device Manager → Update driver → `<quartus>/drivers` |
| DE2: lỗi khi Start | Chưa gạt SW19 sang RUN, hoặc chọn sai Mode (phải là JTAG) |
| DE10: Auto Detect báo lỗi chain | Bật nguồn board trước rồi mới mở Programmer; thử rút/cắm lại cáp |
| Không thấy device Cyclone V / II | Thiếu gói device khi cài Quartus |
| Nạp xong nhưng đứng yên | Chưa gạt SW9 / SW17 lên; hoặc `app_4b.hex` sai định dạng |
| Error `Can't find module tb_device` | `00_src/tb_device.sv` bị thiếu (chép từ template của môn học) |
| Lỗi cú pháp SystemVerilog trên Quartus II 13 (DE2) | Gửi dòng `Error` đầu tiên để sửa |
| Slack âm | Tăng `CLK_SEL` |

## 8. Optional: simulate the wrapper / Mô phỏng wrapper (tùy chọn, Xcelium)

```bash
cd 04_fpga/de10 && bash run_sim.sh     # DE10: 49 điểm kiểm tra
cd 04_fpga/de2  && bash run_sim.sh     # DE2 : 77 điểm kiểm tra
```
Mô phỏng chạy đúng chương trình `app_4b.hex` và đúng cấu hình bộ nhớ như trên FPGA.
