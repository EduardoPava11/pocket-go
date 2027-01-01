// The whole core as the chip gets it: only the memory chip, the clocks and the buttons outside, only the picture looked at.
// It starts by itself, looks once at the empty board, and then Y is held: the five moves it likes must be on the screen, numbered. Then A: a black stone lies in
// the middle, and its influence runs over the board (tools/core.py reads both pictures).
module tb_core;
  parameter WAIT = 62000000; localparam FRAME = 840 * 736;
  reg cf = 0, clk = 0, rst = 1; always #2 cf = ~cf; always #3 clk = ~clk;      // 111.375 and 74.25 MHz
 
  reg [15:0] buttons = 0; reg fv = 0, play = 0; reg [23:0] fa = 0; reg [31:0] fd = 0, w32; integer LEN, ft, t = 0, r, beam = -1, i, got = 0, out, shot = 1, go = WAIT; reg half = 0, was = 0;
  wire [23:0] rgb; wire [3:0] ink; wire [1:0] ba; wire seen, first, ras, cas, we, drive; wire [12:0] a; wire [15:0] dqo, dqi; reg [31:0] pic [0:575999]; string file;
  wire over; wire [31:0] sum; reg [31:0] right = 0; integer looks = 0, badsums = 0;      // after a look the core gives the sum of all it read: that must be the file's own sum
  always @(posedge clk) if (over) begin looks = looks + 1; if (sum !== right) badsums = badsums + 1; end
  integer last = 0, read = 0, ended = 0;                       // the memory stands still when the network has all it wants: that tells how long a look takes
  pocket_core dut(.clk(clk), .clk_fast(cf), .rst(rst), .rst_fast(rst), .buttons(buttons), .fill_valid(fv), .fill_addr(fa), .fill_data(fd), .play(play), .tape_len(LEN[24:0]), .dram_dq_in(dqi),
    .rgb(rgb), .ink(ink), .seen(seen), .first(first), .look_over(over), .look_sum(sum), .dram_a(a), .dram_ba(ba), .dram_ras_n(ras), .dram_cas_n(cas), .dram_we_n(we), .dram_dq_out(dqo), .dram_dq_drive(drive));
  sdram_model chip(.clk(cf), .a(a), .ba(ba), .ras_n(ras), .cas_n(cas), .we_n(we), .dq_in(dqo), .drive(drive), .dq_out(dqi));
  initial begin ft = $fopen("test/data19/net_tape.bin", "rb"); LEN = $fread(chip.mem, ft) / 2; r = $fseek(ft, 0, 0); for (i = 0; i < LEN; i = i + 1) right = right + {16'd0, chip.mem[i]}; for (i = 0; i < 2000; i = i + 1) chip.mem[i] = 16'h5555; end      // the first part comes through the filling port
  always @(negedge clk) begin
    rst <= t < 4; fv <= 0;
    if (t >= 22000 && t < 62000 && t % 40 == 0) begin r = $fread(w32, ft); fv <= 1; fa <= (t - 22000) / 40; fd <= w32; end
    if (t == 64000) play <= 1;
    if (t == WAIT) buttons <= 16'h80;
    if (shot == 2) buttons <= t > go - 6 * FRAME && t < go - 4 * FRAME ? 16'h10 : 0;      // a picture is 2 x FRAME ticks: A for one of them, and three more go by
    if (t > go + 2 * FRAME) begin                            // a new picture has begun since then
      if (first && !was && beam < 0) begin beam = 0; half = 0; end else if (beam >= 0) begin half = ~half; if (!half) beam = beam + 1; end
      if (beam >= 0 && !half && seen) begin pic[got] = {4'd0, ink, rgb}; got = got + 1; end
      was = first; end
    t = t + 1; if (chip.reads != read) begin read = chip.reads; last = t; end if (ended == 0 && t > 1000000 && t - last > 100000) ended = last;
    if (got == 576000) begin if (!$value$plusargs("out=%s", file)) file = "core.raw"; if (shot == 2) file = {file, ".2"}; out = $fopen(file, "wb"); for (i = 0; i < 576000; i = i + 1) $fwrite(out, "%c", pic[i][31:24]); for (i = 0; i < 576000; i = i + 1) $fwrite(out, "%c%c%c", pic[i][23:16], pic[i][15:8], pic[i][7:0]); $fclose(out);
      if (shot == 2) begin $display("Core in Verilog: %0d pixels after %0d ticks; the network had all it wanted at tick %0d; memory: %0d reads, %0d refreshes, %0d rules broken; %0d looks, %0d wrong sums%s", got, t, ended, chip.reads, chip.refs, chip.broken, looks, badsums, looks > 0 && badsums == 0 ? "" : " SUM FAIL"); $finish; end
      shot = 2; go = t + 10 * FRAME; beam = -1; got = 0; end
    if (t > go + 6 * FRAME) begin $display("Core in Verilog: no picture, %0d pixels", got); $finish; end
  end
endmodule
