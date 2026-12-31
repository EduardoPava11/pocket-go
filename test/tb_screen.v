// Draws one frame and writes it as a grey picture file (PGM), a byte a pixel: 0 is the lightest shade, 3 the darkest.
module tb_screen;
  parameter W = 160, H = 144, OUT = "screen.pgm";
  reg clk = 0, rst = 1; always #1 clk = ~clk;
  reg [1:0] stones [0:360]; reg [31:0] info [0:6]; reg put = 0; reg [8:0] spot = 0; reg [1:0] st = 0; wire [1:0] shade; wire seen, frame;
`ifdef BIG
  screen320
`else
  screen160
`endif
    dut(.clk(clk), .rst(rst), .put(put), .spot(spot), .stone(st), .cursor(info[0][9:0]), .last(info[1][9:0]), .white_next(info[2][0]), .by_black(info[3][11:0]), .by_white(info[4][11:0]), .wins(info[5][6:0]), .shade(shade), .seen(seen), .frame(frame));
  integer t = 0, f, n = 0, frames = 0;
  initial begin $readmemh("test/data/screen_board.hex", stones); $readmemh("test/data/screen_info.hex", info); f = $fopen(OUT, "wb"); $fwrite(f, "P5\n%0d %0d\n3\n", W, H); end
  always @(negedge clk) begin
    rst <= t < 4; put <= t >= 8 && t < 369; if (t >= 8 && t < 369) begin spot <= t - 8; st <= stones[t - 8]; end t = t + 1;
    if (frame) frames = frames + 1;
    if (frames == 2 && seen) begin $fwrite(f, "%c", {6'd0, shade}); n = n + 1; end
    if (frames == 3) begin $fclose(f); $display("Screen in Verilog: %0d pixels of %0d x %0d, one frame", n, W, H); if (n == W * H) $display("PASS"); else $display("FAIL"); $finish; end
  end
endmodule
