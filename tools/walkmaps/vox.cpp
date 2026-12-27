// Where can a character walk? Terrain, buildings and props of one continent as columns of 2.08 yards. usage: vox <ek|kal> <mapid>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>
#include <unordered_map>
#include <unordered_set>
#include <vector>
using namespace std;
typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned int u32;
const float TILE = 533.33333f, MID = 17066.66667f, CS = TILE / 256;
const int N = 256;
struct V {
  float x, y, z;
};
static vector<u8> rd(u32 id) {
  vector<u8> b;
  char p[99];
  sprintf(p, "f/%u", id);
  FILE *f = fopen(p, "rb");
  if (!f)
    return b;
  fseek(f, 0, 2);
  b.resize(ftell(f));
  fseek(f, 0, 0);
  if (fread(b.data(), 1, b.size(), f)) {
  }
  fclose(f);
  return b;
}
template <class T> T at(const u8 *p) {
  T t;
  memcpy(&t, p, sizeof t);
  return t;
}
struct Mesh {
  vector<V> v;
  vector<V> liq;
  V lo, hi;
};
unordered_map<u32, Mesh *> meshes;
struct Inst {
  Mesh *m;
  float M[9];
  V p;
  float s;
  V lo, hi;
  bool m2;
};
struct Tile {
  int tx, ty;
  u32 root, obj, tex;
};
struct Span {
  float lo, hi;
  u8 walk, obj;
  float tan;
};
struct Surf {
  short z;
  u8 f;
  u8 tan;
}; // f:1 water 2 object 4 road 8 reached
struct Out {
  vector<u32> idx;
  vector<Surf> s;
};
vector<Tile> tiles;
Out *grid[64][64];
unordered_set<u32> roadtex;
vector<Inst> insts;
vector<int> bins[64][64];
static const float COS = 0.6428f;
struct Col {
  vector<Span> v;
};
static void tri(vector<Col> &g, V a, V b, V c, u8 obj, double ox, double oy) { // ox,oy: tile origin in grid space; vertices in world
  // grid coords
  float X[3] = {(float)((MID - a.y) / CS - ox), (float)((MID - b.y) / CS - ox), (float)((MID - c.y) / CS - ox)},
        Y[3] = {(float)((MID - a.x) / CS - oy), (float)((MID - b.x) / CS - oy), (float)((MID - c.x) / CS - oy)}, Z[3] = {a.z, b.z, c.z};
  float mnx = min({X[0], X[1], X[2]}), mxx = max({X[0], X[1], X[2]}), mny = min({Y[0], Y[1], Y[2]}), mxy = max({Y[0], Y[1], Y[2]});
  if (mxx < 0 || mxy < 0 || mnx >= N || mny >= N)
    return;
  V e{b.x - a.x, b.y - a.y, b.z - a.z}, f{c.x - a.x, c.y - a.y, c.z - a.z};
  float nx = e.y * f.z - e.z * f.y, ny = e.z * f.x - e.x * f.z, nz = e.x * f.y - e.y * f.x;
  float l = sqrtf(nx * nx + ny * ny + nz * nz);
  if (l < 1e-6)
    return;
  float cz = fabsf(nz) / l;
  u8 walk = cz >= COS;
  float tn = cz > .01 ? sqrtf(max(0.f, 1 - cz * cz)) / cz : 99;
  int y0 = max(0, (int)floorf(mny)), y1 = min(N - 1, (int)floorf(mxy)), x0 = max(0, (int)floorf(mnx)), x1 = min(N - 1, (int)floorf(mxx));
  struct P {
    float x, y, z;
  };
  P poly[12], row[12], t1[12];
  auto clip = [](P *in, int n, P *out, int ax, float k, float sg) {
    int m = 0;
    for (int i = 0; i < n; i++) {
      P &p = in[i], &q = in[(i + 1) % n];
      float dp = sg * ((ax ? p.y : p.x) - k), dq = sg * ((ax ? q.y : q.x) - k);
      if (dp >= 0)
        out[m++] = p;
      if ((dp >= 0) != (dq >= 0)) {
        float t = dp / (dp - dq);
        out[m++] = {p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t, p.z + (q.z - p.z) * t};
      }
    }
    return m;
  };
  for (int i = 0; i < 3; i++)
    poly[i] = {X[i], Y[i], Z[i]};
  for (int y = y0; y <= y1; y++) {
    int n = clip(poly, 3, t1, 1, y, 1);
    n = clip(t1, n, row, 1, y + 1, -1);
    if (n < 1)
      continue;
    for (int x = x0; x <= x1; x++) {
      P q[12], r[12];
      int m = clip(row, n, q, 0, x, 1);
      m = clip(q, m, r, 0, x + 1, -1);
      if (m < 1)
        continue;
      float lo = 1e9, hi = -1e9;
      for (int i = 0; i < m; i++) {
        lo = min(lo, r[i].z);
        hi = max(hi, r[i].z);
      }
      auto &cv = g[y * N + x].v; // join with a similar one at once
      bool done = false;
      for (auto &s : cv)
        if (s.obj == obj && s.walk == walk && lo <= s.hi + .05f && hi >= s.lo - .05f) {
          if (hi > s.hi) {
            s.hi = hi;
          }
          s.tan = max(s.tan, min(tn, 9.f));
          s.lo = min(s.lo, lo);
          done = true;
          break;
        }
      if (!done)
        cv.push_back({lo, hi, walk, obj, min(tn, 9.f)});
    }
  }
}
static u8 liqkind(int t) {
  if (t == 3 || t == 7 || t == 19 || t == 121 || t == 141 || t == 4 || t == 20 || t == 8)
    return (t == 3 || t == 7 || t == 19 || t == 121 || t == 141) ? 2 : 1;
  return 1;
}
struct Und {
  int a, b, c, d;
  float z;
};
vector<Und> under; // terrain hidden below a city's floor: nobody gets there
static void doTile(const Tile &T) {
  vector<u8> d = rd(T.root);
  if (d.empty()) {
    printf("no root %d %d\n", T.tx, T.ty);
    return;
  }
  vector<Col> g(N * N);
  vector<float> liq(N * N, -1e9), ter(N * N, -1e9), wl(N * N, -1e9);
  vector<u8> lk(N * N, 0), road(N * N, 0);
  bool any = false;
  double ox = T.tx * 256.0, oy = T.ty * 256.0;
  size_t o = 0;
  const u8 *h2o = 0;
  while (o + 8 <= d.size()) {
    u32 mg = at<u32>(&d[o]), sz = at<u32>(&d[o + 4]);
    const u8 *p = &d[o + 8];
    if (mg == 'MCNK') {
      u32 fl = at<u32>(p), ix = at<u32>(p + 4), iy = at<u32>(p + 8);
      V pos{at<float>(p + 0x68), at<float>(p + 0x6c), at<float>(p + 0x70)};
      unsigned long long hh = 0;
      u16 lowh = at<u16>(p + 0x3c);
      if (fl & 0x10000)
        hh = at<unsigned long long>(p + 0x14);
      else
        for (int r = 0; r < 4; r++)
          for (int c = 0; c < 4; c++)
            if (lowh >> (r * 4 + c) & 1)
              for (int a = 0; a < 2; a++)
                for (int b = 0; b < 2; b++)
                  hh |= 1ull << ((r * 2 + a) * 8 + c * 2 + b);
      size_t q = 128;
      const u8 *mcvt = 0;
      while (q + 8 <= sz) {
        u32 m = at<u32>(p + q), s = at<u32>(p + q + 4);
        if (m == 'MCVT') {
          mcvt = p + q + 8;
          break;
        }
        q += 8 + s;
      }
      if (mcvt) {
        auto H = [&](int r, int c, bool in) {
          int i = in ? r * 17 + 9 + c : r * 17 + c;
          return at<float>(mcvt + i * 4) + pos.z;
        };
        float u = TILE / 128;
        float bx = MID - (T.ty * TILE + iy * TILE / 16), by = MID - (T.tx * TILE + ix * TILE / 16);
        for (int r = 0; r < 8; r++)
          for (int c = 0; c < 8; c++) {
            if (hh >> (r * 8 + c) & 1)
              continue;
            V a{bx - r * u, by - c * u, H(r, c, 0)}, b{bx - r * u, by - (c + 1) * u, H(r, c + 1, 0)}, e{bx - (r + 1) * u, by - c * u, H(r + 1, c, 0)},
                f{bx - (r + 1) * u, by - (c + 1) * u, H(r + 1, c + 1, 0)}, m{bx - (r + .5f) * u, by - (c + .5f) * u, H(r, c, 1)};
            tri(g, a, b, m, 0, ox, oy);
            tri(g, b, f, m, 0, ox, oy);
            tri(g, f, e, m, 0, ox, oy);
            tri(g, e, a, m, 0, ox, oy);
            for (int i = 0; i < 2; i++)
              for (int j = 0; j < 2; j++)
                ter[(iy * 16 + r * 2 + i) * N + ix * 16 + c * 2 + j] = (m.z * 2 + (i ? (j ? f.z : e.z) : (j ? b.z : a.z))) / 3;
          }
      }
    } else if (mg == 'MH2O')
      h2o = p;
    o += 8 + sz;
  }
  if (h2o)
    for (int cy = 0; cy < 16; cy++)
      for (int cx = 0; cx < 16; cx++) {
        const u8 *h = h2o + (cy * 16 + cx) * 12;
        u32 oi = at<u32>(h), n = at<u32>(h + 4);
        for (u32 k = 0; k < n; k++) {
          const u8 *q = h2o + oi + k * 24;
          u16 ty = at<u16>(q), lv = at<u16>(q + 2);
          float mn = at<float>(q + 4), mx = at<float>(q + 8);
          int x = q[12], y = q[13], w = q[14], hh = q[15];
          u32 oe = at<u32>(q + 16), ov = at<u32>(q + 20);
          if (lv == 2 && 0)
            mn = 0;
          bool hm = ov && (lv == 0 || lv == 1 || lv >= 42) && mx - mn > .01f;
          (void)mx;
          for (int r = 0; r < hh; r++)
            for (int c = 0; c < w; c++) {
              int bit = r * w + c;
              if (oe && !(h2o[oe + bit / 8] >> (bit % 8) & 1))
                continue;
              float z = mn;
              if (hm && lv < 2)
                z = at<float>(h2o + ov + (r * (w + 1) + c) * 4);
              for (int i = 0; i < 2; i++)
                for (int j = 0; j < 2; j++) {
                  int id = (cy * 16 + (y + r) * 2 + i) * N + cx * 16 + (x + c) * 2 + j;
                  if (z > liq[id]) {
                    liq[id] = z;
                    lk[id] = liqkind(ty);
                  }
                }
            }
        }
      }
  if (T.tex) {
    vector<u8> t = rd(T.tex);
    vector<u32> ids;
    size_t q = 0;
    int ch = 0;
    while (q + 8 <= t.size()) {
      u32 mg = at<u32>(&t[q]), sz = at<u32>(&t[q + 4]);
      const u8 *p = &t[q + 8];
      if (mg == 'MDID')
        for (u32 i = 0; i < sz; i += 4)
          ids.push_back(at<u32>(p + i));
      if (mg == 'MCNK') {
        const u8 *ly = 0, *al = 0;
        u32 nl = 0, as = 0;
        size_t w = 0;
        while (w + 8 <= sz) {
          u32 m = at<u32>(p + w), s = at<u32>(p + w + 4);
          if (m == 'MCLY') {
            ly = p + w + 8;
            nl = s / 16;
          }
          if (m == 'MCAL') {
            al = p + w + 8;
            as = s;
          }
          w += 8 + s;
        }
        float A[4096] = {0}, S[4096] = {0};
        bool r = false;
        for (u32 k = 0; k < nl; k++) {
          u32 id = at<u32>(ly + k * 16), fl = at<u32>(ly + k * 16 + 4), of = at<u32>(ly + k * 16 + 8);
          bool isr = id < ids.size() && roadtex.count(ids[id]);
          if (isr)
            r = true;
          if (k == 0)
            continue;
          u8 a[4096] = {0};
          if (al && fl & 0x100 && of < as) {
            if (fl & 0x200) {
              u32 i = of;
              int n = 0;
              while (n < 4096 && i < as) {
                u8 c = al[i++];
                int cnt = c & 127;
                if (c & 128) {
                  u8 v = al[i++];
                  while (cnt-- && n < 4096)
                    a[n++] = v;
                } else
                  while (cnt-- && n < 4096 && i < as)
                    a[n++] = al[i++];
                if (!(c & 127))
                  break;
              }
            } else
              memcpy(a, al + of, min(4096u, as - of));
          }
          for (int i = 0; i < 4096; i++) {
            S[i] += a[i] / 255.f;
            if (isr)
              A[i] += a[i] / 255.f;
          }
        }
        if (r) {
          bool base = nl && at<u32>(ly) < ids.size() && roadtex.count(ids[at<u32>(ly)]);
          int cy = ch / 16, cx = ch % 16;
          for (int y = 0; y < 16; y++)
            for (int x = 0; x < 16; x++) {
              float v = 0;
              for (int i = 0; i < 4; i++)
                for (int j = 0; j < 4; j++) {
                  int k = (y * 4 + i) * 64 + x * 4 + j;
                  v += A[k] + (base ? max(0.f, 1 - S[k]) : 0);
                }
              if (v / 16 > .45f)
                road[(cy * 16 + y) * N + cx * 16 + x] = 1;
            }
        }
        ch++;
      }
      q += 8 + sz;
    }
  }
  for (int ii : bins[T.tx][T.ty]) {
    Inst &I = insts[ii];
    auto W = [&](V v) {
      V r{(I.M[0] * v.x + I.M[1] * v.y + I.M[2] * v.z) * I.s, (I.M[3] * v.x + I.M[4] * v.y + I.M[5] * v.z) * I.s,
          (I.M[6] * v.x + I.M[7] * v.y + I.M[8] * v.z) * I.s};
      return V{I.p.x - r.x, I.p.y - r.y, I.p.z + r.z};
    };
    auto &v = I.m->v;
    for (size_t i = 0; i + 2 < v.size(); i += 3)
      tri(g, W(v[i]), W(v[i + 1]), W(v[i + 2]), 1, ox, oy);
    auto &l = I.m->liq;
    for (size_t i = 0; i + 2 < l.size(); i += 3) {
      V a = W(l[i]), b = W(l[i + 1]), c = W(l[i + 2]);
      float z = (a.z + b.z + c.z) / 3;
      float gx = ((MID - a.y) + (MID - b.y) + (MID - c.y)) / 3 / CS - ox, gy = ((MID - a.x) + (MID - b.x) + (MID - c.x)) / 3 / CS - oy;
      for (int y = (int)floorf(gy - .6f); y <= (int)floorf(gy + .6f); y++)
        for (int x = (int)floorf(gx - .6f); x <= (int)floorf(gx + .6f); x++)
          if (x >= 0 && y >= 0 && x < N && y < N)
            wl[y * N + x] = max(wl[y * N + x], z);
    }
  }
  Out *out = new Out;
  out->idx.resize(N * N + 1);
  for (int c = 0; c < N * N; c++) {
    out->idx[c] = out->s.size();
    auto &v = g[c].v;
    sort(v.begin(), v.end(), [](const Span &a, const Span &b) { return a.lo < b.lo; });
    vector<Span> m;
    for (auto &s : v) {
      if (m.size() && s.lo <= m.back().hi + .3f) {
        Span &b = m.back();
        if (fabsf(s.hi - b.hi) <= .5f) {
          if (s.walk && !b.walk) {
            b.walk = 1;
            b.obj = s.obj;
            b.tan = s.tan;
          } else if (s.walk)
            b.tan = max(b.tan, s.tan);
          b.hi = max(b.hi, s.hi);
        } else if (s.hi > b.hi) {
          b.hi = s.hi;
          b.walk = s.walk;
          b.obj = s.obj;
          b.tan = s.tan;
        }
      } else
        m.push_back(s);
    }
    float L = liq[c], G = ter[c];
    bool swim = L > -1e8 && (G < L - 1.6f || G < -1e8);
    auto add = [&](float z, u8 f, float t) {
      out->s.push_back({(short)lrintf(max(-3200.f, min(3200.f, z)) * 10), f, (u8)min(255.f, t * 50)});
      any = true;
    };
    bool swam = false, ws = false;
    float WL = wl[c];
    for (size_t i = 0; i < m.size(); i++) {
      float next = i + 1 < m.size() ? m[i + 1].lo : 1e9;
      if (L > -1e8 && !swam && m[i].lo > L) {
        if (swim && lk[c] != 2 && m[i].lo - L >= 1.5f)
          add(L, 1, 0);
        swam = true;
      }
      if (L > -1e8 && m[i].hi < L - (lk[c] == 2 ? -.1f : 1.6f) && m[i].hi >= G - 1.5f)
        continue;
      if (WL > -1e8 && m[i].hi < WL - 1.6f && m[i].hi > WL - 40) {
        if (!ws && next > WL + 1.5f) {
          add(WL, 1, 0);
          ws = true;
        }
        continue;
      }
      if (!m[i].walk || next - m[i].hi < 2.0f)
        continue;
      if (!m[i].obj) {
        bool hid = false;
        int X = (T.tx * 256 + c % N) / 4, Y = (T.ty * 256 + c / N) / 4;
        for (auto &u : under)
          if (X >= u.a && X < u.b && Y >= u.c && Y < u.d && m[i].hi < u.z)
            hid = true;
        if (hid)
          continue;
      }
      add(m[i].hi, (m[i].obj ? 2 : 0) | (road[c] && !m[i].obj ? 4 : 0), m[i].tan);
    }
    if (L > -1e8 && !swam && swim && lk[c] != 2)
      add(L, 1, 0);
  }
  out->idx[N * N] = out->s.size();
  if (any)
    grid[T.tx][T.ty] = out;
  else
    delete out;
}
int main(int ac, char **av) {
  string k = av[1];
  char p[200];
  FILE *f;
  f = fopen("roadtex", "r");
  u32 id;
  while (fscanf(f, "%u", &id) == 1)
    roadtex.insert(id);
  fclose(f);
  sprintf(p, "%s.under", av[1]);
  if ((f = fopen(p, "r"))) {
    Und u;
    while (fscanf(f, "%d %d %d %d %f", &u.a, &u.b, &u.c, &u.d, &u.z) == 5)
      under.push_back(u);
    fclose(f);
  }
  sprintf(p, "%s.tiles", av[1]);
  f = fopen(p, "r");
  Tile t;
  while (fscanf(f, "%d %d %u %u %u", &t.tx, &t.ty, &t.root, &t.obj, &t.tex) == 5)
    tiles.push_back(t);
  fclose(f);
  unordered_set<unsigned long long> seen;
  int bad = 0, noext = 0;
  double worst = 0;
  int wn = 0;
  for (auto &T : tiles) {
    vector<u8> d = rd(T.obj);
    size_t o = 0;
    while (o + 8 <= d.size()) {
      u32 mg = at<u32>(&d[o]), sz = at<u32>(&d[o + 4]);
      bool w = mg == 'MODF', m = mg == 'MDDF';
      int st = w ? 64 : 36;
      if (w || m)
        for (u32 i = 0; i + st <= sz; i += st) {
          const u8 *q = &d[o + 8 + i];
          u32 n = at<u32>(q), u = at<u32>(q + 4);
          if (!seen.insert(((unsigned long long)(w ? 1 : 2) << 60) | ((unsigned long long)n << 32) | u).second)
            continue;
          auto it = meshes.find(n);
          if (it == meshes.end()) {
            Mesh *M = 0;
            sprintf(p, "mesh/%u", n);
            FILE *g = fopen(p, "rb");
            if (g) {
              int a, b;
              if (fread(&a, 4, 1, g) && fread(&b, 4, 1, g)) {
                M = new Mesh;
                M->v.resize(a);
                M->liq.resize(b);
                if (a && fread(M->v.data(), 12, a, g)) {
                }
                if (b && fread(M->liq.data(), 12, b, g)) {
                }
              }
              fclose(g);
              if (M && !M->v.size() && !M->liq.size()) {
                delete M;
                M = 0;
              }
            } else
              bad++;
            it = meshes.emplace(n, M).first;
          }
          if (!it->second)
            continue;
          Inst I;
          I.m = it->second;
          I.m2 = m;
          V P = at<V>(q + 8), R = at<V>(q + 20);
          I.s = m ? at<u16>(q + 32) / 1024.f : ((at<u16>(q + 56) & 4) ? at<u16>(q + 62) / 1024.f : 1);
          I.p = {MID - P.z, MID - P.x, P.y};
          float a = R.y * M_PI / 180, b = R.x * M_PI / 180, c = R.z * M_PI / 180;
          float ca = cosf(a), sa = sinf(a), cb = cosf(b), sb = sinf(b), cc = cosf(c), sc = sinf(c);
          float M[9] = {
              ca * cb, ca * sb * sc - sa * cc, ca * sb * cc + sa * sc, sa * cb, sa * sb * sc + ca * cc, sa * sb * cc - ca * sc, -sb, cb * sc,
              cb * cc};
          memcpy(I.M, M, sizeof M);
          I.lo = {1e9, 1e9, 1e9};
          I.hi = {-1e9, -1e9, -1e9};
          auto ex = [&](V v) {
            V r{(M[0] * v.x + M[1] * v.y + M[2] * v.z) * I.s, (M[3] * v.x + M[4] * v.y + M[5] * v.z) * I.s,
                (M[6] * v.x + M[7] * v.y + M[8] * v.z) * I.s};
            V z{I.p.x - r.x, I.p.y - r.y, I.p.z + r.z};
            I.lo = {min(I.lo.x, z.x), min(I.lo.y, z.y), min(I.lo.z, z.z)};
            I.hi = {max(I.hi.x, z.x), max(I.hi.y, z.y), max(I.hi.z, z.z)};
          };
          for (auto &v : I.m->v)
            ex(v);
          for (auto &v : I.m->liq)
            ex(v);
          if (w) {
            float e[6];
            memcpy(e, q + 32, 24); // extents: X Y Z in file axes
            float xl = MID - max(e[2], e[5]), xh = MID - min(e[2], e[5]), yl = MID - max(e[0], e[3]), yh = MID - min(e[0], e[3]);
            double dd = max({(double)xl - I.lo.x, (double)I.hi.x - xh, (double)yl - I.lo.y, (double)I.hi.y - yh});
            wn++;
            if (dd > 5)
              noext++;
            worst = max(worst, dd);
          }
          int j = insts.size();
          insts.push_back(I);
          int x0 = max(0, (int)floorf((MID - I.hi.y) / TILE)), x1 = min(63, (int)floorf((MID - I.lo.y) / TILE)),
              y0 = max(0, (int)floorf((MID - I.hi.x) / TILE)), y1 = min(63, (int)floorf((MID - I.lo.x) / TILE));
          for (int x = x0; x <= x1; x++)
            for (int y = y0; y <= y1; y++)
              bins[x][y].push_back(j);
        }
      o += 8 + sz;
    }
  }
  printf("tiles %zu instances %zu models missing %d; buildings %d outside their box %d (worst %.1f)\n", tiles.size(), insts.size(), bad, wn, noext,
         worst);
  fflush(stdout);
  atomic<int> nx{0};
  vector<thread> th;
  for (int i = 0; i < 4; i++)
    th.emplace_back([&] {
      int j;
      while ((j = nx++) < (int)tiles.size())
        doTile(tiles[j]);
    });
  for (auto &x : th)
    x.join();
  size_t ns = 0;
  for (auto &a : grid)
    for (auto o : a)
      if (o)
        ns += o->s.size();
  printf("surfaces %zu\n", ns);
  // flood
  struct Nd {
    int x, y;
    u32 i;
  };
  vector<Nd> q;
  auto G = [&](int x, int y, const Surf *&a, const Surf *&b, Out *&o) -> bool {
    if (x < 0 || y < 0 || x >= 16384 || y >= 16384)
      return false;
    o = grid[x >> 8][y >> 8];
    if (!o)
      return false;
    int c = (y & 255) * N + (x & 255);
    a = &o->s[0] + o->idx[c];
    b = &o->s[0] + o->idx[c + 1];
    return a < b;
  };
  sprintf(p, "%s.seeds", av[1]);
  f = fopen(p, "r");
  char nm[200];
  float sx, sy, sz;
  int hit = 0;
  struct Seed {
    string n;
    Nd a;
    bool ok;
  };
  vector<Seed> seeds;
  while (fscanf(f, "%f %f %f %199[^\n]", &sx, &sy, &sz, nm) == 4) {
    int gx = (MID - sy) / CS, gy = (MID - sx) / CS;
    float best = 1e9;
    Nd b;
    for (int dy = -7; dy <= 7; dy++)
      for (int dx = -7; dx <= 7; dx++) {
        const Surf *a, *e;
        Out *o;
        if (!G(gx + dx, gy + dy, a, e, o))
          continue;
        for (; a < e; a++) {
          float dz = fabsf(a->z / 10.f - sz);
          if (dz > 9)
            continue;
          float s = hypotf(dx, dy) + dz;
          if (s < best) {
            best = s;
            b = {gx + dx, gy + dy, (u32)(a - &o->s[0])};
          }
        }
      }
    seeds.push_back({nm, b, best < 1e9});
  }
  fclose(f);
  vector<int> comp; // components by seed
  vector<vector<int>> cm;
  unordered_map<const Surf *, int> owner;
  int nc = 0;
  auto step = [&](const Surf &a, const Surf &b) {
    int dz = abs(a.z - b.z);
    if ((a.f | b.f) & 1)
      return dz <= 22;
    if ((a.f | b.f) & 2)
      return dz <= 23;
    return dz <= 10 + (int)(CS * 10 * max(a.tan, b.tan) / 50);
  };
  for (auto &s : seeds) {
    if (!s.ok) {
      printf("seed without ground: %s\n", s.n.c_str());
      continue;
    }
    Surf &S = grid[s.a.x >> 8][s.a.y >> 8]->s[s.a.i];
    if (S.f & 8)
      continue;
    nc++;
    S.f |= 8;
    q.clear();
    q.push_back(s.a);
    size_t h = 0, cnt = 0;
    vector<Nd> nxq;
    while (!q.empty()) {
      nxq.clear();
      for (auto &n : q) {
        cnt++;
        const Surf cur = grid[n.x >> 8][n.y >> 8]->s[n.i];
        static const int D[4][2] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
        for (auto &d : D) {
          const Surf *a, *e;
          Out *o;
          if (!G(n.x + d[0], n.y + d[1], a, e, o))
            continue;
          for (; a < e; a++)
            if (!(a->f & 8) && step(cur, *a)) {
              const_cast<Surf *>(a)->f |= 8;
              nxq.push_back({n.x + d[0], n.y + d[1], (u32)(a - &o->s[0])});
            }
        }
      }
      swap(q, nxq);
    }
    (void)h;
    printf("land %d from %s: %zu columns\n", nc, s.n.c_str(), cnt);
  }
  sprintf(p, "out/%s.vox", av[1]);
  f = fopen(p, "wb");
  for (int x = 0; x < 64; x++)
    for (int y = 0; y < 64; y++)
      if (grid[x][y]) {
        auto o = grid[x][y];
        vector<u8> cn(N * N);
        vector<Surf> s;
        for (int c = 0; c < N * N; c++) {
          int n = 0;
          for (u32 i = o->idx[c]; i < o->idx[c + 1]; i++)
            if (o->s[i].f & 8) {
              s.push_back(o->s[i]);
              n++;
            }
          cn[c] = n;
        }
        if (s.empty())
          continue;
        int hd[3] = {x, y, (int)s.size()};
        fwrite(hd, 4, 3, f);
        fwrite(cn.data(), 1, N * N, f);
        fwrite(s.data(), 4, s.size(), f);
      }
  fclose(f);
}
