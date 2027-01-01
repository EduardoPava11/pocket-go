// Holds the save's circuit (src/Diary.hs) to the page's own save (design/forks/save.js): tools/diary.mjs writes down what the game asks and what the diary has to tell, word for word, and this plays it.
// The quick chip is here too, and it is strict. It shows a word only when its address has stood still for 5 ticks of 13.5 ns (the chip needs 55 ns, the rest is for the wires), until then: rubbish.
// It takes a word only if the address stood before the writing began and until it was over, if the writing took at least 50 ns, and if the word was there for its last 25. Nobody drives the wires
// together with the chip. And nothing is written while the card takes a piece.
#include "Vdiary.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>
double sc_time_stamp() { return 0; }
static Vdiary *d; static std::vector<uint16_t> chip(131072); static long ticks = 0, words = 0; static uint32_t luck = 1; static const char *broken = nullptr; static bool given = false;
static uint32_t roll() { luck ^= luck << 13; luck ^= luck >> 17; luck ^= luck << 5; return luck; }
static void tick() {
  static unsigned place = 0, out = 0; static bool showing = false, writing = false, driving = false; static int still = 0, low = 0, held = 0, quiet = 9, before = 0;
  d->wire_in = showing && still >= 5 ? chip[place] : roll();
  d->clk = 0; d->eval(); d->clk = 1; d->eval(); ticks++;
  bool moved = d->place != place || d->showing != showing;
  if (writing && !d->writing) {                                              // the writing is over
    if (d->place != place || d->driving != driving || d->wire_out != out) broken = "address or word let go too early";
    else if (low < 4) broken = "written too briefly"; else if (held < 2) broken = "the word came too late"; else if (before < 1) broken = "written before the address stood still";
    else chip[place] = out;
    words++; if (given) broken = "written while the card took a piece";
  }
  if (d->writing && writing && d->place != place) broken = "the address moved while it was written";
  if (d->writing && !writing) before = d->place == place ? still : 0;
  if (d->driving && (d->showing || quiet < 2)) broken = "two drive the wires";
  still = moved ? 1 : still + 1; low = d->writing ? low + 1 : 0; held = d->driving && driving && d->wire_out == out ? held + 1 : d->driving ? 1 : 0; quiet = d->showing ? 0 : quiet + 1;
  place = d->place; showing = d->showing; writing = d->writing; driving = d->driving; out = d->wire_out;
}
int main(int n, char **v) {
  d = new Vdiary; FILE *f = fopen(v[1], "rb"); fseek(f, 0, SEEK_END); std::vector<uint32_t> w(ftell(f) / 4); rewind(f); if (fread(w.data(), 4, w.size(), f) != w.size()) return 2;
  long asked = 0, told = 0, images = 0, same = 0, began = 0, opening = 0; const char *names[] = {"nothing", "Cover", "Blank", "Offer", "Opened", "Give", "Saved"};
  auto ask = [&](unsigned k, unsigned b, uint64_t l) { d->ask = k; d->board = b; d->three = l; tick(); d->ask = 0; d->three = (uint64_t)roll() << 16 ^ roll(); d->board = roll() & 16383; asked++; };
  auto fail = [&](size_t at, const char *why) { printf("order %zu: %s\nthe save as a circuit: FAIL \n", at, why); exit(1); };
  d->rst = 1; d->ask = 0; for (int i = 0; i < 4; i++) tick(); d->rst = 0;
  for (size_t at = 0; at < w.size() && !broken;) {
    size_t was = at; char say[200];
    if (w[at] == 1) { for (auto &c : chip) c = 0xffff; uint32_t k = w[at + 1]; at += 2; while (k--) { chip[w[at]] = w[at + 1]; at += 2; } images++; }       // the card's file comes into the chip
    else if (w[at] == 2) { for (int i = 0; !d->free; i++) { if (i > 9000000 || d->told) fail(at, "it is never free"); tick(); } if (w[at + 1] == 1) began = ticks; ask(w[at + 1], w[at + 2], (uint64_t)w[at + 3] << 32 | w[at + 4] << 16 | w[at + 5]); at += 6; }
    else if (w[at] == 3) {                                                   // the next thing it tells, and the answer
      long t = ticks; while (!d->told) { tick(); if (broken || ticks - t > 9000000) fail(at, broken ? broken : "it tells nothing"); }
      uint64_t l = (uint64_t)w[at + 3] << 32 | w[at + 4] << 16 | w[at + 5];
      if (d->told != w[at + 1] || d->line != w[at + 2] || d->words != l) { snprintf(say, 200, "%s %u %012llx, wanted %s %u %012llx", names[d->told], d->line, (unsigned long long)d->words, names[w[at + 1]], w[at + 2], (unsigned long long)l); fail(at, say); }
      if (w[at + 1] == 4 && ticks - began > opening) opening = ticks - began;
      told++; if (w[at + 6]) { given = w[at + 1] == 5; for (unsigned i = roll() % 30; i--;) tick(); ask(w[at + 6], roll() & 16383, 0); given = false; } else tick();
      at += 7; }
    else { while (!d->free) tick(); uint32_t h = 2166136261u; for (auto c : chip) h = (h ^ c) * 16777619u; if (h != w[at + 1]) fail(at, "the memory is not what it has to be"); same++; at += 2; }
    if (broken) fail(was, broken);
  }
  printf("%ld files opened, %ld questions, %ld things told, %ld words written, the memory compared %ld times, the longest opening %.1f ms, %ld ticks\nthe save as a circuit: PASS \n", images, asked, told, words, same, opening / 74250., ticks);
}
