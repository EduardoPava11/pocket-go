// The isometric screen circuit (src/Hill.hs) and a beam for it. The test (test/hill.cpp) and the page to walk on (tools/walk.cpp) paint with this.
#include "Vhill.h"
double sc_time_stamp() { return 0; }
struct Hill {
  Vhill d; int page = 0;
  void tick() { d.clk = 0; d.eval(); d.clk = 1; d.eval(); }
  Hill() { d.rst = 1; for (int i = 0; i < 4; i++) tick(); d.rst = 0; }
  // 1,024 tiles and how they are looked at; then the lines from "from" up to "to". A pixel takes two ticks, and its colour comes six ticks after the beam. pixel(x, y, colour)
  template <class F> void paint(const unsigned *tiles, unsigned view, int from, int to, F pixel) {
    d.on = 0; d.put = 1; for (int i = 0; i < 1024; i++) { d.spot = i; d.tile = tiles[i]; tick(); } d.put = 0; d.page = page ^= 1; d.view = view;
    int x = 740, y = (from + 735) % 736, bx[3], by[3];       // it starts before its first line: the circuit looks up to 70 pixels ahead
    for (int n = 0; ; n++) {
      d.x = x; d.y = y; d.on = 0; tick(); d.on = 1; d.clk = 0; d.eval(); int k = n % 3;
      if (n >= 3) { if (by[k] == to) return; if (bx[k] < 800 && by[k] >= from && by[k] < to) pixel(bx[k], by[k], unsigned(d.rgb)); }
      d.clk = 1; d.eval(); bx[k] = x; by[k] = y; if (++x == 840) x = 0, y = y == 735 ? 0 : y + 1; }
  }
};
