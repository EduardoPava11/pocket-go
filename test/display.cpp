// Plays pages, lands and corners to the screen circuit (src/Display.hs) and writes the pictures it draws, three bytes a pixel. The orders come from tools/display.py:
// 1 a page (399 places, and the 2 x 720 rows of the strips), 2 a land (row and column where its news begins; 361 times two levels), 3 the corners, who you are, does the computer think, 4 let so many pictures go by, 5 write the next one
#include "Vdisplay.h"
#include <cstdio>
#include <vector>
double sc_time_stamp() { return 0; }
int main(int n, char **v) {
  auto *d = new Vdisplay; std::vector<unsigned> w; std::vector<unsigned char> pic; unsigned x; bool fresh = true; long ticks = 0;
  FILE *in = fopen(v[1], "r"), *out = fopen(v[2], "wb"); while (fscanf(in, "%x", &x) == 1) w.push_back(x);
  auto tick = [&](int on) { d->on = on; d->clk = 0; d->eval(); d->clk = 1; d->eval(); ticks++; };
  // what is seen comes six ticks, three pixels, after the picture has moved on
  auto pixel = [&](bool keep) { tick(0); d->on = 1; d->clk = 0; d->eval(); if (d->first) pic.clear(); if (keep && d->seen) { pic.push_back(d->rgb >> 16); pic.push_back(d->rgb >> 8); pic.push_back(d->rgb); } d->clk = 1; d->eval(); ticks++; };
  // one whole picture. If nobody sees it: 41 lines in single ticks if there is a new board (so long the influence takes), then straight to the last line
  auto picture = [&](bool keep) { if (keep) { for (int i = 0; i < 840 * 736; i++) pixel(true); }
    else { for (int i = 0; i < (fresh ? 840 * 41 : 1); i++) tick(1); d->skip = 1; tick(0); d->skip = 0; for (int i = 0; i < 1 + 840 * 15; i++) tick(1); for (int i = 0; i < 840; i++) pixel(false); }
    fresh = false; };
  d->rst = 1; for (int i = 0; i < 4; i++) tick(0); d->rst = 0;
  for (size_t at = 0; w[at];) {
    if (w[at] == 1) { if (d->waits) return 1; for (int i = 0; i < 399; i++) { d->put = 1; d->spot = i / 21 << 5 | i % 21; d->place = w[at + 1 + i]; tick(0); } d->put = 0; for (int i = 0; i < 1440; i++) { d->cut = 1; d->where = i / 720 << 10 | i % 720; d->row = w[at + 400 + i]; tick(0); } d->cut = 0; d->turn = d->with_page = 1; tick(0); d->turn = 0; tick(0); fresh = true; at += 1840; }
    else if (w[at] == 2) { for (int i = 0; i < 361; i++) { d->land = 1; d->point = i; d->levels = w[at + 3 + i]; tick(0); } d->land = 0; d->heard = 1; d->source = w[at + 1] << 5 | w[at + 2]; tick(0); d->heard = 0; tick(0); at += 364; }
    else if (w[at] == 3) { d->scene = w[at + 1] << 17 | w[at + 2] << 12 | w[at + 3] << 7 | w[at + 4] << 2 | w[at + 5] << 1 | w[at + 6]; d->turn = 1; d->with_page = 0; tick(0); d->turn = 0; tick(0); at += 7; }
    else if (w[at] == 4) { for (unsigned i = 0; i < w[at + 1]; i++) picture(false); at += 2; }
    else { picture(true); fwrite(pic.data(), 1, pic.size(), out); pic.clear(); at++; }
  }
  fclose(out); printf("%ld ticks\n", ticks); return 0;
}
