// Stand-ins for the parts of the Pocket's chip that Verilator does not know: the clocks, and Analogue's small table memory.
`timescale 1ps/1ps
module clocks (input clk_in, output reg clk, output reg fast, output reg dram, output reg video, output reg video_90, output reg locked);
  initial begin clk = 0; fast = 0; dram = 0; video = 0; video_90 = 0; locked = 0; #400000 locked = 1; end
  initial begin #1100; forever begin clk = 1; video = ~video; #6734 clk = 0; video_90 = video; #6734; end end
  initial begin #1100; forever begin fast = 1; #4489 fast = 0; #4490; end end
  initial begin #(1100 + `PHASE); forever begin dram = 1; #4489 dram = 0; #4490; end end
endmodule
module mf_datatable(input [7:0] address_a, address_b, input clock_a, clock_b, input [31:0] data_a, data_b, input wren_a, wren_b, output reg [31:0] q_a, q_b);
  reg [31:0] m [0:255]; always @(posedge clock_a) begin if (wren_a) m[address_a] <= data_a; q_a <= m[address_a]; end always @(posedge clock_b) begin if (wren_b) m[address_b] <= data_b; q_b <= m[address_b]; end
endmodule
