// The two memory chips of the game, for the simulator (game/pocket.cpp) and the tests (test/console.cpp): as strict as their data sheet. The first one holds the maze, the second one what the computer has thought.
// Whoever uses them says what happens if a rule is broken: wrong(what).
#pragma once
#include <cstdint>
#include <vector>
[[noreturn]] void wrong(const char *what);

// A MEMORY CHIP, 8 million words of 16 bits in two halves. Times in ns, from the data sheet of its smaller sister (AS1C4M16PL-70BIN, revision 1.0, tables 13 and 15): a word 70 after the address stands and the chip
// is awake, 20 after it may speak; the address 5 before and 2 after the end of its mark, and the chip awake 7 before it; writing takes 45, and 70 from the address on, with the word standing for the last 20; it lets go
// of the wires within 7, rests 5 in between, and is never awake for longer than 4,000.
// Wires need up to 12 ns from us to the chip and back, so everything has to fit with 12 to spare. Until its time has come a word is rubbish. A chip that sleeps hears nothing
struct Chip {
  static constexpr double T = 13.468, SPARE = 12; std::vector<uint16_t> w = std::vector<uint16_t>(1 << 23); uint32_t at = 0, was = 0; bool notes, a = 0, o = 0, e = 0, c0 = 0, c1 = 0, known = false;
  double now = 0, stands = 0, awake = -1e9, slept = -1e9, speaks = -1e9, silent = -1e9, writes = 0, word = 0; uint16_t dq = 0; uint32_t luck;
  uint32_t roll() { luck ^= luck << 13; luck ^= luck >> 17; luck ^= luck << 5; return luck; }
  Chip(bool notes, uint32_t luck) : notes(notes), luck(luck) { for (auto &v : w) v = roll(); }
  // the wires as they stand from this tick on, and which halves are awake; back comes what our side sees at its end
  template <class Circuit> uint16_t tick(const Circuit& d, bool C0, bool C1) {
    now += T; bool A = d.maze_adv, O = d.maze_oe, E = d.maze_we, D = d.maze_dq_drive, C = C0 || C1, c = c0 || c1; uint32_t adr = (uint32_t)d.maze_a << 16 | d.maze_dq_out;
    if (C && !c) { if (now - slept < 5 + SPARE) wrong("the memory chip has not rested"); awake = now; } if (!C && c) { slept = now; if (o) silent = now; } if (C && now - awake > 4000) wrong("the memory chip was awake for too long");
    if (A && !D) wrong("no address on the wires"); if (A && (!a || adr != was)) { stands = now; was = adr; }
    if (!A && a && C) { if (now - stands < 5 + SPARE || now - awake < 7 + SPARE) wrong("the address stood for too short a time"); if (!D || adr != was) wrong("the address went away too early"); at = (C1 ? 1u << 22 : 0) | adr; known = true;
      if ((at & 0x3fffff) == 0x3fffff) wrong("that word is the door to the chip's settings"); }
    if (O && !o) { speaks = now; if (A) wrong("it shall speak while it takes the address"); } if (!O && o) silent = now;
    if (D && O && C) wrong("both sides speak on the wires"); if (D && !O && now - silent < 7 + SPARE) wrong("the memory chip has not let go of the wires");
    if (E && !e) writes = now; if (E && (!D || d.maze_dq_out != dq)) word = now;
    if (!E && e && c) { if (!known || now - writes < 45 + SPARE || now - stands < 70 + SPARE || now - awake < 70 + SPARE || now - word < 20 + SPARE) wrong("a word was written too fast"); if (!D || d.maze_dq_out != dq) wrong("the word went away while it was written");
      if (at >> 9 == 16383 ? !notes || (at & 511) > 510 : (at & 511) > 436) wrong("a word that is nobody's was written"); w[at] = dq; }
    if (!C) known = false;
    a = A; o = O; e = E; c0 = C0; c1 = C1; dq = d.maze_dq_out; double end = now + T;
    bool good = O && C && known && end - stands >= 70 + SPARE && end - awake >= 70 + SPARE && end - speaks >= 20 + SPARE; return good ? w[at] : (uint16_t)roll();
  }
};
// Both of them, on the same wires but for those by which they are woken, and those by which they answer. The last page of the first one is the map's own, a number for every turn
struct Chips {
  Chip maze{true, 2463534242u}, thoughts{false, 88675123u}; bool a = 0;
  template <class Circuit> void tick(Circuit& d) {
    int awake = d.maze_ce0 + d.maze_ce1 + d.maze_ce2 + d.maze_ce3; if (awake > 1) wrong("two halves of the memory chips are awake"); if (d.maze_oe && d.maze_we) wrong("the memory chip shall speak and write at once");
    if (!d.maze_adv && a && !awake) wrong("nobody is awake to take the address"); if (d.maze_we && !awake) wrong("it shall write in its sleep"); a = d.maze_adv;
    uint16_t one = maze.tick(d, d.maze_ce0, d.maze_ce1), two = thoughts.tick(d, d.maze_ce2, d.maze_ce3); d.maze_dq_in = one; d.maze2_dq_in = two; }
};
