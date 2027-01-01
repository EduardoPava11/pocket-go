// Plays boards, maps and menus to the joined screen (src/Screens.hs) and writes the pictures it draws, three bytes a pixel. The orders come from tools/screens.py, as in test/display.cpp:
// 1 a page of the board (399 places, and the 2 x 720 rows of the strips), 2 a land (row and column where its news begins; 361 times two levels), 3 the corners, who you are, does the computer think, is the map seen, and how it is looked at,
// 4 let so many pictures go by, 5 write this one, 6 a page of the map (1,024 tiles). As on the chip the beam never waits: what is painted or told comes while the first lines of a picture are drawn, and is seen with the next one
#include "Vscreens.h"
#include <cstdio>
#include <vector>
double sc_time_stamp() { return 0; }
int main(int n, char **v) {
  auto *d = new Vscreens; std::vector<unsigned> w; std::vector<unsigned char> pic; unsigned x; long ticks = 0; bool begun = false, fresh = true; const size_t ALL = 800 * 720 * 3;
  FILE *in = fopen(v[1], "r"), *out = fopen(v[2], "wb"); while (fscanf(in, "%x", &x) == 1) w.push_back(x);
  auto tick = [&](int on) { d->on = on; d->clk = 0; d->eval(); d->clk = 1; d->eval(); ticks++; d->put = d->cut = d->land = d->heard = d->turn = d->lays = 0; };
  // a pixel takes two ticks; in the first one something may be painted or told. Its colour comes six ticks after the beam, and stays for both: if it does not, we write down another one, and no picture will be right
  auto pixel = [&] { d->on = 0; d->clk = 0; d->eval(); unsigned was = d->rgb; bool saw = d->seen; tick(0); d->on = 1; d->clk = 0; d->eval(); if (d->first) { pic.clear(); begun = true; }
    if (d->seen && pic.size() < ALL) { unsigned c = saw && was == d->rgb ? d->rgb : ~d->rgb; pic.push_back(c >> 16); pic.push_back(c >> 8); pic.push_back(c); } d->clk = 1; d->eval(); ticks++; };
  // a picture that nobody sees: 41 lines in single ticks if there is a new board (so long the influence takes), then straight to the last line
  auto unseen = [&] { for (int i = 0; i < (fresh ? 840 * 41 : 1); i++) tick(1); d->skip = 1; tick(0); d->skip = 0; for (int i = 0; i < 1 + 840 * 15; i++) tick(1); for (int i = 0; i < 840; i++) pixel(); pic.clear(); fresh = false; };
  d->skip = 0; d->rst = 1; for (int i = 0; i < 4; i++) tick(0); d->rst = 0;
  for (size_t at = 0; w[at];) {
    if (w[at] == 1 || w[at] == 6) if (d->waits) return 1;
    if (w[at] == 1) { for (int i = 0; i < 399; i++) { d->put = 1; d->spot = i / 21 << 5 | i % 21; d->place = w[at + 1 + i]; pixel(); }
      for (int i = 0; i < 1440; i++) { d->cut = 1; d->where = i / 720 << 10 | i % 720; d->row = w[at + 400 + i]; pixel(); } d->turn = 1; d->with_page = 1; pixel(); at += 1840; fresh = true; }
    else if (w[at] == 2) { for (int i = 0; i < 361; i++) { d->land = 1; d->point = i; d->levels = w[at + 3 + i]; pixel(); } d->heard = 1; d->source = w[at + 1] << 5 | w[at + 2]; pixel(); at += 364; }
    else if (w[at] == 3) { d->scene = w[at + 1] << 17 | w[at + 2] << 12 | w[at + 3] << 7 | w[at + 4] << 2 | w[at + 5] << 1 | w[at + 6]; d->on_map = w[at + 7]; d->view = w[at + 8]; d->turn = 1; d->with_page = 0; pixel(); at += 9; }
    else if (w[at] == 4) { for (unsigned i = 0; i < w[at + 1]; i++) unseen(); at += 2; }
    else if (w[at] == 6) { for (int i = 0; i < 1024; i++) { d->lays = 1; d->floor = i; d->tile = w[at + 1 + i]; pixel(); } d->turn = 1; d->with_page = 1; pixel(); at += 1025; }
    else { while (pic.size() < ALL) pixel(); fwrite(pic.data(), 1, pic.size(), out); begun = false; while (!begun) pixel(); fresh = false; at++; }
  }
  fclose(out); printf("%ld ticks\n", ticks); return 0;
}
