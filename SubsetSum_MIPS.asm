
# Public entry point : load_input   (returns $v0 = status, 0 = OK)
# Public data labels : target, count, array, status
# Integrated program: input validation, subset-sum algorithm, output file
#
# MARS settings required (both are the defaults):
#   Settings -> "Delayed branching"                 : OFF
#   Settings -> "Permit extended (pseudo) instr."   : ON
###############################################################################

        .globl main
        .globl load_input
        .globl target, count, array, status

# ---------------------------- constants -------------------------------------
        .eqv FILENAME_MAX 256      # size of filename buffer (255 chars + NUL)
        .eqv BUF_SIZE     4096     # max bytes we accept from the file
        .eqv MAX_ELEMS    20       # max array elements

        .eqv ST_OK         0       # status codes
        .eqv ST_OPEN       1       # file missing / cannot be opened
        .eqv ST_READ       2       # read syscall failed
        .eqv ST_EMPTY      3       # file has 0 bytes
        .eqv ST_NO_TARGET  4       # no target token (e.g. only whitespace)
        .eqv ST_NO_ELEMS   5       # target present, array empty
        .eqv ST_INVALID    6       # malformed token / bad character
        .eqv ST_OVERFLOW   7       # number outside signed 32-bit range
        .eqv ST_TOO_MANY   8       # more than 20 elements
        .eqv ST_TOO_BIG    9       # file really has more than BUF_SIZE bytes
        .eqv ST_BAD_LINE  10       # extra value on the same line as the target

        .eqv CH_TAB   9            # ASCII codes
        .eqv CH_LF    10
        .eqv CH_CR    13
        .eqv CH_SPACE 32
        .eqv CH_PLUS  43
        .eqv CH_MINUS 45

###############################################################################
.data
# ---- word-sized variables first, so everything is word aligned ----
target:     .word 0                # signed 32-bit target sum
count:      .word 0                # number of valid elements in array
status:     .word 0                # last status code (0 = OK)
bytesRead:  .word 0                # actual bytes returned by syscall 14
array:      .space 80              # 20 words * 4 bytes
errTable:   .word msgOk, msgOpen, msgRead, msgEmpty, msgNoTarget
            .word msgNoElems, msgInvalid, msgOverflow, msgTooMany, msgTooBig
            .word msgBadLine
# OUTPUT FILE DATA
outputFilename: .asciiz  "output.txt"
outputError:    .asciiz "Error: cannot create output file.\n"
outTargetLabel: .asciiz "Target Sum: "
outFound:       .asciiz "Status: Solution Found\n"
outNotFound:    .asciiz "Status: No Solution Exists\n"
outSubsetLabel: .asciiz "Subset: "
outSumLabel:    .asciiz "Subset Sum: "
outNoMessage:   .asciiz "Message: No subset sums to the target value.\n"
outNewline:     .asciiz "\n"
outSpace:       .asciiz " "
outComplete:    .asciiz "Results saved to output.txt.\n"
outWriteError:  .asciiz "Error: failed to write output file.\n"
outputBuffer:   .space 512
outDigits:      .space 10

# ---- byte buffers ----
filename:   .space 256             # FILENAME_MAX
fileBuffer: .space 4097            # BUF_SIZE + 1 (room for NUL terminator)
probeByte:  .space 4               # 1-byte probe: is there data past BUF_SIZE?
# ---- strings ----
promptFile: .asciiz "Enter input file name or full path: "
msgOk:       .asciiz "OK: input loaded successfully.\n"
msgOpen:     .asciiz "Error: file does not exist or cannot be opened.\n"
msgRead:     .asciiz "Error: failed while reading the file.\n"
msgEmpty:    .asciiz "Error: the file is empty.\n"
msgNoTarget: .asciiz "Error: target value is missing.\n"
msgNoElems:  .asciiz "Error: no array elements after the target.\n"
msgInvalid:  .asciiz "Error: invalid character or malformed integer.\n"
msgOverflow: .asciiz "Error: integer outside signed 32-bit range.\n"
msgTooMany:  .asciiz "Error: more than 20 array elements.\n"
msgTooBig:   .asciiz "Error: file too large (limit is 4096 bytes).\n"
msgBadLine:  .asciiz "Error: the target must be alone on the first line.\n"
lblTarget:   .asciiz "target = "
lblCount:    .asciiz "count  = "
lblArray:    .asciiz "array  = ["
lblStatus:   .asciiz "status = "
strComma:    .asciiz ", "
strClose:    .asciiz "]\n"
strNL:       .asciiz "\n"
 
.globl solve_subset_sum
.globl solution_found
.globl selected_mask
.globl solution_sum

solution_found: .word 0
selected_mask:  .word 0
solution_sum:   .word 0

msgSolution:    .asciiz "Solution Found!\n"
msgNoSolution:  .asciiz "No Solution Exists.\n"

p2InvalidMsg: .asciiz "Invalid array size!\n"
p2FoundMsg:   .asciiz "Solution Found!\n"
p2MaskMsg:    .asciiz "Selected Mask: "
p2SubsetMsg:  .asciiz "Subset: "
p2SumMsg:     .asciiz "Subset Sum: "
p2Space:      .asciiz " "
p2NL:         .asciiz "\n"


###############################################################################
.text

main:
        # Load and validate the input file
        jal load_input

        bne $v0, $zero, main_error
        # Find a non-empty subset with the required sum
        jal solve_subset_sum

        # Check returned status
        bltz $v0, solver_test_invalid
        beq $v0, $zero, solver_test_no

        # Print found solution
        jal print_solution
        jal write_output
        j main_exit

solver_test_no:
        la $a0, msgNoSolution
        li $v0, 4
        syscall
        jal write_output
        j main_exit

solver_test_invalid:
        li $v0, 4
        la $a0, p2InvalidMsg
        syscall
        j main_exit

      

main_error:
        move $a0, $v0                   # status code as argument
        jal  print_error
        la   $a0, lblStatus             # also show the numeric status
        li   $v0, 4
        syscall
        lw   $a0, status
        li   $v0, 1
        syscall
        la   $a0, strNL
        li   $v0, 4
        syscall

main_exit:
        li   $v0, 10                    # exit
        syscall

###############################################################################


print_solution:

        addiu $sp, $sp, -24
        sw $s0, 0($sp)
        sw $s1, 4($sp)
        sw $s2, 8($sp)
        sw $s3, 12($sp)
        sw $s4, 16($sp)
        sw $ra, 20($sp)

        # Print solution message
        la $a0, p2FoundMsg
        li $v0, 4
        syscall

        # Print selected mask
        la $a0, p2MaskMsg
        li $v0, 4
        syscall

        lw $a0, selected_mask
        li $v0, 1
        syscall

        la $a0, p2NL
        li $v0, 4
        syscall

        # Print subset label
        la $a0, p2SubsetMsg
        li $v0, 4
        syscall

        # Initialize loop
        li $s0, 0
        lw $s1, count
        lw $s2, selected_mask
        la $s3, array
        li $s4, 0

solver_print_loop:

        bge $s0, $s1, solver_print_done

        # Check current bit
        li $t0, 1
        sllv $t0, $t0, $s0
        and $t1, $s2, $t0

        beq $t1, $zero, solver_print_next

        # Print separator after first element
        beq $s4, $zero, solver_print_value

        la $a0, p2Space
        li $v0, 4
        syscall

solver_print_value:

        li $s4, 1

        lw $a0, 0($s3)
        li $v0, 1
        syscall

solver_print_next:

        addiu $s0, $s0, 1
        addiu $s3, $s3, 4

        j solver_print_loop

solver_print_done:

        # Print newline
        la $a0, p2NL
        li $v0, 4
        syscall

        # Print calculated sum
        la $a0, p2SumMsg
        li $v0, 4
        syscall

        lw $a0, solution_sum
        li $v0, 1
        syscall

        la $a0, p2NL
        li $v0, 4
        syscall

        # Restore registers
        lw $s0, 0($sp)
        lw $s1, 4($sp)
        lw $s2, 8($sp)
        lw $s3, 12($sp)
        lw $s4, 16($sp)
        lw $ra, 20($sp)

        addiu $sp, $sp, 24

        jr $ra

# Method: Bitmask Enumeration
#
# Input:
#   target = target sum
#   count  = number of array elements
#   array  = input integers
#
# Output:
#   $v0 = 1  -> Solution found
#   $v0 = 0  -> No solution
#   $v0 = -1 -> Invalid array size
#
# Memory outputs:
#   solution_found
#   selected_mask
#   solution_sum
###############################################################################

solve_subset_sum:

        # Save registers
        addiu $sp, $sp, -36
        sw $s0, 0($sp)
        sw $s1, 4($sp)
        sw $s2, 8($sp)
        sw $s3, 12($sp)
        sw $s4, 16($sp)
        sw $s5, 20($sp)
        sw $s6, 24($sp)
        sw $s7, 28($sp)
        sw $ra, 32($sp)

        # Clear previous results
        sw $zero, solution_found
        sw $zero, selected_mask
        sw $zero, solution_sum

        # Validate array size
        lw $t0, count

        blez $t0, solver_invalid

        li $t1, 20
        slt $t2, $t1, $t0
        bne $t2, $zero, solver_invalid

        # Calculate total masks = 2^count
        li $t1, 1
        sllv $s1, $t1, $t0

        # FAST CHECK: Does the sum of ALL elements equal the target?
        # This avoids enumerating up to 1,048,575 masks when the full
        # array itself is already a solution (especially for count = 20).
        li $s4, 0                  # 64-bit total: low word
        li $s5, 0                  # 64-bit total: high word
        li $t0, 0                  # array index
        la $t1, array              # array pointer
        lw $s7, target

solver_total_loop:
        lw $t2, count
        bge $t0, $t2, solver_total_check

        lw $t3, 0($t1)             # current signed array element
        move $t4, $s4
        addu $s4, $s4, $t3         # add to low 32 bits
        sltu $t5, $s4, $t4         # carry from low word
        sra $t6, $t3, 31           # sign extension (-1 or 0)
        addu $s5, $s5, $t6
        addu $s5, $s5, $t5         # update high word

        addiu $t0, $t0, 1
        addiu $t1, $t1, 4
        j solver_total_loop

solver_total_check:
        # Compare the 64-bit total with the sign-extended 32-bit target.
        sra $t0, $s7, 31
        bne $s5, $t0, solver_total_not_equal
        bne $s4, $s7, solver_total_not_equal

        # All elements form a solution: mask = (1 << count) - 1.
        addiu $t0, $s1, -1
        sw $t0, selected_mask
        sw $s4, solution_sum
        li $t1, 1
        sw $t1, solution_found
        li $v0, 1
        j solver_exit

solver_total_not_equal:
        # Initialize enumeration if the fast check did not find a solution.
        li $s0, 1                  # First non-empty mask
        la $s6, array

###############################################################################
# OUTER LOOP: Test every possible subset
###############################################################################

solver_outer:

        # Stop when mask reaches 2^count
        slt $t0, $s0, $s1
        beq $t0, $zero, solver_no_solution

        # Initialize 64-bit sum
        li $s4, 0                  # Lower 32 bits
        li $s5, 0                  # Upper 32 bits

        # Initialize inner loop
        li $s2, 0                  # Array index
        li $s3, 1                  # Current bit

        la $t2, array              # Array pointer

###############################################################################
# INNER LOOP: Check selected elements
###############################################################################

solver_inner:

        lw $t0, count
        bge $s2, $t0, solver_check_sum

        # Check whether current bit is selected
        and $t7, $s0, $s3
        beq $t7, $zero, solver_skip

        # Load selected array element
        lw $t3, 0($t2)

        # Add element to 64-bit sum
        move $t4, $s4

        addu $s4, $s4, $t3

        # Detect carry from lower 32 bits
        sltu $t5, $s4, $t4

        # Sign extension of the signed integer
        sra $t6, $t3, 31

        # Update upper 32 bits
        addu $s5, $s5, $t6
        addu $s5, $s5, $t5

###############################################################################
# Move to next array element
###############################################################################

solver_skip:

        sll $s3, $s3, 1

        addiu $t2, $t2, 4

        addiu $s2, $s2, 1

        j solver_inner

###############################################################################
# Compare calculated sum with target
###############################################################################

solver_check_sum:

        # Check whether target is negative
        bltz $s7, solver_negative_target

        # Positive or zero target:
        # Upper 32 bits must equal zero

        bne $s5, $zero, solver_next_mask
        bne $s4, $s7, solver_next_mask

        j solver_found

solver_negative_target:

        # Negative target:
        # Upper 32 bits must equal -1

        li $t0, -1

        bne $s5, $t0, solver_next_mask
        bne $s4, $s7, solver_next_mask

###############################################################################
# Solution found
###############################################################################

solver_found:

        sw $s0, selected_mask
        sw $s4, solution_sum

        li $t0, 1
        sw $t0, solution_found

        li $v0, 1

        j solver_exit

###############################################################################
# Try next subset
###############################################################################

solver_next_mask:

        addiu $s0, $s0, 1

        j solver_outer

###############################################################################
# No solution exists
###############################################################################

solver_no_solution:

        sw $zero, solution_found
        sw $zero, selected_mask
        sw $zero, solution_sum

        li $v0, 0

        j solver_exit

###############################################################################
# Invalid array size
###############################################################################

solver_invalid:

        li $v0, -1

###############################################################################
# Restore registers and return
###############################################################################

solver_exit:

        lw $s0, 0($sp)
        lw $s1, 4($sp)
        lw $s2, 8($sp)
        lw $s3, 12($sp)
        lw $s4, 16($sp)
        lw $s5, 20($sp)
        lw $s6, 24($sp)
        lw $s7, 28($sp)
        lw $ra, 32($sp)

        addiu $sp, $sp, 36

        jr $ra

###############################################################################
        # Main program: load input, solve the problem, and save the result
###############################################################################
# load_input  --  the single entry point for integration
#   in : none
#   out: $v0 = status (0 = OK); target / count / array filled when OK
#   Also stores the status in memory label "status".
###############################################################################
load_input:
        addiu $sp, $sp, -4
        sw    $ra, 0($sp)

        sw    $zero, target             # start from a clean state
        sw    $zero, count
        sw    $zero, bytesRead

        jal   read_filename             # prompt + read + strip newline
        jal   read_file                 # open/read/close -> $v0 status
        bne   $v0, $zero, p1_done       # stop on first error
        jal   parse_input               # parse buffer    -> $v0 status

p1_done:
        sw    $v0, status               # remember status in memory
        lw    $ra, 0($sp)
        addiu $sp, $sp, 4
        jr    $ra

###############################################################################
# read_filename : prompt (syscall 4), read path (syscall 8), strip newline
#   Leaf procedure. Uses $t0, $t1, $a0, $a1, $v0.
###############################################################################
read_filename:
        la   $a0, promptFile
        li   $v0, 4                     # print string
        syscall

        la   $a0, filename              # buffer address
        li   $a1, FILENAME_MAX          # max 255 chars + NUL (no overflow)
        li   $v0, 8                     # read string
        syscall

        la   $t0, filename              # scan for LF / CR / NUL
rfn_loop:
        lb   $t1, 0($t0)
        beq  $t1, $zero, rfn_done       # reached NUL: nothing to strip
        beq  $t1, CH_LF, rfn_cut
        beq  $t1, CH_CR, rfn_cut
        addiu $t0, $t0, 1
        j    rfn_loop
rfn_cut:
        sb   $zero, 0($t0)              # replace newline with NUL
rfn_done:
        jr   $ra                        # return to load_input

###############################################################################
# read_file : open (13), read in a loop until EOF (14), close (16)
#   out: $v0 = status code
#   $s0 = file descriptor, $s1 = total bytes read, $s2 = status to return
#   Reads until syscall 14 returns 0. If the buffer fills up, one extra
#   1-byte read checks whether more data exists (then ST_TOO_BIG); a file of
#   exactly BUF_SIZE bytes is therefore still accepted.
###############################################################################
read_file:
        addiu $sp, $sp, -12
        sw    $s0, 8($sp)
        sw    $s1, 4($sp)
        sw    $s2, 0($sp)

        la   $a0, filename
        li   $a1, 0                     # flags = 0 -> read-only
        li   $a2, 0                     # mode ignored
        li   $v0, 13
        syscall
        bltz $v0, rf_open_err           # negative fd -> cannot open
        move $s0, $v0                   # $s0 = file descriptor
        li   $s1, 0                     # total bytes read so far
        li   $s2, ST_OK                 # status returned after closing

rf_loop:
        li   $t0, BUF_SIZE
        subu $a2, $t0, $s1              # space left (never over-reads buffer)
        beq  $a2, $zero, rf_probe       # buffer full -> is there more data?
        move $a0, $s0
        la   $a1, fileBuffer
        addu $a1, $a1, $s1              # continue where the last read stopped
        li   $v0, 14
        syscall
        bltz $v0, rf_read_err           # negative -> read error
        beq  $v0, $zero, rf_eof         # 0 -> end of file
        addu $s1, $s1, $v0              # add the bytes actually delivered
        j    rf_loop

rf_probe:
        move $a0, $s0
        la   $a1, probeByte
        li   $a2, 1
        li   $v0, 14
        syscall
        bltz $v0, rf_read_err
        beq  $v0, $zero, rf_eof         # nothing more: file fits exactly
        li   $s2, ST_TOO_BIG            # more data exists -> refuse (no truncation)
        j    rf_close

rf_read_err:
        li   $s2, ST_READ
        j    rf_close

rf_eof:
        sw   $s1, bytesRead             # record actual byte count
        bne  $s1, $zero, rf_terminate
        li   $s2, ST_EMPTY
        j    rf_close
rf_terminate:
        la   $t1, fileBuffer            # NUL-terminate right after the data
        addu $t1, $t1, $s1
        sb   $zero, 0($t1)

rf_close:
        move $a0, $s0                   # always close, whatever happened
        li   $v0, 16
        syscall
        move $v0, $s2
        j    rf_exit

rf_open_err:
        li   $v0, ST_OPEN

rf_exit:
        lw   $s0, 8($sp)
        lw   $s1, 4($sp)
        lw   $s2, 0($sp)
        addiu $sp, $sp, 12
        jr   $ra

###############################################################################
# parse_input : turn fileBuffer text into target, array[], count
#   out: $v0 = status code
#   $s0 = cursor, $s1 = end pointer, $s2 = elements stored so far
###############################################################################
parse_input:
        addiu $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)
        sw    $s1, 4($sp)
        sw    $s2, 0($sp)

        la    $s0, fileBuffer           # cursor
        lw    $t0, bytesRead
        addu  $s1, $s0, $t0             # end = buffer + bytesRead
        li    $s2, 0                    # element counter

        # ---------- first token = target ----------
        move  $a0, $s0
        jal   skip_ws
        move  $s0, $v0
        bgeu  $s0, $s1, pi_no_target    # only whitespace in file

        move  $a0, $s0
        jal   parse_int                 # $v0=value $v1=status $a0=new cursor
        bne   $v1, $zero, pi_fail
        sw    $v0, target
        move  $s0, $a0

        # target must be alone on line 1: allow only spaces/tabs, then LF/CR/end
pi_eol:
        lb    $t0, 0($s0)
        beq   $t0, CH_SPACE, pi_eol_next
        beq   $t0, CH_TAB,   pi_eol_next
        beq   $t0, CH_LF,    pi_eol_ok
        beq   $t0, CH_CR,    pi_eol_ok
        beq   $t0, $zero,    pi_eol_ok
        li    $v0, ST_BAD_LINE          # another value follows the target
        j     pi_exit
pi_eol_next:
        addiu $s0, $s0, 1
        j     pi_eol
pi_eol_ok:

        # ---------- remaining tokens = array ----------
pi_loop:
        move  $a0, $s0
        jal   skip_ws
        move  $s0, $v0
        bgeu  $s0, $s1, pi_finish       # end of data

        li    $t0, MAX_ELEMS
        bge   $s2, $t0, pi_too_many     # a 21st token exists

        move  $a0, $s0
        jal   parse_int
        bne   $v1, $zero, pi_fail
        move  $s0, $a0                  # cursor after token

        la    $t0, array
        sll   $t1, $s2, 2               # index * 4
        addu  $t0, $t0, $t1
        sw    $v0, 0($t0)               # array[count] = value
        addiu $s2, $s2, 1
        j     pi_loop

pi_finish:
        beq   $s2, $zero, pi_no_elems
        sw    $s2, count
        li    $v0, ST_OK
        j     pi_exit

pi_fail:      move $v0, $v1             # propagate parse_int status
              j    pi_exit
pi_no_target: li   $v0, ST_NO_TARGET
              j    pi_exit
pi_no_elems:  li   $v0, ST_NO_ELEMS
              j    pi_exit
pi_too_many:  li   $v0, ST_TOO_MANY

pi_exit:
        lw    $ra, 12($sp)
        lw    $s0, 8($sp)
        lw    $s1, 4($sp)
        lw    $s2, 0($sp)
        addiu $sp, $sp, 16
        jr    $ra

###############################################################################
# skip_ws : skip space, TAB, LF, CR
#   in : $a0 = pointer     out: $v0 = pointer to first non-whitespace byte
#   Leaf. (Modifies $a0 and $t0.)
###############################################################################
skip_ws:
sw_loop:
        lb   $t0, 0($a0)
        beq  $t0, CH_SPACE, sw_next
        beq  $t0, CH_TAB,   sw_next
        beq  $t0, CH_LF,    sw_next
        beq  $t0, CH_CR,    sw_next
        move $v0, $a0
        jr   $ra
sw_next:
        addiu $a0, $a0, 1
        j    sw_loop

###############################################################################
# parse_int : convert ONE ASCII token to a signed 32-bit integer
#   in : $a0 = pointer to first character of the token
#   out: $v0 = value, $v1 = status (ST_OK / ST_INVALID / ST_OVERFLOW)
#        $a0 = pointer to the delimiter that ended the token
#   Algorithm: optional sign, then acc = acc*10 + digit.
#   acc is the UNSIGNED magnitude (max 2147483648 = 0x80000000), so every
#   comparison on it uses sltu. Negation at the end gives -2147483648 safely.
#   $t0=acc  $t1=negative flag  $t2=digit count  $t3=char  $t5=digit value
###############################################################################
parse_int:
        li   $t0, 0
        li   $t1, 0
        li   $t2, 0

        lb   $t3, 0($a0)
        beq  $t3, CH_MINUS, pn_neg
        beq  $t3, CH_PLUS,  pn_skip
        j    pn_loop
pn_neg:
        li   $t1, 1                     # remember the minus sign
pn_skip:
        addiu $a0, $a0, 1               # consume the sign character

pn_loop:
        lb   $t3, 0($a0)
        beq  $t3, $zero,    pn_end      # token ends at NUL / whitespace
        beq  $t3, CH_SPACE, pn_end
        beq  $t3, CH_TAB,   pn_end
        beq  $t3, CH_LF,    pn_end
        beq  $t3, CH_CR,    pn_end

        addiu $t5, $t3, -48             # digit = char - '0'
        sltiu $t6, $t5, 10              # unsigned test: 0..9 only
        beq  $t6, $zero, pn_invalid     # also rejects bytes >127 (negative lb)

        # ----- overflow check BEFORE multiplying -----
        li   $t6, 214748364             # (2^31 - 8) / 10
        sltu $t7, $t6, $t0              # limit < acc ?
        bne  $t7, $zero, pn_overflow    # acc*10 would exceed 2^31
        bne  $t0, $t6, pn_accum         # acc < limit: always safe
        sltiu $t7, $t5, 8               # acc == limit: digit 0..7 is safe
        bne  $t7, $zero, pn_accum
        li   $t8, 8
        bne  $t5, $t8, pn_overflow      # digit 9 -> overflow
        beq  $t1, $zero, pn_overflow    # digit 8 allowed only if negative

pn_accum:
        li   $t8, 10
        mul  $t0, $t0, $t8              # acc = acc * 10
        addu $t0, $t0, $t5              # acc = acc + digit
        addiu $t2, $t2, 1               # digit count
        addiu $a0, $a0, 1               # next character
        j    pn_loop

pn_end:
        beq  $t2, $zero, pn_invalid     # "-" or "+" alone, or empty token
        move $v0, $t0
        beq  $t1, $zero, pn_ret
        subu $v0, $zero, $t0            # apply minus sign
pn_ret:
        li   $v1, ST_OK
        jr   $ra
pn_invalid:
        li   $v1, ST_INVALID
        jr   $ra
pn_overflow:
        li   $v1, ST_OVERFLOW
        jr   $ra

###############################################################################
# print_error : print message for a status code
#   in : $a0 = status (0..10)      Leaf.
###############################################################################
print_error:
        la   $t0, errTable
        sll  $t1, $a0, 2                # word index * 4
        addu $t0, $t0, $t1
        lw   $a0, 0($t0)                # address of the message string
        li   $v0, 4
        syscall
        jr   $ra

###############################################################################
# test_print : TEMPORARY - delete (or keep unused) after integration
###############################################################################
test_print:
        addiu $sp, $sp, -8
        sw    $s0, 4($sp)
        sw    $s1, 0($sp)

        la   $a0, msgOk
        li   $v0, 4
        syscall

        la   $a0, lblTarget
        li   $v0, 4
        syscall
        lw   $a0, target
        li   $v0, 1
        syscall
        la   $a0, strNL
        li   $v0, 4
        syscall

        la   $a0, lblCount
        li   $v0, 4
        syscall
        lw   $a0, count
        li   $v0, 1
        syscall
        la   $a0, strNL
        li   $v0, 4
        syscall

        la   $a0, lblArray
        li   $v0, 4
        syscall
        lw   $s1, count
        li   $s0, 0                     # index i
tp_loop:
        bge  $s0, $s1, tp_end
        beq  $s0, $zero, tp_nocomma
        la   $a0, strComma
        li   $v0, 4
        syscall
tp_nocomma:
        la   $t0, array
        sll  $t1, $s0, 2
        addu $t0, $t0, $t1
        lw   $a0, 0($t0)                # array[i]
        li   $v0, 1
        syscall
        addiu $s0, $s0, 1
        j    tp_loop
tp_end:
        la   $a0, strClose
        li   $v0, 4
        syscall

        lw   $s0, 4($sp)
        lw   $s1, 0($sp)
        addiu $sp, $sp, 8
        jr   $ra

###############################################################################
# OUTPUT FILE HANDLING
# write_output returns $v0 = 0 on success, -1 on an output error.
# Builds the result as ASCII in outputBuffer, then writes it with syscall 15.
###############################################################################
write_output:
        addiu $sp, $sp, -32
        sw $s0, 0($sp)
        sw $s1, 4($sp)
        sw $s2, 8($sp)
        sw $s3, 12($sp)
        sw $s4, 16($sp)
        sw $s5, 20($sp)
        sw $ra, 28($sp)

        # Start building the output string.
        la $s1, outputBuffer

        # Target Sum: <target>
        la $a0, outTargetLabel
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

        lw $a0, target
        move $a1, $s1
        jal out_append_int
        move $s1, $v0

        la $a0, outNewline
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

        # Choose the correct output for the solver result.
        lw $t0, solution_found
        beq $t0, $zero, out_no_solution

        la $a0, outFound
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

        la $a0, outSubsetLabel
        move $a1, $s1
        jal out_append_string
        move $s1, $v0
        # Read the subset selected by the solver
        lw $s2, count
        lw $s3, selected_mask
        la $s4, array
        li $s5, 0                  # 0 = no element written yet

out_subset_loop:
        beq $s2, $zero, out_subset_done
        andi $t0, $s3, 1
        beq $t0, $zero, out_subset_next

        # Place a space between elements, not before the first.
        beq $s5, $zero, out_subset_value
        la $a0, outSpace
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

out_subset_value:
        lw $a0, 0($s4)
        move $a1, $s1
        jal out_append_int
        move $s1, $v0
        li $s5, 1

out_subset_next:
        srl $s3, $s3, 1           # examine the next mask bit
        addiu $s4, $s4, 4         # move to next array integer
        addiu $s2, $s2, -1
        j out_subset_loop

out_subset_done:
        la $a0, outNewline
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

        la $a0, outSumLabel
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

        lw $a0, solution_sum
        move $a1, $s1
        jal out_append_int
        move $s1, $v0

        la $a0, outNewline
        move $a1, $s1
        jal out_append_string
        move $s1, $v0
        j out_save_file

out_no_solution:
        la $a0, outNotFound
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

        la $a0, outNoMessage
        move $a1, $s1
        jal out_append_string
        move $s1, $v0

out_save_file:
        # Terminate the buffer, but do not include NUL in the file.
        sb $zero, 0($s1)
        la $t0, outputBuffer
        subu $s2, $s1, $t0        # number of bytes to write

        # Open output.txt in write mode.
        la $a0, outputFilename
        li $a1, 1
        li $a2, 0
        li $v0, 13
        syscall
        bltz $v0, output_open_error
        move $s0, $v0             # save file descriptor

        # Write the formatted result.
        move $a0, $s0
        la $a1, outputBuffer
        move $a2, $s2
        li $v0, 15
        syscall
        bne $v0, $s2, output_write_error

        # Close the file and report success.
        move $a0, $s0
        li $v0, 16
        syscall

        la $a0, outComplete
        li $v0, 4
        syscall
        li $v0, 0
        j output_exit

output_write_error:
        # Close an opened file even when writing fails.
        move $a0, $s0
        li $v0, 16
        syscall
        la $a0, outWriteError
        j output_report_error

output_open_error:
        la $a0, outputError

output_report_error:
        li $v0, 4
        syscall
        li $v0, -1

output_exit:
        lw $s0, 0($sp)
        lw $s1, 4($sp)
        lw $s2, 8($sp)
        lw $s3, 12($sp)
        lw $s4, 16($sp)
        lw $s5, 20($sp)
        lw $ra, 28($sp)
        addiu $sp, $sp, 32
        jr $ra

###############################################################################
# out_append_string: copy an ASCII string without its NUL terminator.
# $a0 = source string, $a1 = output cursor
# $v0 = updated output cursor
###############################################################################
out_append_string:
        lb $t0, 0($a0)
        beq $t0, $zero, out_string_done
        sb $t0, 0($a1)
        addiu $a0, $a0, 1
        addiu $a1, $a1, 1
        j out_append_string

out_string_done:
        move $v0, $a1
        jr $ra

###############################################################################
# out_append_int: convert a signed 32-bit integer to decimal ASCII.
# $a0 = integer, $a1 = output cursor
# $v0 = updated output cursor
###############################################################################
out_append_int:
        move $t0, $a0
        bgez $t0, out_int_magnitude

        # Write the minus sign and obtain unsigned magnitude.
        li $t1, 45
        sb $t1, 0($a1)
        addiu $a1, $a1, 1
        subu $t0, $zero, $t0       # also handles -2147483648

out_int_magnitude:
        la $t2, outDigits
        li $t3, 0                 # digit counter
        li $t4, 10

out_int_divide:
        # Digits are obtained from least significant to most significant.
        divu $t0, $t4
        mfhi $t5                  # remainder (digit)
        mflo $t0                  # quotient
        addiu $t5, $t5, 48        # digit -> ASCII
        sb $t5, 0($t2)
        addiu $t2, $t2, 1
        addiu $t3, $t3, 1
        bne $t0, $zero, out_int_divide

out_int_reverse:
        # Copy the digits back in the correct order.
        beq $t3, $zero, out_int_done
        addiu $t2, $t2, -1
        lb $t5, 0($t2)
        sb $t5, 0($a1)
        addiu $a1, $a1, 1
        addiu $t3, $t3, -1
        j out_int_reverse

out_int_done:
        move $v0, $a1
        jr $ra
