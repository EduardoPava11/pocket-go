// A strict stand-in for the Pocket's memory chip. It counts every broken rule. The shortest times are counted at 148.5 MHz (6.734 ns a tick), the longest
// at 111.375 MHz (8.979 ns), where the reader runs today: what passes here is right at both speeds.
// A new start of the reader may leave out the 40 refreshes of its first 0.3 ms: the chip loses nothing in 64 ms.
// Times from the AS4C16M32MSA-6 data sheet: open 18 ns = 3, close 18 ns = 3, open at least 48 ns = 8, row to row 60 ns = 9,
// refresh 80 ns = 12, write to close 15 ns = 3, 200 us at the start = 29,700, 8,192 refreshes in 64 ms = one in 870, open at most 100 us = 11,137.
module sdram_model(input clk, input [12:0] a, input [1:0] ba, input ras_n, cas_n, we_n, input [15:0] dq_in, input drive, output reg [15:0] dq_out);
  reg [15:0] mem [0:33554431];
  reg open [0:3]; reg [12:0] row [0:3]; integer act [0:3], pre [0:3]; integer now = 0, refs = 0, lref = -100, lmode = -100, lwr = -100, broken = 0, reads = 0, set = 0, k, awake = 0;
  reg sv [0:31]; reg [24:0] sa [0:31];
  initial begin for (k = 0; k < 4; k = k + 1) begin open[k] = 0; act[k] = -100; pre[k] = -100; end for (k = 0; k < 32; k = k + 1) sv[k] = 0; end
  task bad(input integer why); begin broken = broken + 1; if (broken < 6) $display("memory rule %0d broken at tick %0d", why, now); end endtask
  wire any = open[0] | open[1] | open[2] | open[3];
  always @(posedge clk) begin
    if ({ras_n, cas_n, we_n} != 3'b111 && !awake) begin if (now < 29700) bad(1); awake = 1; end
    case ({ras_n, cas_n, we_n})
      3'b011: begin if (open[ba]) bad(2); if (now - pre[ba] < 3) bad(3); if (now - act[ba] < 9) bad(4); if (now - lref < 12) bad(5); if (now - lmode < 2) bad(6); if (set < 2 || set % 2 != 0) bad(7);
                for (k = 0; k < 4; k = k + 1) if (now - act[k] < 2) bad(8); open[ba] = 1; row[ba] = a; act[ba] = now; end
      3'b101: begin if (!open[ba]) bad(9); if (now - act[ba] < 3) bad(10); reads = reads + 1;
                for (k = 0; k < 8; k = k + 1) begin sv[(now + 2 + k) % 32] = 1; sa[(now + 2 + k) % 32] = {row[ba], ba, a[9:3], a[2:0] + k[2:0]}; end end
      3'b100: begin if (!open[ba]) bad(11); if (now - act[ba] < 3) bad(12); if (!drive) bad(13); mem[{row[ba], ba, a[9:0]}] = dq_in; lwr = now; end
      3'b010: begin if (!a[10]) bad(14); if (now - lwr < 3) bad(15);
                for (k = 0; k < 4; k = k + 1) if (open[k]) begin if (now - act[k] < 8) bad(16); if (now - act[k] > 11137) bad(17); open[k] = 0; pre[k] = now; end else if (!set) pre[k] = now;
                for (k = 2; k < 14; k = k + 1) sv[(now + k + 0) % 32] = (k == 2) ? sv[(now + k) % 32] : 0;
                // data asked for before still comes for two more ticks
              end
      3'b001: begin if (any) bad(18); for (k = 0; k < 4; k = k + 1) if (now - pre[k] < 3) bad(19); if (now - lref < 12) bad(20); refs = refs + 1; lref = now; end
      3'b000: begin if (any) bad(21); if (now - lref < 12) bad(22); if (refs < 2) bad(23); if (ba == 0 && a != 13'b01000110011) bad(24); lmode = now; set = set + 1; end
      default: ;
    endcase
    if (awake && (now - 29700) / 870 > refs + 47 + 20 * set) begin bad(25); refs = refs + 1; end
    if (awake && now - lref > 40000) begin bad(26); lref = now; end      // 0.36 ms without any refresh: the reader hangs
    dq_out <= sv[now % 32] ? mem[sa[now % 32]] : 16'hdead; sv[now % 32] = 0; now = now + 1;
  end
endmodule
