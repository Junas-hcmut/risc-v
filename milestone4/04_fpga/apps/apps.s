# =============================================================================
# apps.s - Milestone 3/4 FPGA applications (RV32I, pure software)
#
#   App 0: FULL CALCULATOR  (Hard, 3 points)  signed + - x / on 9-bit operands
#   App 1: SQUARE ROOT      (Medium, 2 points) integer square root of SW[8:0]
#   Total: 5 points. One program, KEY3 switches between the two apps.
#
# Board I/O (same on DE10-Standard and DE2):
#   SW[8:0]  data input (SW9 on DE10 / SW17 on DE2 is the reset switch)
#   KEY0     confirm / next step          KEY1  quotient <-> remainder (div)
#   KEY2     clear calculator (back to A) KEY3  change application
#   LEDR[8:0] = SW[8:0] (binary of the input), LEDR9 = 1 in Square-root app
#
# Calculator steps (HEX5 shows the step letter):
#   A   : HEX3..0 = signed value of SW[8:0] (-256..255), KEY0 -> keep as A
#   op  : SW[1:0] picks the operation, HEX5..2 shows its name, KEY0 -> keep
#           00 "Add"   01 "Sub"   10 "PrOd" (multiply)   11 "quot" (divide)
#   b   : HEX3..0 = signed value of SW[8:0], KEY0 -> keep as B and compute
#   =   : + - x : HEX5..0 = signed result (-65280..65536)
#         /     : HEX5 = q, HEX3..0 = quotient; KEY1 -> HEX5 = r, remainder
#                 (truncated division like RISC-V DIV/REM); B = 0 -> "Err"
#         KEY0 -> new calculation
# Square root: HEX5..3 = N = SW[8:0] (unsigned), HEX2 = "=", HEX1..0 = isqrt(N)
#
# Memory map (Milestone 3): LED 0x4000_0000, HEX 0x4000_1000, SW 0x4000_2000,
#   KEY 0x4000_3000, DMEM 0x8400_0000 (16 KiB). HEX register bit 0 = segment a
#   ... bit 6 = segment g, 1 = segment on (the hardware inverts for the pins).
#
# Register use in the main loop (callee functions use only a/t registers):
#   s0 LED base   s1 HEX base   s2 SW base   s3 KEY base
#   s4 SW[8:0]    s5 app (0 calc, 1 sqrt)    s6 calculator step (0..3)
#   s7 operand A  s8 operand B  s9 operation s10 previous KEY  s11 new presses
#
# DMEM layout: 0x000 digit table 0..9 | 0x040 operation names (4 x 4 words)
#              0x100 RES  0x104 REM  0x108 ERR  0x10C VIEW | stack at the top
# =============================================================================

    .text
    .globl _start
_start:
    lui  s0, 0x40000            # LED
    lui  s1, 0x40001            # HEX
    lui  s2, 0x40002            # SW
    lui  s3, 0x40003            # KEY
    lui  sp, 0x84004            # stack pointer = top of DMEM (16 KiB)
    lui  t6, 0x84000            # DMEM base

    # ---- seven-segment codes of digits 0..9 ----
    li   t0, 0x3F
    sw   t0, 0(t6)
    li   t0, 0x06
    sw   t0, 4(t6)
    li   t0, 0x5B
    sw   t0, 8(t6)
    li   t0, 0x4F
    sw   t0, 12(t6)
    li   t0, 0x66
    sw   t0, 16(t6)
    li   t0, 0x6D
    sw   t0, 20(t6)
    li   t0, 0x7D
    sw   t0, 24(t6)
    li   t0, 0x07
    sw   t0, 28(t6)
    li   t0, 0x7F
    sw   t0, 32(t6)
    li   t0, 0x6F
    sw   t0, 36(t6)

    # ---- operation names, 4 letters each (HEX5, HEX4, HEX3, HEX2) ----
    li   t0, 0x77               # A
    sw   t0, 64(t6)
    li   t0, 0x5E               # d
    sw   t0, 68(t6)
    sw   t0, 72(t6)             # d
    sw   zero, 76(t6)           # blank
    li   t0, 0x6D               # S
    sw   t0, 80(t6)
    li   t0, 0x1C               # u
    sw   t0, 84(t6)
    li   t0, 0x7C               # b
    sw   t0, 88(t6)
    sw   zero, 92(t6)
    li   t0, 0x73               # P
    sw   t0, 96(t6)
    li   t0, 0x50               # r
    sw   t0, 100(t6)
    li   t0, 0x3F               # O
    sw   t0, 104(t6)
    li   t0, 0x5E               # d
    sw   t0, 108(t6)
    li   t0, 0x67               # q
    sw   t0, 112(t6)
    li   t0, 0x1C               # u
    sw   t0, 116(t6)
    li   t0, 0x5C               # o
    sw   t0, 120(t6)
    li   t0, 0x78               # t
    sw   t0, 124(t6)

    # ---- state ----
    sw   zero, 256(t6)          # RES
    sw   zero, 260(t6)          # REM
    sw   zero, 264(t6)          # ERR
    sw   zero, 268(t6)          # VIEW
    li   s5, 0                  # start in the calculator
    li   s6, 0                  # step A
    li   s7, 0
    li   s8, 0
    li   s9, 0
    li   s10, 0
    sw   zero, 24(s1)           # HEX6 off (DE2 only)
    sw   zero, 28(s1)           # HEX7 off (DE2 only)

# =============================================================================
# Main loop: read inputs, detect new key presses, run the active app.
# =============================================================================
main_loop:
    lw   t0, 0(s2)
    andi s4, t0, 0x1FF          # s4 = SW[8:0]
    lw   t1, 0(s3)
    andi t1, t1, 0xF            # KEY (1 = pressed)
    not  t2, s10
    and  s11, t1, t2            # new presses = pressed now and not before
    mv   s10, t1
    slli t3, s5, 9
    or   t3, t3, s4
    sw   t3, 0(s0)              # LEDR = {app, SW[8:0]}

    andi t0, s11, 8             # KEY3: change application
    beqz t0, no_app_change
    xori s5, s5, 1
    li   s6, 0
no_app_change:
    bnez s5, app_sqrt

# ------------------------------- calculator ---------------------------------
    andi t0, s11, 4             # KEY2: clear
    beqz t0, no_clear
    li   s6, 0
    j    main_loop
no_clear:
    li   t0, 1
    beq  s6, t0, step_op
    li   t0, 2
    beq  s6, t0, step_b
    li   t0, 3
    beq  s6, t0, step_res

# ---- step 0: enter A ----
step_a:
    slli a0, s4, 23
    srai a0, a0, 23             # sign-extend SW[8:0]
    andi t0, s11, 1
    beqz t0, show_a
    mv   s7, a0                 # KEY0: keep A
    li   s6, 1
    j    main_loop
show_a:
    li   t0, 0x77               # "A"
    sw   t0, 20(s1)
    sw   zero, 16(s1)
    mv   a1, s1                 # HEX0
    li   a2, 4
    jal  ra, disp_signed
    j    main_loop

# ---- step 1: choose the operation with SW[1:0] ----
step_op:
    andi t1, s4, 3
    andi t0, s11, 1
    beqz t0, show_op
    mv   s9, t1                 # KEY0: keep the operation
    li   s6, 2
    j    main_loop
show_op:
    slli t1, t1, 4              # 16 bytes per name
    lui  t2, 0x84000
    add  t2, t2, t1
    lw   t0, 64(t2)
    sw   t0, 20(s1)             # HEX5
    lw   t0, 68(t2)
    sw   t0, 16(s1)             # HEX4
    lw   t0, 72(t2)
    sw   t0, 12(s1)             # HEX3
    lw   t0, 76(t2)
    sw   t0, 8(s1)              # HEX2
    sw   zero, 4(s1)
    sw   zero, 0(s1)
    j    main_loop

# ---- step 2: enter B, then compute ----
step_b:
    slli a0, s4, 23
    srai a0, a0, 23
    andi t0, s11, 1
    beqz t0, show_b
    mv   s8, a0                 # KEY0: keep B
    jal  ra, compute
    li   s6, 3
    j    main_loop
show_b:
    li   t0, 0x7C               # "b"
    sw   t0, 20(s1)
    sw   zero, 16(s1)
    mv   a1, s1
    li   a2, 4
    jal  ra, disp_signed
    j    main_loop

# ---- step 3: show the result ----
step_res:
    lui  t6, 0x84000
    andi t0, s11, 1             # KEY0: new calculation
    beqz t0, res_no_new
    li   s6, 0
    j    main_loop
res_no_new:
    andi t0, s11, 2             # KEY1: quotient <-> remainder
    beqz t0, res_show
    lw   t1, 268(t6)
    xori t1, t1, 1
    sw   t1, 268(t6)
res_show:
    lw   t0, 264(t6)            # ERR (division by zero)
    beqz t0, res_ok
    li   t0, 0x79               # "Err"
    sw   t0, 20(s1)
    li   t0, 0x50
    sw   t0, 16(s1)
    sw   t0, 12(s1)
    sw   zero, 8(s1)
    sw   zero, 4(s1)
    sw   zero, 0(s1)
    j    main_loop
res_ok:
    li   t0, 3
    beq  s9, t0, res_div
    lw   a0, 256(t6)            # + - x : 6-digit signed result
    mv   a1, s1
    li   a2, 6
    jal  ra, disp_signed
    j    main_loop
res_div:
    lw   t1, 268(t6)            # VIEW
    bnez t1, res_rem
    li   t0, 0x67               # "q"
    lw   a0, 256(t6)
    j    res_div_show
res_rem:
    li   t0, 0x50               # "r"
    lw   a0, 260(t6)
res_div_show:
    sw   t0, 20(s1)
    sw   zero, 16(s1)
    mv   a1, s1
    li   a2, 4
    jal  ra, disp_signed
    j    main_loop

# ------------------------------- square root --------------------------------
app_sqrt:
    mv   a0, s4                 # HEX5..3 = N
    addi a1, s1, 12
    li   a2, 3
    jal  ra, disp_signed
    li   t0, 0x48               # "="
    sw   t0, 8(s1)
    mv   a0, s4
    jal  ra, isqrt
    mv   a1, s1                 # HEX1..0 = isqrt(N)
    li   a2, 2
    jal  ra, disp_signed
    j    main_loop

# =============================================================================
# compute: RES/REM/ERR/VIEW = A (s7) op (s9) B (s8)
# =============================================================================
compute:
    addi sp, sp, -4
    sw   ra, 0(sp)
    lui  t6, 0x84000
    sw   zero, 264(t6)          # ERR  = 0
    sw   zero, 268(t6)          # VIEW = quotient
    li   t0, 1
    beq  s9, t0, c_sub
    li   t0, 2
    beq  s9, t0, c_mul
    li   t0, 3
    beq  s9, t0, c_div
    add  t1, s7, s8             # 0: add
    sw   t1, 256(t6)
    j    c_end
c_sub:
    sub  t1, s7, s8
    sw   t1, 256(t6)
    j    c_end
c_mul:
    mv   a0, s7
    mv   a1, s8
    jal  ra, mul32
    lui  t6, 0x84000
    sw   a0, 256(t6)
    j    c_end
c_div:
    bnez s8, c_div_ok
    li   t0, 1
    sw   t0, 264(t6)            # ERR = 1
    j    c_end
c_div_ok:
    mv   a0, s7
    mv   a1, s8
    jal  ra, sdivmod
    lui  t6, 0x84000
    sw   a0, 256(t6)            # quotient
    sw   a1, 260(t6)            # remainder
c_end:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

# =============================================================================
# mul32: a0 = a0 * a1 (low 32 bits; correct for signed and unsigned)
#   shift-and-add. Uses t0, t1.
# =============================================================================
mul32:
    li   t0, 0
mul_loop:
    beqz a1, mul_end
    andi t1, a1, 1
    beqz t1, mul_skip
    add  t0, t0, a0
mul_skip:
    slli a0, a0, 1
    srli a1, a1, 1
    j    mul_loop
mul_end:
    mv   a0, t0
    ret

# =============================================================================
# udivmod: a0 = a0 / a1, a1 = a0 % a1 (unsigned, a1 != 0)
#   restoring division, 32 iterations. Uses t0..t3.
# =============================================================================
udivmod:
    mv   t0, a0                 # dividend (shifted out from the top)
    li   a0, 0                  # quotient
    li   t1, 0                  # partial remainder
    li   t2, 32
udiv_loop:
    slli t1, t1, 1
    srli t3, t0, 31
    or   t1, t1, t3             # r = (r << 1) | next dividend bit
    slli t0, t0, 1
    slli a0, a0, 1
    bltu t1, a1, udiv_skip
    sub  t1, t1, a1             # r >= d: subtract, quotient bit = 1
    ori  a0, a0, 1
udiv_skip:
    addi t2, t2, -1
    bnez t2, udiv_loop
    mv   a1, t1
    ret

# =============================================================================
# sdivmod: signed a0 / a1 (a1 != 0), truncated toward zero like RISC-V DIV/REM.
#   a0 = quotient, a1 = remainder (same sign as the dividend). Uses a4, a5, t*.
# =============================================================================
sdivmod:
    addi sp, sp, -4
    sw   ra, 0(sp)
    slti a5, a0, 0              # a5 = dividend negative
    slti t0, a1, 0
    xor  a4, a5, t0             # a4 = quotient negative
    bgez a0, sd_a_pos
    neg  a0, a0
sd_a_pos:
    bgez a1, sd_b_pos
    neg  a1, a1
sd_b_pos:
    jal  ra, udivmod
    beqz a4, sd_q_pos
    neg  a0, a0
sd_q_pos:
    beqz a5, sd_r_pos
    neg  a1, a1
sd_r_pos:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

# =============================================================================
# isqrt: a0 = floor(sqrt(a0)) for any unsigned 32-bit a0
#   digit-by-digit (bit-pair) method: only shifts, adds and compares.
# =============================================================================
isqrt:
    mv   t0, a0                 # remaining value
    li   t1, 0                  # result
    li   t2, 0x40000000         # highest power of 4
isq_align:
    bgeu t0, t2, isq_loop       # bit = largest power of 4 <= n
    srli t2, t2, 2
    j    isq_align
isq_loop:
    beqz t2, isq_end
    add  t3, t1, t2
    bltu t0, t3, isq_zero
    sub  t0, t0, t3             # n >= res + bit
    srli t1, t1, 1
    add  t1, t1, t2
    j    isq_next
isq_zero:
    srli t1, t1, 1
isq_next:
    srli t2, t2, 2
    j    isq_loop
isq_end:
    mv   a0, t1
    ret

# =============================================================================
# disp_signed: show a0 as a signed decimal number, right aligned.
#   a1 = address of the rightmost HEX register, a2 = number of digits (width).
#   The '-' sign is placed just left of the first digit; unused digits are off.
#   Uses a3..a6 and calls udivmod.
# =============================================================================
disp_signed:
    addi sp, sp, -4
    sw   ra, 0(sp)
    mv   a3, a1                 # write pointer (HEXi)
    mv   a4, a2                 # digits left
    li   a5, 0                  # negative flag
    mv   a6, a0                 # magnitude
    bgez a6, ds_digit
    li   a5, 1
    neg  a6, a6
ds_digit:
    mv   a0, a6
    li   a1, 10
    jal  ra, udivmod            # a0 = value / 10, a1 = last digit
    mv   a6, a0
    lui  t0, 0x84000
    slli t1, a1, 2
    add  t0, t0, t1
    lw   t0, 0(t0)              # segment code of the digit
    sw   t0, 0(a3)
    addi a3, a3, 4
    addi a4, a4, -1
    beqz a4, ds_end
    bnez a6, ds_digit
    beqz a5, ds_fill
    li   t0, 0x40               # "-"
    sw   t0, 0(a3)
    addi a3, a3, 4
    addi a4, a4, -1
ds_fill:
    beqz a4, ds_end
    sw   zero, 0(a3)            # blank
    addi a3, a3, 4
    addi a4, a4, -1
    j    ds_fill
ds_end:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret
