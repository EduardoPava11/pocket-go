create_clock -name {clk} -period 6.734 [get_ports {clk}]
derive_clock_uncertainty
# as in pocket/pocket.sdc: the waiting weights step into the multipliers only when their set is full, and a full set does not change until it has stepped over, so they cannot come too early there
set_false_path -hold -from [get_registers {*shadow[*]*}] -to [remove_from_collection [all_registers] [get_registers {*shadow[*]*}]]
