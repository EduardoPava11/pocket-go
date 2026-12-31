// Stands in for the memory chip as the network sees it: it takes the orders for the pictures, and gives channels back.
// It dawdles at random, up to LAZY ticks a channel, so that nothing can work by lucky timing. It counts orders it does not understand.
module pictures_model(input clk, input order_valid, input [32:0] order, output reg full, output reg back_valid, output reg [31:0] back);
  parameter PAIRS = 181, BACKS = 184, LAZY = 60;
  reg [15:0] mem [0:1048575]; reg [32:0] q [0:15]; reg [3:0] wp = 0, rp = 0; integer held = 0, bad = 0, wait_ = 0, n = 0, doing = 0, fetched = 0, stored = 0, seed = 7; reg [10:0] home = 0; reg pop;
  initial begin full = 0; back_valid = 0; back = 0; end
  wire [32:0] head = q[rp];
  always @(posedge clk) begin
    pop = 0; back_valid <= 0;
    if (doing == 0 && held > 0) begin if (!head[32]) bad = bad + 1; home = head[10:0]; doing = head[11] ? 2 : 1; n = 0; pop = 1; wait_ = $unsigned($random(seed)) % LAZY; end
    else if (doing != 0 && wait_ > 0) wait_ = wait_ - 1;
    else if (doing == 1) begin back_valid <= 1; back <= {mem[{home, n[7:0], 1'b0}], mem[{home, n[7:0], 1'b1}]}; n = n + 1; if (n == BACKS) begin doing = 0; fetched = fetched + 1; end end
    else if (doing == 2 && held > 0) begin if (head[32]) bad = bad + 1; mem[{home, n[7:0], 1'b0}] = head[31:16]; mem[{home, n[7:0], 1'b1}] = head[15:0]; pop = 1; n = n + 1; if (n == PAIRS) begin doing = 0; stored = stored + 1; end end
    if (pop) begin rp = rp + 1; held = held - 1; end
    if (order_valid === 1'b1) begin if (full) bad = bad + 1; q[wp] = order; wp = wp + 1; held = held + 1; end
    full <= held >= 15;
  end
endmodule
