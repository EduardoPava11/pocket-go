// The memory chip that holds the maze, for the simulator (game/pocket.cpp) and the tests (test/console.cpp): as strict as its data sheet. Whoever uses it says what happens if a rule is broken: wrong(what).
#pragma once
#include <cstdint>
#include <vector>
[[noreturn]] void wrong(const char *what);

// THE MEMORY CHIP, 8 million words of 16 bits in two halves. Times in ns, from the data sheet of its smaller sister (AS1C4M16PL-70BIN, revision 1.0, tables 13 and 15): a word 70 after the address stands and the chip
// is awake, 20 after it may speak; the address 5 before and 2 after the end of its mark, and the chip awake 7 before it; writing takes 45, and 70 from the address on, with the word standing for the last 20; it lets go
// of the wires within 7, rests 5 in between, and is never awake for longer than 4,000.
// Wires need up to 12 ns from us to the chip and back, so everything has to fit with 12 to spare. Until its time has come a word is rubbish
struct Chip {
  static constexpr double T = 13.468, SPARE = 12; std::vector<uint16_t> w = std::vector<uint16_t>(1 << 23); uint32_t at = 0, was = 0; bool a = 0, o = 0, e = 0, c0 = 0, c1 = 0, known = false;
  double now = 0, stands = 0, awake = -1e9, slept = -1e9, speaks = -1e9, silent = -1e9, writes = 0, word = 0; uint16_t dq = 0; uint32_t luck = 2463534242u;
  uint32_t roll() { luck ^= luck << 13; luck ^= luck >> 17; luck ^= luck << 5; return luck; }
  Chip() { for (auto &v : w) v = roll(); }
  // the wires as they stand from this tick on; back comes what our side sees at its end
  template <class Circuit> uint16_t tick(const Circuit& d) {
    now += T; bool A = d.maze_adv, O = d.maze_oe, E = d.maze_we, D = d.maze_dq_drive, C0 = d.maze_ce0, C1 = d.maze_ce1, C = C0 || C1, c = c0 || c1; uint32_t adr = (uint32_t)d.maze_a << 16 | d.maze_dq_out;
    if (C0 && C1) wrong("both halves of the memory chip are awake"); if (O && E) wrong("the memory chip shall speak and write at once");
    if (C && !c) { if (now - slept < 5 + SPARE) wrong("the memory chip has not rested"); awake = now; } if (!C && c) { slept = now; if (o) silent = now; } if (C && now - awake > 4000) wrong("the memory chip was awake for too long");
    if (A && !D) wrong("no address on the wires"); if (A && (!a || adr != was)) { stands = now; was = adr; }
    if (!A && a) { if (!C || now - stands < 5 + SPARE || now - awake < 7 + SPARE) wrong("the address stood for too short a time"); if (!D || adr != was) wrong("the address went away too early"); at = (C1 ? 1u << 22 : 0) | adr; known = true; }
    if (O && !o) { speaks = now; if (A) wrong("it shall speak while it takes the address"); } if (!O && o) silent = now;
    if (D && O && C) wrong("both sides speak on the wires"); if (D && !O && now - silent < 7 + SPARE) wrong("the memory chip has not let go of the wires");
    if (E && !e) writes = now; if (E && (!D || d.maze_dq_out != dq)) word = now;
    if (!E && e) { if (!known || now - writes < 45 + SPARE || now - stands < 70 + SPARE || now - awake < 70 + SPARE || now - word < 20 + SPARE) wrong("a word was written too fast"); if (!D || d.maze_dq_out != dq) wrong("the word went away while it was written");
      if ((at & 511) > 436 || at >> 9 == 16383) wrong("a word that is nobody's was written"); w[at] = dq; }
    if (E && !C) wrong("it shall write in its sleep"); if (!C) known = false;
    a = A; o = O; e = E; c0 = C0; c1 = C1; dq = d.maze_dq_out; double end = now + T;
    bool good = O && C && known && end - stands >= 70 + SPARE && end - awake >= 70 + SPARE && end - speaks >= 20 + SPARE; return good ? w[at] : (uint16_t)roll();
  }
};
