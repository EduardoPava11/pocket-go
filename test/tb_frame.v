// The core in Analogue's frame, as the Pocket sees it: this bench plays the Pocket. It wakes the core up, hands over the network's file word by word
// through the bridge, lets the game run, and looks at the picture and its marks. The memory chip hangs on wires that take time, as on the board.
//   OUT_NS, IN_NS: how long a command takes to the chip, and an answer back (in picoseconds)      SPOIL=1: one number of the file arrives wrong
//   SHOW: the picture after which the first copy is kept      PLAY=1: then the Pocket's menu, a stone and a new start, each with a copy; 10: ten more new starts too, and the five moves once more
//   SPOIL=2: one bit turns over in the memory chip after loading      GAP: ticks from one word of the file to the next (88 on the Pocket, 12 at least)
`timescale 1ps/1ps
module tb_frame;
  parameter OUT_PS = 3600, IN_PS = 900, CHIP_PS = 5500, HOLD_PS = 2500, SPOIL = 0, GAP = 12, SHOW = 2, WORDS = 0, PLAY = 0; localparam FRAME = 840 * 736;
  reg c74 = 0; initial #500 forever #6734 c74 = ~c74;
  reg [31:0] addr = 0, wdata = 0; reg wr = 0, rd = 0; wire [31:0] rdata; reg [31:0] keys = 0; integer LEN, f, r, i, k, n, t = 0; reg [31:0] w32; string file;
  wire [12:0] a; wire [1:0] ba, dqm; wire [15:0] dq; wire dclk, cke, ras, cas, we; wire [23:0] rgb; wire vclk, vclk90, de, vs, hs, skip;
  core_top dut(.clk_74a(c74), .clk_74b(c74), .bridge_addr(addr), .bridge_wr_data(wdata), .bridge_wr(wr), .bridge_rd(rd), .bridge_rd_data(rdata), .cont1_key(keys),
    .dram_a(a), .dram_ba(ba), .dram_dq(dq), .dram_dqm(dqm), .dram_clk(dclk), .dram_cke(cke), .dram_ras_n(ras), .dram_cas_n(cas), .dram_we_n(we),
    .video_rgb(rgb), .video_rgb_clock(vclk), .video_rgb_clock_90(vclk90), .video_de(de), .video_skip(skip), .video_vs(vs), .video_hs(hs));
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
    repeat (100) @(negedge c74); if (SPOIL == 2) chip.mem[7654321][3] = ~chip.mem[7654321][3];
    tell(16'h008F, 0, 0); tell(16'h0011, 0, 0); $display("the file is over, %0d ms", $time / 1000000000); runs = 1;
    frame(SHOW - 3); keys = 32'h80; frame(SHOW); picture(1); keys = 0;               // Y held: the five moves it likes
    if (PLAY) begin
      frame(SHOW + 1); tell(16'h00B0, 1, 0); keys = 32'h10; frame(SHOW + 2); keys = 0; frame(SHOW + 5); picture(2); tell(16'h00B0, 0, 0);   // A while the Pocket's own menu is open: nothing
      frame(SHOW + 6); keys = 32'h10; frame(SHOW + 7); keys = 0; frame(SHOW + 11); picture(3);                                             // A: a stone
      tell(16'h0010, 0, 0); frame(SHOW + 12); tell(16'h0011, 0, 0); frame(SHOW + 16); picture(4);                                          // started again from the Pocket's menu
      if (PLAY > 1) begin
        for (n = 0; n < PLAY; n = n + 1) begin repeat (400000 + 54321 * n) @(negedge c74); tell(16'h0010, 0, 0); repeat (n * n * 30 + (n == 5 ? 150000 : 0)) @(negedge c74); tell(16'h0011, 0, 0); end      // and again, at any moment of a look
        n = frames; frame(n + 48); keys = 32'h80; frame(n + 52); picture(5); keys = 0; end end
    $display("Frame in Verilog: %0d pictures, %0d picture rules broken; memory: %0d reads, %0d refreshes, %0d rules broken", frames, wrong, chip.reads, chip.refs, chip.broken); $finish;
  end
  task frame(input integer n); while (frames < n) @(posedge vclk); endtask
  task picture(input integer n); begin if (!$value$plusargs("out=%s", file)) file = "frame.raw"; out = $fopen($sformatf("%s.%0d", file, n), "wb"); wait (got == 576000);
    for (i = 0; i < 576000; i = i + 1) $fwrite(out, "%c", pic[i] == 24'he0f8d0 ? 8'd0 : pic[i] == 24'h88c070 ? 8'd1 : pic[i] == 24'h346856 ? 8'd2 : pic[i] == 24'h081820 ? 8'd3 : 8'd9); $fclose(out); end endtask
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
