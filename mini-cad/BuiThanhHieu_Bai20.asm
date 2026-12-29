.eqv KEY_CTRL       0xFFFF0000      # Keyboard control (bit 0 = ready)
.eqv KEY_DATA       0xFFFF0004      # Keyboard ASCII data
.eqv DISP_CTRL      0xFFFF0008      # Display control (bit 0 = ready)
.eqv DISP_DATA      0xFFFF000C      # Display ASCII data

.eqv MONITOR_SCREEN 0x10040000      # Bitmap Display base (heap, 128x128, unit 4x4)
.eqv SCREEN_W       128
.eqv SCREEN_H       128
.eqv CMD_COUNT      6

.data

# ======================== DISPLAY MMIO MESSAGES ========================
msg_welcome:        .ascii "=== MINI CAD (128x128) ===\nCommands: line, rectangle, circle, color, fill, clear\n"
                    .asciz "Colors: 0=Black; 1=White; 2=Red; 3=Green; 4=Blue; 5=Yellow; 6=Cyan; 7=Magenta\n"

msg_prompt:         .asciz "> "
msg_ok:             .asciz "[OK] Command executed.\n"
msg_err_cmd:        .asciz "[Error] Unknown command.\n"
msg_err_syntax:     .asciz "[Error] Invalid syntax or argument count.\n"
msg_err_range:      .asciz "[Error] Argument out of range.\n"

# ======================== COMMAND KEYWORDS ========================
str_line:           .asciz "line"
str_rect:           .asciz "rectangle"
str_circle:         .asciz "circle"
str_color:          .asciz "color"
str_fill:           .asciz "fill"
str_clear:          .asciz "clear"

# ======================== INPUT & TOKEN BUFFERS ========================
cmd_buf:            .space 128      # Raw command line from Keyboard MMIO
token_buf:          .space 32       # Extracted command keyword

# ======================== COMMAND DISPATCH & DATA TABLES ========================
.align 2
cmd_name_table:
    .word str_line
    .word str_rect
    .word str_circle
    .word str_color
    .word str_fill
    .word str_clear

cmd_argc_table:
    .word 4                         # line x1 y1 x2 y2
    .word 4                         # rectangle x1 y1 x2 y2
    .word 3                         # circle x y r
    .word 1                         # color n
    .word 2                         # fill x y
    .word 0                         # clear

cmd_func_table:
    .word cmd_line
    .word cmd_rect
    .word cmd_circle
    .word cmd_color
    .word cmd_fill
    .word cmd_clear

color_table:
    .word 0x00000000                # 0: Black
    .word 0x00FFFFFF                # 1: White (default)
    .word 0x00FF0000                # 2: Red
    .word 0x0000FF00                # 3: Green
    .word 0x000000FF                # 4: Blue
    .word 0x00FFFF00                # 5: Yellow
    .word 0x0000FFFF                # 6: Cyan
    .word 0x00FF00FF                # 7: Magenta

args:               .space 16       # Parsed integer arguments args[0..3]
fill_stack:         .space 32768    # Static stack for Flood Fill (16384 halfwords)

.text

# ======================== 1. MAIN LOOP ========================

# main() -> initializes drawing color (s0) and runs the MMIO command loop
main:
    li   s0, 0x00FFFFFF             # Default drawing color: White

    la   a0, msg_welcome
    jal  mmio_puts

cad_loop:
    la   a0, msg_prompt
    jal  mmio_puts

    la   a0, cmd_buf
    li   a1, 128
    jal  mmio_read_line

    jal  parse_and_exec
    j    cad_loop

# ======================== 2. MMIO I/O ========================

# mmio_getc() -> a0: ASCII code of the next key from Keyboard MMIO
mmio_getc:
    li   t0, KEY_CTRL
mmio_getc_wait:
    lw   t1, 0(t0)
    andi t1, t1, 1
    beqz t1, mmio_getc_wait

    li   t1, KEY_DATA
    lw   a0, 0(t1)
    ret

# mmio_putc(a0 = char) -> writes one ASCII character to Display MMIO
mmio_putc:
    li   t0, DISP_CTRL
mmio_putc_wait:
    lw   t1, 0(t0)
    andi t1, t1, 1
    beqz t1, mmio_putc_wait

    li   t0, DISP_DATA
    sw   a0, 0(t0)
    ret

# mmio_puts(a0 = str_ptr) -> writes null-terminated string to Display MMIO
mmio_puts:
    addi sp, sp, -8
    sw   ra, 4(sp)
    sw   s1, 0(sp)

    mv   s1, a0
mmio_puts_loop:
    lbu  a0, 0(s1)
    beqz a0, mmio_puts_done
    jal  mmio_putc
    addi s1, s1, 1
    j    mmio_puts_loop

mmio_puts_done:
    lw   s1, 0(sp)
    lw   ra, 4(sp)
    addi sp, sp, 8
    ret

# mmio_read_line(a0 = buf, a1 = max) -> reads a command line until Enter
mmio_read_line:
    addi sp, sp, -16
    sw   ra, 12(sp)
    sw   s1, 8(sp)
    sw   s2, 4(sp)
    sw   s3, 0(sp)

    mv   s1, a0
    addi s2, a1, -1
    li   s3, 0

mmio_read_line_loop:
    jal  mmio_getc

    li   t0, 8                      # Backspace
    beq  a0, t0, read_backspace
    li   t0, 127                    # DEL
    beq  a0, t0, read_backspace

    li   t0, 10                     # '\n'
    beq  a0, t0, mmio_read_line_done
    li   t0, 13                     # '\r'
    beq  a0, t0, mmio_read_line_done

    bge  s3, s2, mmio_read_line_loop

    add  t1, s1, s3
    sb   a0, 0(t1)
    jal  mmio_putc
    addi s3, s3, 1
    j    mmio_read_line_loop

read_backspace:
    beqz s3, mmio_read_line_loop
    addi s3, s3, -1
    j    mmio_read_line_loop

mmio_read_line_done:
    li   a0, 10
    jal  mmio_putc

    add  t1, s1, s3
    sb   zero, 0(t1)

    lw   s3, 0(sp)
    lw   s2, 4(sp)
    lw   s1, 8(sp)
    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

# ======================== 3. COMMAND PARSER ========================

# str_eq(a0 = s1, a1 = s2) -> a0: 1 if equal, 0 otherwise
str_eq:
    mv   t0, a0
    mv   t1, a1
str_eq_loop:
    lbu  t2, 0(t0)
    lbu  t3, 0(t1)
    bne  t2, t3, str_eq_false
    beqz t2, str_eq_true
    addi t0, t0, 1
    addi t1, t1, 1
    j    str_eq_loop
str_eq_true:
    li   a0, 1
    ret
str_eq_false:
    li   a0, 0
    ret

# trim(a0 = ptr) -> a0: pointer advanced past leading spaces
trim:
    li   t6, 32
    lbu  t0, 0(a0)
    beq  t0, t6, trim_loop
    ret
trim_loop:
    addi a0, a0, 1
    lbu  t0, 0(a0)
    beq  t0, t6, trim_loop
    ret

# parse_and_exec() -> parses cmd_buf, validates syntax, dispatches via cmd_func_table
parse_and_exec:
    addi sp, sp, -20
    sw   ra, 16(sp)
    sw   s1, 12(sp)                 # Pointer walking cmd_buf
    sw   s2, 8(sp)                  # Matched command index k
    sw   s3, 4(sp)                  # Parsed argument count
    sw   s4, 0(sp)                  # Target handler address

    la   s1, cmd_buf
    mv   a0, s1
    jal  trim
    mv   s1, a0

    lbu  t0, 0(s1)
    beqz t0, parse_done

    la   t6, token_buf
    li   t1, 0
    li   t2, 31
    li   t3, 32

parse_token_loop:
    lbu  t0, 0(s1)
    beqz t0, parse_token_end
    beq  t0, t3, parse_token_end
    bge  t1, t2, parse_token_next
    add  t4, t6, t1
    sb   t0, 0(t4)
    addi t1, t1, 1
parse_token_next:
    addi s1, s1, 1
    j    parse_token_loop

parse_token_end:
    add  t4, t6, t1
    sb   zero, 0(t4)

    li   s2, 0
parse_find_loop:
    li   t0, CMD_COUNT
    bge  s2, t0, parse_err_unknown

    la   t1, cmd_name_table
    slli t2, s2, 2
    add  t1, t1, t2
    lw   a1, 0(t1)
    la   a0, token_buf
    jal  str_eq
    bnez a0, parse_args_init

    addi s2, s2, 1
    j    parse_find_loop

parse_args_init:
    li   s3, 0

parse_args_loop:
    mv   a0, s1
    jal  trim
    mv   s1, a0

    lbu  t0, 0(s1)
    beqz t0, parse_check_argc

    li   t1, 4
    bge  s3, t1, parse_err_syntax

    li   t1, 48
    blt  t0, t1, parse_err_syntax
    li   t1, 57
    bgt  t0, t1, parse_err_syntax

    li   t2, 0
    li   t3, 10
parse_num_loop:
    lbu  t0, 0(s1)
    li   t1, 48
    blt  t0, t1, parse_num_end
    li   t1, 57
    bgt  t0, t1, parse_num_end
    mul  t2, t2, t3
    addi t0, t0, -48
    add  t2, t2, t0
    addi s1, s1, 1
    j    parse_num_loop

parse_num_end:
    beqz t0, parse_store_arg
    li   t1, 32
    bne  t0, t1, parse_err_syntax

parse_store_arg:
    la   t4, args
    slli t5, s3, 2
    add  t4, t4, t5
    sw   t2, 0(t4)
    addi s3, s3, 1
    j    parse_args_loop

parse_check_argc:
    la   t0, cmd_argc_table
    slli t1, s2, 2
    add  t0, t0, t1
    lw   t2, 0(t0)
    bne  s3, t2, parse_err_syntax

    la   t0, cmd_func_table
    add  t0, t0, t1
    lw   s4, 0(t0)
    jalr ra, s4, 0
    j    parse_done

parse_err_unknown:
    la   a0, msg_err_cmd
    jal  mmio_puts
    j    parse_done

parse_err_syntax:
    la   a0, msg_err_syntax
    jal  mmio_puts

parse_done:
    lw   s4, 0(sp)
    lw   s3, 4(sp)
    lw   s2, 8(sp)
    lw   s1, 12(sp)
    lw   ra, 16(sp)
    addi sp, sp, 20
    ret

# ======================== 4. GRAPHICS & COMMAND HANDLERS ========================

# get_pixel(a0 = x, a1 = y) -> a0: current RGB color at (x, y)
get_pixel:
    li   t0, SCREEN_W
    mul  t0, a1, t0
    add  t0, t0, a0
    slli t0, t0, 2
    li   t1, MONITOR_SCREEN
    add  t0, t0, t1
    lw   a0, 0(t0)
    ret

# plot_pixel(a0 = x, a1 = y) -> draws one pixel in color s0 if inside screen bounds
plot_pixel:
    li   t0, SCREEN_W
    bgeu a0, t0, plot_pixel_ret
    li   t1, SCREEN_H
    bgeu a1, t1, plot_pixel_ret

    mul  t0, a1, t0                 # y * SCREEN_W
    add  t0, t0, a0                 # y * SCREEN_W + x
    slli t0, t0, 2
    li   t1, MONITOR_SCREEN
    add  t0, t0, t1
    sw   s0, 0(t0)

plot_pixel_ret:
    ret

# cmd_line() -> draws line (x1, y1) to (x2, y2) using Bresenham's algorithm
cmd_line:
    addi sp, sp, -40
    sw   ra, 36(sp)
    sw   s1, 32(sp)                 # x1
    sw   s2, 28(sp)                 # y1
    sw   s3, 24(sp)                 # x2
    sw   s4, 20(sp)                 # y2
    sw   s5, 16(sp)                 # dx (>= 0)
    sw   s6, 12(sp)                 # sx (+1 or -1)
    sw   s7, 8(sp)                  # dy (<= 0)
    sw   s8, 4(sp)                  # sy (+1 or -1)
    sw   s9, 0(sp)                  # err

    la   t0, args
    lw   s1, 0(t0)
    lw   s2, 4(t0)
    lw   s3, 8(t0)
    lw   s4, 12(t0)

    li   t5, SCREEN_W
    li   t6, SCREEN_H
    bgeu s1, t5, cmd_line_err_range
    bgeu s3, t5, cmd_line_err_range
    bgeu s2, t6, cmd_line_err_range
    bgeu s4, t6, cmd_line_err_range

    sub  s5, s3, s1
    li   s6, 1
    bgez s5, cmd_line_init_dy
    neg  s5, s5
    li   s6, -1

cmd_line_init_dy:
    sub  s7, s4, s2
    li   s8, 1
    bgez s7, cmd_line_neg_dy
    neg  s7, s7
    li   s8, -1
cmd_line_neg_dy:
    neg  s7, s7

    add  s9, s5, s7                 # err = dx + dy

cmd_line_loop:
    mv   a0, s1
    mv   a1, s2
    jal  plot_pixel

    bne  s1, s3, cmd_line_step
    beq  s2, s4, cmd_line_ok

cmd_line_step:
    slli t0, s9, 1                  # e2 = 2 * err

    blt  t0, s7, cmd_line_check_y
    add  s9, s9, s7
    add  s1, s1, s6

cmd_line_check_y:
    bgt  t0, s5, cmd_line_loop
    add  s9, s9, s5
    add  s2, s2, s8
    j    cmd_line_loop

cmd_line_ok:
    la   a0, msg_ok
    jal  mmio_puts
    j    cmd_line_done

cmd_line_err_range:
    la   a0, msg_err_range
    jal  mmio_puts

cmd_line_done:
    lw   s9, 0(sp)
    lw   s8, 4(sp)
    lw   s7, 8(sp)
    lw   s6, 12(sp)
    lw   s5, 16(sp)
    lw   s4, 20(sp)
    lw   s3, 24(sp)
    lw   s2, 28(sp)
    lw   s1, 32(sp)
    lw   ra, 36(sp)
    addi sp, sp, 40
    ret

# cmd_rect() -> draws rectangle outline between (x1, y1) and (x2, y2)
cmd_rect:
    addi sp, sp, -24
    sw   ra, 20(sp)
    sw   s1, 16(sp)                 # x1
    sw   s2, 12(sp)                 # y1
    sw   s3, 8(sp)                  # x2
    sw   s4, 4(sp)                  # y2
    sw   s5, 0(sp)                  # loop index

    la   t0, args
    lw   s1, 0(t0)
    lw   s2, 4(t0)
    lw   s3, 8(t0)
    lw   s4, 12(t0)

    li   t5, SCREEN_W
    li   t6, SCREEN_H
    bgeu s1, t5, cmd_rect_err_range
    bgeu s3, t5, cmd_rect_err_range
    bgeu s2, t6, cmd_rect_err_range
    bgeu s4, t6, cmd_rect_err_range

    ble  s1, s3, cmd_rect_swap_y
    mv   t0, s1
    mv   s1, s3
    mv   s3, t0

cmd_rect_swap_y:
    ble  s2, s4, cmd_rect_draw
    mv   t0, s2
    mv   s2, s4
    mv   s4, t0

cmd_rect_draw:
    mv   s5, s1
horizontal_loop:
    mv   a0, s5
    mv   a1, s2
    jal  plot_pixel
    mv   a1, s4
    jal  plot_pixel
    addi s5, s5, 1
    bge  s3, s5, horizontal_loop

    mv   s5, s2
vertical_loop:
    mv   a1, s5
    mv   a0, s1
    jal  plot_pixel
    mv   a0, s3
    jal  plot_pixel
    addi s5, s5, 1
    bge  s4, s5, vertical_loop

    la   a0, msg_ok
    jal  mmio_puts
    j    cmd_rect_done

cmd_rect_err_range:
    la   a0, msg_err_range
    jal  mmio_puts

cmd_rect_done:
    lw   s5, 0(sp)
    lw   s4, 4(sp)
    lw   s3, 8(sp)
    lw   s2, 12(sp)
    lw   s1, 16(sp)
    lw   ra, 20(sp)
    addi sp, sp, 24
    ret

# cmd_circle() -> draws circle (xc, yc, r) using Midpoint Circle algorithm
cmd_circle:
    addi sp, sp, -24
    sw   ra, 20(sp)
    sw   s1, 16(sp)                 # xc
    sw   s2, 12(sp)                 # yc
    sw   s3, 8(sp)                  # x (starts at r)
    sw   s4, 4(sp)                  # y (starts at 0)
    sw   s5, 0(sp)                  # decision d = 1 - r

    la   t0, args
    lw   s1, 0(t0)
    lw   s2, 4(t0)
    lw   s3, 8(t0)

    li   t5, SCREEN_W
    li   t6, SCREEN_H
    bgeu s1, t5, cmd_circle_err_range
    bgeu s2, t6, cmd_circle_err_range
    bgeu s3, t5, cmd_circle_err_range

    li   s4, 0
    li   t0, 1
    sub  s5, t0, s3

cmd_circle_loop:
    # Plot 8 symmetric octant points
    add  a1, s2, s4
    add  a0, s1, s3
    jal  plot_pixel
    sub  a0, s1, s3
    jal  plot_pixel

    sub  a1, s2, s4
    add  a0, s1, s3
    jal  plot_pixel
    sub  a0, s1, s3
    jal  plot_pixel

    add  a1, s2, s3
    add  a0, s1, s4
    jal  plot_pixel
    sub  a0, s1, s4
    jal  plot_pixel

    sub  a1, s2, s3
    add  a0, s1, s4
    jal  plot_pixel
    sub  a0, s1, s4
    jal  plot_pixel

    addi s4, s4, 1

    bgt  s5, zero, update_d_positive
    slli t0, s4, 1
    addi t0, t0, 1
    add  s5, s5, t0
    j    cmd_circle_next

update_d_positive:
    addi s3, s3, -1
    sub  t0, s4, s3
    slli t0, t0, 1
    addi t0, t0, 1
    add  s5, s5, t0

cmd_circle_next:
    bge  s3, s4, cmd_circle_loop

    la   a0, msg_ok
    jal  mmio_puts
    j    cmd_circle_done

cmd_circle_err_range:
    la   a0, msg_err_range
    jal  mmio_puts

cmd_circle_done:
    lw   s5, 0(sp)
    lw   s4, 4(sp)
    lw   s3, 8(sp)
    lw   s2, 12(sp)
    lw   s1, 16(sp)
    lw   ra, 20(sp)
    addi sp, sp, 24
    ret

# cmd_color() -> sets active drawing color s0 from color_table[0..7]
cmd_color:
    addi sp, sp, -4
    sw   ra, 0(sp)

    la   t1, args
    lw   t0, 0(t1)

    li   t1, 8
    bgeu t0, t1, cmd_color_err_range

    la   t1, color_table
    slli t0, t0, 2
    add  t0, t0, t1
    lw   s0, 0(t0)

    la   a0, msg_ok
    jal  mmio_puts
    j    cmd_color_done

cmd_color_err_range:
    la   a0, msg_err_range
    jal  mmio_puts

cmd_color_done:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

# fill_try_push(a0 = nx, a1 = ny) -> paints and pushes (nx, ny) if inside bounds & matches s1
# Shared state from cmd_fill: s1 = target_color, s2 = &fill_stack, s3 = top
fill_try_push:
    li   t0, SCREEN_W
    bgeu a0, t0, fill_try_push_ret
    li   t1, SCREEN_H
    bgeu a1, t1, fill_try_push_ret

    mul  t1, a1, t0                 # y * SCREEN_W
    add  t1, t1, a0
    slli t1, t1, 2
    li   t2, MONITOR_SCREEN
    add  t1, t1, t2

    lw   t3, 0(t1)
    bne  t3, s1, fill_try_push_ret

    sw   s0, 0(t1)                  # Paint on push to prevent duplicates

    slli t0, a1, 8
    or   t0, t0, a0                 # Pack (ny << 8) | nx into 16-bit halfword
    slli t3, s3, 1
    add  t3, t3, s2
    sh   t0, 0(t3)
    addi s3, s3, 1

fill_try_push_ret:
    ret

# cmd_fill() -> iterative DFS Flood Fill starting at (args[0], args[1])
cmd_fill:
    addi sp, sp, -24
    sw   ra, 20(sp)
    sw   s1, 16(sp)                 # target_color
    sw   s2, 12(sp)                 # &fill_stack
    sw   s3, 8(sp)                  # top
    sw   s4, 4(sp)                  # x
    sw   s5, 0(sp)                  # y

    la   t0, args
    lw   s4, 0(t0)
    lw   s5, 4(t0)

    li   t5, SCREEN_W
    li   t6, SCREEN_H
    bgeu s4, t5, cmd_fill_err_range
    bgeu s5, t6, cmd_fill_err_range

    mv   a0, s4
    mv   a1, s5
    jal  get_pixel
    mv   s1, a0
    beq  s1, s0, cmd_fill_ok

    la   s2, fill_stack
    li   s3, 0

    mv   a0, s4
    mv   a1, s5
    jal  fill_try_push

cmd_fill_loop:
    blez s3, cmd_fill_ok
    addi s3, s3, -1

    slli t0, s3, 1
    add  t0, t0, s2
    lhu  t3, 0(t0)

    andi s4, t3, 0xFF               # Unpack x
    srli s5, t3, 8                  # Unpack y

    mv   a1, s5
    addi a0, s4, 1
    jal  fill_try_push
    addi a0, s4, -1
    jal  fill_try_push

    mv   a0, s4
    addi a1, s5, -1
    jal  fill_try_push
    addi a1, s5, 1
    jal  fill_try_push

    j    cmd_fill_loop

cmd_fill_ok:
    la   a0, msg_ok
    jal  mmio_puts
    j    cmd_fill_done

cmd_fill_err_range:
    la   a0, msg_err_range
    jal  mmio_puts

cmd_fill_done:
    lw   s5, 0(sp)
    lw   s4, 4(sp)
    lw   s3, 8(sp)
    lw   s2, 12(sp)
    lw   s1, 16(sp)
    lw   ra, 20(sp)
    addi sp, sp, 24
    ret

# cmd_clear() -> fills entire SCREEN_W x SCREEN_H framebuffer with black
cmd_clear:
    addi sp, sp, -4
    sw   ra, 0(sp)

    li   t0, MONITOR_SCREEN
    li   t2, SCREEN_W
    li   t3, SCREEN_H
    mul  t2, t2, t3
    slli t2, t2, 2                  # Total framebuffer bytes
    add  t1, t0, t2

clear_loop:
    sw   zero, 0(t0)
    addi t0, t0, 4
    blt  t0, t1, clear_loop

    la   a0, msg_ok
    jal  mmio_puts

    lw   ra, 0(sp)
    addi sp, sp, 4
    ret