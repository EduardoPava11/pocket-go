create_clock -name {clk} -period 13.468 [get_ports {clk}]
create_clock -name {clk_fast} -period 6.734 [get_ports {clk_fast}]
# The two sides only meet in queues made for crossing clocks.
set_clock_groups -asynchronous -group {clk} -group {clk_fast}
derive_clock_uncertainty
# The waiting weights (shadow) step into the multipliers only when their set is full, and a full set does not change until it has stepped over (src/Net.hs,
# filled and wants). So they cannot come too early there. Whether they come too late is still measured, and so is every other wire.
# tools/harsh.py stops the test if a weight ever changes in that tick.
set_false_path -hold -from [get_registers {shadow[*]*}] -to [remove_from_collection [all_registers] [get_registers {shadow[*]*}]]
# Only while placing: ask for a little more than is needed, so that the measurement afterwards, with the real limits, has room on every kind of chip.
if {[string equal quartus_fit $::TimeQuestInfo(nameofexecutable)]} {
  foreach c {clk clk_fast} { set_clock_uncertainty -add -setup 0.2 -from $c -to $c; set_clock_uncertainty -add -hold 0.12 -from $c -to $c }
}
