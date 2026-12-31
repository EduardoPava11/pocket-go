// The machine with its memory chip: the tape lies in the chip, its first part put there through the filling port.
module tb_system;
  parameter LOOKS = 1, STOP = 0, FILL = 3000; localparam P = 361, POKES = 22 * P + 19, NUMBERS = 25933 * P;
  reg cf = 0, clk = 0, rst = 1; always #2 cf = ~cf; always #3 clk = ~clk;      // 111.375 and 74.25 MHz
 
  reg go = 0, pv = 0, fv = 0, play = 0; reg [35:0] pk [0:3*POKES-1]; reg [35:0] pokew = 0; reg [39:0] want; reg [23:0] fa = 0; reg [31:0] fd = 0, w32;
  wire wv, done; wire [1:0] wp, ba; wire [2:0] wb; wire [12:0] a; wire [14:0] wr; wire [15:0] wx, dqo, dqi; wire ras, cas, we, drive; integer LEN;
  pocket_system dut(.clk(clk), .clk_fast(cf), .rst(rst), .rst_fast(rst), .go(go), .poke_valid(pv), .poke_pic(pokew[35:34]), .poke_bank(pokew[33:31]), .poke_row(pokew[30:16]), .poke_value(pokew[15:0]),
    .fill_valid(fv), .fill_addr(fa), .fill_data(fd), .play(play), .tape_len(LEN[24:0]), .dram_dq_in(dqi), .write_valid(wv), .write_pic(wp), .write_bank(wb), .write_row(wr), .write_value(wx), .done(done),
    .dram_a(a), .dram_ba(ba), .dram_ras_n(ras), .dram_cas_n(cas), .dram_we_n(we), .dram_dq_out(dqo), .dram_dq_drive(drive));
  sdram_model chip(.clk(cf), .a(a), .ba(ba), .ras_n(ras), .cas_n(cas), .we_n(we), .dq_in(dqo), .drive(drive), .dq_out(dqi));
  integer t = 0, n = 0, right = 0, t0 = 0, wrong = -1, i, ft, fw, r, look = 0, each = 0, base = 1000000000;
  initial begin $readmemh("test/data19/net_pokes.hex", pk); fw = $fopen("test/data19/net_writes.bin", "rb"); ft = $fopen("test/data19/net_tape.bin", "rb");
    LEN = $fread(chip.mem, ft) / 2; for (i = 0; i < 2 * FILL; i = i + 1) chip.mem[i] = 16'h5555; r = $fseek(ft, 0, 0); end
  always @(negedge clk) begin
    rst <= t < 4; fv <= 0;
    if (t >= 22000 && (t - 22000) % 40 == 0 && (t - 22000) / 40 < FILL) begin r = $fread(w32, ft); fv <= 1; fa <= (t - 22000) / 40; fd <= w32; end      // the Pocket hands over a word now and then
    if (t == 22000 + 40 * FILL + 1000) begin play <= 1; base = t + 300; end
    i = t - base; pv <= i >= 0 && i < POKES; if (i >= 0 && i < POKES) pokew <= pk[look * POKES + i];
    go <= i == POKES + 3; if (i == POKES + 3) t0 = t;
    if (wv) begin r = $fread(want, fw); if (r == 5 && want[35:0] === {wp, wb, wr, wx}) right = right + 1; else if (wrong < 0) wrong = n; n = n + 1; end
    t = t + 1;
    if (i > POKES + 5 && done) begin look = look + 1; each = t - t0; base = t + 3; end
    if ((STOP != 0 && n == STOP) || look == LOOKS || t > 80000000 * LOOKS) begin
      $display("System in Verilog: %0d of %0d numbers right, %0d boards, %0d ticks a look, first wrong one %0d; memory: %0d reads, %0d refreshes, %0d rules broken", right, n, look, each, wrong, chip.reads, chip.refs, chip.broken);
      if (right == n && n > 0 && chip.broken == 0 && (n == STOP || n == LOOKS * NUMBERS)) $display("PASS"); else $display("FAIL"); $finish; end
  end
endmodule
