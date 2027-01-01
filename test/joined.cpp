// The game circuit and the network circuit wired to each other, with nobody in between: the first stone is played with A in the middle of the
// first look, and the computer must answer it by itself. Out: every board the network is given ('L') and every answer the game hears ('a').
// The game stands still while it has nothing to do and nothing reaches it, which saves half the time and changes nothing.
#include "Vconsole.h"
#include "Vnet.h"
#include "verilated.h"
#include <cstdio>
#include <vector>
double sc_time_stamp() { return 0; }
// The memory chip as the network sees it: it takes orders for the pictures in turn, and gives channels back (test/pictures_model.v says the same).
struct Pictures { std::vector<uint16_t> mem = std::vector<uint16_t>(1 << 20); std::vector<uint64_t> line; int doing = 0, n = 0, late = 0; uint32_t home = 0;
  void tick(Vnet& net, bool ordered, uint64_t order) {                     // after the clock's edge: what stood on the wires before it, and what the network sees next
    net.back_valid = 0; if (doing == 0 && !line.empty()) { uint64_t o = line.front(); line.erase(line.begin()); home = (o & 2047) << 9; doing = o >> 11 & 1 ? 2 : 1; n = 0; late = 24; }
    else if (doing && late) late--;
    else if (doing == 1) { net.back_valid = 1; net.back = (uint32_t)mem[home + 2 * n] << 16 | mem[home + 2 * n + 1]; if (++n == 184) doing = 0; }
    else if (doing == 2 && !line.empty()) { uint64_t o = line.front(); line.erase(line.begin()); mem[home + 2 * n] = o >> 16; mem[home + 2 * n + 1] = o; if (++n == 181) doing = 0; }
    if (ordered) line.push_back(order); net.order_full = line.size() >= 15; } };
static const int P = 361; static uint8_t planes[22 * P]; static int16_t nums[19], heard[725];
// first the strongest level, through the menu (Start, up, eight times right, B), a frame each and a frame between; then A, while the network still looks at the empty board
static int pressed(int f) { if (f >= 30 && f < 34) return 1 << 4; if (f % 2 || f < 2 || f > 22) return 0; int k = f / 2 - 1; return k == 0 ? 1 << 15 : k == 1 ? 1 << 0 : k < 10 ? 1 << 3 : 1 << 5; }
int main(int argc, char** argv) {
  static Vconsole game; static Vnet net; static Pictures pictures; Verilated::commandArgs(argc, argv); setvbuf(stdout, nullptr, _IOFBF, 1 << 16);
  FILE* f = fopen("test/data19/net_tape.bin", "rb"); if (!f) return 2; std::vector<uint64_t> tape; uint8_t b[6];
  while (fread(b, 1, 6, f) == 6) { uint64_t v = 0; for (int i = 0; i < 6; i++) v = v << 8 | b[i]; tape.push_back(v); }
  size_t at = 0; int calm = 0, looks = 0; bool go1 = false, go2 = false, over = false; long since = 0;
  for (long t = 0; t < 130000000 && looks < 3; t++) {
    bool reset = t < 4; long inFrame = (t - 4) % 1237500; int frame = (t - 4) / 1237500;      // a sixtieth of a second
    bool hear = net.write_valid && net.write_pic == 2 || over || net.done, awake = reset || hear || calm < 2000 || (!reset && inFrame < 4);
    if (awake) {
      game.clk = 0; game.rst = reset; game.frame = !reset && inFrame == 0; game.buttons = pressed(frame);
      game.answer = net.write_valid && net.write_pic == 2; game.answer_bank = net.write_bank; game.answer_row = net.write_row; game.answer_value = net.write_value; game.look_done = net.done; game.eval();
      if (game.answer) { int k = net.write_bank, r = net.write_row, i = k == 0 && r == 0 ? 0 : k == 0 && r >= P && r < 3 * P ? r - P + 1 : r == 3 * P && k < 2 ? 723 + k : -1; if (i >= 0) heard[i] = net.write_value; } }
    net.clk = 0; net.rst = reset; net.poke_valid = awake && game.show; net.poke_pic = game.show_picture ? 1 : 3; net.poke_bank = game.show_bank; net.poke_row = game.show_row; net.poke_value = game.show_value;
    net.go = go2; net.tape_valid = !reset; net.tape = tape[at]; net.eval();
    if (net.poke_valid) { if (game.show_picture) planes[(game.show_row / P * 6 + game.show_bank) * P + game.show_row % P] = game.show_value; else nums[game.show_row * 6 + game.show_bank] = game.show_value; }
    bool look = awake && game.look, pull = net.pull && !reset, done = net.done, ordered = net.order_valid && !reset; uint64_t order = net.order;
    if (look) { putchar('L'); fwrite(planes, 1, sizeof planes, stdout); fwrite(nums, 1, sizeof nums, stdout); looks++; since = t; }
    if (done && !over) { putchar('a'); fwrite(heard, 1, sizeof heard, stdout); fprintf(stderr, "look %d took %ld ticks\n", looks, t - since); }
    if (awake) { game.clk = 1; game.eval(); calm = game.quiet ? calm + 1 : 0; } net.clk = 1; net.eval(); pictures.tick(net, ordered, order); go2 = go1; go1 = look; over = done; if (pull) at = (at + 1) % tape.size(); }
  fflush(stdout); return looks < 3; }
