// Cells -> small walking maps. usage: pack <ek|kal>   writes out/<c>.pack (text lines for pack.py)
// Grid of 8.33-yard cells in blocks of 16; every connected part of a block is a region with one centre cell; regions and the cost
// between their centres are the coarse map, the cells themselves the fine one.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <map>
#include <queue>
#include <string>
#include <unordered_map>
#include <vector>
using namespace std;
typedef unsigned char u8;
struct Nd {
  int x, y, l, c, b, n, z;
  vector<int> e;
  int r = -1;
};
vector<Nd> a;
unordered_map<int, int> at[4];
static inline int K(int x, int y) { return y * 4096 + x; }
static const float W[3] = {1.4f, 1.0f, 3.5f};
int main(int, char **v) {
  char p[99];
  sprintf(p, "out/%s.flat", v[1]);
  FILE *f = fopen(p, "rb");
  int nr, nc;
  fread(&nr, 4, 1, f);
  fread(&nc, 4, 1, f);
  vector<int> R(nr * 4), C(nc * 6);
  fread(R.data(), 4, nr * 4, f);
  fread(C.data(), 4, nc * 6, f);
  fclose(f);
  a.resize(nr);
  int skip = 0;
  for (int i = 0; i < nr; i++) {
    int q = R[i * 4 + 2];
    a[i].x = R[i * 4];
    a[i].y = R[i * 4 + 1];
    a[i].l = q & 15;
    a[i].c = q >> 4 & 15;
    a[i].b = q >> 8 & 3;
    a[i].n = q >> 16;
    a[i].z = R[i * 4 + 3];
    if (a[i].l < 4)
      at[a[i].l][K(a[i].x, a[i].y)] = i;
    else
      skip++;
  }
  auto F = [&](int x, int y, int l) {
    if (l > 3)
      return -1;
    auto t = at[l].find(K(x, y));
    return t == at[l].end() ? -1 : t->second;
  };
  auto link = [&](int i, int j) {
    a[i].e.push_back(j);
    a[j].e.push_back(i);
  };
  for (int i = 0; i < nr; i++)
    if (a[i].l < 4) {
      int j;
      if (a[i].b & 1 && (j = F(a[i].x + 1, a[i].y, a[i].l)) >= 0)
        link(i, j);
      if (a[i].b & 2 && (j = F(a[i].x, a[i].y + 1, a[i].l)) >= 0)
        link(i, j);
    }
  for (int i = 0; i < nc; i++) {
    int *c = &C[i * 6];
    int s = F(c[0], c[1], c[2]), t = F(c[3], c[4], c[5]);
    if (s >= 0 && t >= 0)
      link(s, t);
  }
  // open sea: water further than 8 cells from land goes
  vector<int> d(nr, 99), q;
  for (int i = 0; i < nr; i++)
    if (a[i].c != 2) {
      d[i] = 0;
      q.push_back(i);
    }
  for (size_t k = 0; k < q.size(); k++)
    if (d[q[k]] < 8)
      for (int e : a[q[k]].e)
        if (d[e] == 99) {
          d[e] = d[q[k]] + 1;
          q.push_back(e);
        }
  vector<u8> ok(nr);
  for (int i = 0; i < nr; i++)
    ok[i] = a[i].l < 4 && d[i] < 99;
  // dead ends on the upper layers (ledges, tables, roofs) go
  for (int r = 0; r < 6; r++) {
    vector<int> k;
    for (int i = 0; i < nr; i++)
      if (ok[i] && a[i].l > 0) {
        int m = 0;
        for (int e : a[i].e)
          m += ok[e];
        if (m < 2)
          k.push_back(i);
      }
    for (int i : k)
      ok[i] = 0;
  }
  // lifts and portals: known spots; and places cut off by a small gap get a link to the land around them
  struct Lk {
    int a, b, c;
  };
  vector<Lk> lk;
  auto near = [&](float x, float y, float z, int far) {
    int cx = (17066.6667f - y) / 8.33333f, cy = (17066.6667f - x) / 8.33333f, b = -1;
    float bd = 1e9;
    for (int i = 0; i < nr; i++)
      if (ok[i] && abs(a[i].x - cx) <= far && abs(a[i].y - cy) <= far) {
        float d = hypotf(a[i].x - cx, a[i].y - cy) + fabsf(a[i].z / 10.f - z) * .5f;
        if (fabsf(a[i].z / 10.f - z) < 9 && d < bd) {
          bd = d;
          b = i;
        }
      }
    return b;
  };
  {
    char q2[99];
    sprintf(q2, "%s.lifts", v[1]);
    FILE *h = fopen(q2, "r");
    float x, y, z, X, Y, Z;
    int c;
    char nm[99];
    while (h && fscanf(h, "%f %f %f %f %f %f %d %98[^\n]", &x, &y, &z, &X, &Y, &Z, &c, nm) == 8) {
      int i = near(x, y, z, 5), j = near(X, Y, Z, 5);
      printf("lift %s: %d %d", nm, i, j);
      if (i >= 0 && j >= 0) {
        lk.push_back({i, j, c});
        printf(" (%d %d l%d z%d) (%d %d l%d z%d)", a[i].x, a[i].y, a[i].l, a[i].z, a[j].x, a[j].y, a[j].l, a[j].z);
      }
      puts("");
    }
  }
  // pieces: small ones without a place anyone travels to go
  vector<pair<int, int>> kp;
  {
    char q2[99];
    sprintf(q2, "%s.keep", v[1]);
    FILE *h = fopen(q2, "r");
    int x, y;
    while (fscanf(h, "%d %d", &x, &y) == 2)
      kp.push_back({x, y});
    fclose(h);
  }
  vector<int> cp(nr, -1);
  vector<int> sz;
  for (int i = 0; i < nr; i++)
    if (ok[i] && cp[i] < 0) {
      vector<int> s{i};
      cp[i] = sz.size();
      for (size_t k = 0; k < s.size(); k++)
        for (int e : a[s[k]].e)
          if (ok[e] && cp[e] < 0) {
            cp[e] = sz.size();
            s.push_back(e);
          }
      bool want = s.size() > 8000;
      if (!want && s.size() > 4)
        for (int e : s)
          for (auto &k : kp)
            if (abs(a[e].x - k.first) < 5 && abs(a[e].y - k.second) < 5)
              want = true;
      if (!want)
        for (int e : s)
          ok[e] = 0;
      else
        printf("piece %zu at %d %d\n", s.size(), a[i].x, a[i].y);
      sz.push_back(s.size());
    }
  {
    map<int, int> size;
    vector<int> cc(nr, -1);
    vector<pair<int, int>> big;
    for (int i = 0; i < nr; i++)
      if (ok[i] && cc[i] < 0) {
        vector<int> s{i};
        cc[i] = big.size();
        for (size_t k = 0; k < s.size(); k++)
          for (int e : a[s[k]].e)
            if (ok[e] && cc[e] < 0) {
              cc[e] = big.size();
              s.push_back(e);
            }
        big.push_back({(int)s.size(), i});
      }
    int mc = max_element(big.begin(), big.end()) - big.begin();
    for (size_t p = 0; p < big.size(); p++)
      if ((int)p != mc && big[p].first < 1000) {
        int bi = -1, bj = -1, bd = 170;
        for (int i = 0; i < nr; i++)
          if (ok[i] && cc[i] == (int)p)
            for (int l = 0; l < 4; l++)
              for (int dy = -12; dy <= 12; dy++)
                for (int dx = -12; dx <= 12; dx++) {
                  int d = dx * dx + dy * dy;
                  if (d >= bd)
                    continue;
                  int j = F(a[i].x + dx, a[i].y + dy, l);
                  if (j >= 0 && ok[j] && cc[j] == mc && a[j].c != 2) {
                    bd = d;
                    bi = i;
                    bj = j;
                  }
                }
        printf("small piece %d at %d %d: gap %d\n", big[p].first, a[big[p].second].x, a[big[p].second].y, bd);
        if (bi >= 0)
          lk.push_back({bi, bj, (int)(2 * sqrt(bd)) + 1});
      }
  }
  // regions
  vector<int> cen;
  vector<int> ord;
  for (int i = 0; i < nr; i++)
    if (ok[i])
      ord.push_back(i);
  sort(ord.begin(), ord.end(), [&](int i, int j) {
    auto k = [&](int t) { return make_pair(a[t].y / 16 * 256 + a[t].x / 16, a[t].l * 65536 + a[t].y % 16 * 16 + a[t].x % 16); };
    return k(i) < k(j);
  });
  for (int i : ord)
    if (a[i].r < 0) {
      int id = cen.size();
      vector<int> s{i};
      a[i].r = id;
      double sx = 0, sy = 0;
      for (size_t k = 0; k < s.size(); k++) {
        sx += a[s[k]].x;
        sy += a[s[k]].y;
        for (int e : a[s[k]].e)
          if (ok[e] && a[e].r < 0 && a[e].x / 16 == a[i].x / 16 && a[e].y / 16 == a[i].y / 16) {
            a[e].r = id;
            s.push_back(e);
          }
      }
      sx /= s.size();
      sy /= s.size();
      int b = i;
      double bd = 1e9;
      for (int e : s) {
        double k = (a[e].x - sx) * (a[e].x - sx) + (a[e].y - sy) * (a[e].y - sy) - (a[e].c == 1 ? 40 : 0) + (a[e].c == 2 ? 30 : 0);
        if (k < bd) {
          bd = k;
          b = e;
        }
      }
      cen.push_back(b);
    }
  // cost between the centres of touching regions
  vector<vector<int>> nb(cen.size());
  for (int i : ord)
    for (int e : a[i].e)
      if (ok[e] && a[e].r != a[i].r)
        nb[a[i].r].push_back(a[e].r);
  vector<float> g(nr, 1e9);
  size_t ne = 0;
  sprintf(p, "out/%s.pack", v[1]);
  f = fopen(p, "w");
  for (size_t r = 0; r < cen.size(); r++) {
    sort(nb[r].begin(), nb[r].end());
    nb[r].erase(unique(nb[r].begin(), nb[r].end()), nb[r].end());
    int c = cen[r];
    fprintf(f, "R %d %d %d", a[c].x, a[c].y, a[c].l);
    vector<int> want;
    for (int k : nb[r])
      if (k > (int)r)
        want.push_back(k);
    if (!want.empty()) {
      vector<int> tch{c};
      g[c] = 0;
      priority_queue<pair<float, int>> Q;
      Q.push({0, c});
      size_t left = want.size();
      while (!Q.empty() && left) {
        auto [w, i] = Q.top();
        Q.pop();
        w = -w;
        if (w > g[i])
          continue;
        if (cen[a[i].r] == i && find(want.begin(), want.end(), a[i].r) != want.end()) {
          left--;
          fprintf(f, " %d %d", a[i].r, (int)(w + .5));
          ne++;
        }
        auto rel = [&](int e, float k) {
          float t = w + k * (W[a[i].c] + W[a[e].c]) / 2;
          if (t < g[e] - 1e-4) {
            if (g[e] > 1e8)
              tch.push_back(e);
            g[e] = t;
            Q.push({-t, e});
          }
        };
        for (int e : a[i].e)
          if (ok[e] && abs(a[e].x / 16 - a[c].x / 16) < 2 && abs(a[e].y / 16 - a[c].y / 16) < 2) {
            rel(e, 1);
            if (a[e].y == a[i].y)
              for (int k : a[e].e)
                if (ok[k] && a[k].x == a[e].x)
                  for (int m : a[i].e)
                    if (a[m].x == a[i].x && ok[m] && find(a[m].e.begin(), a[m].e.end(), k) != a[m].e.end())
                      rel(k, 1.414f);
          }
      }
      for (int t : tch)
        g[t] = 1e9;
    }
    for (auto &q : lk)
      for (int t = 0; t < 2; t++) {
        int i = t ? q.b : q.a, j = t ? q.a : q.b;
        if (a[i].r == (int)r && a[j].r > (int)r && !binary_search(nb[r].begin(), nb[r].end(), a[j].r))
          fprintf(f, " %d %d", a[j].r, q.c + 12);
      }
    fprintf(f, "\n");
  }
  for (auto &q : lk)
    if (ok[q.a] && ok[q.b])
      fprintf(f, "L %d %d %d %d %d %d %d\n", a[q.a].x, a[q.a].y, a[q.a].l, a[q.b].x, a[q.b].y, a[q.b].l, q.c);
  int cn[4] = {0}, cx = 0;
  for (int i : ord) {
    cn[a[i].l]++;
    int b = 0;
    for (int e : a[i].e)
      if (ok[e]) {
        if (a[e].l == a[i].l) {
          if (a[e].x == a[i].x + 1)
            b |= 1;
          if (a[e].y == a[i].y + 1)
            b |= 2;
        } else if (e > i) {
          fprintf(f, "X %d %d %d %d %d %d\n", a[i].x, a[i].y, a[i].l, a[e].x, a[e].y, a[e].l);
          cx++;
        }
      }
    fprintf(f, "C %d %d %d %d %d\n", a[i].x, a[i].y, a[i].l, 1 + a[i].c * 4 + b, a[i].z);
  }
  fclose(f);
  printf("cells %d %d %d %d, cross %d, above layer 3 %d, regions %zu, links %zu\n", cn[0], cn[1], cn[2], cn[3], cx, skip, cen.size(), ne);
}
