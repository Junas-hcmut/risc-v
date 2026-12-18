# ============================================================================
# smoke.s - chuong trinh kiem tra board DE2 sau khi nap FPGA.
#   LEDR[17:0]= SW[17:0]  (LEDR17 luon sang vi SW17 = 1 de MCU chay)
#   LEDG[3:0] = KEY[3:0]  (sang khi nhan),  LEDG[8] (= LEDB) = SW0
#   HEX0      = 7 doan cua SW[6:0] (moi switch bat 1 doan: SW0 = a ... SW6 = g)
#   HEX1      = KEY[3:0] -> doan a..d sang khi nhan KEY0..KEY3
#   HEX2      = 7 bit cua Timer COUNT_LO[28:22] (nhay theo thoi gian)
#   HEX3      = 0x7F: sang het 7 doan (so 8) -> kiem tra cuc tinh
#   HEX4      = chu so hex cua SW[3:0] (bang giai ma 7 doan luu trong DMEM)
#   HEX5      = so vong lap (bit 26..20) -> CPU dang chay
#   HEX6      = chu so hex cua SW[7:4]
#   HEX7      = 0x7F: sang het 7 doan (so 8)
# ============================================================================
start:
    lui  s0, 0x40000          # LED   0x4000_0000
    lui  s1, 0x40001          # HEX   0x4000_1000
    lui  s2, 0x40002          # SW    0x4000_2000
    lui  s3, 0x40003          # KEY   0x4000_3000
    lui  s4, 0x40004          # TIMER 0x4000_4000
    lui  s5, 0x84000          # DMEM  0x8400_0000 (bang 7 doan)
    addi t0, zero, 3          # CTRL = EN | CLR
    sw   t0, 0(s4)
    # bang giai ma 0..F (bit 0 = a ... bit 6 = g, 1 = sang)
    addi t0, zero, 0x3F
    sw   t0, 0(s5)
    addi t0, zero, 0x06
    sw   t0, 4(s5)
    addi t0, zero, 0x5B
    sw   t0, 8(s5)
    addi t0, zero, 0x4F
    sw   t0, 12(s5)
    addi t0, zero, 0x66
    sw   t0, 16(s5)
    addi t0, zero, 0x6D
    sw   t0, 20(s5)
    addi t0, zero, 0x7D
    sw   t0, 24(s5)
    addi t0, zero, 0x07
    sw   t0, 28(s5)
    addi t0, zero, 0x7F
    sw   t0, 32(s5)
    addi t0, zero, 0x6F
    sw   t0, 36(s5)
    addi t0, zero, 0x77
    sw   t0, 40(s5)
    addi t0, zero, 0x7C
    sw   t0, 44(s5)
    addi t0, zero, 0x39
    sw   t0, 48(s5)
    addi t0, zero, 0x5E
    sw   t0, 52(s5)
    addi t0, zero, 0x79
    sw   t0, 56(s5)
    addi t0, zero, 0x71
    sw   t0, 60(s5)
    addi a0, zero, 0          # bo dem vong lap
loop:
    lw   t1, 0(s2)            # SW
    sw   t1, 0(s0)            # LEDR = SW
    andi t2, t1, 0x7F
    sw   t2, 0(s1)            # HEX0 = SW[6:0]
    lw   t3, 0(s3)            # KEY (1 = dang nhan)
    sw   t3, 4(s1)            # HEX1
    lw   t4, 4(s4)            # COUNT_LO
    srli t4, t4, 22
    andi t4, t4, 0x7F
    sw   t4, 8(s1)            # HEX2
    addi t5, zero, 0x7F
    sw   t5, 12(s1)           # HEX3 = 8
    andi t6, t1, 0xF          # SW[3:0]
    slli t6, t6, 2            # x4 -> offset word
    add  t6, t6, s5
    lw   t6, 0(t6)            # tra bang
    sw   t6, 16(s1)           # HEX4
    addi a0, a0, 1
    srli a1, a0, 20
    andi a1, a1, 0x7F
    sw   a1, 20(s1)           # HEX5
    sw   t3, 4(s0)            # LEDG = KEY
    andi t0, t1, 1
    sw   t0, 8(s0)            # LEDB (LEDG8) = SW0
    srli t6, t1, 4            # SW[7:4]
    andi t6, t6, 0xF
    slli t6, t6, 2
    add  t6, t6, s5
    lw   t6, 0(t6)            # tra bang
    sw   t6, 24(s1)           # HEX6
    addi t5, zero, 0x7F
    sw   t5, 28(s1)           # HEX7 = 8
    jal  zero, loop
