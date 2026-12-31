// Draws one picture of the full screen: the board, the marks, the game so far and the words come from a small file.
module tb_display;
  reg clk = 0, rst = 1; always #1 clk = ~clk;
  reg [9:0] w [0:1023]; reg put = 0, past = 0; reg [8:0] spot = 0, pm = 0; reg [5:0] pt = 0; reg [6:0] pc = 0; wire [1:0] shade; wire seen, frame; integer t = 0, f, frames = 0, n = 0, i; string in, out; reg [319:0] words;
  display dut(.clk(clk), .rst(rst), .put(put), .spot(spot), .point(pt), .past(past), .past_move(pm), .past_chance(pc), .cursor(w[900]), .last(w[901]), .white_next(w[902][0]), .thinking(w[902][1]),
    .by_black({w[903], w[904]}), .by_white({w[905], w[906]}), .moves(w[907][8:0]), .viewing(w[910][8:0]), .words_on(w[908][0]), .chosen(w[909][3:0]), .words(words), .shade(shade), .seen(seen), .frame(frame));
  initial begin if (!$value$plusargs("in=%s", in)) in = "test/data19/display.hex"; if (!$value$plusargs("out=%s", out)) out = "display.pgm"; $readmemh(in, w); for (i = 0; i < 32; i = i + 1) words[319 - 10*i -: 10] = w[920 + i]; f = $fopen(out, "wb"); $fwrite(f, "P5\n800 720\n3\n"); end
  always @(negedge clk) begin
    t = t + 1; rst <= t < 4; put <= t > 8 && t <= 8 + 361; past <= t > 8 && t <= 8 + 512;
    if (t > 8 && t <= 8 + 361) begin spot <= t - 9; pt <= w[t - 9][5:0]; end
    if (t > 8 && t <= 8 + 512) begin pm <= t - 9; pc <= w[361 + t - 9][6:0]; end
    if (t > 700 && frame) frames = frames + 1;
    if (frames == 1 && seen) begin $fwrite(f, "%c", {6'd0, shade}); n = n + 1; end
    if (frames == 2) begin $fclose(f); $display("Display in Verilog: %0d pixels of 576000", n); if (n == 576000) $display("PASS"); else $display("FAIL"); $finish; end
  end
endmodule
