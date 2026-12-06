# build.tcl : creates and compiles the DE0-Nano self-test project.
#
# Usage (Command Prompt, inside board\quartus):
#   quartus_sh -t build.tcl              -> W = 32, N = 3, all five IPs
#   quartus_sh -t build.tcl W N EN       -> e.g.  quartus_sh -t build.tcl 64 5 31
#
#   W  : operand width of the four mul/div IPs (8, 16, 32, 64, 128)
#   N  : matrix size (2, 3, 5, 7)
#   EN : which IPs to build, sum of  1 shift-add, 2 Booth, 4 restoring, 8 SRT, 16 matrix
#
# Output: board_w<W>_n<N>_en<EN>/output_files/board_w<W>_n<N>_en<EN>.sof

set W  32
set N  3
set EN 31
if {[llength $quartus(args)] >= 1} { set W  [lindex $quartus(args) 0] }
if {[llength $quartus(args)] >= 2} { set N  [lindex $quartus(args) 1] }
if {[llength $quartus(args)] >= 3} { set EN [lindex $quartus(args) 2] }

set here [file normalize [file dirname [info script]]]
set root [file normalize [file join $here .. ..]]
set name "board_w${W}_n${N}_en${EN}"

# ---- source files (packages first) ----
set ip_files {
    "Shift Add Multiplier/rtl/mul_pkg.sv"
    "Restoring Divider/rtl/div_pkg.sv"
    "SRT Divider/rtl/srt_pkg.sv"
    "Shift Add Multiplier/rtl/mul_ctrl.sv"
    "Shift Add Multiplier/rtl/mul_datapath.sv"
    "Shift Add Multiplier/rtl/mul_top.sv"
    "Booth Multiplier/rtl/booth_compressor_3to2.sv"
    "Booth Multiplier/rtl/booth_encoder.sv"
    "Booth Multiplier/rtl/booth_group_encoder.sv"
    "Booth Multiplier/rtl/booth_pp_gen.sv"
    "Booth Multiplier/rtl/booth_pp_align.sv"
    "Booth Multiplier/rtl/booth_neg_align.sv"
    "Booth Multiplier/rtl/booth_reduce_tree.sv"
    "Booth Multiplier/rtl/booth_multiplier_tree_recursive.sv"
    "Booth Multiplier/rtl/booth_mul_unsigned.sv"
    "Restoring Divider/rtl/div_ctrl.sv"
    "Restoring Divider/rtl/div_datapath.sv"
    "Restoring Divider/rtl/div_top.sv"
    "SRT Divider/rtl/lzc.sv"
    "SRT Divider/rtl/srt_qsel.sv"
    "SRT Divider/rtl/srt_ctrl.sv"
    "SRT Divider/rtl/srt_datapath.sv"
    "SRT Divider/rtl/srt_top.sv"
    "Matrix Multiplier Maximum Performance/parametrized/rtl/pe.sv"
    "Matrix Multiplier Maximum Performance/parametrized/rtl/array_top.sv"
    "Matrix Multiplier Maximum Performance/parametrized/rtl/skew_top.sv"
    "Matrix Multiplier Maximum Performance/parametrized/rtl/matmul_ctrl.sv"
    "Matrix Multiplier Maximum Performance/parametrized/rtl/systolic_matmul.sv"
    "board/rtl/reset_sync.sv"
    "board/rtl/xorshift64.sv"
    "board/rtl/stim_gen.sv"
    "board/rtl/test_ctrl.sv"
    "board/rtl/mul_check.sv"
    "board/rtl/div_check.sv"
    "board/rtl/booth_wrap.sv"
    "board/rtl/harness_mul.sv"
    "board/rtl/harness_div.sv"
    "board/rtl/mm_harness.sv"
    "board/rtl/board_top.sv"
}

load_package flow

file mkdir [file join $here $name]
cd [file join $here $name]

project_new $name -overwrite
set_global_assignment -name FAMILY "Cyclone IV E"
set_global_assignment -name DEVICE EP4CE22F17C6
set_global_assignment -name TOP_LEVEL_ENTITY board_top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL
set_global_assignment -name RESERVE_ALL_UNUSED_PINS "AS INPUT TRI-STATED"
set_global_assignment -name SDC_FILE [file join $here board.sdc]

foreach f $ip_files {
    set path [file join $root $f]
    if {![file exists $path]} { puts "ERROR: missing file $path"; exit 1 }
    set_global_assignment -name SYSTEMVERILOG_FILE $path
}

set_parameter -name W  $W
set_parameter -name N  $N
set_parameter -name EN $EN

# ---- DE0-Nano pins (same as the blink test, plus SW) ----
set pins {
    CLOCK_50 PIN_R8
    KEY[0]   PIN_J15   KEY[1] PIN_E1
    SW[0]    PIN_M1    SW[1]  PIN_T8    SW[2] PIN_B9    SW[3] PIN_M15
    LED[0]   PIN_A15   LED[1] PIN_A13   LED[2] PIN_B13  LED[3] PIN_A11
    LED[4]   PIN_D1    LED[5] PIN_F3    LED[6] PIN_B1   LED[7] PIN_L3
}
foreach {port pin} $pins {
    set_location_assignment $pin -to $port
    set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to $port
}
export_assignments

puts "==== Compiling $name (W=$W, N=$N, EN=$EN) ===="
if {[catch {execute_flow -compile} err]} {
    puts "ERROR: compilation failed - see the messages above."
    project_close
    exit 1
}
project_close

# ---- short summary ----
proc show {file} {
    if {[file exists $file]} {
        set fh [open $file r]; puts [read $fh]; close $fh
    }
}
puts "==== Resource summary ===="
show "output_files/$name.fit.summary"
puts "==== Timing summary (every Slack must be positive) ===="
show "output_files/$name.sta.summary"
puts "==== Bitstream: [file normalize output_files/$name.sof] ===="
