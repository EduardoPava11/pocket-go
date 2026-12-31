# How much room the wires to the memory chip have, on a slow and a fast chip, cold and warm: quartus_sta -t memory.tcl
project_open ap_core; create_timing_netlist; read_sdc
foreach_in_collection o [get_available_operating_conditions] {
  set_operating_conditions $o; update_timing_netlist
  foreach {what kind from to} {"commands late" -setup * dram_chip "commands early" -hold * dram_chip "answers late" -setup dram_chip * "answers early" -hold dram_chip *} {
    set r [report_timing $kind -npaths 1 -from_clock $from -to_clock $to]; puts "MEMORY [get_operating_conditions_info $o -display_name] | $what: [lindex $r 1] ns of room" } }
project_close
