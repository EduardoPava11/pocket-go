# Timing rules for Pocket Go in Analogue's frame. Analogue's own file (apf_constraints.sdc) names clk_74a, clk_74b and bridge_spiclk, and reads this one.
set pll {ic|our_clocks|pll|general}
set out {.gpll~PLL_OUTPUT_COUNTER|divclk}
set fast  "$pll\[0\]$out"
set shift "$pll\[1\]$out"
set ours  "$pll\[2\]$out"
set vid   "$pll\[3\]$out"
set vid90 "$pll\[4\]$out"
# the memory chip's clock as it arrives at the chip
create_generated_clock -name dram_chip -source [get_pins $shift] [get_ports dram_clk]
derive_clock_uncertainty
# Clocks in different groups only meet in queues or held values made for crossing (src/System.hs, src/Frame.hs)
set_clock_groups -asynchronous -group {bridge_spiclk} -group {clk_74a} -group {clk_74b} -group [get_clocks [list $ours $vid $vid90]] -group [get_clocks [list $fast $shift dram_chip]]

# The memory chip, AS4C32M16MSA-6. Its numbers at 1.8 V, three ticks to answer (data sheet of the same family, AS4C16M32MSA-6, December 2017):
# an answer is there 5.5 ns after its clock at the latest and stays 2.5 ns at least; a command must stand 2.0 ns before the clock and 1.0 ns after it.
# The copper between the two chips is not known; 0.1 to 0.3 ns each way is allowed for.
set far 0.3
set near 0.1
set commands [get_ports {dram_a[*] dram_ba[*] dram_ras_n dram_cas_n dram_we_n dram_dq[*]}]
set_output_delay -clock dram_chip -max [expr 2.0 + $far - $near] $commands
set_output_delay -clock dram_chip -min [expr -1.0 + $near - $far] $commands
set_input_delay -clock dram_chip -max [expr 5.5 + 2 * $far] [get_ports {dram_dq[*]}]
set_input_delay -clock dram_chip -min [expr 2.5 + 2 * $near] [get_ports {dram_dq[*]}]
# we look at an answer two ticks after the chip's clock that brought it, not at the first chance
set_multicycle_path -setup -end 2 -from [get_clocks dram_chip] -to [get_clocks $fast]
set_false_path -to [get_ports {dram_clk dram_cke dram_dqm[*]}]

# The two chips of the game, with the maze and with the thoughts, work without a clock, and src/Pages.hs gives them whole ticks for everything. All it needs is that no wire is more than 12 ns behind another, on the way out or in: test/console.cpp counts on it.
# And the address must stand for 2 ns after its mark has ended. We take it away a tick later, 13.5 ns: so with every wire at most 12.1 and at least 1 ns after our clock it stands for 2.4 ns even in the worst case.
set maze [get_ports {cram0_a[*] cram0_dq[*] cram0_adv_n cram0_ce0_n cram0_ce1_n cram0_oe_n cram0_we_n cram1_a[*] cram1_dq[*] cram1_adv_n cram1_ce0_n cram1_ce1_n cram1_oe_n cram1_we_n}]
set_output_delay -clock $ours -max 1.4 $maze
set_output_delay -clock $ours -min -1 $maze
set_input_delay -clock $ours -max 1.4 [get_ports {cram0_dq[*] cram1_dq[*]}]
set_input_delay -clock $ours -min 0 [get_ports {cram0_dq[*] cram1_dq[*]}]
set_false_path -to [get_ports {cram0_clk cram0_cre cram0_ub_n cram0_lb_n cram1_clk cram1_cre cram1_ub_n cram1_lb_n}]

# The waiting weights (shadow) step into the multipliers only when their set is full, and a full set does not change until it has stepped over (src/Net.hs).
# So they cannot come too early there. tools/harsh.py stops the test if a weight ever changes in that tick.
set_false_path -hold -from [get_registers {*shadow[*]*}] -to [remove_from_collection [all_registers] [get_registers {*shadow[*]*}]]
# Only while placing: ask for a little more than is needed, so that the measurement afterwards, with the real limits, has room on every kind of chip.
if {[string equal quartus_fit $::TimeQuestInfo(nameofexecutable)]} {
  # A signal that comes too early cannot be cured by a slower clock, and what the placing guesses may be wrong by more than a fifth of a nanosecond (seen on 2027-01-01, in the network's rows, with 94 in 100 memory blocks in use).
  foreach {c early} [list $ours 0.35 $fast 0.12] { set_clock_uncertainty -add -setup 0.2 -from $c -to $c; set_clock_uncertainty -add -hold $early -from $c -to $c }
}
