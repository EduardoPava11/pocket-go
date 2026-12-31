create_clock -name {clk} -period 13.468 [get_ports {clk}]
create_clock -name {clk_fast} -period 6.734 [get_ports {clk_fast}]
# The two sides only meet in queues made for crossing clocks.
set_clock_groups -asynchronous -group {clk} -group {clk_fast}
derive_clock_uncertainty
