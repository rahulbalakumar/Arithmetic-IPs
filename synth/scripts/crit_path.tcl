# crit_path.tcl : worst setup path at the slow 85 C corner.
#
# Usage (from synth/work/<run_id>/):
#   quartus_sta -t crit_path.tcl <run_id> <output .rpt path>

set run_id [lindex $quartus(args) 0]
set out    [lindex $quartus(args) 1]

project_open $run_id
create_timing_netlist
read_sdc

set conds [get_available_operating_conditions]
puts "Available operating conditions: $conds"
set corner 6_slow_1200mv_85c
if {[lsearch -exact $conds $corner] < 0} {
    puts "ERROR: operating condition $corner not available"
    delete_timing_netlist
    project_close
    exit 1
}
set_operating_conditions $corner
update_timing_netlist

report_timing -setup -npaths 1 -detail full_path -file $out

delete_timing_netlist
project_close
