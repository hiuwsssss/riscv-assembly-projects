/*
    Nay làm xong đoạn kiểm tra có đọc được file hay không

    Việc cần làm tiếp:
        Tiếp tục cho file ouput
        Handle xử lí được đọc các số trong file input...
        Và tiếp tục...
*/

.data

# ======================== MENU & STATUS MESSAGES ========================
msg_menu_header:    .asciz "\n========================================\n   SORTING ALGORITHM BENCHMARK (RARS)\n========================================\n"
msg_current_file:   .asciz "Current file: "
msg_menu_body:
                    .ascii "\n----------------------------------------\n"
                    .ascii "1. Load input file\n"
                    .ascii "2. Bubble Sort\n"
                    .ascii "3. Selection Sort\n"
                    .ascii "4. Insertion Sort\n"
                    .ascii "5. Quick Sort\n"
                    .ascii "6. Merge Sort\n"
                    .ascii "7. Heap Sort\n"
                    .ascii "0. Exit\n"
                    .ascii "----------------------------------------\n"
                    .asciz "Enter your choice (0-7): "

# ======================== INPUT / OUTPUT PROMPTS ========================
msg_enter_in_file:  .asciz "Enter input filename (e.g., input.txt): "
msg_enter_out_file: .asciz "Enter output filename (e.g., output.txt): "
msg_load_ok:        .asciz "[OK] Loaded elements: "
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
name_heap:          .asciz "Heap Sort"

# ======================== STRING & I/O BUFFERS ========================
choice_buf:         .space 16       # Buffer đọc lựa chọn menu (tránh crash ecall 5)
filename_buf:       .space 256
in_filename_buf:    .space 256      # Buffer tên file đầu vào
out_filename_buf:   .space 256      # Buffer tên file kết quả
num_str_buf:        .space 16       # Buffer tạm cho hàm int_to_str (tối đa 12 ký tự)
io_buf:             .space 4096     # Buffer đọc/ghi file theo khối 4 KB

# ======================== JUMP TABLES & ARRAYS (4-BYTE ALIGNED) ========================
.align 2
sort_table:
    .word bubble_sort
    .word selection_sort
    .word insertion_sort
    .word quick_sort
    .word merge_sort
    .word heap_sort

sort_name_table:
    .word name_bubble
    .word name_selection
    .word name_insertion
    .word name_quick
    .word name_merge
    .word name_heap

orig_arr:           .space 40000
work_arr:           .space 40000
merge_buf:          .space 40000

.text
    
main:
    li s0, 0

menu_loop:
    jal print_menu

    jal read_menu_choice
    mv s1, a0

    bltz s1, menu_loop
    beqz s1, exit_program

    li t0, 1
    beq s1, t0, do_load_file

    j menu_loop

exit_program:
    li a7, 4
    la a0, msg_goodbye
    ecall 

    li a7, 10
    ecall

print_menu:

    li a7, 4
    la a0, msg_menu_header
    ecall 

    la a0, msg_current_file
    ecall

    bnez s0, print_loaded_name

    la a0, msg_file_none
    j print_file_name_done

print_loaded_name:
    la a0, in_filename_buf
print_file_name_done:
    ecall

    la a0, msg_menu_body
    ecall

    ret

read_menu_choice:
    la a0, choice_buf
    li a1, 16
    li a7, 8
    ecall

    la t0, choice_buf
    lbu t1, 0(t0)
    lbu t2, 1(t0)

    li t3, 10                       # '\n'
    beq t2, t3, check_digit
    
    li t3, 13                       # '\r'
    beq t2, t3, check_digit
    
    beqz t2, check_digit            # '\0'

    j invalid_choice

check_digit:
    li t3, 48       # '0'
    blt t1, t3, invalid_choice
    
    li t3, 55       # '7'
    bgt t1, t3, invalid_choice

    addi a0, t1, -48
    ret 

invalid_choice:
    li a7, 4
    la a0, msg_err_choice
    ecall 

    li a0, -1
    ret

do_load_file:
    jal load_file 
    bltz a0, menu_loop

    mv s0, a0
    j menu_loop

load_file:
    addi sp, sp, -4
    sw   ra, 0(sp)

    la   a0, msg_enter_in_file
    li   a7, 4
    ecall

    la   a0, filename_buf
    li   a1, 256
    li   a7, 8
    ecall

    # Xóa \n, \r
    la   a0, filename_buf
    jal  strip_newline

    # 3. Nên mở thử file (ecall 1024) TRƯỚC, mở thành công rồi mới copy_str!
    la   a0, filename_buf
    li   a1, 0                   # Read-only
    li   a7, 1024
    ecall
    bltz a0, load_open_err       # Mở thất bại -> không ghi đè in_filename_buf!

    # (Tạm test mở file thành công: cất fd, chép tên file, đóng file)
    mv   t6, a0                  # Tạm giữ fd (lát đọc chunk sẽ dùng s1)

    la   a0, filename_buf        # Source
    la   a1, in_filename_buf     # Destination
    jal  copy_str

    # Đóng file tạm (lát sẽ thêm vòng lặp ecall 63 ở ngay trước dòng này)
    mv   a0, t6
    li   a7, 57
    ecall

    li   a0, 1                   # Tạm trả về 1 để Current file hiện tên file đã mở!
    j    load_file_done

load_open_err:
    la   a0, msg_err_open_read
    li   a7, 4
    ecall
    li   a0, -1

load_file_done:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

copy_str:
    mv t0, a0   # Source
    mv t1, a1   # Destination
copy_str_loop:
    lbu t2, 0(t0)
    sb t2, 0(t1)

    beqz t2, copy_str_done

    addi t0, t0, 1
    addi t1, t1, 1
    j copy_str_loop

copy_str_done:
ret 

strip_newline:
    mv t0, a0
strip_loop:
    lbu t1, 0(t0)
    beqz t1, strip_done

    li t2, 10
    beq t1, t2, strip_replace

    li t2, 13
    beq t1, t2, strip_replace

    addi t0, t0, 1
    j strip_loop

strip_replace:
    sb zero, 0(t0)

strip_done:
    ret

bubble_sort:
selection_sort:
insertion_sort:
quick_sort:
merge_sort:
heap_sort: