// The Pocket on this Mac: the game's circuit and the screen's, tick by tick, and the two memory chips of the game beside them. This file knows no Go, and no colours either: both come from the circuits.
// It is driven over two pipes, one picture at a time.
//   in:   'b' and 2 bytes: a picture goes by with these buttons held. It is drawn if there is something new on it. What the game paints while it goes by is on the next one, as on the chip ('d': it is drawn anyway)
//         'c' and 2 bytes: the same for somebody who watches: a picture comes every second time, if this Mac can draw them so fast, but at least every 24th. The others go by unseen, and so the colours live
//         'n' and 2 bytes: the same for nobody: the screen stands still
//         'a' and 726 numbers of 2 bytes: the network's answer (pass, 361 moves, 361 owners, win, loss, lead)
//   out:  'L', 22 x 361 bytes and 19 numbers of 2 bytes: a board for the network
//         'F', its number (4 bytes) and 800 x 720 x 3 bytes: a picture
//         '.' and 3 numbers of 4 bytes: the picture has gone by. How much is left to do, how long nobody has pressed anything (at most 16), is there a page still to be shown
// The screen circuit needs longer for a picture than a picture lasts. So it can be there several times (pocket 3): all of them hear the same, and they draw in turn.
#include "Vconsole.h"
#include "Vscreens.h"
#include "chip.h"
#include "verilated.h"
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <thread>
double sc_time_stamp() { return 0; }
static const int P = 361, N = 800 * 720;
static void put(const void* p, size_t n) { fwrite(p, 1, n, stdout); }
static bool get(void* p, size_t n) { return fread(p, 1, n, stdin) == n; }
void wrong(const char* what) { fprintf(stderr, "FAIL: %s\n", what); fflush(stdout); _Exit(1); }

struct Glass {                                             // one screen circuit, in a thread of its own
  VerilatedContext own; Vscreens d{&own}; using News = std::vector<std::function<void(Vscreens&)>>; using Picture = std::vector<uint8_t>;
  struct Frame { std::shared_ptr<const News> news; char what; long nr; bool stones; };      // what the game told in it; draw it, let it go by, or stand still; are there other stones
  std::deque<Frame> todo; std::map<long, std::unique_ptr<Picture>> done; bool busy = false; std::mutex m; std::condition_variable more, rest; std::thread t;
  static constexpr int WIDE = 840, HIGH = 736, SHINES = 41;      // the places of a picture, those nobody sees too; so many lines of single ticks the influence of the stones takes
  bool fresh = true;
  void tick(int on) { d.on = on; d.clk = 0; d.eval(); d.clk = 1; d.eval(); }
  void hear(const News& news) { for (auto& f : news) { f(d); tick(0); d.put = d.land = d.heard = d.turn = d.cut = d.lays = 0; } }      // it takes something in, and the beam stands still
  void start() { d.rst = 1; for (int i = 0; i < 4; i++) tick(0); d.rst = 0; t = std::thread([this] { run(); }); }
  void run() { for (;;) { Frame f; { std::unique_lock<std::mutex> l(m); busy = false; rest.notify_all(); more.wait(l, [this] { return !todo.empty(); }); f = todo.front(); todo.pop_front(); busy = true; }
      // as on the chip the news comes while the picture is on its way, when the influence of the stones, as they lay before, is worked out already; and what is painted is seen in the next one
      if (f.what == 'd') { auto p = std::make_unique<Picture>(3 * N); int n = 0;      // a pixel takes two ticks
        for (int i = 0; i < WIDE * HIGH; i++) { if (i == WIDE * SHINES + 810) hear(*f.news);      // to the right of what is seen: there the beam may stand still
          tick(0); d.on = 1; d.clk = 0; d.eval(); if (d.first) n = 0; if (d.seen && n < N) { uint32_t c = d.rgb; uint8_t* q = &(*p)[3 * n++]; q[0] = c >> 16; q[1] = c >> 8; q[2] = c; } d.clk = 1; d.eval(); }
        std::lock_guard<std::mutex> l(m); done[f.nr] = std::move(p); }
      if (f.what == 's') { for (int i = 0; i < (fresh ? WIDE * SHINES : 1); i++) tick(1); hear(*f.news);      // nobody sees it: the influence, if there are other stones; then what happens below the last line
        d.skip = 1; tick(0); d.skip = 0; for (int i = 0; i < 1 + WIDE * 15; i++) tick(1); for (int i = 0; i < 2 * WIDE; i++) tick(i & 1); }
      if (f.what == '-') { hear(*f.news); fresh |= f.stones; } else fresh = f.stones; } }
  void give(Frame f) { std::unique_lock<std::mutex> l(m); rest.wait(l, [this] { return todo.size() < 60; }); todo.push_back(f); more.notify_one(); }      // never more than a second behind
  size_t behind() { std::lock_guard<std::mutex> l(m); return todo.size() + busy; }
  bool idle() { std::lock_guard<std::mutex> l(m); return !busy && todo.empty(); }
  void wait() { std::unique_lock<std::mutex> l(m); rest.wait(l, [this] { return !busy && todo.empty(); }); }
  std::unique_ptr<Picture> take(long nr) { std::lock_guard<std::mutex> l(m); auto i = done.find(nr); if (i == done.end()) return nullptr; auto p = std::move(i->second); done.erase(i); return p; } };

static Vconsole game; static Chips chips; static Glass::News news; static uint8_t planes[22 * P]; static int16_t nums[19];
static bool stones, page, waits, look; static int rounds, scene = -1, onMap = -1; static unsigned view; static int32_t open_ = -1, still = -1;

// one tick of the game. What it paints now is seen with the next picture, so until then the screen says that it waits
static void gameTick() {
  game.clk = 1; game.eval(); game.clk = 0; chips.tick(game); game.eval();
  if (game.show) { if (game.show_picture) { int c = game.show_row / P * 6 + game.show_bank; planes[c * P + game.show_row % P] = game.show_value; } else nums[game.show_row * 6 + game.show_bank] = game.show_value; }
  look |= game.look;
  if (game.put) { int s = game.spot, v = game.place; if (waits) wrong("it paints on a page that has not been shown"); stones = true; news.push_back([s, v](Vscreens& d) { d.put = 1; d.spot = s; d.place = v; }); }
  if (game.cut) { int r = game.where, v = game.row; if (waits) wrong("it paints on a page that has not been shown"); news.push_back([r, v](Vscreens& d) { d.cut = 1; d.where = r; d.row = v; }); }
  if (game.lays) { int f = game.floor; unsigned v = game.tile; if (waits) wrong("it paints on a page that has not been shown"); news.push_back([f, v](Vscreens& d) { d.lays = 1; d.floor = f; d.tile = v; }); }
  if (game.land) { int p = game.point, l = game.levels; news.push_back([p, l](Vscreens& d) { d.land = 1; d.point = p; d.levels = l; }); }
  if (game.heard) { int s = game.source; news.push_back([s](Vscreens& d) { d.heard = 1; d.source = s; }); }
  if (game.turn) { int w = game.with_page; waits = page = true; news.push_back([w](Vscreens& d) { d.turn = 1; d.with_page = w; }); }
  // what is told beside a page is taken when the page is turned, as it stands then
  if (int s = game.scene, m = game.on_map; s != scene || m != onMap || game.view != view) { scene = s; onMap = m; view = game.view; unsigned v = view; news.push_back([s, m, v](Vscreens& d) { d.scene = s; d.on_map = m; d.view = v; }); }
  if (game.rests) { rounds++; open_ = (int32_t)(game.open << 12) >> 12; still = (int32_t)(game.still << 12) >> 12; }
  game.showing = waits; }

int main(int argc, char** argv) {
  Verilated::commandArgs(argc, argv); setvbuf(stdout, nullptr, _IOFBF, 1 << 18); const int LASTS = 1237500;      // so many ticks a picture lasts on the chip
  int many = argc > 1 && atoi(argv[1]) > 1 ? atoi(argv[1]) : 1; std::vector<std::unique_ptr<Glass>> glass; for (int i = 0; i < many; i++) { glass.push_back(std::make_unique<Glass>()); glass[i]->start(); }
  game.rst = 1; game.eval(); for (int i = 0; i < 4; i++) { game.clk = 1; game.eval(); game.clk = 0; game.eval(); } game.rst = 0;
  int turn = 0, waited = 0; long given = 0, sent = 0; std::deque<int32_t> shows; unsigned char c;
  while (get(&c, 1)) {
    if (c == 'a') { int16_t v[726]; if (!get(v, sizeof v)) break;
      for (int i = 0; i < 726; i++) { game.answer = 1; game.answer_bank = i < 724 ? 0 : i == 724 ? 1 : 4; game.answer_row = i == 0 ? 0 : i <= 2 * P ? P + i - 1 : 3 * P; game.answer_value = v[i]; gameTick(); }
      game.answer = 0; for (int i = 0; i < 9; i++) gameTick(); game.look_done = 1; gameTick(); game.look_done = 0; continue; }
    if (c != 'b' && c != 'c' && c != 'd' && c != 'n') break;
    uint16_t held; if (!get(&held, 2)) break;
    // a new picture begins, with the page that waited. The game works until it has nothing more to do in this one
    game.buttons = held; bool other = page; waits = page = false; game.showing = 0; game.frame = 1; gameTick(); game.frame = 0; rounds = 0;
    for (int n = 1, seen = 0, o = 0, s = 0; n < LASTS; n++) { gameTick(); if (rounds != seen) { seen = rounds; if (seen > 2 && open_ == o && still == s) break; o = open_; s = still; } }
    if (look) { look = false; put("L", 1); put(planes, sizeof planes); put(nums, sizeof nums); }
    // the news goes to every screen circuit, and one of them draws, if a picture is wanted and one is free
    Glass* draws = nullptr; waited++; bool wanted = c == 'd' || (c == 'b' && other) || (c == 'c' && (other || waited >= 2));
    if (wanted) for (auto& g : glass) if (!draws && (c != 'c' || g->idle())) draws = g.get();
    if (c == 'c' && !draws && waited >= 24) for (auto& g : glass) if (!draws || g->behind() < draws->behind()) draws = g.get();
    auto all = std::make_shared<const Glass::News>(std::move(news)); news.clear(); for (auto& g : glass) g->give({all, g.get() == draws ? 'd' : c == 'n' ? '-' : 's', given, stones}); stones = false;
    if (draws) { given++; shows.push_back(turn); waited = 0; if (c != 'c') draws->wait(); }
    for (bool found = true; found && sent < given;) { found = false; for (auto& g : glass) if (auto p = g->take(sent)) { put("F", 1); put(&shows.front(), 4); shows.pop_front(); put(p->data(), p->size()); sent++; found = true; break; } }
    turn++; int32_t end[3] = {open_, still, waits}; put(".", 1); put(end, sizeof end); fflush(stdout); }
  fflush(stdout); _Exit(0); }
