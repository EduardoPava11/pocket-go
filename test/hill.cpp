// Plays hills to the isometric screen circuit (src/Hill.hs) and writes the pictures it draws, three bytes a pixel: for each one 1,024 tiles, and how they are looked at. They come from tools/hill.py
#include "hill.h"
#include <cstdio>
#include <vector>
int main(int n, char **v) {
  auto *h = new Hill; std::vector<unsigned> w; std::vector<unsigned char> pic(800 * 720 * 3); unsigned x; int cuts = n > 3 ? atoi(v[3]) : 1;
  FILE *in = fopen(v[1], "r"), *out = fopen(v[2], "wb"); while (fscanf(in, "%x", &x) == 1) w.push_back(x);
  for (size_t at = 0; at + 1025 <= w.size(); at += 1025) {
    for (int c = 0; c < cuts; c++) h->paint(&w[at], w[at + 1024], 720 * c / cuts, 720 * (c + 1) / cuts, [&](int x, int y, unsigned c) { unsigned char *p = &pic[(y * 800 + x) * 3]; p[0] = c >> 16; p[1] = c >> 8; p[2] = c; });
    fwrite(pic.data(), 1, pic.size(), out); }
  fclose(out); return 0;
}
