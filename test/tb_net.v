// Plays the whole KataGo tape on the generated Verilog and compares every number it writes, and where. SIDE is 9 or 19.
module tb_net;
  parameter SIDE = 19, LAZY = 60; localparam P = SIDE * SIDE, R = $clog2(64 * P), POKES = 22 * P + 19, NUMBERS = (SIDE == 19 ? 25933 : 25928) * P;
  parameter RATE = 1000;                              // memory speed: words in 1,000 ticks (the Pocket's SDRAM: about 600)
  parameter LOOKS = 3;                                // boards looked at, one after the other
  parameter STOP = 0;                                 // stop after this many numbers (0: the whole look)
  reg clk = 0, rst = 1; always #1 clk = ~clk;
  reg go = 0, pv = 0, tv = 0, pulled = 0; reg [R+20:0] pk [0:3*POKES-1]; reg [R+20:0] pokew = 0; reg [47:0] tape = 0, nextw; reg [39:0] want;
  wire pull, wv, done; wire [1:0] wp; wire [2:0] wb; wire [R-1:0] wr; wire [15:0] wx;
  net dut(.clk(clk), .rst(rst), .go(go), .poke_valid(pv), .poke_pic(pokew[R+20:R+19]), .poke_bank(pokew[R+18:R+16]), .poke_row(pokew[R+15:16]), .poke_value(pokew[15:0]),
          .tape_valid(tv), .tape(tape), .pull(pull), .write_valid(wv), .write_pic(wp), .write_bank(wb), .write_row(wr), .write_value(wx), .done(done),
          .order_valid(ov), .order(o), .order_full(fu), .back_valid(bv), .back(bk));
  wire ov, fu, bv; wire [32:0] o; wire [31:0] bk;
  pictures_model #(.PAIRS((P + 1) / 2), .BACKS((P + 7) / 8 * 4), .LAZY(LAZY)) pictures(.clk(clk), .order_valid(ov), .order(o), .full(fu), .back_valid(bv), .back(bk));
  integer base = 5, look = 0, each = 0, t = 0, n = 0, right = 0, t0 = 0, wrong = -1, i, ft, fw, credit = 0, got = 0, waits = 0, r;
  initial if (SIDE == 9) begin $readmemh("test/data/net_pokes.hex", pk); ft = $fopen("test/data/net_tape.bin", "rb"); fw = $fopen("test/data/net_writes.bin", "rb"); end
          else begin $readmemh("test/data19/net_pokes.hex", pk); ft = $fopen("test/data19/net_tape.bin", "rb"); fw = $fopen("test/data19/net_writes.bin", "rb"); end
  always @(negedge clk) begin
    rst <= t < 2; i = t - base; pv <= i >= 0 && i < POKES; if (i >= 0 && i < POKES) pokew <= pk[look * POKES + i];
    go <= i == POKES + 3; if (i == POKES + 3) t0 = t;
    // the memory: a small store that fills at RATE and hands out a word whenever the machine pulls
    if (tv && pulled) begin got = got + 1; tv = 0; end
    if (credit < 64000) credit = credit + RATE;
    if (!tv && credit >= 1000) begin r = $fread(nextw, ft); if (r != 6) begin r = $fseek(ft, 0, 0); r = $fread(nextw, ft); end if (r == 6) begin tape = nextw; tv = 1; credit = credit - 1000; end end
    if (pull && !tv && i > POKES + 3) waits = waits + 1;
    pulled = pull;
    if (wv) begin
      r = $fread(want, fw);
      if (r == 5 && want[R+20:0] === {wp, wb, wr, wx}) right = right + 1; else if (wrong < 0) wrong = n;
      n = n + 1; end
    t = t + 1;
    if (i > POKES + 5 && done) begin look = look + 1; each = t - t0; base = t + 3; end
    if ((i > POKES + 5 && (look == LOOKS || (STOP != 0 && n == STOP))) || t > (SIDE == 9 ? 30000000 : 100000000) * LOOKS) begin
      r = $fread(want, fw);
      $display("Net in Verilog: %0d of %0d numbers right, %0d tape words, %0d boards, %0d ticks a look, first wrong one %0d, waited for memory %0d ticks; %0d channels fetched, %0d stored, %0d orders wrong", right, n, got, look, each, wrong, waits, pictures.fetched, pictures.stored, pictures.bad);
      if (pictures.bad == 0 && right == n && n > 0 && wrong < 0 && (STOP != 0 || (look == LOOKS && n == LOOKS * NUMBERS))) $display("PASS"); else $display("FAIL");
      $finish; end
  end
endmodule
