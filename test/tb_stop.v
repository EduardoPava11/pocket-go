// The Pocket can stop us at any moment. The core is stopped 120 times in the middle of a look, goes on, and begins afresh now and then. The network first
// finishes what it has the weights for. Then, once no row was opened for 4,095 ticks (that is how src/Frame.hs knows it), all rows must be closed, stay closed,
// and the refreshing must go on for as long as the stop lasts, or the chip forgets the network.
module tb_stop;
  parameter STOPS = 120, SEED = 1; reg cf = 0, clk = 0, rst = 1, play = 0; always #2 cf = ~cf; always #3 clk = ~clk;
  wire [23:0] rgb; wire [3:0] ink; wire [1:0] ba; wire seen, first, over, ras, cas, we, drive; wire [31:0] sum; wire [12:0] a; wire [15:0] dqo, dqi; integer LEN, ft, n, i, open = 0, w, most = 0, calm = 0, had, still = 0, seed = SEED;
  pocket_core dut(.clk(clk), .clk_fast(cf), .rst(rst), .rst_fast(rst), .buttons(16'd0), .fill_valid(1'b0), .fill_addr(24'd0), .fill_data(32'd0), .play(play), .tape_len(LEN[24:0]), .dram_dq_in(dqi),
    .rgb(rgb), .ink(ink), .seen(seen), .first(first), .look_over(over), .look_sum(sum), .dram_a(a), .dram_ba(ba), .dram_ras_n(ras), .dram_cas_n(cas), .dram_we_n(we), .dram_dq_out(dqo), .dram_dq_drive(drive));
  sdram_model chip(.clk(cf), .a(a), .ba(ba), .ras_n(ras), .cas_n(cas), .we_n(we), .dq_in(dqo), .drive(drive), .dq_out(dqi));
  always @(posedge cf) calm <= {ras, cas, we} == 3'b011 ? 0 : calm + 1;
  task ticks(input integer k); repeat (k) @(negedge clk); endtask
  initial begin ft = $fopen("test/data19/net_tape.bin", "rb"); LEN = $fread(chip.mem, ft) / 2;
    for (n = 0; n < STOPS; n = n + 1) begin if (n % 40 == 0) begin rst = 1; ticks(64); rst = 0; ticks(22000); end play = 1; ticks($dist_uniform(seed, 1000, 120000)); play = 0; w = 0; while (calm < 4095 && w < 20000000) begin @(negedge clk); w = w + 1; end if (w > most) most = w; if (w == 20000000) open = open + 1;
      had = chip.refs; ticks(1200);                          // in 1,200 ticks of ours two refreshes come, and between them every row must be closed
      if (chip.refs - had < 1) still = still + 1; if (calm < 4095) open = open + 1; for (i = 0; i < 4; i = i + 1) if (chip.open[i]) begin open = open + 1; end end
    $display("Stop in Verilog: stopped %0d times; %0d times a row stayed open, %0d times the refreshing stood still, at rest after %0d ticks at most; memory: %0d reads, %0d refreshes, %0d rules broken", STOPS, open, still, most, chip.reads, chip.refs, chip.broken);
    if (open == 0 && still == 0 && chip.broken == 0 && chip.reads > 100000) $display("PASS"); else $display("FAIL"); $finish; end
endmodule
