// Rules and network in one circuit, at the same time: three looks at real boards, and the rules playing on while the network looks.
// Every board, every number of the network and every move it picks must be exactly right. SIDE is 9 or 19.
module tb_both;
  parameter SIDE = 19, STEPS = 100; localparam P = SIDE * SIDE, R = $clog2(64 * P), W = (4 * P + 18 + 3) / 4 * 4, NUMBERS = (SIDE == 19 ? 25933 : 25928) * P;
  reg clk = 0, rst = 1; always #1 clk = ~clk;
  reg [W-1:0] step [0:STEPS-1]; reg [W-1:0] want; reg [1:0] what = 0; reg pass = 0; reg [4:0] tl = 0, tc = 0, peek = 0; reg tv = 0, pulled = 0; reg [47:0] tape = 0, nextw; reg [39:0] num;
  wire pull, ready, refused, looking, waiting, wn, wv, picked, pp; wire [SIDE-1:0] b, w, al, ko; wire [1:0] wp; wire [2:0] wb; wire [R-1:0] wr; wire [15:0] wx; wire [4:0] pl, pc;
  both dut(.clk(clk), .rst(rst), .what(what), .pass(pass), .to_line(tl), .to_col(tc), .peek(peek), .tape_valid(tv), .tape(tape), .pull(pull), .ready(ready), .refused(refused), .looking(looking), .waiting(waiting),
           .white_next(wn), .black(b), .white(w), .allowed(al), .ko(ko), .write_valid(wv), .write_pic(wp), .write_bank(wb), .write_row(wr), .write_value(wx), .picked(picked), .pick_pass(pp), .pick_line(pl), .pick_col(pc),
           .order_valid(ov), .order(o), .order_full(fu), .back_valid(bv), .back(bk));
  wire ov, fu, bv; wire [32:0] o; wire [31:0] bk;
  pictures_model #(.PAIRS((P + 1) / 2), .BACKS((P + 7) / 8 * 4)) pictures(.clk(clk), .order_valid(ov), .order(o), .full(fu), .back_valid(bv), .back(bk));
  integer k = 0, st = 0, l = 0, r, ft, fw, badboards = 0, right = 0, n = 0, looks = 0, picks = 0, asked = 0, during = 0, during0 = 0, first = -1; reg [10:0] pick [0:7]; reg was = 0;
  longint work0 = 0, look0 = 0, t = 0, busy = 0, same = 0, idle = 0, ended = 0, held = 0;
  initial if (SIDE == 9) begin $readmemh("test/data/both.hex", step); ft = $fopen("test/data/net_tape.bin", "rb"); fw = $fopen("test/data/net_writes.bin", "rb"); end
          else begin $readmemh("test/data19/both.hex", step); ft = $fopen("test/data19/net_tape.bin", "rb"); fw = $fopen("test/data19/net_writes.bin", "rb"); end
  always @(negedge clk) begin
    rst <= t < 4; t = t + 1; what <= 0;
    if (tv && pulled) tv = 0;                                                     // the memory: a word is always waiting
    if (!tv) begin r = $fread(nextw, ft); if (r != 6) begin r = $fseek(ft, 0, 0); r = $fread(nextw, ft); end tape = nextw; tv = 1; end
    pulled = pull;
    if (wv) begin r = $fread(num, fw); if (r == 5 && num[R+20:0] === {wp, wb, wr, wx}) right = right + 1; else if (first < 0) first = n; n = n + 1; end
    if (picked) begin if ({pp, pl, pc} === (pick[looks][10] ? {1'b1, 10'd0} : pick[looks])) picks = picks + 1; else $display("look %0d picks pass %0d line %0d column %0d, wanted %b", looks, pp, pl, pc, pick[looks]); looks = looks + 1; end
    if (looking) busy = busy + 1; if (looking && !ready && !waiting) same = same + 1; if (waiting) held = held + 1;
    if (was && !looking) begin ended = t; $display("  look %0d took %0d ticks; meanwhile the rules played %0d moves in %0d ticks", looks, t - look0, during - during0, same - work0); end
    if (!was && looking) begin if (ended != 0) idle = idle + t - ended; look0 = t; during0 = during; work0 = same; end was = looking;
    case (st)
      0: if (t > 8 && ready && k < STEPS) begin want = step[k]; what <= want[W-4 -: 2]; pass <= want[W-6]; tl <= want[W-7 -: 5]; tc <= want[W-12 -: 5];
           if (want[W-4 -: 2] == 3) begin pick[asked] = want[W-6 -: 11]; asked = asked + 1; end else if (looking) during = during + 1; st = 1; end
      1: st = 2;
      2: if (ready) begin l = 0; peek <= 0; st = 3; if (wn != want[W-18-4*P]) badboards = badboards + 1; end
      3: st = 4; 4: st = 5;
      5: begin if ({b, w, al, ko} !== {want[W-17-P+l*SIDE +: SIDE], want[W-17-2*P+l*SIDE +: SIDE], want[W-17-3*P+l*SIDE +: SIDE], want[W-17-4*P+l*SIDE +: SIDE]}) badboards = badboards + 1;
           l = l + 1; if (l == SIDE) begin st = 0; k = k + 1; end else begin peek <= l; st = 3; end end
    endcase
    if ((k == STEPS && looks == asked && !looking) || t > (SIDE == 9 ? 60000000 : 250000000)) begin
      $display("Both in Verilog, %0d x %0d: %0d of %0d boards right, %0d of %0d numbers right (first wrong %0d), %0d of %0d picks right", SIDE, SIDE, k - badboards, STEPS, right, n, first, picks, looks);
      $display("  %0d ticks in all, the network looked for %0d; the rules worked in %0d of those ticks and played %0d moves in them; a ready board waited %0d ticks; %0d ticks between two looks", t, busy, same, during, held, idle);
      if (pictures.bad == 0 && k == STEPS && badboards == 0 && right == n && n == asked * NUMBERS && picks == asked && looks == asked) $display("PASS"); else $display("FAIL, stopped in step %0d", k); $finish; end
  end
endmodule
