// The line-at-a-time rules, on 9 x 9 or 19 x 19: every step's board, free points, ko, turn, pictures and numbers must be exactly right.
module tb_umpire;
  parameter STEPS = 1000, SIDE = 19, FROM = 0; localparam P = SIDE * SIDE, W = 319 + 26 * P, R = $clog2(64 * P);
  reg clk = 0, rst = 1; always #1 clk = ~clk;
  reg [W-1:0] step [0:STEPS-1]; reg [W-1:0] want; reg [1:0] what = 0; reg pass = 0; reg [4:0] tl = 0, tc = 0, peek = 0;
  wire ready, sent, refused, wn, put, picture; wire [SIDE-1:0] b, w, al, ko; wire [2:0] bank; wire [R-1:0] row; wire [15:0] value;
  umpire dut(.clk(clk), .rst(rst), .what(what), .pass(pass), .to_line(tl), .to_col(tc), .peek(peek), .ready(ready), .sent(sent), .refused(refused), .white_next(wn),
             .black(b), .white(w), .allowed(al), .ko(ko), .put(put), .bank(bank), .row(row), .value(value), .picture(picture));
  integer k = FROM, st = 0, puts = 0, bad = 0, wrong = 0, first = -1, no = 0, c, l = 0, why = 0; longint t = 0, move0 = 0, slow = 0, all = 0, tell0 = 0, tell = 0; reg ok; string file;
  initial begin if (!$value$plusargs("file=%s", file)) file = "test/data19/umpire.hex"; $readmemh(file, step); end
  always @(negedge clk) begin
    rst <= t < 4; t = t + 1; what <= 0; if (refused) no = no + 1;
    if (put) begin puts = puts + 1;                  // where it lands says what it is: a point of a picture, or a number
      if (picture) begin c = (row / P) * 6 + bank; if (c > 21 || value !== {15'd0, want[c * P + row % P]}) begin if (bad == 0) why = c; bad = bad + 1; end end
      else begin c = row * 6 + bank; if (c > 18 || value !== want[22 * P + 16 * c +: 16]) begin if (bad == 0) why = 100 + c; bad = bad + 1; end end end
    case (st)
      0: if (t > 8 && ready) begin want = step[k]; what <= want[W-1 -: 2]; pass <= want[W-3]; tl <= want[W-4 -: 5]; tc <= want[W-9 -: 5]; puts = 0; bad = 0; no = 0; st = 1; move0 = t; end
      1: st = 2;
      2: if (ready) begin ok = no == want[W-14] && wn == want[22*P+304]; if (!ok) why = 200; if (t - move0 > slow) slow = t - move0; all = all + t - move0; l = 0; peek <= 0; st = 5; end
      5: st = 6; 6: st = 7;
      7: begin if ({b, w, al, ko} !== {want[22*P+305+3*P+l*SIDE +: SIDE], want[22*P+305+2*P+l*SIDE +: SIDE], want[22*P+305+P+l*SIDE +: SIDE], want[22*P+305+l*SIDE +: SIDE]}) begin ok = 0; why = 300 + l; end
           l = l + 1; if (l == SIDE) begin what <= 3; pass <= 0; st = 3; tell0 = t; end else begin peek <= l; st = 5; end end
      3: st = 4;
      4: if (ready) begin tell = t - tell0; if (!ok || puts != 22 * P + 19 || bad != 0) begin wrong = wrong + 1; if (first < 0) begin first = k; $display("step %0d is wrong first: %0d (a picture, 100: a number, 200: turn or refusal, 300: a line of the board), %0d points", k, why, bad); end end k = k + 1; st = 0; end
    endcase
    if (k == STEPS || t - move0 > 20000000) begin
      $display("Umpire in Verilog, %0d x %0d: %0d of %0d steps right, first wrong one %0d, slowest move %0d ticks, all moves %0d ticks, pictures %0d ticks", SIDE, SIDE, k - FROM - wrong, STEPS - FROM, first, slow, all, tell);
      if (k == STEPS && wrong == 0) $display("PASS"); else $display("FAIL, stopped in step %0d", k); $finish; end
  end
endmodule
