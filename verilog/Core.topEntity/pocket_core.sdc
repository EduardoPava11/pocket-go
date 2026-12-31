create_clock -name {clk} -period 13.468 -waveform {0.000 6.734} [get_ports {clk}]
create_clock -name {clk_fast} -period 6.734 -waveform {0.000 3.367} [get_ports {clk_fast}]

