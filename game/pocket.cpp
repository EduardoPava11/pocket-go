// The Pocket on this Mac: the game circuit and the screen circuit, tick by tick. This file knows no Go.
// It is driven over pipes, one frame at a time.
//   in:   'b' and 2 bytes: the buttons held in this frame ('n': the same, and no picture wanted)      'a' and 725 numbers of 2 bytes: the network's answers (pass, 361 moves, 361 owners, win, loss)
//   out:  'L', 22 x 361 bytes and 19 numbers of 2 bytes: a board for the network       'F' and 144,000 bytes: a new picture, four pixels a byte
//         '.' and board, total, known, you, ticks (5 numbers of 4 bytes): the frame is over
#include "Vconsole.h"
#include "Vdisplay.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <vector>
double sc_time_stamp() { return 0; }
static const int P = 361, FRAME = 840 * 736;
static Vconsole game; static Vdisplay glass;
static int beam = -1; static uint8_t picture[144000], points[512], past[512]; static bool dirty = true;
static uint8_t planes[22 * P]; static int16_t nums[19];
static void put(const void* p, size_t n) { fwrite(p, 1, n, stdout); }
static bool get(void* p, size_t n) { return fread(p, 1, n, stdin) == n; }

static void glassTick(bool keep) {                         // one pixel of the screen
  glass.clk = 1; glass.eval(); glass.clk = 0; glass.eval(); beam = glass.frame ? 0 : beam < 0 ? -1 : beam + 1;
  if (keep && glass.seen) { int x = beam % 840, y = beam / 840, i = y * 800 + x; if (i < 576000) { int s = 2 * (i & 3); picture[i >> 2] = (picture[i >> 2] & ~(3 << s)) | glass.shade << s; } } }

template <class A, class B> static void same(A& to, const B& from) { if (memcmp(&to, &from, sizeof to)) { memcpy(&to, &from, sizeof to); dirty = true; } }
static void wires() {                                      // everything the game tells the screen, except what lies on the points
  same(glass.cursor, game.cursor); same(glass.last, game.last); same(glass.white_next, game.white_next); same(glass.thinking, game.thinking); same(glass.by_black, game.by_black); same(glass.by_white, game.by_white);
  same(glass.moves, game.moves); same(glass.viewing, game.viewing); same(glass.words_on, game.words_on); same(glass.chosen, game.chosen); same(glass.words, game.words); }

static bool gameTick() {                                   // one tick of the game; true: a board for the network is ready
  game.clk = 0; game.eval();
  if (game.show) { if (game.show_picture) { int c = game.show_row / P * 6 + game.show_bank; planes[c * P + game.show_row % P] = game.show_value; } else nums[game.show_row * 6 + game.show_bank] = game.show_value; }
  bool p = game.put && points[game.spot] != game.point, q = game.past && past[game.past_move] != game.past_chance, look = game.look;
  if (p) points[game.spot] = game.point; if (q) past[game.past_move] = game.past_chance;
  if (p || q) { glass.put = p; glass.spot = game.spot; glass.point = game.point; glass.past = q; glass.past_move = game.past_move; glass.past_chance = game.past_chance; glassTick(false); glass.put = glass.past = 0; dirty = true; }
  game.clk = 1; game.eval(); return look; }

int main(int argc, char** argv) {
  Verilated::commandArgs(argc, argv); memset(points, 255, sizeof points); memset(past, 255, sizeof past); setvbuf(stdout, nullptr, _IOFBF, 1 << 18);
  game.rst = glass.rst = 1; for (int i = 0; i < 4; i++) { gameTick(); glassTick(false); } game.rst = glass.rst = 0; while (beam < 0) glassTick(false);
  const long ticks = getenv("TICKS") ? atol(getenv("TICKS")) : 0;      // 0: every frame lasts until the game has nothing left to do. Else exactly so many ticks, as on the chip (1,237,500)
  int turn = 0; unsigned char c;
  while (get(&c, 1)) {
    if (c == 'a') { int16_t v[725]; if (!get(v, sizeof v)) break;
      for (int i = 0; i < 725; i++) { game.answer = 1; game.answer_bank = i == 724; game.answer_row = i == 0 ? 0 : i <= 2 * P ? P + i - 1 : 3 * P; game.answer_value = v[i]; gameTick(); }
      game.answer = 0; for (int i = 0; i < 8; i++) gameTick(); game.look_done = 1; for (int i = 0; i < 4; i++) gameTick(); game.look_done = 0; continue; }
    if (c != 'b' && c != 'n') break;
    uint16_t held; if (!get(&held, 2)) break;
    game.buttons = held; game.frame = 1; bool look = gameTick(); game.frame = 0; int calm = 0, n = 1;
    while (ticks ? n < ticks : calm < 1000 && n < 40000000) { bool l = gameTick(); look |= l; n++; calm = game.quiet ? calm + 1 : 0; }      // until the game has nothing left to do
    wires(); if (look) { put("L", 1); put(planes, sizeof planes); put(nums, sizeof nums); }
    if (c == 'b' && (dirty || (game.thinking && turn % 4 == 0))) { for (int i = 0; i < FRAME; i++) glassTick(true); put("F", 1); put(picture, sizeof picture); dirty = false; }
    turn++; int32_t end[5] = {(int)game.board, (int)game.total, (int)game.known, (int)game.you_white, n}; put(".", 1); put(end, sizeof end); fflush(stdout); }
}
