.data

# ======================== MENU & STATUS MESSAGES ========================
msg_menu_header:    .asciz "\n========================================\n   SORTING ALGORITHM BENCHMARK (RARS)\n========================================\n"
msg_input_file:     .asciz "Input file:  "
msg_output_file:    .asciz "\nOutput file: "
msg_menu_body:
                    .ascii "\n----------------------------------------\n"
                    .ascii "1. Load input file\n"
                    .ascii "2. Load output file\n"
                    .ascii "3. Bubble Sort\n"
                    .ascii "4. Selection Sort\n"
                    .ascii "5. Insertion Sort\n"
                    .ascii "6. Quick Sort\n"
                    .ascii "7. Merge Sort\n"
                    .ascii "0. Exit\n"
                    .ascii "----------------------------------------\n"
                    .asciz "Enter your choice (0-7): "

# ======================== INPUT / OUTPUT PROMPTS ========================
msg_enter_in_file:  .asciz "Enter input filename (e.g., input.txt): "
msg_enter_out_file: .asciz "Enter output filename (e.g., output.txt): "
msg_load_ok:        .asciz "[OK] Loaded elements: "
msg_load_save_ok:   .asciz "[OK] Loaded output file\n"
msg_save_ok:        .asciz "[OK] Sorted result saved to file.\n"
msg_running_algo:   .asciz "\nRunning algorithm: "
msg_elapsed_time:   .asciz "\nExecution time: "
msg_ms_unit:        .asciz " ms\n"
msg_verify_ok:      .asciz "Verification: SORTED OK\n"
msg_verify_fail:    .asciz "Verification: FAILED!\n"
msg_goodbye:        .asciz "\nProgram terminated. Goodbye!\n"
msg_newline:        .asciz "\n"
msg_file_none:      .asciz "[None]"

# ======================== ERROR & WARNING MESSAGES ========================
msg_err_choice:     .asciz "[Error] Invalid choice! Please enter a number from 0 to 7.\n"
msg_err_no_data:    .asciz "[Error] No data loaded! Please choose option 1 first.\n"
msg_err_no_output:  .asciz "[Error] No output file set! Please choose option 2 first.\n"
msg_err_open_read:  .asciz "[Error] Cannot open input file! Check filename/path.\n"
msg_err_open_write: .asciz "[Error] Cannot open/create output file!\n"
msg_err_empty_file: .asciz "[Warning] Input file contains no valid integers.\n"
msg_warn_truncated: .asciz "[Warning] File exceeds 10000 elements. Truncated to 10000.\n"

# ======================== ALGORITHM NAMES ========================
name_bubble:        .asciz "Bubble Sort"
name_selection:     .asciz "Selection Sort"
name_insertion:     .asciz "Insertion Sort"
name_quick:         .asciz "Quick Sort"
name_merge:         .asciz "Merge Sort"

# ======================== STRING & I/O BUFFERS ========================
choice_buf:         .space 16       # Menu choice buffer
filename_buf:       .space 256      # Temporary filename buffer
in_filename_buf:    .space 256      # Active input filename
out_filename_buf:   .space 256      # Active output filename
num_str_buf:        .space 16       # Temp digits for int_to_str
io_buf:             .space 4096     # 4 KB file read/write buffer

# ======================== JUMP TABLES & ARRAYS ========================
.align 2
sort_table:
    .word bubble_sort
    .word selection_sort
    .word insertion_sort
    .word quick_sort
    .word merge_sort

sort_name_table:
    .word name_bubble
    .word name_selection
    .word name_insertion
    .word name_quick
    .word name_merge

orig_arr:           .space 40000    # Original unsorted array (max 10000 ints)
work_arr:           .space 40000    # Working copy for sorting
merge_buf:          .space 40000    # Auxiliary array for Merge Sort

.text

# ======================== 1. MAIN & MENU LOOP ========================

# main() -> initializes state (s0 = element count, s5 = output file flag) and runs menu
main:
    li   s0, 0
    li   s5, 0

menu_loop:
    jal  print_menu
    jal  read_menu_choice
    mv   s1, a0                     # s1 = user choice (0..7)

    bltz s1, menu_loop
    beqz s1, exit_program

    li   t0, 1
    beq  s1, t0, do_load_file

    li   t0, 2
    beq  s1, t0, do_load_save_file

    # Require both input data and output path before sorting
    beqz s0, err_no_data
    beqz s5, err_no_output

    # Dispatch selected sort algorithm via jump table (index = choice - 3)
    addi t0, s1, -3
    slli t0, t0, 2

    la   t1, sort_table
    add  t1, t1, t0
    lw   s4, 0(t1)                  # s4 = target sort function address

    la   a0, msg_running_algo
    li   a7, 4
    ecall

    la   t1, sort_name_table
    add  t1, t1, t0
    lw   a0, 0(t1)
    li   a7, 4
    ecall

    jal  copy_array

    # Measure execution time in milliseconds
    li   a7, 30
    ecall
    mv   s2, a0                     # start_ms

    la   a0, work_arr
    mv   a1, s0
    jalr ra, s4, 0                  # Run selected sort(work_arr, n)

    li   a7, 30
    ecall
    sub  s3, a0, s2                 # elapsed_ms = end_ms - start_ms

    la   a0, msg_elapsed_time
    li   a7, 4
    ecall
    mv   a0, s3
    li   a7, 1
    ecall
    la   a0, msg_ms_unit
    li   a7, 4
    ecall

    jal  verify_sorted
    beqz a0, menu_loop

    jal  write_output_file
    j    menu_loop

err_no_data:
    la   a0, msg_err_no_data
    li   a7, 4
    ecall
    j    menu_loop

err_no_output:
    la   a0, msg_err_no_output
    li   a7, 4
    ecall
    j    menu_loop

exit_program:
    la   a0, msg_goodbye
    li   a7, 4
    ecall
    li   a7, 10
    ecall

# print_menu() -> prints header, active file names, and menu options
print_menu:
    li   a7, 4
    la   a0, msg_menu_header
    ecall

    la   a0, msg_input_file
    ecall
    bnez s0, print_in_name
    la   a0, msg_file_none
    j    print_in_done
print_in_name:
    la   a0, in_filename_buf
print_in_done:
    ecall

    la   a0, msg_output_file
    ecall
    bnez s5, print_out_name
    la   a0, msg_file_none
    j    print_out_done
print_out_name:
    la   a0, out_filename_buf
print_out_done:
    ecall

    la   a0, msg_menu_body
    ecall
    ret

# read_menu_choice() -> a0: valid option (0..7), or -1 on invalid input
read_menu_choice:
    la   a0, choice_buf
    li   a1, 16
    li   a7, 8
    ecall

    la   t0, choice_buf
    lbu  t1, 0(t0)
    lbu  t2, 1(t0)

    li   t3, 10                     # '\n'
    beq  t2, t3, check_digit
    li   t3, 13                     # '\r'
    beq  t2, t3, check_digit
    beqz t2, check_digit            # '\0'
    j    invalid_choice

check_digit:
    li   t3, 48                     # '0'
    blt  t1, t3, invalid_choice
    li   t3, 55                     # '7'
    bgt  t1, t3, invalid_choice

    addi a0, t1, -48
    ret

invalid_choice:
    la   a0, msg_err_choice
    li   a7, 4
    ecall
    li   a0, -1
    ret

# ======================== 2. FILE I/O HANDLERS ========================

do_load_file:
    jal  load_file
    bltz a0, menu_loop
    mv   s0, a0
    j    menu_loop

# load_file() -> a0: count of loaded integers (0..10000), or -1 on open error
load_file:
    addi sp, sp, -28
    sw   ra, 24(sp)
    sw   s1, 20(sp)                 # fd
    sw   s2, 16(sp)                 # count
    sw   s3, 12(sp)                 # val
    sw   s4, 8(sp)                  # in_num
    sw   s5, 4(sp)                  # is_neg
    sw   s6, 0(sp)                  # truncated

    la   a0, msg_enter_in_file
    li   a7, 4
    ecall

    la   a0, filename_buf
    li   a1, 256
    li   a7, 8
    ecall

    la   a0, filename_buf
    jal  strip_newline

    la   a0, filename_buf
    li   a1, 0                      # Read-only
    li   a7, 1024
    ecall
    bltz a0, load_open_err
    mv   s1, a0

    la   a0, filename_buf
    la   a1, in_filename_buf
    jal  copy_str

    li   s2, 0
    li   s3, 0
    li   s4, 0
    li   s5, 0
    li   s6, 0

load_read_chunk:
    mv   a0, s1
    la   a1, io_buf
    li   a2, 4096
    li   a7, 63
    ecall
    blez a0, load_eof

    la   t0, io_buf
    add  t1, t0, a0

load_parse_loop:
    bge  t0, t1, load_read_chunk
    lbu  t2, 0(t0)

    li   t3, 45                     # '-'
    bne  t2, t3, load_check_digit
    bnez s4, load_non_digit
    li   s5, 1
    j    load_next_char

load_check_digit:
    li   t3, 48
    blt  t2, t3, load_non_digit
    li   t3, 57
    bgt  t2, t3, load_non_digit

    li   t3, 10
    mul  s3, s3, t3
    addi t2, t2, -48
    add  s3, s3, t2
    li   s4, 1
    j    load_next_char

load_non_digit:
    beqz s4, load_reset_sign

    li   t3, 10000
    bge  s2, t3, load_set_truncated

    beqz s5, load_store_num
    sub  s3, zero, s3

load_store_num:
    la   t4, orig_arr
    slli t5, s2, 2
    add  t4, t4, t5
    sw   s3, 0(t4)
    addi s2, s2, 1

    li   s3, 0
    li   s4, 0

load_reset_sign:
    li   s5, 0

load_next_char:
    addi t0, t0, 1
    j    load_parse_loop

load_eof:
    # Handle last number if file ends without trailing space
    beqz s4, load_close_file
    li   t3, 10000
    bge  s2, t3, load_set_truncated

    beqz s5, load_store_last
    neg  s3, s3

load_store_last:
    la   t4, orig_arr
    slli t5, s2, 2
    add  t4, t4, t5
    sw   s3, 0(t4)
    addi s2, s2, 1
    j    load_close_file

load_set_truncated:
    li   s6, 1

load_close_file:
    mv   a0, s1
    li   a7, 57
    ecall

    beqz s6, load_check_empty
    la   a0, msg_warn_truncated
    li   a7, 4
    ecall

load_check_empty:
    bnez s2, load_print_ok
    la   a0, msg_err_empty_file
    li   a7, 4
    ecall
    li   a0, 0
    j    load_file_done

load_print_ok:
    la   a0, msg_load_ok
    li   a7, 4
    ecall
    mv   a0, s2
    li   a7, 1
    ecall
    la   a0, msg_newline
    li   a7, 4
    ecall

    mv   a0, s2
    j    load_file_done

load_open_err:
    la   a0, msg_err_open_read
    li   a7, 4
    ecall
    li   a0, -1

load_file_done:
    lw   s6, 0(sp)
    lw   s5, 4(sp)
    lw   s4, 8(sp)
    lw   s3, 12(sp)
    lw   s2, 16(sp)
    lw   s1, 20(sp)
    lw   ra, 24(sp)
    addi sp, sp, 28
    ret

do_load_save_file:
    jal  load_save_file
    beqz a0, menu_loop
    mv   s5, a0
    j    menu_loop

# load_save_file() -> a0: 1 if output file path is valid, 0 on error
load_save_file:
    addi sp, sp, -8
    sw   ra, 4(sp)
    sw   s1, 0(sp)

    la   a0, msg_enter_out_file
    li   a7, 4
    ecall

    la   a0, filename_buf
    li   a1, 256
    li   a7, 8
    ecall

    la   a0, filename_buf
    jal  strip_newline

    la   a0, filename_buf
    li   a1, 1                      # Write-only check
    li   a7, 1024
    ecall
    bltz a0, load_save_open_err
    mv   s1, a0

    la   a0, filename_buf
    la   a1, out_filename_buf
    jal  copy_str

    mv   a0, s1
    li   a7, 57
    ecall
    j    load_save_file_ok

load_save_open_err:
    la   a0, msg_err_open_write
    li   a7, 4
    ecall
    li   a0, 0
    j    load_save_file_done

load_save_file_ok:
    la   a0, msg_load_save_ok
    li   a7, 4
    ecall
    li   a0, 1

load_save_file_done:
    lw   s1, 0(sp)
    lw   ra, 4(sp)
    addi sp, sp, 8
    ret

# write_output_file() -> writes work_arr[0..s0-1] to out_filename_buf
write_output_file:
    addi sp, sp, -20
    sw   ra, 16(sp)
    sw   s1, 12(sp)                 # fd
    sw   s2, 8(sp)                  # index i
    sw   s3, 4(sp)                  # io_buf length
    sw   s4, 0(sp)                  # n

    mv   s4, s0

    la   a0, out_filename_buf
    li   a1, 1                      # Write-only
    li   a7, 1024
    ecall
    bltz a0, write_open_error
    mv   s1, a0

    li   s2, 0
    li   s3, 0

write_loop:
    bge  s2, s4, write_flush_last

    # Flush when buffer reaches 4080 bytes (leaves room for max 12-byte int)
    li   t0, 4080
    blt  s3, t0, write_convert
    mv   a0, s1
    la   a1, io_buf
    mv   a2, s3
    li   a7, 64
    ecall
    li   s3, 0

write_convert:
    la   t0, work_arr
    slli t1, s2, 2
    add  t0, t0, t1
    lw   a0, 0(t0)

    la   a1, io_buf
    add  a1, a1, s3
    jal  int_to_str
    add  s3, s3, a0

    la   t1, io_buf
    add  t1, t1, s3
    li   t2, 32                     # ' '
    sb   t2, 0(t1)
    addi s3, s3, 1

    addi s2, s2, 1
    j    write_loop

write_flush_last:
    beqz s3, write_close
    mv   a0, s1
    la   a1, io_buf
    mv   a2, s3
    li   a7, 64
    ecall

write_close:
    mv   a0, s1
    li   a7, 57
    ecall

    la   a0, msg_save_ok
    li   a7, 4
    ecall
    j    write_done

write_open_error:
    la   a0, msg_err_open_write
    li   a7, 4
    ecall

write_done:
    lw   s4, 0(sp)
    lw   s3, 4(sp)
    lw   s2, 8(sp)
    lw   s1, 12(sp)
    lw   ra, 16(sp)
    addi sp, sp, 20
    ret

# ======================== 3. UTILITY FUNCTIONS ========================

# copy_str(a0 = src, a1 = dst) -> copies null-terminated string
copy_str:
    mv   t0, a0
    mv   t1, a1
copy_str_loop:
    lbu  t2, 0(t0)
    sb   t2, 0(t1)
    beqz t2, copy_str_done
    addi t0, t0, 1
    addi t1, t1, 1
    j    copy_str_loop
copy_str_done:
    ret

# strip_newline(a0 = str) -> removes trailing '\n' or '\r'
strip_newline:
    mv   t0, a0
strip_loop:
    lbu  t1, 0(t0)
    beqz t1, strip_done
    li   t2, 10
    beq  t1, t2, strip_replace
    li   t2, 13
    beq  t1, t2, strip_replace
    addi t0, t0, 1
    j    strip_loop
strip_replace:
    sb   zero, 0(t0)
strip_done:
    ret

# copy_array() -> copies s0 elements from orig_arr to work_arr
copy_array:
    la   t0, orig_arr
    la   t1, work_arr
    li   t2, 0
copy_array_loop:
    bge  t2, s0, copy_arr_done
    lw   t3, 0(t0)
    sw   t3, 0(t1)
    addi t0, t0, 4
    addi t1, t1, 4
    addi t2, t2, 1
    j    copy_array_loop
copy_arr_done:
    ret

# verify_sorted() -> a0: 1 if work_arr is sorted ascending, 0 otherwise
verify_sorted:
    li   t5, 1
    ble  s0, t5, verify_sorted_ok

    la   t0, work_arr
    lw   t6, 0(t0)
    li   t1, 1
verify_sorted_loop:
    bge  t1, s0, verify_sorted_ok
    slli t2, t1, 2
    add  t2, t0, t2
    lw   t3, 0(t2)
    bgt  t6, t3, verify_sorted_failed
    mv   t6, t3
    addi t1, t1, 1
    j    verify_sorted_loop

verify_sorted_ok:
    la   a0, msg_verify_ok
    li   a7, 4
    ecall
    li   a0, 1
    ret

verify_sorted_failed:
    la   a0, msg_verify_fail
    li   a7, 4
    ecall
    li   a0, 0
    ret

# int_to_str(a0 = value, a1 = dst_buf) -> a0: number of ASCII bytes written
int_to_str:
    mv   t0, a0
    mv   t1, a1
    li   t5, 0                      # total length

    bgez t0, its_positive
    li   t2, 45                     # '-'
    sb   t2, 0(t1)
    addi t1, t1, 1
    addi t5, t5, 1
    sub  t0, zero, t0

its_positive:
    la   t2, num_str_buf
    li   t3, 0                      # digit count
    li   t4, 10

its_div_loop:
    remu t6, t0, t4                 # Unsigned division handles INT_MIN safely
    divu t0, t0, t4
    addi t6, t6, 48
    sb   t6, 0(t2)
    addi t2, t2, 1
    addi t3, t3, 1
    bnez t0, its_div_loop

    add  t5, t5, t3

its_rev_loop:
    addi t2, t2, -1
    lbu  t6, 0(t2)
    sb   t6, 0(t1)
    addi t1, t1, 1
    addi t3, t3, -1
    bnez t3, its_rev_loop

    mv   a0, t5
    ret

# ======================== 4. SORTING ALGORITHMS ========================

# bubble_sort(a0 = arr, a1 = n) -> sorts ascending with early-exit flag
bubble_sort:
    addi sp, sp, -12
    sw   ra, 8(sp)
    sw   s1, 4(sp)
    sw   s0, 0(sp)

    mv   s0, a0
    mv   s1, a1
    addi t0, s1, -1
    li   t1, 0

bubble_sort_outer_loop:
    bge  t1, t0, bubble_sort_done
    li   a1, 0                      # swapped = 0
    sub  a0, t0, t1
    li   t2, 0

bubble_sort_inner_loop:
    slli t3, t2, 2
    add  t3, t3, s0
    lw   t4, 0(t3)
    lw   t5, 4(t3)
    bge  t5, t4, bubble_no_swap

    li   a1, 1                      # swapped = 1
    sw   t5, 0(t3)
    sw   t4, 4(t3)

bubble_no_swap:
    addi t2, t2, 1
    blt  t2, a0, bubble_sort_inner_loop

    beqz a1, bubble_sort_done
    addi t1, t1, 1
    j    bubble_sort_outer_loop

bubble_sort_done:
    lw   s0, 0(sp)
    lw   s1, 4(sp)
    lw   ra, 8(sp)
    addi sp, sp, 12
    ret

# selection_sort(a0 = arr, a1 = n) -> selects minimum each pass and swaps once
selection_sort:
    addi t0, a1, -1
    blez t0, selection_sort_done
    li   t1, 0

selection_sort_outer_loop:
    mv   t3, t1                     # min_idx
    slli t5, t1, 2
    add  t5, t5, a0
    lw   t4, 0(t5)                  # min_val
    addi t2, t1, 1

selection_sort_inner_loop:
    slli t5, t2, 2
    add  t5, t5, a0
    lw   t6, 0(t5)
    bge  t6, t4, selection_sort_inner_loop_next
    mv   t3, t2
    mv   t4, t6

selection_sort_inner_loop_next:
    addi t2, t2, 1
    blt  t2, a1, selection_sort_inner_loop

    beq  t3, t1, selection_sort_outer_loop_next
    slli t5, t1, 2
    add  t5, t5, a0
    lw   t6, 0(t5)
    sw   t4, 0(t5)

    slli t5, t3, 2
    add  t5, t5, a0
    sw   t6, 0(t5)

selection_sort_outer_loop_next:
    addi t1, t1, 1
    blt  t1, t0, selection_sort_outer_loop

selection_sort_done:
    ret

# insertion_sort(a0 = arr, a1 = n) -> inserts each key into sorted left part
insertion_sort:
    li   t0, 1
    ble  a1, t0, insertion_sort_done

insertion_sort_outer_loop:
    slli t3, t0, 2
    add  t3, t3, a0
    lw   t2, 0(t3)                  # key = arr[i]
    addi t1, t0, -1

insertion_sort_inner_loop:
    slli t3, t1, 2
    add  t3, t3, a0
    bltz t1, insertion_sort_outer_loop_next

    lw   t4, 0(t3)
    bge  t2, t4, insertion_sort_outer_loop_next

    sw   t4, 4(t3)
    addi t1, t1, -1
    j    insertion_sort_inner_loop

insertion_sort_outer_loop_next:
    sw   t2, 4(t3)
    addi t0, t0, 1
    blt  t0, a1, insertion_sort_outer_loop

insertion_sort_done:
    ret

# quick_sort(a0 = arr, a1 = n) -> entry wrapper for recursive Quick Sort
quick_sort:
    addi sp, sp, -4
    sw   ra, 0(sp)

    li   t0, 1
    ble  a1, t0, quick_sort_done

    addi a2, a1, -1
    li   a1, 0
    jal  quick_sort_rec

quick_sort_done:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

# quick_sort_rec(a0 = arr, a1 = left, a2 = right) -> Hoare partition sort
quick_sort_rec:
    addi sp, sp, -12
    sw   ra, 8(sp)
    sw   s1, 4(sp)
    sw   s0, 0(sp)

    bge  a1, a2, quick_sort_rec_done

    mv   t0, a1
    mv   t1, a2
    add  t6, t0, t1
    srli t6, t6, 1
    slli t6, t6, 2
    add  t6, t6, a0
    lw   t2, 0(t6)                  # pivot = arr[mid]

quick_sort_rec_loop:
quick_sort_rec_loop_i:
    slli t3, t0, 2
    add  t3, t3, a0
    lw   t4, 0(t3)
    bge  t4, t2, quick_sort_rec_loop_j
    addi t0, t0, 1
    j    quick_sort_rec_loop_i

quick_sort_rec_loop_j:
    slli t5, t1, 2
    add  t5, t5, a0
    lw   t6, 0(t5)
    ble  t6, t2, quick_sort_rec_check_swap
    addi t1, t1, -1
    j    quick_sort_rec_loop_j

quick_sort_rec_check_swap:
    bgt  t0, t1, quick_sort_rec_loop_next
    sw   t4, 0(t5)
    sw   t6, 0(t3)
    addi t0, t0, 1
    addi t1, t1, -1

quick_sort_rec_loop_next:
    bge  t1, t0, quick_sort_rec_loop

    mv   s0, t0                     # Save i
    mv   s1, a2                     # Save right

    blt  a1, t1, quick_sort_rec_left
    blt  t0, a2, quick_sort_rec_right
    j    quick_sort_rec_done

quick_sort_rec_left:
    mv   a2, t1
    jal  quick_sort_rec

quick_sort_rec_right:
    mv   a1, s0
    mv   a2, s1
    jal  quick_sort_rec

quick_sort_rec_done:
    lw   s0, 0(sp)
    lw   s1, 4(sp)
    lw   ra, 8(sp)
    addi sp, sp, 12
    ret

# merge_sort(a0 = arr, a1 = n) -> entry wrapper for recursive Merge Sort
merge_sort:
    addi sp, sp, -4
    sw   ra, 0(sp)

    li   t0, 1
    ble  a1, t0, merge_sort_done

    addi a2, a1, -1
    li   a1, 0
    jal  merge_sort_rec

merge_sort_done:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

# merge_sort_rec(a0 = arr, a1 = left, a2 = right) -> divides and merges recursively
merge_sort_rec:
    bge  a1, a2, merge_rec_ret

    addi sp, sp, -16
    sw   ra, 12(sp)
    sw   s0, 8(sp)                  # left
    sw   s1, 4(sp)                  # mid
    sw   s2, 0(sp)                  # right

    mv   s0, a1
    mv   s2, a2
    add  s1, s0, s2
    srli s1, s1, 1

    mv   a1, s0
    mv   a2, s1
    jal  merge_sort_rec

    addi a1, s1, 1
    mv   a2, s2
    jal  merge_sort_rec

    mv   a1, s0
    mv   a2, s1
    mv   a3, s2
    jal  merge

    lw   s2, 0(sp)
    lw   s1, 4(sp)
    lw   s0, 8(sp)
    lw   ra, 12(sp)
    addi sp, sp, 16
merge_rec_ret:
    ret

# merge(a0 = arr, a1 = left, a2 = mid, a3 = right) -> merges two halves via merge_buf
merge:
    mv   t0, a1                     # i = left
    addi t1, a2, 1                  # j = mid + 1
    mv   t2, a1                     # k = left
    la   t3, merge_buf

merge_both_loop:
    bgt  t0, a2, merge_right_rest
    bgt  t1, a3, merge_left_rest

    slli t4, t0, 2
    add  t4, a0, t4
    lw   t5, 0(t4)

    slli t4, t1, 2
    add  t4, a0, t4
    lw   t6, 0(t4)

    bgt  t5, t6, merge_take_right

    slli t4, t2, 2
    add  t4, t3, t4
    sw   t5, 0(t4)
    addi t0, t0, 1
    addi t2, t2, 1
    j    merge_both_loop

merge_take_right:
    slli t4, t2, 2
    add  t4, t3, t4
    sw   t6, 0(t4)
    addi t1, t1, 1
    addi t2, t2, 1
    j    merge_both_loop

merge_left_rest:
    bgt  t0, a2, merge_copy_back
    slli t4, t0, 2
    add  t4, a0, t4
    lw   t5, 0(t4)
    slli t4, t2, 2
    add  t4, t3, t4
    sw   t5, 0(t4)
    addi t0, t0, 1
    addi t2, t2, 1
    j    merge_left_rest

merge_right_rest:
    bgt  t1, a3, merge_copy_back
    slli t4, t1, 2
    add  t4, a0, t4
    lw   t6, 0(t4)
    slli t4, t2, 2
    add  t4, t3, t4
    sw   t6, 0(t4)
    addi t1, t1, 1
    addi t2, t2, 1
    j    merge_right_rest

merge_copy_back:
    mv   t2, a1
merge_copy_loop:
    bgt  t2, a3, merge_done
    slli t4, t2, 2
    add  t5, t3, t4
    lw   t6, 0(t5)
    add  t5, a0, t4
    sw   t6, 0(t5)
    addi t2, t2, 1
    j    merge_copy_loop

merge_done:
    ret