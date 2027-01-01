# How much time every part of the core has to spare in a tick, on a slow chip, cold and warm: quartus_sta -t slowest.tcl. The part with the least sets the speed limit
project_open ap_core; create_timing_netlist; read_sdc
set main [get_clocks {ic|our_clocks|pll|general[2].gpll~PLL_OUTPUT_COUNTER|divclk}]
foreach_in_collection o [get_available_operating_conditions] {
  if {![string match "Slow*" [get_operating_conditions_info $o -display_name]]} { continue }
  set_operating_conditions $o; update_timing_netlist
  foreach {what in without} {theNetwork *theNetwork* {} theRules *theRules* {} topEntity_tree *topEntity_tree* {} theGame *theGame* {*theRules* *topEntity_tree*}
                             theScreen *theScreen* {} pocket_core: *pocket_core:* {*theNetwork* *theGame* *theScreen*} apf_top * *pocket_core:*} {
    set r [get_registers $in]; foreach x $without { set r [remove_from_collection $r [get_registers $x]] }
    foreach_in_collection p [get_timing_paths -setup -npaths 1 -to_clock $main -to $r] { puts "SPARE $what [get_path_info $p -slack] [get_operating_conditions_info $o -display_name]" } } }
project_close
