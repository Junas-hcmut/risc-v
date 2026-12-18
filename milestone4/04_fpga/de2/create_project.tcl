# ============================================================================
# create_project.tcl - tao project Quartus II cho DE2 (Cyclone II EP2C35F672C6)
# Can Quartus II 13.0sp1 Web Edition (ban cuoi cung con ho tro Cyclone II).
# Chay trong thu muc 04_fpga/de2:   quartus_sh -t create_project.tcl
# (hoac Quartus GUI: View > Utility Windows > Tcl Console, cd toi 04_fpga/de2, source create_project.tcl)
# ============================================================================
project_new de2_m4 -overwrite

set_global_assignment -name FAMILY "Cyclone II"
set_global_assignment -name DEVICE EP2C35F672C6
set_global_assignment -name TOP_LEVEL_ENTITY de2_top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files

# RTL: toan bo 00_src (gom ca tb_device.sv vi milestone4 co instance cua no) + wrapper
foreach f [lsort [glob ../../00_src/*.sv]] {
    set_global_assignment -name SYSTEMVERILOG_FILE $f
}
set_global_assignment -name SYSTEMVERILOG_FILE de2_top.sv
set_global_assignment -name SDC_FILE de2_top.sdc

# IMEM doc file 4B (moi dong 1 word) -> mang word, Quartus suy ra block memory (M4K).
# EP2C35 chi co ~60 KiB block memory: IMEM 16 KiB + DMEM 16 KiB.
# M4_CONFIG chon cau hinh pipeline (1..5) dung tren board.
set_global_assignment -name VERILOG_MACRO "IMEM_4B=1"
set_global_assignment -name VERILOG_MACRO "IMEM_ADDR_WIDTH=14"
set_global_assignment -name VERILOG_MACRO "M4_CONFIG=5"

# Cyclone II dung TimeQuest (doc file .sdc)
set_global_assignment -name USE_TIMEQUEST_TIMING_ANALYZER ON

# Chan khong dung: de o trang thai input tha noi (an toan cho board)
set_global_assignment -name RESERVE_ALL_UNUSED_PINS "AS INPUT TRI-STATED"

# Pin assignment: loc tu DE2_pin_assignment.qsf cua TA (chi cac port wrapper dung)
if {[file exists pins.tcl]} {
    source pins.tcl
} else {
    puts "!! Chua co pins.tcl - project tao xong nhung CHUA gan chan."
}

project_close
