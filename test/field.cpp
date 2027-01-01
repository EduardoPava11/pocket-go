// Plays boards and readings of the network to the land's circuit (src/Field.hs) and writes the pictures it draws, three bytes a pixel. The orders come from tools/field.py:
// 1 a reading (once or twice heard, White to move, line and column of the newest stone, 361 numbers), 2 let so many pictures go by, 3 write the next one, 4 a board (361 stones, and in the two bits above each the lines that go on from there: 2 to the right, 1 down), 0 the end.
#include "Vfield.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int n, char **v) {
  auto *d = new Vfield; std::vector<unsigned> w; std::vector<unsigned char> pic; unsigned x; bool fresh = true; long ticks = 0;
  FILE *in = fopen(v[1], "r"), *out = fopen(v[2], "wb"); while (fscanf(in, "%x", &x) == 1) w.push_back(x);
  auto tick = [&](int on) { d->on = on; d->clk = 0; d->eval(); d->clk = 1; d->eval(); ticks++; };
  auto pixel = [&](bool keep) { tick(0); d->on = 1; d->clk = 0; d->eval(); if (d->first) pic.clear(); if (keep && d->seen) { pic.push_back(d->rgb >> 16); pic.push_back(d->rgb >> 8); pic.push_back(d->rgb); } d->clk = 1; d->eval(); ticks++; };      // two ticks, as on the chip. However long it stood at the first pixel, that is one pixel
  // one whole picture. If nobody sees it: 41 lines in single ticks if there is a new board (so long the influence takes), then straight to the last line
  auto picture = [&](bool keep) { if (keep) { for (int i = 0; i < 840 * 736; i++) pixel(true); }
    else { if (fresh) for (int i = 0; i < 840 * 41; i++) tick(1); d->skip = 1; tick(0); d->skip = 0; for (int i = 0; i < 1 + 840 * 15; i++) tick(1); for (int i = 0; i < 840; i++) pixel(false); }
    fresh = false; };
  d->rst = 1; for (int i = 0; i < 4; i++) tick(0); d->rst = 0;
  for (size_t at = 0; w[at];) {
    if (w[at] == 1) { d->heard = 0; d->white = w[at + 2]; d->newest = w[at + 3] << 5 | w[at + 4]; for (int i = 0; i < 361; i++) { d->hears = 1; d->spot = i; d->own = w[at + 5 + i]; tick(0); } d->hears = 0; for (int i = 0; i < 5; i++) tick(0); d->heard = w[at + 1]; tick(0); at += 366; }
    else if (w[at] == 4) { for (int i = 0; i < 361; i++) { d->put = 1; d->place = i; d->stone = w[at + 1 + i] & 3; d->lines = w[at + 1 + i] >> 2; tick(0); } d->put = 0; tick(0); fresh = true; at += 362; }
    else if (w[at] == 2) { for (unsigned i = 0; i < w[at + 1]; i++) picture(false); at += 2; }
    else { picture(true); fwrite(pic.data(), 1, pic.size(), out); pic.clear(); at++; }
  }
  fclose(out); printf("%ld ticks\n", ticks); return 0;
}
