# ============================================================================
# de2_top.sdc - rang buoc timing cho DE2 (Cyclone II)
# ============================================================================

# Clock vao board: 50 MHz
create_clock -name CLOCK_50 -period 20.000 [get_ports CLOCK_50]

# Clock chia tu flip-flop lat. CLK_SEL = 0 dung thang CLOCK_50 (hai dong duoi
# khi do bao 'not found' va co the bo qua); CLK_SEL = 1 -> clk_d2, 2 -> clk_d4.
create_generated_clock -name clk_d2 -source [get_ports CLOCK_50] -divide_by 2 [get_registers {*clk_d2_q}]
create_generated_clock -name clk_d4 -source [get_ports CLOCK_50] -divide_by 4 [get_registers {*clk_d4_q}]

derive_clock_uncertainty

# Ngo vao bat dong bo (switch, nut, GPIO) da qua bo dong bo 2 FF;
# ngo ra LED/HEX/GPIO khong co yeu cau timing.
set_false_path -from [get_ports {SW[*] KEY[*] GPIO_0[*]}]
set_false_path -to   [get_ports {LEDR[*] LEDG[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*] HEX6[*] HEX7[*] GPIO_0[*]}]
