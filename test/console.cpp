// The game's circuit (src/Console.hs) with everything around it that is not the game: the memory chips of the maze and of the thoughts as their data sheet has them, a screen that shows a painted page with the next
// picture while the next one is painted over the one before, and a network whose answers come from outside. tools/maze.mjs plays it through two pipes, in whole numbers of 32 bits:  1 buttons: a new picture begins.
// 2: a round of the program.  3 pass win loss lead 361 361: the network's answer.  4 n k: what is on the screen, n pages of the maze and k of the thoughts.   After 1, 2 and 3 comes back: how much is left to do, how
// still it is, is a page still to be shown, is the network asked.
// 5: the board that the network was given, 22 x 361 bytes and 19 numbers of 16 bits.
#include "Vconsole.h"
#include "../game/chip.h"
#include "verilated.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <utility>
#include <vector>
double sc_time_stamp() { return 0; }
static Vconsole *d; static FILE *in, *out; static long ticks, slowest;
void wrong(const char *what) { printf("FAIL: %s, in tick %ld\n", what, ticks); fflush(stdout); exit(1); }

// a page: the places of the board, the rows of the two sides, the tiles of the map. Two of them, and what nobody has painted is rubbish
struct Page { uint32_t places[399], tiles[1024]; uint8_t rows[1440]; }; static Page pages[2], *painted = pages, *shown = pages + 1; struct Told { int you, when, flags; uint32_t view; }; static Told seen;
static Chips *chips; static int8_t news[2][512], land[2][361]; static int from = -1; static bool waiting, page, asked; static uint8_t planes[22 * 361]; static int16_t nums[19]; static int rounds; static int32_t open_, still;

static void tick() {
  d->clk = 1; d->eval(); d->clk = 0; ticks++;
  chips->tick(*d); d->eval();
  if (d->put) { int r = d->spot >> 5, c = d->spot & 31; if (r > 18 || c > 20) wrong("a place that is not there was painted"); if (waiting) wrong("it paints on a page that has not been shown"); painted->places[r * 21 + c] = d->place; }
  if (d->cut) { int r = d->where & 1023; if (r > 719) wrong("a row that is not there was painted"); if (waiting) wrong("it paints on a page that has not been shown"); painted->rows[(d->where >> 10) * 720 + r] = d->row; }
  if (d->lays) { if (waiting) wrong("it paints on a page that has not been shown"); painted->tiles[d->floor] = d->tile; }
  if (d->land) { news[0][d->point] = d->levels >> 8; news[1][d->point] = d->levels; } if (d->heard) { for (int k = 0; k < 2; k++) for (int i = 0; i < 361; i++) land[k][i] = news[k][i]; from = (d->source >> 5) * 19 + (d->source & 31); }
  if (d->turn) { waiting = true; page = page || d->with_page; }  // what is told beside it holds as it stands when the picture begins
  if (d->rests) { rounds++; open_ = (int32_t)(d->open << 12) >> 12; still = (int32_t)(d->still << 12) >> 12; }
  if (d->show) { if (d->show_picture) planes[(d->show_row / 361 * 6 + d->show_bank) * 361 + d->show_row % 361] = d->show_value; else nums[d->show_row * 6 + d->show_bank] = d->show_value; }
  if (d->look) asked = true; d->showing = waiting;
}
static void round_(int n) { long t = ticks; rounds = 0; while (rounds < n) { tick(); if (ticks - t > 60000000) wrong("the program does not come to an end"); } if (n > 1 && ticks - t > slowest) slowest = ticks - t; }
static int32_t get() { int32_t v; if (fread(&v, 4, 1, in) != 1) exit(0); return v; }
static void say(int32_t v) { fwrite(&v, 4, 1, out); }

int main(int argc, char **argv) {
  if (argc < 3) return 2; d = new Vconsole; chips = new Chips; for (auto &p : pages) { for (auto &v : p.places) v = chips->maze.roll() >> 12; for (auto &v : p.tiles) v = chips->maze.roll() >> 2; for (auto &v : p.rows) v = chips->maze.roll() >> 30; }
  in = fopen(argv[1], "rb"); out = fopen(argv[2], "wb"); if (!in || !out) return 2;
  d->clk = 0; d->rst = 1; d->buttons = 0; d->frame = d->answer = d->look_done = d->showing = 0; d->eval(); for (int i = 0; i < 4; i++) { d->clk = 1; d->eval(); d->clk = 0; d->eval(); } d->rst = 0; d->eval();
  for (;;) switch (int what = get()) {
    case 1: d->buttons = get(); if (waiting) { if (page) std::swap(shown, painted); seen = {(int)(d->scene >> 12 & 1023), (int)(d->scene >> 2 & 1023), (int)((d->scene >> 1 & 1) | (d->scene & 1) << 1 | d->on_map << 2), d->view}; waiting = page = false; }
      d->showing = 0; d->frame = 1; tick(); d->frame = 0; [[fallthrough]];
    case 2: round_(what == 1 ? 2 : 1); say(open_); say(still); say(waiting); say(asked); fflush(out); break;
    case 3: { int32_t pass = get(), win = get(), loss = get(), lead = get(), v[722]; for (int &x : v) x = get(); d->answer = 1; auto put = [&](int bank, int row, int x) { d->answer_bank = bank; d->answer_row = row; d->answer_value = x; tick(); };
      put(0, 0, pass); for (int i = 0; i < 361; i++) { put(0, 361 + i, v[i]); put(0, 722 + i, v[361 + i]); put(2, 722 + i, 77); } put(0, 1083, win); put(1, 1083, loss); put(2, 1083, 5); put(3, 1083, 6); put(4, 1083, lead);
      d->answer = 0; asked = false; for (int i = 0; i < 9; i++) tick(); d->look_done = 1; tick(); d->look_done = 0; round_(2); say(open_); say(still); say(waiting); say(asked); fflush(out); break; }
    case 4: { int n = get(), k = get(); for (uint32_t v : shown->places) say(v); for (uint8_t v : shown->rows) say(v); for (uint32_t v : shown->tiles) say(v); say(seen.you); say(seen.when); say(seen.flags); say(seen.view); for (auto &l : land) for (int8_t v : l) say(v);
      say(from); say(slowest); fwrite(chips->maze.w.data(), 1024, n, out); fwrite(chips->thoughts.w.data(), 1024, k, out); fflush(out); break; }
    case 5: fwrite(planes, 1, sizeof planes, out); fwrite(nums, 2, 19, out); fflush(out); break;
    default: return 0;
  }
}
