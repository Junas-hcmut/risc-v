# ============================================================================
# create_project.tcl - tao project Quartus cho DE10-Standard
# Chay trong thu muc 04_fpga/de10:   quartus_sh -t create_project.tcl
# (hoac Quartus GUI: View > Utility Windows > Tcl Console, cd toi 04_fpga/de10, source create_project.tcl)
# ============================================================================
project_new de10_m4 -overwrite

set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSXFC6D6F31C6
set_global_assignment -name TOP_LEVEL_ENTITY de10_top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files

# RTL: toan bo 00_src (gom ca tb_device.sv vi milestone4 co instance cua no) + wrapper
foreach f [lsort [glob ../../00_src/*.sv]] {
    set_global_assignment -name SYSTEMVERILOG_FILE $f
}
set_global_assignment -name SYSTEMVERILOG_FILE de10_top.sv
set_global_assignment -name SDC_FILE de10_top.sdc

# IMEM doc file 4B (moi dong 1 word) -> mang word, Quartus suy ra block memory.
# M4_CONFIG chon cau hinh pipeline (1..5) dung tren board.
set_global_assignment -name VERILOG_MACRO "IMEM_4B=1"
set_global_assignment -name VERILOG_MACRO "M4_CONFIG=5"

# Cyclone V: chan khong dung mac dinh da la input tri-state co weak pull-up (an toan).

# Pin assignment: loc tu DE10_configed_pin_assignment.qsf cua TA (chi cac port wrapper dung)
if {[file exists pins.tcl]} {
    source pins.tcl
} else {
    puts "!! Chua co pins.tcl - project tao xong nhung CHUA gan chan."
}

# Chay trong GUI thi project van mo san; chay bang quartus_sh thi dong lai.
export_assignments
catch {project_close}
