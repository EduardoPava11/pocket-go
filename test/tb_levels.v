// How often the levels circuit plays each of five moves, 40,000 boards a level, held to the formula: e to the power (liking / chance). Level 9 always plays the favourite.
module tb_levels;
  reg clk = 0, rst = 1; always #1 clk = ~clk; reg [3:0] level = 1; reg start = 0, ok = 0; reg [8:0] spot = 0; reg signed [15:0] like = 0; wire found; wire [8:0] best;
  levels dut(.clk(clk), .rst(rst), .level(level), .start(start), .allowed(ok), .spot(spot), .liking(like), .found(found), .best(best));
  integer t = 0, k = 0, n = 0, i, bad = 0; integer c [0:5], L [0:5]; real chance [0:9], w, all, off, worst = 0;
  initial begin L[0] = 0; L[1] = -256; L[2] = -512; L[3] = -1536; L[4] = -4096; L[5] = 900;      // in 512ths. The sixth is liked best of all, and is not allowed
    chance[1] = 48; chance[2] = 38; chance[3] = 31; chance[4] = 27; chance[5] = 25; chance[6] = 23; chance[7] = 21; chance[8] = 19; for (i = 0; i < 6; i = i + 1) c[i] = 0; end
  always @(negedge clk) begin rst <= t < 4; t = t + 1; start <= 0; ok <= 0;
    if (t > 8) begin
      if (k == 0) start <= 1;
      if (k >= 1 && k < 7) begin ok <= k != 6; spot <= k - 1; like <= L[k - 1]; end
      if (k == 11) begin if (!found || best > 4) bad = bad + 1; else c[best] = c[best] + 1; n = n + 1; end
      k = k == 11 + (n % 7) ? 0 : k + 1;
      if (n == 40000) begin
        all = 0; for (i = 0; i < 5; i = i + 1) all = all + (level == 9 ? (i == 0) : $exp(L[i] / 32.0 / chance[level]));
        for (i = 0; i < 5; i = i + 1) begin w = (level == 9 ? (i == 0) : $exp(L[i] / 32.0 / chance[level])) / all; off = c[i] / 40000.0 - w; if (off < 0) off = -off; if (off > worst) worst = off; c[i] = 0; end
        n = 0; k = 0;
        if (level == 9) begin $display("Levels in Verilog: nine levels, 40,000 boards each, furthest from the formula %0.2f in 100, %0d moves that were not allowed", 100 * worst, bad); if (worst < 0.015 && bad == 0) $display("PASS"); else $display("FAIL"); $finish; end
        level <= level + 1; end end end
endmodule
