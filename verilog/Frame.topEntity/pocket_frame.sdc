create_clock -name {clk_host} -period 13.468 -waveform {0.000 6.734} [get_ports {clk_host}]
create_clock -name {clk} -period 13.468 -waveform {0.000 6.734} [get_ports {clk}]
create_clock -name {clk_fast} -period 8.978 -waveform {0.000 4.489} [get_ports {clk_fast}]

