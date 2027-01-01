// The two screen circuits of the game in a browser: the map (src/Hill.hs) and the board (src/Display.hs), both as Verilator makes them from their Verilog. The page (index.html) fills their memories and shows what they paint.
#include "../../test/hill.h"
#include "Vdisplay.h"
#include <emscripten.h>
static unsigned tiles[1024], places[399], land[361], rows[1440], out[800 * 720];
static unsigned rgb(unsigned c) { return 0xff000000u | (c & 255) << 16 | (c & 0xff00) | c >> 16; }
struct Board {
  Vdisplay d; bool fresh = true;
  void tick(int on) { d.on = on; d.clk = 0; d.eval(); d.clk = 1; d.eval(); }
  Board() { d.rst = 1; for (int i = 0; i < 4; i++) tick(0); d.rst = 0; }
  // a pixel takes two ticks, and its colour comes six ticks after the beam: so this is the colour of the third pixel before
  unsigned pixel() { tick(0); d.on = 1; d.clk = 0; d.eval(); unsigned c = d.rgb; d.clk = 1; d.eval(); return c; }
  // below the picture the land moves on; the last line is there to prepare the first one
  void finish() { d.skip = 1; tick(0); d.skip = 0; for (int i = 0; i < 1 + 840 * 15; i++) tick(1); for (int i = 0; i < 840; i++) pixel(); fresh = false; }
  // a picture that nobody sees. After something new it takes 41 lines until the influence of the stones is known
  void skip() { if (fresh) for (int i = 0; i < 840 * 41; i++) tick(1); finish(); }
  void paint() { for (int at = -3; at < 720 * 840; at++) { unsigned c = pixel(); if (at >= 0 && at % 840 < 800) out[at / 840 * 800 + at % 840] = rgb(c); } finish(); }
  void tell(unsigned scene, bool page) { d.scene = scene; d.turn = 1; d.with_page = page; tick(0); d.turn = 0; tick(0); }
  void load(unsigned scene, unsigned source) {
    while (d.waits) skip();
    for (int i = 0; i < 1440; i++) { d.cut = 1; d.where = i / 720 << 10 | i % 720; d.row = rows[i]; tick(0); } d.cut = 0;
    for (int i = 0; i < 399; i++) { d.put = 1; d.spot = i / 21 << 5 | i % 21; d.place = places[i]; tick(0); } d.put = 0; tell(scene, true);
    for (int i = 0; i < 361; i++) { d.land = 1; d.point = i; d.levels = land[i]; tick(0); } d.land = 0; d.heard = 1; d.source = source; tick(0); d.heard = 0; tick(0); fresh = true; }
};
static Hill *hill; static Board *board;
extern "C" {
EMSCRIPTEN_KEEPALIVE unsigned *room(int which) { return which == 0 ? tiles : which == 1 ? places : which == 2 ? land : rows; }
EMSCRIPTEN_KEEPALIVE unsigned *paint(unsigned view, int from, int to) { if (!hill) hill = new Hill; hill->paint(tiles, view, from, to, [&](int x, int y, unsigned c) { out[(y - from) * 800 + x] = rgb(c); }); return out; }
// a new board; the same board with the corners elsewhere; and the picture that comes so many pictures later
EMSCRIPTEN_KEEPALIVE void load(unsigned scene, unsigned source) { if (!board) board = new Board; board->load(scene, source); }
EMSCRIPTEN_KEEPALIVE void look(unsigned scene) { board->tell(scene, false); }
EMSCRIPTEN_KEEPALIVE void skip(int pictures) { while (pictures--) board->skip(); }
EMSCRIPTEN_KEEPALIVE unsigned *later(int pictures) { for (int i = 1; i < pictures; i++) board->skip(); board->paint(); return out; }
}
