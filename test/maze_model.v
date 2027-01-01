// One of the two memory chips of the game (AS1C8M16PL-70BIN, asked without its clock), for the benches that play the whole core: test/tb_core.v and test/tb_frame.v. The same rules as in game/chip.h, but
// with real time, so that the wires to it and back may take some, and not all of them the same. It counts every broken rule. While it sleeps it hears nothing: the address, the words and the marks may be the other one's.
// Times in ns, from the data sheet of its smaller sister, AS1C4M16PL-70BIN, revision 1.0, tables 13 and 15. Until its time has come, what it says is rubbish.
//   NS: how many ns a unit of the bench's time is      WAKES: ns it needs after the power comes, 150 us by the data sheet      NOTES=1: its last page is the map's own, a number for every turn
module maze_model #(parameter real NS = 0.001, parameter real WAKES = 150000.0, parameter integer NOTES = 0)
  (input [5:0] a, input [15:0] dq_in, input drive, adv_n, ce0_n, ce1_n, oe_n, we_n, output [15:0] dq_out);
  reg [15:0] mem [0:8388607]; integer broken = 0, reads = 0, writes = 0, i; reg [31:0] luck = 32'd2463534242;
  function [31:0] roll(input [31:0] v); reg [31:0] q; begin q = v ^ (v << 13); q = q ^ (q >> 17); roll = q ^ (q << 5); end endfunction
  initial for (i = 0; i < 8388608; i = i + 1) begin luck = roll(luck); mem[i] = luck[15:0]; end
  task bad(input integer why); begin broken = broken + 1; if (broken < 8) $display("maze chip: rule %0d broken at %0.1f us", why, now / 1000.0); end endtask
  real now, stands = -1000.0, awake = -1000.0, slept = -1000.0, marked = -1000.0, ended = -1000.0, speaks = -1000.0, silent = -1000.0, begun = -1000.0, word = -1000.0, t;
  wire ce = !ce0_n || !ce1_n; wire [21:0] adr = {a, dq_in}; reg [22:0] at = 0; reg known = 0;
  reg [31:0] asked = 0, ripe = 0; reg [15:0] rubbish = 16'hdead; wire says = ce && !oe_n && we_n && adv_n;
  assign dq_out = says && known && ripe == asked ? mem[at] : rubbish;
  function real most(input real x, input real y); most = x > y ? x : y; endfunction

  // the address: 5 before the end of its mark and 2 after it, the mark itself 5, the chip awake 7 before its end
  always @(adr or drive) begin now = $realtime * NS; if (!adv_n) stands = now; else if (now - ended < 2.0 && known) bad(1); if (!we_n && ce) word = now; if (!drive && !we_n && ce) bad(2); end
  // the last word of each half is a door to the chip's settings: nobody goes there
  always @(negedge adv_n) begin now = $realtime * NS; marked = now; stands = now; if (now < WAKES) bad(3); end
  always @(posedge adv_n) begin now = $realtime * NS; if (now > 1.0) begin if (ce) begin
    if (!drive) bad(4); if (now - stands < 5.0 || now - marked < 5.0 || now - awake < 7.0) bad(5); if (&adr) bad(17); ended = now; at = {!ce1_n, adr}; end known = ce; asked = asked + 1; end end
  // its two halves: never both; 5 of rest in between; never awake for longer than 4,000
  always @(ce0_n or ce1_n) begin now = $realtime * NS; if (!ce0_n && !ce1_n) bad(6); end
  always @(posedge ce) begin now = $realtime * NS; if (now - slept < 5.0) bad(7); awake = now; asked = asked + 1; end
  always @(negedge ce) begin now = $realtime * NS; if (now - awake > 4000.0) bad(8); if (!we_n) bad(9); slept = now; if (!oe_n) silent = now; known = 0; asked = asked + 1; end
  // it speaks: never while the address is on the wires, and never against us. It lets go of the wires within 7
  always @(negedge oe_n) begin now = $realtime * NS; speaks = now; if (ce) begin if (!adv_n) bad(10); if (!we_n) bad(11); if (drive) bad(12); reads = reads + 1; end asked = asked + 1; end
  always @(posedge oe_n) begin now = $realtime * NS; if (now > 1.0 && ce) silent = now; asked = asked + 1; end
  always @(posedge drive) begin now = $realtime * NS; if (ce && !oe_n) bad(12); if (now - silent < 7.0) bad(13); end
  always @(asked) begin now = $realtime * NS; luck = roll(luck); rubbish = luck[15:0]; t = most(most(stands, marked) + 70.0, most(awake + 70.0, speaks + 20.0)) - now; if (says) ripe <= #(t > 0.0 ? t / NS : 0.0) asked; end
  // writing takes 45; 70 from the address, its mark and the waking on; the word stands for the last 20
  always @(negedge we_n) begin now = $realtime * NS; begun = now; word = now; if (!oe_n && ce) bad(11); end
  always @(posedge we_n) begin now = $realtime * NS; if (now > 1.0 && ce) begin writes = writes + 1;
    if (!known || now - begun < 45.0 || now - most(stands, marked) < 70.0 || now - awake < 70.0) bad(14); if (!drive || now - word < 20.0) bad(15); if (at[22:9] == 16383 ? NOTES == 0 || at[8:0] > 510 : at[8:0] > 436) bad(16); mem[at] = dq_in; end end
endmodule
