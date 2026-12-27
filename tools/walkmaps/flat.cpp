// Columns -> cells of 8.33 yards with up to 3 layers. usage: flat <ek|kal>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <map>
#include <queue>
#include <vector>
using namespace std;
typedef unsigned char u8;
typedef unsigned int u32;
struct Surf {
  short z;
  u8 f, tan;
};
const int N = 256;
const float CS = 533.33333f / 256;
struct T {
  vector<u32> idx;
  vector<Surf> s;
  vector<int> nd;
};
T *g[64][64];
struct Node {
  int cx, cy;
  short n;
  short z;
  u8 cls;
  u8 layer;
  vector<int> e;
};
vector<Node> nodes;
static bool stp(const Surf &a, const Surf &b) {
  int dz = abs(a.z - b.z);
  if ((a.f | b.f) & 1)
    return dz <= 22;
  if ((a.f | b.f) & 2)
    return dz <= 23;
  return dz <= 10 + (int)(CS * 10 * max(a.tan, b.tan) / 50);
}
int main(int c, char **v) {
  char p[99];
  sprintf(p, "out/%s.vox", v[1]);
  FILE *f = fopen(p, "rb");
  int h[3];
  while (fread(h, 4, 3, f) == 3) {
    T *t = new T;
    vector<u8> cn(N * N);
    if (!fread(cn.data(), 1, N * N, f))
      return 1;
    t->idx.resize(N * N + 1);
    u32 o = 0;
    for (int i = 0; i < N * N; i++) {
      t->idx[i] = o;
      o += cn[i];
    }
    t->idx[N * N] = o;
    t->s.resize(h[2]);
    if (!fread(t->s.data(), 4, h[2], f))
      return 1;
    t->nd.assign(h[2], -1);
    g[h[0]][h[1]] = t;
  }
  fclose(f);
  // components in each cell
  for (int tx = 0; tx < 64; tx++)
    for (int ty = 0; ty < 64; ty++)
      if (T *t = g[tx][ty])
        for (int cy = 0; cy < 64; cy++)
          for (int cx = 0; cx < 64; cx++) {
            for (int s0 = 0; s0 < 16; s0++) {
              int col = (cy * 4 + s0 / 4) * N + cx * 4 + s0 % 4;
              for (u32 i = t->idx[col]; i < t->idx[col + 1]; i++)
                if (t->nd[i] < 0) {
                  int id = nodes.size();
                  vector<pair<int, u32>> q{{s0, i}};
                  t->nd[i] = id;
                  int wat = 0, rd = 0;
                  long zs = 0;
                  for (size_t k = 0; k < q.size(); k++) {
                    auto [s, j] = q[k];
                    Surf &A = t->s[j];
                    wat += A.f & 1;
                    rd += (A.f >> 2) & 1;
                    zs += A.z;
                    static const int D[4][2] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
                    for (auto &d : D) {
                      int x = s % 4 + d[0], y = s / 4 + d[1];
                      if (x < 0 || y < 0 || x > 3 || y > 3)
                        continue;
                      int c2 = (cy * 4 + y) * N + cx * 4 + x;
                      for (u32 m = t->idx[c2]; m < t->idx[c2 + 1]; m++)
                        if (t->nd[m] < 0 && stp(A, t->s[m])) {
                          t->nd[m] = id;
                          q.push_back({y * 4 + x, m});
                        }
                    }
                  }
                  int n = q.size();
                  nodes.push_back({tx * 64 + cx, ty * 64 + cy, (short)n, (short)(zs / n), (u8)(wat * 2 > n ? 2 : rd * 3 >= n ? 1 : 0), 255, {}});
                }
            }
          }
  printf("nodes %zu\n", nodes.size());
  auto add = [&](int a, int b) {
    auto &e = nodes[a].e;
    if (find(e.begin(), e.end(), b) == e.end())
      e.push_back(b);
    auto &k = nodes[b].e;
    if (find(k.begin(), k.end(), a) == k.end())
      k.push_back(a);
  };
  for (int tx = 0; tx < 64; tx++)
    for (int ty = 0; ty < 64; ty++)
      if (T *t = g[tx][ty])
        for (int y = 0; y < N; y++)
          for (int x = 0; x < N; x++) {
            int col = y * N + x;
            for (int d = 0; d < 2; d++) {
              if (d == 0 ? x % 4 != 3 : y % 4 != 3)
                continue;
              int X = tx * N + x + (d == 0), Y = ty * N + y + (d == 1);
              if (X >= 16384 || Y >= 16384)
                continue;
              T *u = g[X >> 8][Y >> 8];
              if (!u)
                continue;
              int c2 = (Y & 255) * N + (X & 255);
              for (u32 i = t->idx[col]; i < t->idx[col + 1]; i++)
                for (u32 j = u->idx[c2]; j < u->idx[c2 + 1]; j++)
                  if (stp(t->s[i], u->s[j]))
                    add(t->nd[i], u->nd[j]);
            }
          }
  // drop crumbs: tiny nodes with one way in, over and over
  vector<u8> dead(nodes.size());
  for (int r = 0; r < 3; r++)
    for (size_t i = 0; i < nodes.size(); i++)
      if (!dead[i] && nodes[i].n <= (r ? 4 : 3)) {
        int k = 0;
        for (int e : nodes[i].e)
          k += !dead[e];
        if (k <= 1)
          dead[i] = 1;
      }
  // layers: grow from big nodes, keep the parent's layer when it is free
  map<long long, int> used;
  vector<vector<u8>> occ;
  static u8 Oc[4096][4096];
  memset(Oc, 0, sizeof Oc);
  vector<int> order;
  size_t cross = 0, ed = 0, lost = 0, L[8] = {0};
  // connected pieces, largest first
  vector<int> comp(nodes.size(), -1);
  vector<pair<size_t, int>> cs;
  for (size_t i = 0; i < nodes.size(); i++)
    if (comp[i] < 0 && !dead[i]) {
      int id = cs.size();
      vector<int> q{(int)i};
      comp[i] = id;
      for (size_t k = 0; k < q.size(); k++)
        for (int e : nodes[q[k]].e)
          if (comp[e] < 0 && !dead[e]) {
            comp[e] = id;
            q.push_back(e);
          }
      cs.push_back({q.size(), (int)i});
    }
  sort(cs.rbegin(), cs.rend());
  for (size_t i = 0; i < cs.size() && i < 8; i++)
    printf("piece %zu at %d %d\n", cs[i].first, nodes[cs[i].second].cx, nodes[cs[i].second].cy);
  for (auto &s : cs) { // region growing layer by layer
    vector<int> front{s.second};
    nodes[s.second].layer = 99;
    vector<int> pend{s.second};
    while (!pend.empty()) {
      vector<int> later;
      int l = 0;
      for (size_t pi = 0; pi < pend.size(); pi++) {
        int st = pend[pi];
        if (nodes[st].layer < 8)
          continue;
        Node &S = nodes[st];
        l = 0;
        while (l < 7 && Oc[S.cx][S.cy] >> l & 1)
          l++;
        S.layer = l;
        Oc[S.cx][S.cy] |= 1 << l;
        vector<int> q{st};
        for (size_t k = 0; k < q.size(); k++)
          for (int e : nodes[q[k]].e) {
            Node &E = nodes[e];
            if (dead[e] || E.layer < 8)
              continue;
            if (Oc[E.cx][E.cy] >> l & 1) {
              if (E.layer == 255) {
                E.layer = 99;
                later.push_back(e);
              }
              continue;
            }
            E.layer = l;
            Oc[E.cx][E.cy] |= 1 << l;
            q.push_back(e);
          }
      }
      pend = later;
    }
  }
  for (size_t i = 0; i < nodes.size(); i++)
    if (!dead[i]) {
      L[min<int>(7, nodes[i].layer)]++;
      for (int e : nodes[i].e)
        if (!dead[e] && e > (int)i) {
          ed++;
          cross += nodes[e].layer != nodes[i].layer;
        }
    } else
      lost++;
  printf("layers %zu %zu %zu %zu %zu+; edges %zu, across layers %zu, crumbs %zu\n", L[0], L[1], L[2], L[3], L[4] + L[5] + L[6] + L[7], ed, cross,
         lost);
  sprintf(p, "out/%s.flat", v[1]);
  f = fopen(p, "wb"); // records: cx cy layer cls n z, bits E S; then cross edges
  vector<int> rec;
  vector<int> cr;
  for (size_t i = 0; i < nodes.size(); i++)
    if (!dead[i]) {
      Node &n = nodes[i];
      int b = 0;
      for (int e : n.e)
        if (!dead[e]) {
          Node &m = nodes[e];
          if (m.layer == n.layer) {
            if (m.cx == n.cx + 1 && m.cy == n.cy)
              b |= 1;
            if (m.cy == n.cy + 1 && m.cx == n.cx)
              b |= 2;
          } else if (e > (int)i) {
            cr.insert(cr.end(), {n.cx, n.cy, n.layer, m.cx, m.cy, m.layer});
          }
        }
      rec.insert(rec.end(), {n.cx, n.cy, n.layer | n.cls << 4 | b << 8 | n.n << 16, n.z});
    }
  int nr = rec.size() / 4, nc = cr.size() / 6;
  fwrite(&nr, 4, 1, f);
  fwrite(&nc, 4, 1, f);
  fwrite(rec.data(), 4, rec.size(), f);
  fwrite(cr.data(), 4, cr.size(), f);
  fclose(f);
}
