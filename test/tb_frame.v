// The core in Analogue's frame, as the Pocket sees it: this bench plays the Pocket. It wakes the core up, hands over the network's file word by word
// through the bridge, lets the game run, and looks at the picture and its marks. The memory chip hangs on wires that take time, as on the board.
//   OUT_NS, IN_NS: how long a command takes to the chip, and an answer back (in picoseconds)      SPOIL=1: one number of the file arrives wrong
//   SHOW: the picture after which the first copy is kept      PLAY=1: then the Pocket's menu, a stone and a new start, each with a copy; 10: ten more new starts too, and the five moves once more
//   SPOIL=2: one bit turns over in the memory chip after loading      GAP: ticks from one word of the file to the next (88 on the Pocket, 12 at least)
//   FAR_PS, MARKS_PS, BACK_PS: the same for the two chips of the game, with the maze and with the thoughts: address and words on the way out, the marks (take the address, be awake, speak, write), and the words on the way back
//   +script=file: what the player and the Pocket do, instead of PLAY. Each line: after which picture, what, a number in hex.   0 these buttons are held   1 keep this picture, under this number   2 the Pocket's
//      own menu is open, or not   3 the Pocket stops us, or lets us go on   4 so many ticks go by   5 the end
//   +told=file: everything that the game tells the screen inside the chip, tick by tick, and when what happened around it. From that tools/frame.py works out every picture anew, and holds the kept ones to it, pixel for pixel.
//      R the core begins   P n: its picture n begins   T t w: in tick t of it this was painted   S t w: and told beside it   B w: these buttons reach the game   A w: a look is over, and the sum of what was read   K k: the picture was kept as number k
//      C p w: in the end, for the first boards of the maze and the first thoughts: which stone the computer's level took on page p
`timescale 1ps/1ps
module tb_frame;
  parameter OUT_PS = 3600, IN_PS = 900, FAR_PS = 9000, MARKS_PS = 3000, BACK_PS = 9000, CHIP_PS = 5500, HOLD_PS = 2500, SPOIL = 0, GAP = 12, SHOW = 2, WORDS = 0, PLAY = 0; localparam FRAME = 840 * 736;
  reg c74 = 0; initial #500 forever #6734 c74 = ~c74;
  reg [31:0] addr = 0, wdata = 0; reg wr = 0, rd = 0; wire [31:0] rdata; reg [31:0] keys = 0; integer LEN, f, r, i, k, n, t = 0; reg [31:0] w32; string file;
  wire [12:0] a; wire [1:0] ba, dqm; wire [15:0] dq; wire dclk, cke, ras, cas, we; wire [23:0] rgb; wire vclk, vclk90, de, vs, hs, skip;
  core_top dut(.clk_74a(c74), .clk_74b(c74), .bridge_addr(addr), .bridge_wr_data(wdata), .bridge_wr(wr), .bridge_rd(rd), .bridge_rd_data(rdata), .cont1_key(keys),
    .dram_a(a), .dram_ba(ba), .dram_dq(dq), .dram_dqm(dqm), .dram_clk(dclk), .dram_cke(cke), .dram_ras_n(ras), .dram_cas_n(cas), .dram_we_n(we),
    .video_rgb(rgb), .video_rgb_clock(vclk), .video_rgb_clock_90(vclk90), .video_de(de), .video_skip(skip), .video_vs(vs), .video_hs(hs),
    .cram0_a(ma), .cram0_dq(mdq), .cram0_adv_n(madv), .cram0_ce0_n(mce0), .cram0_ce1_n(mce1), .cram0_oe_n(moe), .cram0_we_n(mwe),
    .cram1_a(ma2), .cram1_dq(mdq2), .cram1_adv_n(madv2), .cram1_ce0_n(mce2), .cram1_ce1_n(mce3), .cram1_oe_n(moe2), .cram1_we_n(mwe2));
  // the chip with the maze, behind wires of its own; and the one with the thoughts
  wire [5:0] ma; wire [15:0] mdq, msays; wire madv, mce0, mce1, moe, mwe; reg [5:0] xa = 0; reg [15:0] xd = 0, xback = 0; reg xdrive = 0, xadv = 1, xce0 = 1, xce1 = 1, xoe = 1, xwe = 1;
  always @(ma, dut.maze_out, dut.maze_drive) {xa, xd, xdrive} <= #(FAR_PS) {ma, dut.maze_out, dut.maze_drive}; always @(madv, mce0, mce1, moe, mwe) {xadv, xce0, xce1, xoe, xwe} <= #(MARKS_PS) {madv, mce0, mce1, moe, mwe};
  always @(msays) xback <= #(BACK_PS) msays; assign mdq = dut.maze_drive ? 16'hzzzz : xback;
  wire [5:0] ma2; wire [15:0] mdq2, msays2; wire madv2, mce2, mce3, moe2, mwe2; reg [5:0] ya = 0; reg [15:0] yd = 0, yback = 0; reg ydrive = 0, yadv = 1, yce0 = 1, yce1 = 1, yoe = 1, ywe = 1;
  always @(ma2, dut.maze_out, dut.maze_drive) {ya, yd, ydrive} <= #(FAR_PS) {ma2, dut.maze_out, dut.maze_drive}; always @(madv2, mce2, mce3, moe2, mwe2) {yadv, yce0, yce1, yoe, ywe} <= #(MARKS_PS) {madv2, mce2, mce3, moe2, mwe2};
  always @(msays2) yback <= #(BACK_PS) msays2; assign mdq2 = dut.maze_drive ? 16'hzzzz : yback;
  // the Pocket has been on for seconds before it gives us the chips, so they have long been awake
  maze_model #(.WAKES(0.0), .NOTES(1)) maze(.a(xa), .dq_in(xd), .drive(xdrive), .adv_n(xadv), .ce0_n(xce0), .ce1_n(xce1), .oe_n(xoe), .we_n(xwe), .dq_out(msays));
  maze_model #(.WAKES(0.0)) thoughts(.a(ya), .dq_in(yd), .drive(ydrive), .adv_n(yadv), .ce0_n(yce0), .ce1_n(yce1), .oe_n(yoe), .we_n(ywe), .dq_out(msays2));
  // of the four halves never are two awake, and somebody must be when an address or a word is given
  integer alone = 0; wire [2:0] up = {2'b0, !mce0} + {2'b0, !mce1} + {2'b0, !mce2} + {2'b0, !mce3};
  always @(up) #1 if (up > 1) alone = alone + 1; always @(posedge madv) if ($time > 0 && up != 1) alone = alone + 1; always @(negedge mwe) if (up != 1) alone = alone + 1;
  // the board: commands and the chip's clock take equally long, the answers come 5.5 ns after the clock and stay 2.5 ns; in between they are rubbish
  reg [12:0] ca; reg [1:0] cba; reg cras = 1, ccas = 1, cwe = 1, cclk = 0, cdrive = 0; reg [15:0] cdq; wire [15:0] from; reg [15:0] back = 16'hdead; reg [15:0] there; reg on;
  always @(dclk) cclk <= #(OUT_PS) dclk; always @(a, ba, ras, cas, we) {ca, cba, cras, ccas, cwe} <= #(OUT_PS) {a, ba, ras, cas, we}; always @(dut.dram_out, dut.dram_drive) {cdq, cdrive} <= #(OUT_PS) {dut.dram_out, dut.dram_drive};
  sdram_model chip(.clk(cclk), .a(ca), .ba(cba), .ras_n(cras), .cas_n(ccas), .we_n(cwe), .dq_in(cdq), .drive(cdrive), .dq_out(from));
  always @(posedge cclk) begin back <= #(HOLD_PS + IN_PS) 16'hdead; #1 there = from; back <= #(CHIP_PS + IN_PS - 1) there; end
  assign dq = dut.dram_drive ? 16'hzzzz : back;
  // Analogue's side
  task put(input [31:0] w, input [31:0] d); begin @(negedge c74); addr = w; wdata = d; wr = 1; @(negedge c74); wr = 0; end endtask
  task get(input [31:0] w); begin @(negedge c74); addr = w; rd = 1; @(negedge c74); rd = 0; repeat (3) @(negedge c74); end endtask
  task tell(input [15:0] c, input [31:0] p, input [31:0] q); begin put(32'hF8000020, p); put(32'hF8000024, q); put(32'hF8000000, {16'h434D, c}); k = 0; get(32'hF8000000);
    while (rdata[31:16] != 16'h4F4B && k < 50) begin get(32'hF8000000); k = k + 1; end if (k == 50) begin $display("the core does not answer command %h", c); $finish; end end endtask
  initial begin
    f = $fopen("test/data19/net_tape.bin", "rb"); LEN = $fread(chip.mem, f) / 2; r = $fseek(f, 0, 0);
    if (WORDS == 0) for (i = 0; i < LEN; i = i + 1) chip.mem[i] = 16'h5555;
    #1000000; rdata_state = 0; while (rdata_state < 2) begin tell(0, 0, 0); rdata_state = rdata[15:0]; end $display("ready for files after %0d us", $time / 1000000);
    tell(16'h0010, 0, 0); tell(16'h0082, 0, LEN * 2);
    for (i = 0; i < (WORDS == 0 ? LEN / 2 : WORDS); i = i + 1) begin r = $fread(w32, f); if (SPOIL == 1 && i == 1234567) w32 = w32 ^ 32'h00000100; put(i * 4, w32); repeat (GAP - 2) @(negedge c74); end
    if (WORDS != 0) force dut.game.right = 1'b1;       // to try something quickly: only the first words of the file come, the chip holds the others already, and the check that all have come is passed over
    repeat (100) @(negedge c74); if (SPOIL == 2) chip.mem[7654321][3] = ~chip.mem[7654321][3];
    tell(16'h008F, 0, 0); tell(16'h0011, 0, 0); $display("the file is over, %0d ms", $time / 1000000000); runs = 1;
    if ($value$plusargs("script=%s", script)) begin f = $fopen(script, "r"); what = 0;
      while (what != 5 && $fscanf(f, "%d %d %h\n", n, what, w32) == 3) begin frame(n);
        case (what) 0: keys = w32; 1: picture(w32); 2: tell(16'h00B0, w32, 0); 3: tell(w32 != 0 ? 16'h0010 : 16'h0011, 0, 0); 4: repeat (w32) @(negedge c74); default: ; endcase end
      over; wait (0); end
    frame(SHOW - 3); keys = 32'h80; frame(SHOW); picture(1); keys = 0;               // Y held: the five moves it likes
    if (PLAY) begin
      frame(SHOW + 1); tell(16'h00B0, 1, 0); keys = 32'h10; frame(SHOW + 2); keys = 0; frame(SHOW + 5); picture(2); tell(16'h00B0, 0, 0);   // A while the Pocket's own menu is open: nothing
      frame(SHOW + 6); keys = 32'h10; frame(SHOW + 7); keys = 0; frame(SHOW + 11); picture(3);                                             // A: a stone
      tell(16'h0010, 0, 0); frame(SHOW + 12); tell(16'h0011, 0, 0); frame(SHOW + 16); picture(4);                                          // started again from the Pocket's menu
      if (PLAY > 1) begin
        for (n = 0; n < PLAY; n = n + 1) begin repeat (400000 + 54321 * n) @(negedge c74); tell(16'h0010, 0, 0); repeat (n * n * 30 + (n == 5 ? 150000 : 0)) @(negedge c74); tell(16'h0011, 0, 0); end      // and again, at any moment of a look
        n = frames; frame(n + 48); keys = 32'h80; frame(n + 52); picture(5); keys = 0; end end
    over;
  end
  string script; integer what;
  // what goes over from the game to the screen (pocket/simulate.sh knows where the two are)
  integer book = 0, shown = -1, tock = 0; reg [52:0] told = {53{1'b1}}; reg [15:0] held = 0; reg marked = 0, stopped = 1, ended = 0; wire [124:0] paints = `SCREEN.c$arg_1; wire [52:0] tells = `SCREEN.c$arg_0; wire marks = `SCREEN.result[1];
  initial begin if ($value$plusargs("told=%s", file)) book = $fopen(file, "w"); end
  always @(negedge dut.clk) if (book != 0) begin
    if (`CORE.rst) begin if (!stopped) $fwrite(book, "R\n"); stopped = 1; shown = -1; marked = 0; told = {53{1'b1}}; end else begin stopped = 0;
      if (marks && !marked) begin shown = shown + 1; tock = 0; $fwrite(book, "P %0d\n", shown); end else tock = tock + 1; marked = marks;
      if (tells !== told) begin told = tells; $fwrite(book, "S %0d %h\n", tock, told); end
      if (paints[124] || paints[93] || paints[67] || paints[56] || paints[54] || paints[40]) $fwrite(book, "T %0d %h\n", tock, paints);
      if (held !== `CORE.buttons) begin held = `CORE.buttons; $fwrite(book, "B %h\n", held); end
      if (`CORE.look_over && !ended) $fwrite(book, "A %h\n", `CORE.look_sum); ended = `CORE.look_over; end end
  task over; begin if (book != 0) for (n = 0; n < 64; n = n + 1) $fwrite(book, "C %0d %h\nC %0d %h\n", n, maze.mem[n * 512 + 14], 16384 + n, thoughts.mem[n * 512 + 14]);
    $display("Frame in Verilog: %0d pictures, %0d picture rules broken; memory: %0d reads, %0d refreshes, %0d rules broken; the maze's chip: %0d reads, %0d writes, %0d rules broken; the thoughts': %0d, %0d, %0d; %0d times nobody or two were awake",
    frames, wrong, chip.reads, chip.refs, chip.broken, maze.reads, maze.writes, maze.broken, thoughts.reads, thoughts.writes, thoughts.broken, alone); $finish; end endtask
  task frame(input integer n); while (frames < n) @(posedge vclk); endtask
  task picture(input integer n); begin if (!$value$plusargs("out=%s", file)) file = "frame.raw"; out = $fopen($sformatf("%s.%0d", file, n), "wb"); wait (got == 576000);
    for (i = 0; i < 576000; i = i + 1) $fwrite(out, "%c%c%c", pic[i][23:16], pic[i][15:8], pic[i][7:0]); $fclose(out); if (book != 0) $fwrite(book, "K %0d\n", n); end endtask
  reg [15:0] rdata_state; reg runs = 0;
  // the picture: every mark is counted and held against what the Pocket asks for
  integer x = 0, y = 0, since = 1000, frames = 0, wrong = 0, look = 0, out, seenframes = 0, got = 0, afterhs = 1000; reg wasde = 0, wasvs = 0, washs = 0; reg [23:0] pic [0:575999];
  task no(input integer why); begin wrong = wrong + 1; if (wrong < 6) $display("picture rule %0d broken, frame %0d line %0d", why, frames, y); end endtask
  always @(posedge vclk) if (runs) begin
    since = since + 1; afterhs = afterhs + 1;
    if (vs) begin if (wasvs) no(1); if (de) no(2); if (hs) no(3); if (frames > 1 && y != 720) no(4); if (frames > 1 && got != 576000) no(5); y = 0; got = 0; since = 0; frames = frames + 1; end
    if (hs) begin if (washs) no(6); if (de) no(7); if (since < 3) no(8); afterhs = 0; end
    if (de) begin if (!wasde) begin x = 0; if (afterhs < 4) no(9); end if (frames > 1) pic[got] = rgb; got = got + 1; x = x + 1; end else begin if (rgb != 0) no(10); if (wasde) begin y = y + 1; if (frames > 1 && x != 800) no(11); end end
    if (skip) no(12);
    wasde = de; wasvs = vs; washs = hs;
  end
endmodule
