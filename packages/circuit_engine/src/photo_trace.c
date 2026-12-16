// Photo of notes -> centre-line strokes, the pixel work of
// lib/features/canvas/data/photo_ink (README.md there has the steps and the
// numbers; the Dart code is the reference and the fallback). Runs on the ink
// net's threads; single threaded as WebAssembly.

#include <float.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#define CE_EXPORT __declspec(dllexport)
#else
#define CE_EXPORT __attribute__((visibility("default")))
#endif
#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

// abnn.c
typedef void (*job_fn)(void* ctx, int lo, int hi);
void abnn_parallel(void* m, job_fn fn, void* ctx, int total, int chunk);
int abnn_inkseg(void* m, const float* r, const float* g, const float* b, int w, int h, uint8_t* cls);
int abnn_run(void* m, const float* input, int nd, const int64_t* dims, const float** out, int* ond, int64_t* od);

static inline int imin(int a, int b) { return a < b ? a : b; }
static inline int imax(int a, int b) { return a > b ? a : b; }
static inline int iclamp(int v, int a, int b) { return v < a ? a : v > b ? b : v; }
static inline double dclamp(double v, double a, double b) { return v < a ? a : v > b ? b : v; }
static inline int rnd(double v) { return (int)lround(v); }

// The value sorting would put at [k]; [v] is reordered.
static float nth(float* v, int n, int k) {
  int lo = 0, hi = n - 1;
  while (lo < hi) {
    const float p = v[lo + (hi - lo) / 2];
    int i = lo, j = hi;
    while (i <= j) {
      while (v[i] < p) i++;
      while (v[j] > p) j--;
      if (i > j) break;
      const float q = v[i];
      v[i++] = v[j];
      v[j--] = q;
    }
    if (k <= j) hi = j;
    else if (k >= i) lo = i;
    else break;
  }
  return v[k];
}
static int cmp_d(const void* a, const void* b) {
  const double x = *(const double*)a, y = *(const double*)b;
  return (x > y) - (x < y);
}

// Bench builds only. -DCE_LAPS prints the time of each step; -DCE_CACHE keeps
// the net's classes in the folder $PI_CACHE (one per model), so a change
// after the net is measured without running it again.
#if defined(CE_LAPS) || defined(CE_CACHE)
#include <stdio.h>
#endif
#ifdef CE_LAPS
#include <time.h>
static double lap_at;
static void lap(const char* what) {
  struct timespec q;
  clock_gettime(CLOCK_MONOTONIC, &q);
  const double now = q.tv_sec * 1e3 + q.tv_nsec * 1e-6;
  if (what) fprintf(stderr, "%s %.1f  ", what, now - lap_at);
  lap_at = now;
}
#else
#define lap(what) ((void)0)
#endif

// A state's memory: freed together, NULL anywhere fails the trace.
typedef struct {
  void** p;
  int n, cap, bad;
} arena;

static void* get(arena* a, size_t bytes) {
  if (a->bad) return NULL;
  if (a->n == a->cap) {
    const int cap = a->cap ? 2 * a->cap : 64;
    void** q = (void**)realloc(a->p, cap * sizeof(void*));
    if (!q) return a->bad = 1, NULL;
    a->p = q;
    a->cap = cap;
  }
  void* q = calloc(bytes ? bytes : 1, 1);
  if (!q) return a->bad = 1, NULL;
  return a->p[a->n++] = q;
}

static void drop(arena* a, void* q) {
  for (int i = a->n - 1; i >= 0; i--) {
    if (a->p[i] == q) {
      free(q);
      a->p[i] = a->p[--a->n];
      return;
    }
  }
}

static void drop_all(arena* a) {
  for (int i = 0; i < a->n; i++) free(a->p[i]);
  free(a->p);
  memset(a, 0, sizeof *a);
}

typedef struct {
  double x, y;
} pt;

typedef struct {
  int w, h;
  float* c[3];
} rgb;

typedef struct {
  int first, n;  // pixels in px
} path;

typedef struct {
  // Options.
  double pen_px, print_min, splice;
  int max_side, board, rectified;
  void* net;
  arena a;
  rgb work, raw, small;
  float* yw;
  int W, H, sw, sh, f;
  uint8_t *cls, *ink, *ink_printed, *hl;
  float *pr[3], *qr[3], *py, *dark, *dist;
  double pen, half;
  // Skeleton paths.
  int* px;
  path* paths;
  int n_paths;
  path* hpaths;
  int *hpx, n_hpaths;
  float* hdist;
  // Pictures.
  int n_pics;
  double* pics;    // x y w h pw ph, 6 each
  uint8_t** pics_rgba;
  // Last emit.
  double* out;
  int out_n;
} trace;

// ------------------------------------------------------------- planes

typedef struct {
  const uint8_t* s;
  rgb* o;
} unpack_job;

static void unpack(void* c, int lo, int hi) {
  unpack_job* j = (unpack_job*)c;
  const int w = j->o->w;
  for (int i = lo * w; i < hi * w; i++) {
    const uint8_t* q = j->s + 4 * (size_t)i;
    if (q[3] == 255) {
      for (int k = 0; k < 3; k++) j->o->c[k][i] = q[k];
    } else {
      const float a = q[3] / 255.0f;
      for (int k = 0; k < 3; k++) j->o->c[k][i] = q[k] * a + 255 * (1 - a);
    }
  }
}

// Per output index along one axis the taps of a resampling: area average
// when shrinking; growing: linear, or Catmull-Rom ([cubic]).
typedef struct {
  int n;
  int* ix;
  float* wt;
} taps;

static taps make_taps(int n, int nn, int cubic) {
  taps t = {0, NULL, NULL};
  const double s = (double)n / nn;
  t.n = s > 1 ? (int)ceil(s) + 1 : cubic ? 4 : 2;
  t.ix = (int*)calloc((size_t)t.n * nn, sizeof(int));
  t.wt = (float*)calloc((size_t)t.n * nn, sizeof(float));
  if (!t.ix || !t.wt) return t;
  for (int i = 0; i < nn; i++) {
    int* ix = t.ix + (size_t)i * t.n;
    float* wt = t.wt + (size_t)i * t.n;
    if (s > 1) {
      const double f0 = i * s, f1 = (i + 1) * s;
      int m = 0;
      for (int k = (int)floor(f0); k < (int)ceil(f1) && k < n && m < t.n; k++) {
        const double c = fmin(f1, k + 1.0) - fmax(f0, k);
        if (c <= 0) continue;
        ix[m] = k;
        wt[m++] = (float)(c / s);
      }
      for (int k = m; k < t.n; k++) ix[k] = ix[m ? m - 1 : 0];
      continue;
    }
    const double f = dclamp((i + 0.5) * s - 0.5, 0, n - 1.0);
    const int k0 = (int)floor(f);
    const double u = f - k0, u2 = u * u, u3 = u2 * u;
    if (!cubic) {
      ix[0] = k0;
      ix[1] = imin(k0 + 1, n - 1);
      wt[0] = (float)(1 - u);
      wt[1] = (float)u;
    } else {
      for (int j = -1; j <= 2; j++) ix[j + 1] = iclamp(k0 + j, 0, n - 1);
      wt[0] = (float)(0.5 * (-u3 + 2 * u2 - u));
      wt[1] = (float)(0.5 * (3 * u3 - 5 * u2 + 2));
      wt[2] = (float)(0.5 * (-3 * u3 + 4 * u2 + u));
      wt[3] = (float)(0.5 * (u3 - u2));
    }
  }
  return t;
}

typedef struct {
  const float* s;
  float *tmp, *o;
  int w, nw;
  taps x, y;
} resize_job;

static void resize_rows(void* c, int lo, int hi) {
  const resize_job* j = (resize_job*)c;
  const int n = j->x.n, nw = j->nw;
  for (int y = lo; y < hi; y++) {
    const float* s = j->s + (size_t)y * j->w;
    float* o = j->tmp + (size_t)y * nw;
    const int* ix = j->x.ix;
    const float* wt = j->x.wt;
    if (n == 4) {
      for (int x = 0; x < nw; x++, ix += 4, wt += 4)
        o[x] = s[ix[0]] * wt[0] + s[ix[1]] * wt[1] + s[ix[2]] * wt[2] + s[ix[3]] * wt[3];
    } else if (n == 2) {
      for (int x = 0; x < nw; x++, ix += 2, wt += 2) o[x] = s[ix[0]] * wt[0] + s[ix[1]] * wt[1];
    } else {
      for (int x = 0; x < nw; x++, ix += n, wt += n) {
        float v = 0;
        for (int k = 0; k < n; k++) v += s[ix[k]] * wt[k];
        o[x] = v;
      }
    }
  }
}

static void resize_cols(void* c, int lo, int hi) {
  const resize_job* j = (resize_job*)c;
  const int n = j->y.n, nw = j->nw;
  for (int y = lo; y < hi; y++) {
    float* __restrict o = j->o + (size_t)y * nw;
    const int* iy = j->y.ix + (size_t)y * n;
    const float* wt = j->y.wt + (size_t)y * n;
    if (n == 4) {
      const float *a = j->tmp + (size_t)iy[0] * nw, *b = j->tmp + (size_t)iy[1] * nw;
      const float *d = j->tmp + (size_t)iy[2] * nw, *e = j->tmp + (size_t)iy[3] * nw;
      const float fa = wt[0], fb = wt[1], fd = wt[2], fe = wt[3];
      for (int x = 0; x < nw; x++) o[x] = a[x] * fa + b[x] * fb + d[x] * fd + e[x] * fe;
      continue;
    }
    memset(o, 0, (size_t)nw * sizeof(float));
    for (int k = 0; k < n; k++) {
      const float f = wt[k];
      if (f == 0) continue;
      const float* s = j->tmp + (size_t)iy[k] * nw;
      for (int x = 0; x < nw; x++) o[x] += s[x] * f;
    }
  }
}

static float* resize(trace* t, const float* s, int w, int h, int nw, int nh, int cubic) {
  float* o = (float*)get(&t->a, (size_t)nw * nh * sizeof(float));
  if (!o) return NULL;
  if (w == nw && h == nh) {
    memcpy(o, s, (size_t)w * h * sizeof(float));
    return o;
  }
  resize_job j = {s, (float*)get(&t->a, (size_t)nw * h * sizeof(float)), o, w, nw, make_taps(w, nw, cubic), make_taps(h, nh, cubic)};
  if (j.tmp && j.x.ix && j.x.wt && j.y.ix && j.y.wt) {
    abnn_parallel(t->net, resize_rows, &j, h, 32);
    abnn_parallel(t->net, resize_cols, &j, nh, 32);
  } else {
    t->a.bad = 1;
  }
  free(j.x.ix);
  free(j.x.wt);
  free(j.y.ix);
  free(j.y.wt);
  drop(&t->a, j.tmp);
  return o;
}

static rgb resize_rgb(trace* t, const rgb* s, int nw, int nh, int cubic) {
  rgb o = {nw, nh, {0}};
  for (int k = 0; k < 3; k++) o.c[k] = resize(t, s->c[k], s->w, s->h, nw, nh, cubic);
  return o;
}

static void drop_rgb(trace* t, rgb* s) {
  for (int k = 0; k < 3; k++) {
    drop(&t->a, s->c[k]);
    s->c[k] = NULL;
  }
}

// [s]: the planes read, or [b]: the opaque photo's bytes, sw x sh.
typedef struct {
  const rgb* s;
  const uint8_t* b;
  rgb* o;
  const double* m;
  int sw, sh;
} warp_job;

static void warp(void* c, int lo, int hi) {
  const warp_job* j = (warp_job*)c;
  const double* m = j->m;
  const int w = j->sw, h = j->sh, W = j->o->w;
  for (int y = lo; y < hi; y++)
    for (int x = 0; x < W; x++) {
      const double z = m[6] * x + m[7] * y + m[8];
      const double sx = dclamp((m[0] * x + m[1] * y + m[2]) / z, 0, w - 1.0);
      const double sy = dclamp((m[3] * x + m[4] * y + m[5]) / z, 0, h - 1.0);
      const int x0 = (int)sx, y0 = (int)sy, x1 = imin(x0 + 1, w - 1), y1 = imin(y0 + 1, h - 1);
      const float tx = (float)(sx - x0), ty = (float)(sy - y0);
      const size_t a = (size_t)y0 * w, b = (size_t)y1 * w, i = (size_t)y * W + x;
      if (j->b) {
        const uint8_t *p = j->b + 4 * a, *q = j->b + 4 * b;
        for (int k = 0; k < 3; k++)
          j->o->c[k][i] = (p[4 * x0 + k] * (1 - tx) + p[4 * x1 + k] * tx) * (1 - ty) + (q[4 * x0 + k] * (1 - tx) + q[4 * x1 + k] * tx) * ty;
        continue;
      }
      for (int k = 0; k < 3; k++) {
        const float* p = j->s->c[k];
        j->o->c[k][i] = (p[a + x0] * (1 - tx) + p[a + x1] * tx) * (1 - ty) + (p[b + x0] * (1 - tx) + p[b + x1] * tx) * ty;
      }
    }
}

// RGBA to planes, at most [src_w] x [src_h], straightened by [inv] when given.
static rgb load_planes(trace* t, const uint8_t* rgba, int w, int h, int src_w, int src_h, const double* inv, int W, int H) {
  rgb s = {w, h, {0}};
  if (inv && src_w == w && src_h == h) {
    size_t i = 0;
    const size_t n = (size_t)w * h;
    while (i < n && rgba[4 * i + 3] == 255) i++;
    if (i == n) {
      rgb r = {W, H, {0}};
      for (int k = 0; k < 3; k++) r.c[k] = (float*)get(&t->a, (size_t)W * H * sizeof(float));
      if (t->a.bad) return r;
      warp_job j = {NULL, rgba, &r, inv, w, h};
      abnn_parallel(t->net, warp, &j, H, 16);
      return r;
    }
  }
  for (int k = 0; k < 3; k++) s.c[k] = (float*)get(&t->a, (size_t)w * h * sizeof(float));
  if (t->a.bad) return s;
  unpack_job u = {rgba, &s};
  abnn_parallel(t->net, unpack, &u, h, 64);
  if (src_w != w || src_h != h) {
    rgb r = resize_rgb(t, &s, src_w, src_h, 0);
    drop_rgb(t, &s);
    s = r;
  }
  if (inv && !t->a.bad) {
    rgb r = {W, H, {0}};
    for (int k = 0; k < 3; k++) r.c[k] = (float*)get(&t->a, (size_t)W * H * sizeof(float));
    if (t->a.bad) return s;
    warp_job j = {&s, NULL, &r, inv, s.w, s.h};
    abnn_parallel(t->net, warp, &j, H, 16);
    drop_rgb(t, &s);
    s = r;
  }
  return s;
}

// ------------------------------------------------------------- filters

// Running max / min over k, van Herk: [n] lanes of [len] values, lanes side
// by side (stride [n]), the window clipped to the plane.
static void extreme_lanes(const float* s, float* o, int n, int len, int stride, int k0, int mx, float* g, float* hh) {
  const int r = k0 / 2, k = 2 * r + 1, m = len + 2 * r;
  const float pad = mx ? -FLT_MAX : FLT_MAX;
#define AT(i) ((i) < r || (i) >= len + r ? NULL : s + (size_t)((i)-r) * stride)
  for (int i = 0; i < m; i++) {
    const float* a = AT(i);
    float* __restrict q = g + (size_t)i * n;
    const float* p = q - n;
    if (i % k == 0) {
      for (int x = 0; x < n; x++) q[x] = a ? a[x] : pad;
    } else if (!a) {
      memcpy(q, p, (size_t)n * sizeof(float));
    } else if (mx) {
      for (int x = 0; x < n; x++) q[x] = a[x] > p[x] ? a[x] : p[x];
    } else {
      for (int x = 0; x < n; x++) q[x] = a[x] < p[x] ? a[x] : p[x];
    }
  }
  for (int i = m - 1; i >= 0; i--) {
    const float* a = AT(i);
    float* __restrict q = hh + (size_t)i * n;
    const float* p = q + n;
    if ((i + 1) % k == 0 || i == m - 1) {
      for (int x = 0; x < n; x++) q[x] = a ? a[x] : pad;
    } else if (!a) {
      memcpy(q, p, (size_t)n * sizeof(float));
    } else if (mx) {
      for (int x = 0; x < n; x++) q[x] = a[x] > p[x] ? a[x] : p[x];
    } else {
      for (int x = 0; x < n; x++) q[x] = a[x] < p[x] ? a[x] : p[x];
    }
  }
#undef AT
  for (int y = 0; y < len; y++) {
    const float *p = hh + (size_t)y * n, *q = g + (size_t)(y + 2 * r) * n;
    float* __restrict d = o + (size_t)y * stride;
    if (mx) {
      for (int x = 0; x < n; x++) d[x] = p[x] > q[x] ? p[x] : q[x];
    } else {
      for (int x = 0; x < n; x++) d[x] = p[x] < q[x] ? p[x] : q[x];
    }
  }
}

static void transpose(const float* s, int ss, float* o, int so, int w, int h) {
  for (int x0 = 0; x0 < w; x0 += 8)
    for (int y = 0; y < h; y++)
      for (int x = x0; x < imin(w, x0 + 8); x++) o[(size_t)x * so + y] = s[(size_t)y * ss + x];
}

enum { LANES = 64 };

typedef struct {
  const float* s;
  float* o;
  int w, h, k, mx, across, bad;
} ext_job;

// Max / min in blocks of LANES columns (or rows, turned on their side).
static void extreme_blocks(void* c, int lo, int hi) {
  ext_job* j = (ext_job*)c;
  const int w = j->w, h = j->h, len = j->across ? w : h, lanes = j->across ? h : w;
  const size_t m = (size_t)(len + j->k + 1) * LANES;
  float* g = (float*)malloc(4 * m * sizeof(float));
  if (!g) {
    j->bad = 1;
    return;
  }
  for (int b = lo; b < hi; b++) {
    const int a = b * LANES, n = imin(LANES, lanes - a);
    if (j->across) {
      transpose(j->s + (size_t)a * w, w, g + 2 * m, LANES, w, n);
      extreme_lanes(g + 2 * m, g + 3 * m, n, w, LANES, j->k, j->mx, g, g + m);
      transpose(g + 3 * m, LANES, j->o + (size_t)a * w, w, n, w);
    } else {
      extreme_lanes(j->s + a, j->o + a, n, h, w, j->k, j->mx, g, g + m);
    }
  }
  free(g);
}

typedef struct {
  const float *s, *in;
  float *tmp, *o;
  int w, h, r, bad;
} box_job;

static void box_rows(void* c, int from, int to) {
  const box_job* j = (box_job*)c;
  const int w = j->w, r = j->r;
  for (int y = from; y < to; y++) {
    const float* q = j->in + (size_t)y * w;
    double sum = 0;
    int lo = 0, hi = -1;
    for (int x = 0; x < w; x++) {
      while (hi < imin(w - 1, x + r)) sum += q[++hi];
      while (lo < imax(0, x - r)) sum -= q[lo++];
      j->tmp[(size_t)y * w + x] = (float)(sum / (hi - lo + 1));
    }
  }
}

// Column means, never below the plane itself.
static void box_cols(void* c, int from, int to) {
  const box_job* j = (box_job*)c;
  const int w = j->w, h = j->h, r = j->r;
  for (int b = from; b < to; b++) {
    const int a = b * LANES, n = imin(LANES, w - a);
    double col[LANES] = {0};
    int lo = 0, hi = -1;
    for (int y = 0; y < h; y++) {
      while (hi < imin(h - 1, y + r)) {
        hi++;
        for (int x = 0; x < n; x++) col[x] += j->tmp[(size_t)hi * w + a + x];
      }
      while (lo < imax(0, y - r)) {
        for (int x = 0; x < n; x++) col[x] -= j->tmp[(size_t)lo * w + a + x];
        lo++;
      }
      const float* s = j->s + (size_t)y * w + a;
      float* o = j->o + (size_t)y * w + a;
      for (int x = 0; x < n; x++) {
        const float v = (float)(col[x] / (hi - lo + 1));
        o[x] = v < s[x] ? s[x] : v;
      }
    }
  }
}

// The paper's level: max then min over k x k (ink removed, shadow edges
// kept), softened, never below the plane.
static int closing(void* net, const float* s, float* o, int w, int h, int k) {
  const size_t n = (size_t)w * h;
  float *a = (float*)malloc(n * 4), *b = (float*)malloc(n * 4);
  int ok = a && b;
  const float* from = s;
  for (int pass = 0; ok && pass < 4; pass++) {
    ext_job j = {from, pass & 1 ? b : a, w, h, k, pass < 2, !(pass & 1), 0};
    abnn_parallel(net, extreme_blocks, &j, ((j.across ? h : w) + LANES - 1) / LANES, 1);
    from = j.o;
    ok = !j.bad;
  }
  if (ok) {
    box_job j = {s, b, a, o, w, h, ((k / 2) | 1) / 2, 0};
    abnn_parallel(net, box_rows, &j, h, 32);
    abnn_parallel(net, box_cols, &j, (w + LANES - 1) / LANES, 1);
  }
  free(a);
  free(b);
  return ok;
}

// Binary dilation by a kx x ky box.
typedef struct {
  const uint8_t* s;
  uint8_t *tmp, *o;
  int w, h, rx, ry;
} dil_job;

static void dil_rows(void* c, int lo, int hi) {
  const dil_job* j = (dil_job*)c;
  const int w = j->w;
  for (int y = lo; y < hi; y++) {
    const uint8_t* s = j->s + (size_t)y * w;
    uint8_t* o = j->tmp + (size_t)y * w;
    int upto = 0;  // set up to here
    memset(o, 0, w);
    const uint8_t* q = s;
    while ((q = (const uint8_t*)memchr(q, 1, s + w - q))) {
      const int x = (int)(q - s), a = imax(upto, x - j->rx), b = imin(w, x + j->rx + 1);
      if (b > a) memset(o + a, 1, b - a);
      upto = b;
      if (++q >= s + w) break;
    }
  }
}

static void dil_cols(void* c, int lo, int hi) {
  const dil_job* j = (dil_job*)c;
  const int w = j->w, h = j->h, r = j->ry;
  // Rows set in the window, per column.
  uint16_t col[512];
  for (int b = lo; b < hi; b++) {
    const int x0 = b * 512, n = imin(512, w - x0);
    memset(col, 0, sizeof col);
    for (int y = 0; y <= imin(r, h - 1); y++)
      for (int x = 0; x < n; x++) col[x] += j->tmp[(size_t)y * w + x0 + x];
    for (int y = 0; y < h; y++) {
      uint8_t* o = j->o + (size_t)y * w + x0;
      for (int x = 0; x < n; x++) o[x] = col[x] > 0;
      if (y + r + 1 < h) {
        const uint8_t* q = j->tmp + (size_t)(y + r + 1) * w + x0;
        for (int x = 0; x < n; x++) col[x] += q[x];
      }
      if (y - r >= 0) {
        const uint8_t* q = j->tmp + (size_t)(y - r) * w + x0;
        for (int x = 0; x < n; x++) col[x] -= q[x];
      }
    }
  }
}

static uint8_t* dilate(trace* t, const uint8_t* s, int w, int h, int kx, int ky) {
  const size_t n = (size_t)w * h;
  dil_job j = {s, (uint8_t*)get(&t->a, n), (uint8_t*)get(&t->a, n), w, h, kx / 2, ky / 2};
  if (t->a.bad) return NULL;
  abnn_parallel(t->net, dil_rows, &j, h, 64);
  abnn_parallel(t->net, dil_cols, &j, (w + 511) / 512, 1);
  drop(&t->a, j.tmp);
  return j.o;
}

static uint8_t* erode(trace* t, const uint8_t* s, int w, int h, int kx, int ky) {
  const size_t n = (size_t)w * h;
  uint8_t* inv = (uint8_t*)get(&t->a, n);
  if (!inv) return NULL;
  for (size_t i = 0; i < n; i++) inv[i] = !s[i];
  uint8_t* o = dilate(t, inv, w, h, kx, ky);
  drop(&t->a, inv);
  if (o)
    for (size_t i = 0; i < n; i++) o[i] = !o[i];
  return o;
}

// ------------------------------------------------------------- components

typedef struct {
  int n, cap, comps;
  int *a, *b, *up, *id;  // first pixel, one past the last, parent, component
  int* area;             // per component, [0] unused
} runs;

static void free_runs(runs* r) {
  free(r->a);
  free(r->b);
  free(r->up);
  free(r->id);
  free(r->area);
  memset(r, 0, sizeof *r);
}

static int root_of(int* up, int i) {
  while (up[i] != i) i = up[i] = up[up[i]];
  return i;
}

// The [value] pixels as row runs joined into components, in reading order.
static int find_runs(runs* r, const uint8_t* m, int w, int h, int value, int eight) {
  memset(r, 0, sizeof *r);
  const int reach = eight ? 1 : 0;
  int p0 = 0, p1 = 0;
  for (int y = 0; y < h; y++) {
    const int row = y * w, end = row + w, first = r->n;
    int q = p0;
    for (int i = row; i < end;) {
      const uint8_t* f = (const uint8_t*)memchr(m + i, value, end - i);
      if (!f) break;
      const int s = (int)(f - m);
      f = (const uint8_t*)memchr(f, !value, m + end - f);
      i = f ? (int)(f - m) : end;
      if (r->n == r->cap) {
        const int cap = r->cap ? 2 * r->cap : 4096;
        int *a = (int*)realloc(r->a, cap * sizeof(int)), *b = NULL, *u = NULL;
        if (a) r->a = a, b = (int*)realloc(r->b, cap * sizeof(int));
        if (b) r->b = b, u = (int*)realloc(r->up, cap * sizeof(int));
        if (!u) return 0;
        r->up = u;
        r->cap = cap;
      }
      const int n = r->n;
      r->a[n] = s;
      r->b[n] = i;
      r->up[n] = n;
      while (q < p1 && r->b[q] + w + reach <= s) q++;
      for (int k = q; k < p1 && r->a[k] + w < i + reach; k++) {
        const int r0 = root_of(r->up, k), r1 = root_of(r->up, n);
        if (r0 < r1) r->up[r1] = r0;
        else r->up[r0] = r1;
      }
      r->n++;
    }
    p0 = first;
    p1 = r->n;
  }
  r->id = (int*)calloc(r->n + 1, sizeof(int));
  r->area = (int*)calloc(r->n + 2, sizeof(int));
  if (!r->id || !r->area) return 0;
  r->comps = 1;
  for (int i = 0; i < r->n; i++) {
    const int q = root_of(r->up, i);
    r->id[i] = q == i ? r->comps++ : r->id[q];
    r->area[r->id[i]] += r->b[i] - r->a[i];
  }
  return 1;
}

// Components with the area below [min] (value 1) or up to it (holes) flipped.
static void flip_small(trace* t, uint8_t* m, int w, int h, int value, int below) {
  runs r;
  if (!find_runs(&r, m, w, h, value, value)) t->a.bad = 1;
  else
    for (int i = 0; i < r.n; i++)
      if (r.area[r.id[i]] < below) memset(m + r.a[i], !value, r.b[i] - r.a[i]);
  free_runs(&r);
}

// Distance to the nearest paper pixel, 3x3 chamfer.
static float* chamfer(trace* t, const uint8_t* m, int w, int h) {
  const float a = 0.955f, b = 1.3693f;
  float* d = (float*)get(&t->a, (size_t)w * h * sizeof(float));
  if (!d) return NULL;
  for (int y = 0; y < h; y++) {
    const uint8_t *s = m + (size_t)y * w, *e = s + w, *q = s;
    float* o = d + (size_t)y * w;
    while (q < e && (q = (const uint8_t*)memchr(q, 1, e - q))) {
      for (; q < e && *q; q++) {
        const int x = (int)(q - s);
        if (x == 0 || y == 0 || x == w - 1) {
          o[x] = a;
          continue;
        }
        float v = o[x - 1] + a;
        const float n = o[x - w] + a, nw = o[x - w - 1] + b, ne = o[x - w + 1] + b;
        v = n < v ? n : v;
        v = nw < v ? nw : v;
        o[x] = ne < v ? ne : v;
      }
    }
  }
  for (int y = h - 1; y >= 0; y--) {
    const uint8_t* s = m + (size_t)y * w;
    float* o = d + (size_t)y * w;
    for (int x = w - 1; x >= 0; x--) {
      if (!s[x]) continue;
      if (x == 0 || y == h - 1 || x == w - 1) {
        o[x] = a;
        continue;
      }
      float v = o[x];
      const float e = o[x + 1] + a, n = o[x + w] + a, se = o[x + w + 1] + b, sw = o[x + w - 1] + b;
      v = e < v ? e : v;
      v = n < v ? n : v;
      v = se < v ? se : v;
      o[x] = sw < v ? sw : v;
    }
  }
  return d;
}

// Median distance to paper along the ink's ridges; [least] values or 0.
static double half_width(trace* t, const float* d, int w, int h, int least) {
  int n = 0, cap = 1 << 16;
  float* v = (float*)malloc(cap * sizeof(float));
  for (int y = 1; v && y < h - 1; y++)
    for (int x = 1; x < w - 1; x++) {
      const size_t i = (size_t)y * w + x;
      const float q = d[i];
      if (q == 0 || q < d[i - 1] || q < d[i + 1] || q < d[i - w] || q < d[i + w]) continue;
      if (n == cap) {
        float* u = (float*)realloc(v, (cap *= 2) * sizeof(float));
        if (!u) {
          free(v);
          v = NULL;
          break;
        }
        v = u;
      }
      v[n++] = q;
    }
  if (!v) return t->a.bad = 1, 0;
  double r = 0;
  if (n >= least) {
    r = nth(v, n, n / 2);
  }
  free(v);
  return r;
}

static double line_width(double half) { return fmax(1.0, 2 * half / 0.955 - 1); }

// ------------------------------------------------------------- skeleton

static uint8_t thin_table[256], stair_table[256];

static int groups(const int* ring) {
  int n = 0, seen[8] = {0};
  for (int k = 0; k < 8; k++) {
    if (!ring[k] || seen[k]) continue;
    n++;
    int stack[64], s = 0;
    stack[s++] = k;
    while (s) {
      const int i = stack[--s];
      if (seen[i]) continue;
      seen[i] = 1;
      for (int j = 0; j < 8; j++) {
        if (!ring[j] || seen[j]) continue;
        const int d = (i - j + 8) % 8;
        if (d == 1 || d == 7 || ((d == 2 || d == 6) && !(i & 1) && !(j & 1))) stack[s++] = j;
      }
    }
  }
  return n;
}

static void tables(void) {
  uint8_t thin[256] = {0}, stair[256] = {0};
  for (int r = 0; r < 256; r++) {
    int p[8], b = 0, a = 0;
    for (int k = 0; k < 8; k++) b += p[k] = r >> k & 1;
    for (int k = 0; k < 8; k++) a += !p[k] && p[(k + 1) % 8];
    if (b >= 2 && b <= 6 && a == 1) {
      if (!(p[0] && p[2] && p[4]) && !(p[2] && p[4] && p[6])) thin[r] |= 1;
      if (!(p[0] && p[2] && p[6]) && !(p[0] && p[4] && p[6])) thin[r] |= 2;
    }
    stair[r] = b >= 2 && b <= 4 && groups(p) == 1;
  }
  // The same bytes from any thread.
  memcpy(thin_table, thin, 256);
  memcpy(stair_table, stair, 256);
}

// 8-neighbourhood as (dy, dx), clockwise from north.
static const int NB[8][2] = {{-1, 0}, {-1, 1}, {0, 1}, {1, 1}, {1, 0}, {1, -1}, {0, -1}, {-1, -1}};

static int ring_of(const uint8_t* g, int w, int h, int i) {
  const int y = i / w, x = i - y * w;
  if (x > 0 && y > 0 && x < w - 1 && y < h - 1)
    return g[i - w] | g[i - w + 1] << 1 | g[i + 1] << 2 | g[i + w + 1] << 3 | g[i + w] << 4 | g[i + w - 1] << 5 |
           g[i - 1] << 6 | g[i - w - 1] << 7;
  int r = 0;
  for (int k = 0; k < 8; k++) {
    const int yy = y + NB[k][0], xx = x + NB[k][1];
    if (xx >= 0 && yy >= 0 && xx < w && yy < h) r |= g[yy * w + xx] << k;
  }
  return r;
}

static int* set_pixels(trace* t, const uint8_t* m, int n, int* count) {
  int k = 0;
  for (int i = 0; i < n; i++) k += m[i];
  int* o = (int*)get(&t->a, (size_t)(k + 1) * sizeof(int));
  *count = k;
  if (!o) return NULL;
  k = 0;
  for (const uint8_t *q = m, *e = m + n; q < e && (q = (const uint8_t*)memchr(q, 1, e - q)); q++) o[k++] = (int)(q - m);
  return o;
}

typedef struct {
  uint8_t* g;
  int *live, *kill, *cnt;
  int w, h, n, step;
} thin_job;

enum { THIN_CHUNK = 8192 };

static void thin_mark(void* c, int lo, int hi) {
  thin_job* j = (thin_job*)c;
  for (int b = lo; b < hi; b++) {
    const int a = b * THIN_CHUNK, e = imin(j->n, a + THIN_CHUNK);
    int k = a;
    for (int q = a; q < e; q++) {
      const int i = j->live[q];
      if (j->g[i] && thin_table[ring_of(j->g, j->w, j->h, i)] & j->step) j->kill[k++] = i;
    }
    j->cnt[b] = k - a;
  }
}

// Zhang-Suen thinning in place.
static void thin(trace* t, uint8_t* g, int w, int h) {
  int n;
  int* live = set_pixels(t, g, w * h, &n);
  int* kill = (int*)get(&t->a, (size_t)(n + 1) * sizeof(int));
  int* cnt = (int*)get(&t->a, (size_t)(n / THIN_CHUNK + 2) * sizeof(int));
  if (t->a.bad) return;
  thin_job j = {g, live, kill, cnt, w, h, n, 0};
  for (int changed = 1; changed;) {
    changed = 0;
    const int chunks = (j.n + THIN_CHUNK - 1) / THIN_CHUNK;
    for (j.step = 1; j.step <= 2; j.step++) {
      abnn_parallel(t->net, thin_mark, &j, chunks, 1);
      for (int b = 0; b < chunks; b++) {
        for (int q = 0; q < cnt[b]; q++) g[kill[b * THIN_CHUNK + q]] = 0;
        if (cnt[b]) changed = 1;
      }
    }
    int m = 0;
    for (int q = 0; q < j.n; q++)
      if (g[live[q]]) live[m++] = live[q];
    j.n = m;
  }
  drop(&t->a, cnt);
  drop(&t->a, kill);
  drop(&t->a, live);
}

static void unstair(trace* t, uint8_t* g, int w, int h) {
  int n;
  int* live = set_pixels(t, g, w * h, &n);
  if (!live) return;
  for (int changed = 1; changed;) {
    changed = 0;
    for (int q = 0; q < n; q++)
      if (g[live[q]] && stair_table[ring_of(g, w, h, live[q])]) g[live[q]] = 0, changed = 1;
  }
  drop(&t->a, live);
}

// Growing int list.
typedef struct {
  int *v, n, cap, bad;
} ints;

static void push(ints* l, int x) {
  if (l->n == l->cap) {
    int* q = (int*)realloc(l->v, (l->cap = l->cap ? 2 * l->cap : 1024) * sizeof(int));
    if (!q) {
      l->bad = 1;
      l->n = 0;
      l->cap = l->n;
      return;
    }
    l->v = q;
  }
  l->v[l->n++] = x;
}

typedef struct {
  int a, b, first, n;  // nodes at both ends (-1: none), pixels
} edge;

static int neighbours(const uint8_t* g, int w, int h, int p, int* o) {
  const int r = ring_of(g, w, h, p);
  int n = 0;
  for (int k = 0; k < 8; k++)
    if (r >> k & 1) o[n++] = p + NB[k][0] * w + NB[k][1];
  return n;
}

// Bit of the step p -> q in a pixel's "used" byte.
static int step_bit(int w, int p, int q) {
  for (int k = 0; k < 8; k++)
    if (q - p == NB[k][0] * w + NB[k][1]) return 1 << k;
  return 0;
}

static int in_list(const int* v, int n, int x) {
  for (int i = 0; i < n; i++)
    if (v[i] == x) return 1;
  return 0;
}

// Where an edge has left its node ([from] pixels on) and the unit direction
// it takes from there over [len] pixels.
typedef struct {
  double x, y, dx, dy;
} heading;

static int heading_of(const int* p, int n, int at_start, int w, int from, int len, heading* h) {
  if (n < 2) return 0;
  const int a = imax(0, imin(from, n - 4)), b = imin(n - 1, a + len);
  const int pa = at_start ? p[a] : p[n - 1 - a], pb = at_start ? p[b] : p[n - 1 - b];
  const double vx = pb % w - pa % w, vy = pb / w - pa / w, l = sqrt(vx * vx + vy * vy);
  if (l == 0) return 0;
  h->x = pa % w;
  h->y = pa / w;
  h->dx = vx / l;
  h->dy = vy / l;
  return 1;
}

// How straight a pen runs from one edge into the other: 1 = dead straight.
static double through(const heading* a, const heading* b) {
  const double vx = a->x - b->x, vy = a->y - b->y, l = sqrt(vx * vx + vy * vy), c = -(a->dx * b->dx + a->dy * b->dy);
  if (l < 1) return c;
  const double on = (a->dx * vx + a->dy * vy - b->dx * vx - b->dy * vy) / (2 * l);
  return 0.6 * c + 0.4 * on;
}

// Pairs the edge ends of a junction ([n] of them) that a pen ran straight
// through: the best set of pairs as a whole for four, best first otherwise.
static void pair_ends(const int* end, const heading* at, int n, int* link) {
  const double straight = 0.85;
  double s[16][16];
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++) s[i][j] = end[i] / 2 == end[j] / 2 ? -1 : through(&at[i], &at[j]);
  if (n == 4) {
    static const int M[3][4] = {{0, 1, 2, 3}, {0, 2, 1, 3}, {0, 3, 1, 2}};
    double best = 0;
    int bm = -1;
    for (int m = 0; m < 3; m++) {
      const double v = fmax(0, s[M[m][0]][M[m][1]] - straight) + fmax(0, s[M[m][2]][M[m][3]] - straight);
      if (v > best) best = v, bm = m;
    }
    for (int k = 0; bm >= 0 && k < 4; k += 2) {
      const int i = M[bm][k], j = M[bm][k + 1];
      if (s[i][j] > straight) link[end[i]] = end[j], link[end[j]] = end[i];
    }
    return;
  }
  for (;;) {
    double best = straight;
    int bi = -1, bj = -1;
    for (int i = 0; i < n; i++)
      for (int j = i + 1; j < n; j++)
        if (link[end[i]] < 0 && link[end[j]] < 0 && s[i][j] > best) best = s[i][j], bi = i, bj = j;
    if (bi < 0) return;
    link[end[bi]] = end[bj];
    link[end[bj]] = end[bi];
  }
}

// Skeleton -> pixel paths: spurs up to [min_spur] off a junction pruned,
// paths carried straight through junctions, lone dots as two equal pixels.
static int trace_skeleton(trace* t, uint8_t* sk, int w, int h, int min_spur, int max_bridge, int** px_out, path** paths_out, int* n_out) {
  const int N = w * h;
  uint8_t* deg = (uint8_t*)get(&t->a, N);
  int* node_of = (int*)get(&t->a, (size_t)N * sizeof(int));  // node + 1
  uint8_t* used = (uint8_t*)get(&t->a, N);
  ints way = {0}, nodes = {0}, node_at = {0}, stack = {0}, px = {0}, es = {0};
  path* paths = NULL;
  int n_paths = 0, ok = 0, n = 0, nb[8], *live = NULL, *link = NULL;
  uint8_t* done = NULL;
  if (t->a.bad) return 0;

  for (int round = 0; round < 2; round++) {
    live = set_pixels(t, sk, N, &n);
    if (!live) goto end;
    for (int i = 0; i < n; i++) deg[live[i]] = (uint8_t)neighbours(sk, w, h, live[i], nb);
    int removed = 0;
    for (int i = 0; i < n; i++) {
      const int e = live[i];
      if (deg[e] != 1) continue;
      way.n = 0;
      push(&way, e);
      int prev = -1, cur = e;
      for (;;) {
        const int* tail = way.v + imax(0, way.n - 3);
        const int nt = imin(3, way.n), c = neighbours(sk, w, h, cur, nb);
        int k = 0, nx = -1;
        for (int q = 0; q < c; q++)
          if (nb[q] != prev && !in_list(tail, nt, nb[q])) nx = nb[q], k++;
        if (k != 1 || deg[nx] >= 3 || way.n > min_spur) break;
        prev = cur;
        cur = nx;
        push(&way, cur);
      }
      if (way.n > min_spur || deg[cur] >= 3) continue;
      const int c = neighbours(sk, w, h, cur, nb);
      int hit = 0;
      for (int q = 0; q < c; q++) hit |= nb[q] != prev && deg[nb[q]] >= 3;
      if (!hit) continue;
      for (int q = 0; q < way.n; q++) sk[way.v[q]] = 0;
      removed = 1;
    }
    for (int i = 0; i < n; i++) deg[live[i]] = 0;
    drop(&t->a, live);
    live = NULL;
    if (!removed) break;
    thin(t, sk, w, h);
    unstair(t, sk, w, h);
  }
  live = set_pixels(t, sk, N, &n);
  if (!live) goto end;
  for (int i = 0; i < n; i++) deg[live[i]] = (uint8_t)neighbours(sk, w, h, live[i], nb);

  // Junctions (touching junction pixels together), then line ends.
  int n_nodes = 0;
  for (int i = 0; i < n; i++) {
    if (deg[live[i]] < 3 || node_of[live[i]]) continue;
    push(&node_at, nodes.n);
    n_nodes++;
    stack.n = 0;
    push(&stack, live[i]);
    node_of[live[i]] = n_nodes;
    while (stack.n) {
      const int q = stack.v[--stack.n];
      push(&nodes, q);
      const int c = neighbours(sk, w, h, q, nb);
      for (int k = 0; k < c; k++)
        if (deg[nb[k]] >= 3 && !node_of[nb[k]]) {
          node_of[nb[k]] = n_nodes;
          push(&stack, nb[k]);
        }
    }
  }
  for (int i = 0; i < n; i++)
    if (deg[live[i]] <= 1 && !node_of[live[i]]) {
      push(&node_at, nodes.n);
      push(&nodes, live[i]);
      node_of[live[i]] = ++n_nodes;
    }
  push(&node_at, nodes.n);

  // Edges as a, b, first, n in [es], their pixels in [way].
  way.n = 0;
  uint8_t* has = (uint8_t*)get(&t->a, n_nodes + 1);
  uint8_t* seen = (uint8_t*)get(&t->a, N);
  if (t->a.bad) goto end;
  for (int ni = 0; ni < n_nodes; ni++)
    for (int pi = node_at.v[ni]; pi < node_at.v[ni + 1]; pi++) {
      const int p = nodes.v[pi];
      int out[8];
      const int c = neighbours(sk, w, h, p, out);
      for (int k = 0; k < c; k++) {
        const int q = out[k];
        if (node_of[q] || used[p] & step_bit(w, p, q)) continue;
        const int first = way.n;
        push(&way, p);
        push(&way, q);
        used[p] |= step_bit(w, p, q);
        used[q] |= step_bit(w, q, p);
        int prev = p, cur = q;
        while (!node_of[cur]) {
          const int m = neighbours(sk, w, h, cur, nb);
          int best = -1, bk = 99;
          for (int j = 0; j < m; j++) {
            const int r = nb[j];
            if (r == prev || used[cur] & step_bit(w, cur, r)) continue;
            const int key = (node_of[r] ? 10 : 0) + abs(r % w - cur % w) + abs(r / w - cur / w);
            if (key < bk) bk = key, best = r;
          }
          if (best < 0) break;
          used[cur] |= step_bit(w, cur, best);
          used[best] |= step_bit(w, best, cur);
          prev = cur;
          cur = best;
          push(&way, cur);
        }
        push(&es, ni);
        push(&es, node_of[cur] - 1);
        push(&es, first);
        push(&es, way.n - first);
        has[ni] = 1;
        if (node_of[cur]) has[node_of[cur] - 1] = 1;
      }
    }
  if (way.bad || es.bad || nodes.bad || node_at.bad || stack.bad) goto end;
  for (int i = 0; i < way.n; i++) seen[way.v[i]] = 1;
  // Rings with no junction.
  for (int i = 0; i < n; i++) {
    if (deg[live[i]] != 2 || seen[live[i]]) continue;
    const int first = way.n;
    int prev = -1, cur = live[i];
    push(&way, cur);
    seen[cur] = 1;
    for (;;) {
      const int m = neighbours(sk, w, h, cur, nb);
      int nx = -1;
      for (int j = 0; j < m && nx < 0; j++)
        if (nb[j] != prev && !seen[nb[j]]) nx = nb[j];
      if (nx < 0) break;
      prev = cur;
      cur = nx;
      seen[cur] = 1;
      push(&way, cur);
    }
    if (way.n - first > 4) {
      push(&way, live[i]);
      push(&es, -1);
      push(&es, -1);
      push(&es, first);
      push(&es, way.n - first);
    } else {
      way.n = first;
    }
  }
  if (way.bad || es.bad) goto end;

  // Edges meeting head-on at a node are one line. Ends are 2 e + at_start.
  const edge* E = (const edge*)es.v;
  const int ne = es.n / 4;
  link = (int*)malloc((size_t)(2 * ne + 1) * sizeof(int));
  int* head = (int*)malloc((size_t)(n_nodes + 1) * sizeof(int));
  int* next = (int*)malloc((size_t)(2 * ne + 1) * sizeof(int));
  int* bridge = (int*)malloc((size_t)(n_nodes + 1) * sizeof(int));  // its end here, a node's
  done = (uint8_t*)calloc(ne + n_nodes + 1, 1);  // edges, then nodes
  paths = (path*)malloc((size_t)(ne + n_nodes + 1) * sizeof(path));
  if (!link || !head || !next || !bridge || !done || !paths) {
    free(head);
    free(next);
    free(bridge);
    goto end;
  }
  for (int i = 0; i < 2 * ne; i++) link[i] = next[i] = -1;
  for (int i = 0; i < n_nodes; i++) head[i] = -1;
  for (int e = ne - 1; e >= 0; e--) {
    if (E[e].n < 2) continue;
    if (E[e].b >= 0) next[2 * e] = head[E[e].b], head[E[e].b] = 2 * e;
    if (E[e].a >= 0) next[2 * e + 1] = head[E[e].a], head[E[e].a] = 2 * e + 1;
  }
  // Two junctions a short [bridge] apart are one crossing.
  for (int v = 0; v < n_nodes; v++) bridge[v] = -1;
  for (int len = 2; len <= max_bridge; len++)
    for (int e = 0; e < ne; e++) {
      const int a = E[e].a, b = E[e].b;
      if (E[e].n != len || a < 0 || b < 0 || a == b || bridge[a] >= 0 || bridge[b] >= 0) continue;
      int na = 0, nb2 = 0;
      for (int x = head[a]; x >= 0; x = next[x]) na++;
      for (int x = head[b]; x >= 0; x = next[x]) nb2++;
      if (na == 3 && nb2 == 3) bridge[a] = 2 * e + 1, bridge[b] = 2 * e;
    }
  for (int round = 0; round < 2; round++)
    for (int v = 0; v < n_nodes; v++) {
      const int br = bridge[v], other = br < 0 ? -1 : br & 1 ? E[br / 2].b : E[br / 2].a;
      if (round ? done[v + ne] : br < 0 || other < v) continue;
      int end[16], n_end = 0;
      heading at[16];
      for (int side = 0; side < (round ? 1 : 2); side++)
        for (int x = head[side ? other : v]; x >= 0; x = next[x]) {
          if ((!round && x / 2 == br / 2) || n_end == 16 || link[x] >= 0) continue;
          if (heading_of(way.v + E[x / 2].first, E[x / 2].n, x & 1, w, round && E[x / 2].n <= max_bridge ? 0 : (int)(0.6 * min_spur), 2 * min_spur, &at[n_end])) end[n_end++] = x;
        }
      pair_ends(end, at, n_end, link);
      if (round) continue;
      // The bridge goes to the strokes crossing it; between two strokes that
      // only touch it is not a line of its own.
      int across = 0, free_ends = 0;
      for (int k = 0; k < n_end; k++) {
        const int x = end[k], y = link[x];
        if (y < 0) free_ends++;
        else across |= (x & 1 ? E[x / 2].a : E[x / 2].b) != (y & 1 ? E[y / 2].a : E[y / 2].b);
      }
      if (across || !free_ends) done[br / 2] = done[v + ne] = done[other + ne] = 1;
    }
  free(head);
  free(next);
  for (int e0 = 0; e0 < ne; e0++) {
    if (done[e0]) continue;
    int cur = 2 * e0 + 1;
    for (int guard = 0; link[cur] >= 0 && guard < ne; guard++) {
      const int nx = link[cur];
      if (nx / 2 == e0) break;
      cur = nx ^ 1;
    }
    const int first = px.n;
    int e = cur;
    while (!done[e / 2]) {
      done[e / 2] = 1;
      const edge* q = &E[e / 2];
      for (int k = px.n == first ? 0 : 1; k < q->n; k++) push(&px, way.v[q->first + (e & 1 ? k : q->n - 1 - k)]);
      const int at = e ^ 1, va = at & 1 ? E[at / 2].a : E[at / 2].b;
      e = link[at];
      if (e < 0) break;
      const int br = va < 0 ? -1 : bridge[va];
      if (br < 0 || !done[br / 2] || br / 2 == at / 2 || br / 2 == e / 2 || (e & 1 ? E[e / 2].a : E[e / 2].b) == va) continue;
      q = &E[br / 2];
      for (int k = 0; k < q->n; k++) push(&px, way.v[q->first + (br & 1 ? k : q->n - 1 - k)]);
    }
    paths[n_paths].first = first;
    paths[n_paths++].n = px.n - first;
  }
  free(bridge);
  for (int v = 0; v < n_nodes; v++)
    if (!has[v]) {
      paths[n_paths].first = px.n;
      paths[n_paths++].n = 2;
      push(&px, nodes.v[node_at.v[v]]);
      push(&px, nodes.v[node_at.v[v]]);
    }
  if (px.bad) goto end;
  *px_out = (int*)get(&t->a, (size_t)(px.n + 1) * sizeof(int));
  *paths_out = (path*)get(&t->a, (size_t)(n_paths + 1) * sizeof(path));
  if (t->a.bad) goto end;
  memcpy(*px_out, px.v, (size_t)px.n * sizeof(int));
  memcpy(*paths_out, paths, (size_t)n_paths * sizeof(path));
  *n_out = n_paths;
  ok = 1;
end:
  if (!ok) t->a.bad = 1;
  free(way.v);
  free(nodes.v);
  free(node_at.v);
  free(stack.v);
  free(px.v);
  free(es.v);
  free(link);
  free(done);
  free(paths);
  if (ok) {
    drop(&t->a, has);
    drop(&t->a, seen);
    drop(&t->a, live);
    drop(&t->a, used);
    drop(&t->a, node_of);
    drop(&t->a, deg);
  }
  return ok;
}

// ------------------------------------------------------------- steps

// Ink pixels of the net's classes; highlighter where it covers half a cell.
typedef struct {
  trace* t;
  uint32_t* cnt;
} ink_job;

static void net_ink(void* c, int lo, int hi) {
  trace* t = ((ink_job*)c)->t;
  uint32_t* cnt = ((ink_job*)c)->cnt;
  const int W = t->W, H = t->H, sw = t->sw, sh = t->sh;
  const int m = t->rectified ? imax(3, rnd(0.01 * imax(W, H))) : 0;
  // Bands of small rows: a cell belongs to one band.
  const int y0 = (int)(((int64_t)lo * H + sh - 1) / sh), y1 = hi == sh ? H : (int)(((int64_t)hi * H + sh - 1) / sh);
  for (int y = y0; y < y1; y++) {
    const int ys = imin(sh - 1, (int)((int64_t)y * sh / H));
    const uint8_t* s = t->cls + (size_t)y * W;
    uint8_t* o = t->ink + (size_t)y * W;
    uint32_t* q = cnt + 2 * (size_t)ys * sw;
    for (int j = 0, x = 0; j < sw; j++) {
      const int e = j == sw - 1 ? W : (int)(((int64_t)(j + 1) * W + sw - 1) / sw);
      uint32_t k = 0;
      q[2 * j] += e - x;
      for (; x < e; x++) k += (s[x] & 3) == 2;
      q[2 * j + 1] += k;
    }
    if (y >= m && y < H - m)
      for (int x = m; x < W - m; x++) o[x] = (s[x] & 3) == 1;
  }
}

static void majority(void* c, int lo, int hi) {
  void** v = (void**)c;
  const uint8_t* m = (const uint8_t*)v[0];
  uint8_t* o = (uint8_t*)v[1];
  const int w = ((trace*)v[2])->W, h = ((trace*)v[2])->H;
  for (int y = lo; y < hi; y++) {
    const uint8_t *a = m + (size_t)imax(0, y - 1) * w, *b = m + (size_t)y * w, *d = m + (size_t)imin(h - 1, y + 1) * w;
    uint8_t* q = o + (size_t)y * w;
    for (int x = 1; x < w - 1; x++)
      q[x] = (uint8_t)(a[x - 1] + a[x] + a[x + 1] + b[x - 1] + b[x] + b[x + 1] + d[x - 1] + d[x] + d[x + 1]) >= 5;
    for (int s = 0; s < 2 && w > 0; s++) {
      const int x = s ? w - 1 : 0, l = imax(0, x - 1), r = imin(w - 1, x + 1);
      q[x] = a[l] + a[x] + a[r] + b[l] + b[x] + b[r] + d[l] + d[x] + d[r] >= 5;
    }
  }
}

// The net's centre lines where the ink is clotted, the ink elsewhere; NULL
// without centre lines.
static uint8_t* centre_lines(trace* t, double half) {
  const int W = t->W, H = t->H, n = W * H;
  const double KC = 1.3;
  uint8_t *clot = (uint8_t*)get(&t->a, n), *mid = (uint8_t*)get(&t->a, n), *c = (uint8_t*)get(&t->a, n);
  if (t->a.bad) return NULL;
  const float lim = (float)(KC * half);
  int any = 0;
  for (int i = 0; i < n; i++) {
    clot[i] = t->dist[i] > lim;
    mid[i] = t->cls[i] >> 2 & 1;
    any |= mid[i];
  }
  if (!any) return NULL;
  const int k = 2 * (int)ceil(KC * half + 1) + 1;
  uint8_t* near = dilate(t, clot, W, H, k, k);
  uint8_t* fat = t->board ? mid : dilate(t, mid, W, H, 3, 3);
  if (t->a.bad) return NULL;
  for (int i = 0; i < n; i++) c[i] = t->ink[i] & ((!near[i]) | fat[i]);
  const int reach = 2 * (int)ceil(2 * KC * half + 1) + 1;
  uint8_t* near2 = dilate(t, c, W, H, reach, reach);
  if (!near2) return NULL;
  int some = 0;
  for (int i = 0; i < n; i++) some |= clot[i] = t->ink[i] & (!near2[i]);
  if (some) {
    uint8_t* back = dilate(t, clot, W, H, 2 * reach - 1, 2 * reach - 1);
    if (!back) return NULL;
    for (int i = 0; i < n; i++) c[i] |= t->ink[i] & back[i];
    drop(&t->a, back);
  }
  drop(&t->a, near2);
  drop(&t->a, near);
  if (fat != mid) drop(&t->a, fat);
  drop(&t->a, mid);
  drop(&t->a, clot);
  return c;
}

// Ink running off the picture goes unless it is as thin as the pen.
static void drop_touching(trace* t, uint8_t* m, uint8_t* sk, double pen) {
  const int w = t->W, h = t->H;
  runs r;
  int *edge = NULL, *box = NULL, *cnt = NULL;
  float* v = NULL;
  if (!find_runs(&r, m, w, h, 1, 1)) goto bad;
  edge = (int*)calloc(r.comps + 1, sizeof(int));
  box = (int*)malloc((size_t)(r.comps + 1) * 4 * sizeof(int));
  if (!edge || !box) goto bad;
  for (int c = 0; c < r.comps; c++) box[4 * c] = w, box[4 * c + 1] = h, box[4 * c + 2] = box[4 * c + 3] = -1;
  int any = 0;
  for (int i = 0; i < r.n; i++) {
    const int c = r.id[i], y = r.a[i] / w, x0 = r.a[i] - y * w, x1 = r.b[i] - 1 - y * w;
    box[4 * c] = imin(box[4 * c], x0);
    box[4 * c + 1] = imin(box[4 * c + 1], y);
    box[4 * c + 2] = imax(box[4 * c + 2], x1);
    box[4 * c + 3] = imax(box[4 * c + 3], y);
    if (x0 == 0 || x1 == w - 1 || y == 0 || y == h - 1) any = edge[c] = 1;
  }
  if (!any) goto end;
  for (int c = 1; c < r.comps; c++) {
    if (!edge[c]) continue;
    const double area = (double)(box[4 * c + 2] - box[4 * c] + 1) * (box[4 * c + 3] - box[4 * c + 1] + 1);
    int n = 0;
    v = (float*)realloc(v, (size_t)(r.area[c] + 1) * sizeof(float));
    if (!v) goto bad;
    for (int i = 0; i < r.n; i++)
      if (r.id[i] == c)
        for (int p = r.a[i]; p < r.b[i]; p++)
          if (sk[p]) v[n++] = t->dist[p];
    if (area > 0.25 * w * h || !n || 2 * nth(v, n, n / 2) > 1.8 * pen) edge[c] = 2;
  }
  for (int i = 0; i < r.n; i++)
    if (edge[r.id[i]] == 2) {
      memset(m + r.a[i], 0, r.b[i] - r.a[i]);
      memset(sk + r.a[i], 0, r.b[i] - r.a[i]);
    }
  goto end;
bad:
  t->a.bad = 1;
end:
  free_runs(&r);
  free(edge);
  free(box);
  free(cnt);
  free(v);
}

static void clear_frame(uint8_t* sk, int w, int h, int m) {
  for (int y = 0; y < h; y++) {
    if (y < m || y >= h - m) {
      memset(sk + (size_t)y * w, 0, w);
      continue;
    }
    memset(sk + (size_t)y * w, 0, imin(m, w));
    memset(sk + (size_t)y * w + imax(0, w - m), 0, imin(m, w));
  }
}

// ------------------------------------------------------------- print

enum { PRINT_CELL = 16 };

typedef struct {
  trace* t;
  float* py_full;
  float* yc;
} dark_job;

static void darkness(void* c, int lo, int hi) {
  dark_job* j = (dark_job*)c;
  const int W = j->t->W;
  for (size_t i = (size_t)lo * W; i < (size_t)hi * W; i++) {
    const float y = j->yc[i], p = fmaxf(fmaxf(j->py_full[i], y), 1);
    const float v = 1 - y / p;
    j->t->dark[i] = v < 0 ? 0 : v;
  }
}

static int* label_map(trace* t, const uint8_t* m, int w, int h, runs* r) {
  int* lab = (int*)get(&t->a, (size_t)w * h * sizeof(int));
  if (!lab || !find_runs(r, m, w, h, 1, 1)) return t->a.bad = 1, NULL;
  for (int i = 0; i < r->n; i++)
    for (int p = r->a[i]; p < r->b[i]; p++) lab[p] = r->id[i];
  return lab;
}

static int* print_regions(trace* t, const uint8_t* printed, double pen, runs* r) {
  memset(r, 0, sizeof *r);
  uint8_t* d = dilate(t, printed, t->W, t->H, imax(3, rnd(6 * pen)) | 1, imax(3, rnd(4 * pen)) | 1);
  if (!d) return NULL;
  int* lab = label_map(t, d, t->W, t->H, r);
  drop(&t->a, d);
  return lab;
}

// The classifier over the net's ink, then the printed pixels out of [ink].
static uint8_t* split_printed(trace* t, void* net) {
  const int W = t->W, H = t->H, n = W * H;
  const int pw = (W + 63) / 64 * 16, ph = (H + 63) / 64 * 16, gw = pw / 4, gh = ph / 4;
  float *x = (float*)get(&t->a, (size_t)pw * ph * 4), *lg = (float*)get(&t->a, (size_t)gw * gh * 4);
  enum { T = 384, OV = 64, M = OV / 8 };
  if (t->a.bad) return NULL;
  for (int y = 0; y < H; y++) {
    float* row = x + (size_t)(y / 4) * pw;
    const uint8_t* s = t->cls + (size_t)y * W;
    for (int i = 0; i < W; i++)
      if ((s[i] & 3) == 1) row[i / 4] += 1 / 16.0f;
  }
  const int tw = imin(T, pw), th = imin(T, ph);
  float* in = (float*)get(&t->a, (size_t)tw * th * 4);
  if (!in) return NULL;
  for (int y0 = 0, ly = 0; !ly; y0 += T - 2 * OV) {
    if (y0 + th >= ph) y0 = ph - th, ly = 1;
    for (int x0 = 0, lx = 0; !lx; x0 += T - 2 * OV) {
      if (x0 + tw >= pw) x0 = pw - tw, lx = 1;
      for (int y = 0; y < th; y++) memcpy(in + (size_t)y * tw, x + (size_t)(y0 + y) * pw + x0, (size_t)tw * 4);
      const int64_t d[4] = {1, 1, th, tw};
      const float* o;
      int nd;
      int64_t od[6];
      if (abnn_run(net, in, 4, d, &o, &nd, od) || nd != 4 || od[2] * od[3] != (int64_t)(th / 4) * (tw / 4)) return NULL;
      const int cw = tw / 4, ch = th / 4, cx = x0 / 4, cy = y0 / 4;
      const int ax = cx ? M : 0, ay = cy ? M : 0, bx = cx + cw >= gw ? cw : cw - M, by = cy + ch >= gh ? ch : ch - M;
      for (int y = ay; y < by; y++)
        memcpy(lg + (size_t)(cy + y) * gw + cx + ax, o + (size_t)y * cw + ax, (size_t)(bx - ax) * 4);
    }
  }
  drop(&t->a, in);
  drop(&t->a, x);
  // The page's lean to print.
  double total = 0, print = 0;
  for (int y = 0; y < H; y++)
    for (int i = 0; i < W; i++)
      if (t->ink[(size_t)y * W + i]) {
        const float l = lg[(y / PRINT_CELL) * gw + i / PRINT_CELL];
        total++;
        print += l > 2.2f ? 1 : l < -2.2f ? 0 : 0.5;
      }
  double shift = 0;
  if (total > 0) {
    const double p = dclamp(print / total, 0.5, 0.99);
    shift = log(p / (1 - p));
  }
  int any = 0;
  for (int i = 0; i < gw * gh; i++) {
    lg[i] = (float)(1 / (1 + exp(-lg[i] - shift)));
    any |= lg[i] >= t->print_min;
  }
  uint8_t* printed = NULL;
  if (!any) goto none;
  runs r;
  int* lab = label_map(t, t->ink, W, H, &r);
  float* p = (float*)get(&t->a, (size_t)n * 4);
  printed = (uint8_t*)get(&t->a, n);
  double* sum = (double*)get(&t->a, (size_t)(r.comps + 1) * 8);
  int *hi = (int*)get(&t->a, (size_t)(r.comps + 1) * 4), *lo = (int*)get(&t->a, (size_t)(r.comps + 1) * 4);
  if (t->a.bad) {
    free_runs(&r);
    return NULL;
  }
  for (int i = 0; i < n; i++) {
    const int l = lab[i];
    if (!l) continue;
    const double fx = (i % W + 0.5) / PRINT_CELL - 0.5, fy = (i / W + 0.5) / PRINT_CELL - 0.5;
    const int x0 = iclamp((int)floor(fx), 0, gw - 1), y0 = iclamp((int)floor(fy), 0, gh - 1);
    const int x1 = imin(gw - 1, x0 + 1), y1 = imin(gh - 1, y0 + 1);
    const double tx = dclamp(fx - x0, 0, 1), ty = dclamp(fy - y0, 0, 1);
    const double a = lg[y0 * gw + x0] * (1 - tx) + lg[y0 * gw + x1] * tx, b = lg[y1 * gw + x0] * (1 - tx) + lg[y1 * gw + x1] * tx;
    const double v = a * (1 - ty) + b * ty;
    p[i] = (float)v;
    sum[l] += v;
    hi[l] += v >= 0.8;
    lo[l] += v <= 0.2;
  }
  const double big = 60 * t->pen_px * t->pen_px, min = t->print_min;
  int k = 0;
  for (int i = 0; i < n; i++) {
    const int l = lab[i];
    if (!l) continue;
    const int area = r.area[l];
    const int split = area > big && hi[l] > area / 3.0 && lo[l] > area / 3.0;
    if (split ? p[i] >= min : sum[l] >= min * area) printed[i] = 1, k++;
  }
  free_runs(&r);
  drop(&t->a, p);
  drop(&t->a, lab);
  if (k) {
    int* rl = print_regions(t, printed, t->pen_px, &r);
    int* cnt = (int*)get(&t->a, (size_t)(r.comps + 1) * 4);
    k = 0;
    if (!t->a.bad) {
      for (int i = 0; i < n; i++)
        if (printed[i]) cnt[rl[i]]++;
      for (int i = 0; i < n; i++) {
        if (!printed[i]) continue;
        if (cnt[rl[i]] < 12 * t->pen_px * t->pen_px) printed[i] = 0;
        else t->ink[i] = 0, k++;
      }
    }
    free_runs(&r);
    drop(&t->a, rl);
  }
  if (!k) printed = NULL;
none:
  drop(&t->a, lg);
  return printed;
}

static void printed_pictures(trace* t, const uint8_t* printed) {
  const int W = t->W, H = t->H, n = W * H, sw = t->sw, sh = t->sh, MAXS = 2400;
  // Every pixel's darkness against the paper.
  dark_job dj = {t, resize(t, t->py, sw, sh, W, H, 0), resize(t, t->yw, t->work.w, t->work.h, W, H, 1)};
  t->dark = (float*)get(&t->a, (size_t)n * 4);
  if (t->a.bad) return;
  abnn_parallel(t->net, darkness, &dj, H, 64);
  drop(&t->a, dj.py_full);
  drop(&t->a, dj.yc);
  const float* d = t->dark;
  float* lv = (float*)get(&t->a, (size_t)(n / 3 + 1) * 4);
  if (!lv) return;
  int m = 0;
  for (int i = 0; i < n; i += 3)
    if (printed[i]) lv[m++] = d[i];
  if (!m) return;
  const double lvl = fmax(0.15, nth(lv, m, rnd(0.9 * (m - 1)))), lo = 0.15 * lvl, hi = 0.6 * lvl;
  drop(&t->a, lv);
  const int grow = imax(1, rnd(t->pen_px / 2)) * 2 + 1;
  uint8_t *near = dilate(t, printed, W, H, grow, grow), *hand = dilate(t, t->ink_printed, W, H, 3, 3);
  runs r;
  int* rl = print_regions(t, printed, t->pen_px, &r);
  int* box = (int*)get(&t->a, (size_t)(r.comps + 1) * 5 * 4);
  t->pics = (double*)get(&t->a, (size_t)(r.comps + 1) * 6 * 8);
  t->pics_rgba = (uint8_t**)get(&t->a, (size_t)(r.comps + 1) * sizeof(void*));
  if (t->a.bad) goto end;
  for (int c = 0; c < r.comps; c++) box[5 * c] = W, box[5 * c + 1] = H, box[5 * c + 2] = box[5 * c + 3] = -1;
  for (int i = 0; i < r.n; i++) {
    int* b = box + 5 * r.id[i];
    const int y = r.a[i] / W;
    b[0] = imin(b[0], r.a[i] - y * W);
    b[1] = imin(b[1], y);
    b[2] = imax(b[2], r.b[i] - 1 - y * W);
    b[3] = imax(b[3], y);
  }
  for (int i = 0; i < n; i++)
    if (printed[i]) box[5 * rl[i] + 4] = 1;
  const double ox = (double)t->work.w / W, oy = (double)t->work.h / H;
  for (int k = 1; k < r.comps; k++) {
    const int* b = box + 5 * k;
    if (!b[4]) continue;
    const int x0 = b[0], y0 = b[1], cw = b[2] - x0 + 1, ch = b[3] - y0 + 1;
    const int f = imax(1, (imax(cw, ch) + MAXS - 1) / MAXS), pw = (cw + f - 1) / f, ph = (ch + f - 1) / f;
    uint8_t* out = (uint8_t*)get(&t->a, (size_t)4 * pw * ph);
    if (!out) goto end;
    for (int py = 0; py < ph; py++)
      for (int px = 0; px < pw; px++) {
        double sa = 0, s[3] = {0};
        int c = 0;
        for (int y = y0 + py * f; y < imin(y0 + ch, y0 + py * f + f); y++)
          for (int x = x0 + px * f; x < imin(x0 + cw, x0 + px * f + f); x++) {
            c++;
            const int i = y * W + x;
            if (rl[i] != k || !near[i] || hand[i]) continue;
            const double a = dclamp((d[i] - lo) / (hi - lo), 0, 1);
            if (a == 0) continue;
            const int wi = imin(t->work.h - 1, (int)(y * oy)) * t->work.w + imin(t->work.w - 1, (int)(x * ox));
            const int j = imin(sh - 1, (int)((int64_t)y * sh / H)) * sw + imin(sw - 1, (int)((int64_t)x * sw / W));
            sa += a;
            for (int q = 0; q < 3; q++) {
              const double u = fmin(1, t->work.c[q][wi] / fmax(t->pr[q][j], 1));
              s[q] += a * u * u;
            }
          }
        if (sa == 0) continue;
        uint8_t* o = out + 4 * ((size_t)py * pw + px);
        for (int q = 0; q < 3; q++) o[q] = (uint8_t)rnd(255 * s[q] / sa);
        o[3] = (uint8_t)rnd(255 * sa / c);
      }
    const double v[6] = {x0 * ox, y0 * oy, cw * ox, ch * oy, pw, ph};
    memcpy(t->pics + 6 * t->n_pics, v, sizeof v);
    t->pics_rgba[t->n_pics++] = out;
  }
end:
  free_runs(&r);
  drop(&t->a, rl);
  drop(&t->a, near);
  drop(&t->a, hand);
}

// ------------------------------------------------------------- lines

static double dark_at(const trace* t, double x, double y) {
  const int w = t->work.w, h = t->work.h;
  const double fx = dclamp(x * w / t->W - 0.5, 0, w - 1.0), fy = dclamp(y * h / t->H - 0.5, 0, h - 1.0);
  const int x0 = (int)fx, y0 = (int)fy, x1 = imin(x0 + 1, w - 1), y1 = imin(y0 + 1, h - 1);
  const double tx = fx - x0, ty = fy - y0;
  const float *a = t->yw + (size_t)y0 * w, *b = t->yw + (size_t)y1 * w;
  const double v = (a[x0] * (1 - tx) + a[x1] * tx) * (1 - ty) + (b[x0] * (1 - tx) + b[x1] * tx) * ty;
  const int j = iclamp((int)floor(y * t->sh / t->H), 0, t->sh - 1) * t->sw + iclamp((int)floor(x * t->sw / t->W), 0, t->sw - 1);
  const double d = 1 - v / fmax(t->py[j], 1);
  return d > 0 ? d : 0;
}

static void smooth(const pt* p, pt* o, int n, double sigma, int closed) {
  if (n < 5 || sigma <= 0) {
    memcpy(o, p, (size_t)n * sizeof(pt));
    return;
  }
  const int r = (int)(3 * sigma);
  double k[257], ks = 0;
  const int rr = imin(r, 128);
  for (int i = -rr; i <= rr; i++) ks += k[i + rr] = exp(-0.5 * (i / sigma) * (i / sigma));
  for (int i = 0; i < n; i++) {
    double x = 0, y = 0;
    for (int j = -rr; j <= rr; j++) {
      const pt* q = &p[closed ? ((i + j) % (n - 1) + n - 1) % (n - 1) : iclamp(i + j, 0, n - 1)];
      x += k[j + rr] * q->x;
      y += k[j + rr] * q->y;
    }
    o[i].x = x / ks;
    o[i].y = y / ks;
  }
  if (closed) o[n - 1] = o[0];
  else o[0] = p[0], o[n - 1] = p[n - 1];
}

// Least squares near the middles [c] (weights [w]) with a penalty on the
// second difference, one factoring for x and y. [b]: 7 (n + 2 pad) doubles.
static void stiffen(const pt* c, const double* w, pt* out, int nv, double len, int closed, int pad, double* b) {
  const int n = nv + 2 * pad, m = nv - 1;
  const double lam = pow(len / (2 * M_PI), 4) * 4;
  double *d = b, *e = b + n, *f = b + 2 * n, *zx = b + 3 * n, *zy = b + 4 * n, *X = b + 5 * n, *Y = b + 6 * n;
  for (int i = 0; i < n; i++) {
    const int at = closed ? ((i - pad) % m + m) % m : i, in = imin(i, n - 1 - i);
    const double c0 = in == 0 ? 1 : in == 1 ? 5 : 6, c1 = i == 0 || i == n - 2 ? -2 : -4;
    double a = w[at] + lam * c0, q = i < n - 1 ? lam * c1 : 0, rx = w[at] * c[at].x, ry = w[at] * c[at].y;
    const double g = i < n - 2 ? lam : 0;
    if (i > 0) {
      a -= d[i - 1] * e[i - 1] * e[i - 1];
      q -= d[i - 1] * e[i - 1] * f[i - 1];
      rx -= e[i - 1] * zx[i - 1];
      ry -= e[i - 1] * zy[i - 1];
    }
    if (i > 1) {
      a -= d[i - 2] * f[i - 2] * f[i - 2];
      rx -= f[i - 2] * zx[i - 2];
      ry -= f[i - 2] * zy[i - 2];
    }
    d[i] = a;
    e[i] = q / a;
    f[i] = g / a;
    zx[i] = rx;
    zy[i] = ry;
  }
  for (int i = n - 1; i >= 0; i--) {
    X[i] = zx[i] / d[i] - (i < n - 1 ? e[i] * X[i + 1] : 0) - (i < n - 2 ? f[i] * X[i + 2] : 0);
    Y[i] = zy[i] / d[i] - (i < n - 1 ? e[i] * Y[i + 1] : 0) - (i < n - 2 ? f[i] * Y[i + 2] : 0);
  }
  for (int i = 0; i < nv; i++) {
    const int k = closed && i == m ? pad : i + pad;
    out[i].x = X[k];
    out[i].y = Y[k];
  }
}

// The path onto the middle of the ink, smoothed (photo_smooth.dart).
static int pen_line(const trace* t, const pt* p, pt* line, int n, double pen, int closed, double stiff) {
  smooth(p, line, n, fmax(0.7, 0.3 * pen), closed);
  if (n < 5) return 1;
  const double step = fmax(0.35, pen / 10);
  const int reach = (int)ceil(1.3 * pen / step), cut = rnd(0.8 * pen / step);
  const int pad = closed ? imin(n - 1, (int)ceil(4 * stiff * pen)) : 0;
  double prof[64];
  if (2 * reach + 1 > 64) return 0;
  pt* c = (pt*)malloc((size_t)n * sizeof(pt));
  double *w = (double*)malloc((size_t)n * 8), *b = (double*)malloc((size_t)(n + 2 * pad) * 7 * 8);
  const int ok = c && w && b;
  for (int round = 0; ok && round < 2; round++) {
    for (int i = 0; i < n; i++) {
      c[i] = line[i];
      w[i] = 0.3;
      const pt a = line[closed ? (i - 2 + n - 1) % (n - 1) : imax(0, i - 2)];
      const pt q = line[closed ? (i + 2) % (n - 1) : imin(n - 1, i + 2)];
      const double dx = q.x - a.x, dy = q.y - a.y, l = sqrt(dx * dx + dy * dy);
      if (l < 1e-6) continue;
      const double nx = -dy / l * step, ny = dx / l * step;
      double top = 0;
      int at = reach;
      for (int k = -reach; k <= reach; k++) {
        const double v = prof[k + reach] = dark_at(t, line[i].x + k * nx, line[i].y + k * ny);
        if (abs(k) <= cut && v > top) top = v, at = k + reach;
      }
      if (top < 0.08) continue;
      const double fl = 0.4 * top;
      int lo = at, hi = at;
      while (lo > 0 && prof[lo - 1] > fl) lo--;
      while (hi < 2 * reach && prof[hi + 1] > fl) hi++;
      if (lo == 0 || hi == 2 * reach || (hi - lo) * step > 1.6 * pen) continue;
      double s = 0, m = 0;
      for (int k = lo; k <= hi; k++) s += prof[k] - fl, m += (prof[k] - fl) * (k - reach);
      if (s <= 0) continue;
      c[i].x += m / s * nx;
      c[i].y += m / s * ny;
      w[i] = 1;
    }
    stiffen(c, w, line, n, stiff * pen, closed, pad, b);
  }
  free(c);
  free(w);
  free(b);
  return ok;
}

// Width along [p] over the line's own median (photo_pressure.dart).
static int pressure(const trace* t, const pt* p, int n, double pen, double* out) {
  const double step = fmax(0.5, pen / 6);
  const int reach = (int)ceil(1.5 * pen / step), r = imax(2, rnd(1.5 * pen));
  double *raw = (double*)calloc((size_t)3 * n + 2 * r + 1, 8), *med = raw + n, *v = raw + 2 * n;
  if (!raw) return 0;
  for (int i = 0; i < n; i++) {
    const pt a = p[imax(0, i - 3)], b = p[imin(n - 1, i + 3)];
    const double dx = b.x - a.x, dy = b.y - a.y, l = sqrt(dx * dx + dy * dy);
    if (l < 1e-6) continue;
    const double nx = -dy / l * step, ny = dx / l * step, mid = dark_at(t, p[i].x, p[i].y);
    double sum = mid;
    for (int side = -1; side <= 1; side += 2) {
      double low = mid;
      for (int k = 1; k <= reach; k++) {
        const double q = dark_at(t, p[i].x + side * k * nx, p[i].y + side * k * ny);
        if (k * step > pen / 2 && q > low + 0.03) break;
        if (q < low) low = q;
        sum += q;
      }
    }
    raw[i] = sum * step;
  }
  // Running median over a sorted window.
  int m = 0;
#define PUT(x)                                           \
  if ((x) > 0) {                                         \
    int k = m++;                                         \
    for (; k > 0 && v[k - 1] > (x); k--) v[k] = v[k - 1]; \
    v[k] = (x);                                          \
  }
  for (int i = 0; i < imin(r, n); i++) PUT(raw[i])
  for (int i = 0; i < n; i++) {
    if (i + r < n) PUT(raw[i + r])
    if (i - r - 1 >= 0 && raw[i - r - 1] > 0) {
      int k = 0;
      while (k < m - 1 && v[k] != raw[i - r - 1]) k++;
      memmove(v + k, v + k + 1, (size_t)(m - 1 - k) * 8);
      m--;
    }
    med[i] = m ? v[m / 2] : 0;
  }
#undef PUT
  m = 0;
  for (int i = 0; i < n; i++)
    if (med[i] > 0) v[m++] = med[i];
  if (!m) {
    for (int i = 0; i < n; i++) out[i] = 1;
  } else {
    qsort(v, m, 8, cmp_d);
    const double mid = v[m / 2];
    double s = 0;
    int lo = 0, hi = -1;
    for (int i = 0; i < n; i++) {
      while (hi < imin(n - 1, i + r)) hi++, s += med[hi] > 0 ? med[hi] : mid;
      while (lo < i - r) s -= med[lo] > 0 ? med[lo] : mid, lo++;
      out[i] = dclamp(s / (hi - lo + 1) / mid, 0.5, 1.6);
    }
  }
  free(raw);
  return 1;
}

// Douglas-Peucker to [eps] that also keeps where the width bends; marks keep.
static int thin_out(const pt* p, const double* f, int n, double pen, double eps, uint8_t* keep) {
  if (n < 1) return 0;
  memset(keep, 0, n);
  keep[0] = keep[n - 1] = 1;
  if (n < 3) return 1;
  int* st = (int*)malloc((size_t)(n + 2) * 2 * sizeof(int));
  if (!st) return 0;
  int s = 0;
  st[s++] = 0;
  st[s++] = n - 1;
  while (s) {
    const int b = st[--s], a = st[--s];
    const double dx = p[b].x - p[a].x, dy = p[b].y - p[a].y, len = sqrt(dx * dx + dy * dy);
    int far = -1;
    double best = eps;
    for (int i = a + 1; i < b; i++) {
      const double ex = p[i].x - p[a].x, ey = p[i].y - p[a].y;
      double d = len == 0 ? sqrt(ex * ex + ey * ey) : fabs(ex * dy - ey * dx) / len;
      if (f) d = fmax(d, fabs(f[i] - f[a] - (f[b] - f[a]) * (i - a) / (b - a)) * pen);
      if (d > best) far = i, best = d;
    }
    if (far < 0) continue;
    keep[far] = 1;
    st[s++] = a;
    st[s++] = far;
    st[s++] = far;
    st[s++] = b;
  }
  free(st);
  return 1;
}

typedef struct {
  trace* t;
  double stiff, thin;
  pt* pts;         // all paths' points, laid out as px
  double *width, *len;
  uint32_t* argb;
  int *kid_at, *kids;  // per path its children in [kids]: child, index, from end
  uint8_t* joined;
  double** res;  // per path: n, then x y f per kept point (NULL: joined)
  int bad;
} emit_job;

static uint32_t argb_of(const double* c) {
  uint32_t v = 0xFF;
  for (int k = 0; k < 3; k++) v = v << 8 | (uint32_t)iclamp(rnd(255 * c[k]), 0, 255);
  return v;
}

static void emit_lines(void* c, int lo, int hi) {
  emit_job* j = (emit_job*)c;
  trace* t = j->t;
  const int W = t->W, H = t->H, sw = t->sw, sh = t->sh, w = t->work.w, h = t->work.h;
  for (int i = lo; i < hi; i++) {
    const path* q = &t->paths[i];
    const int n = q->n, *px = t->px + q->first;
    const int closed = n > 8 && px[0] == px[n - 1];
    float* v = (float*)malloc((size_t)n * 5 * 4);
    pt* raw = (pt*)malloc((size_t)n * sizeof(pt));
    if (!v || !raw) {
      j->bad = 1;
      free(v);
      free(raw);
      return;
    }
    float *dk = v + n, *ch = v + 2 * n;
    for (int k = 0; k < n; k++) {
      const int x = px[k] % W, y = px[k] / W;
      raw[k].x = x + 0.5;
      raw[k].y = y + 0.5;
      v[k] = t->dist[px[k]];
    }
    const double wide = line_width(nth(v, n, n / 2));
    j->width[i] = wide * w / W;
#define WORK(k) ((size_t)imin(h - 1, (int)((double)(px[k] / W) * h / H)) * w + imin(w - 1, (int)((double)(px[k] % W) * w / W)))
#define CELL(k) (imin(sh - 1, (int)((int64_t)(px[k] / W) * sh / H)) * sw + imin(sw - 1, (int)((int64_t)(px[k] % W) * sw / W)))
    for (int k = 0; k < n; k++) dk[k] = v[k] = fmaxf(0, 1 - t->yw[WORK(k)] / fmaxf(t->py[CELL(k)], 1));
    const float cut = nth(v, n, n / 2);
    double col[3];
    for (int b = 0; b < 3; b++) {
      int m = 0;
      for (int k = 0; k < n; k++)
        if (dk[k] >= cut) ch[m++] = fminf(1, t->work.c[b][WORK(k)] / fmaxf(t->pr[b][CELL(k)], 1));
      col[b] = m ? nth(ch, m, m / 2) : 0;
    }
#undef WORK
#undef CELL
    j->argb[i] = argb_of(col);
    pt* o = j->pts + q->first;
    if (!pen_line(t, raw, o, n, fmax(2, wide), closed, j->stiff)) j->bad = 1;
    double l = 0;
    for (int k = 1; k < n; k++) l += hypot(o[k].x - o[k - 1].x, o[k].y - o[k - 1].y);
    j->len[i] = l;
    free(v);
    free(raw);
  }
}

static int expand_n(const emit_job* j, int i) {
  int n = j->t->paths[i].n;
  for (int k = j->kid_at[i]; k < j->kid_at[i + 1]; k++) n += 2 * expand_n(j, j->kids[3 * k]) + 1;
  return n;
}

// Path [i] with its short neighbours drawn in, there and back.
static int expand(const emit_job* j, int i, pt* o) {
  const path* q = &j->t->paths[i];
  const pt* p = j->pts + q->first;
  int n = 0, c = j->kid_at[i];
  for (int k = 0; k < q->n; k++) {
    o[n++] = p[k];
    for (; c < j->kid_at[i + 1] && j->kids[3 * c + 1] == k; c++) {
      pt* s = o + n;
      const int m = expand(j, j->kids[3 * c], s);
      if (j->kids[3 * c + 2])
        for (int a = 0, b = m - 1; a < b; a++, b--) {
          const pt x = s[a];
          s[a] = s[b];
          s[b] = x;
        }
      n += m;
      if (hypot(s[0].x - s[m - 1].x, s[0].y - s[m - 1].y) >= 3)
        for (int a = m - 2; a >= 0; a--) o[n++] = s[a];
      o[n++] = p[k];
    }
  }
  return n;
}

static void finish_lines(void* c, int lo, int hi) {
  emit_job* j = (emit_job*)c;
  trace* t = j->t;
  const double ox = (double)t->work.w / t->W, oy = (double)t->work.h / t->H;
  for (int i = lo; i < hi; i++) {
    if (j->joined[i]) continue;
    const int cap = expand_n(j, i);
    pt* p = (pt*)malloc((size_t)cap * sizeof(pt));
    double* f = (double*)malloc((size_t)cap * 8);
    uint8_t* keep = (uint8_t*)malloc(cap);
    if (p && f && keep) {
      const int n = expand(j, i, p);
      const double wide = fmax(2, j->width[i] / ox);
      if (pressure(t, p, n, wide, f) && thin_out(p, f, n, wide, j->thin, keep)) {
        int m = 0;
        for (int k = 0; k < n; k++) m += keep[k];
        double* r = j->res[i] = (double*)malloc((size_t)(1 + 3 * m) * 8);
        if (r) {
          *r++ = m;
          for (int k = 0; k < n; k++)
            if (keep[k]) *r++ = p[k].x * ox, *r++ = p[k].y * oy, *r++ = f[k];
        }
      }
    }
    if (!j->res[i]) j->bad = 1;
    free(p);
    free(f);
    free(keep);
  }
}

static int near_colour(uint32_t a, uint32_t b) {
  for (int s = 0; s <= 16; s += 8)
    if (abs((int)(a >> s & 255) - (int)(b >> s & 255)) > 40) return 0;
  return 1;
}

// Short paths onto the longer one of the same colour they touch.
static int splice(emit_job* j, double max_len, double reach) {
  trace* t = j->t;
  const int n = t->n_paths, W = t->W, H = t->H, r = (int)ceil(reach);
  int* own = (int*)calloc((size_t)W * H, sizeof(int));  // position in px + 1
  int total = n ? t->paths[n - 1].first + t->paths[n - 1].n : 0;
  int *who = (int*)malloc((size_t)(total + 1) * 4), *par = (int*)malloc((size_t)(n + 1) * 3 * 4);
  if (!own || !who || !par) {
    free(own);
    free(who);
    free(par);
    return 0;
  }
  for (int i = 0; i < n; i++)
    for (int k = t->paths[i].first; k < t->paths[i].first + t->paths[i].n; k++) {
      int* o = &own[t->px[k]];
      who[k] = i;
      if (!*o || j->len[who[*o - 1]] < j->len[i]) *o = k + 1;
    }
  for (int i = 0; i < n; i++) {
    const path* q = &t->paths[i];
    int bp = -1, bk = 0, be = 0;
    par[3 * i] = -1;
    if (j->len[i] > max_len || q->n < 2) continue;
    double bl = j->len[i];
    for (int end = 0; end < 2; end++) {
      const int e = t->px[q->first + (end ? q->n - 1 : 0)], ex = e % W, ey = e / W;
      for (int dy = -r; dy <= r; dy++)
        for (int dx = -r; dx <= r; dx++) {
          if (dx * dx + dy * dy > reach * reach) continue;
          const int x = ex + dx, y = ey + dy;
          if (x < 0 || y < 0 || x >= W || y >= H || !own[y * W + x]) continue;
          const int k = own[y * W + x] - 1, o = who[k];
          if (o == i || !near_colour(j->argb[i], j->argb[o])) continue;
          const double l = j->len[o];
          if (l > bl || (l == bl && o < i && bp < 0)) bp = o, bk = k - t->paths[o].first, be = end, bl = l;
        }
    }
    if (bp < 0) continue;
    par[3 * i] = bp;
    par[3 * i + 1] = bk;
    par[3 * i + 2] = be;
    j->joined[i] = 1;
    j->kid_at[bp + 1]++;
  }
  for (int i = 0; i < n; i++) j->kid_at[i + 1] += j->kid_at[i];
  int* fill = own;  // reused: n <= W H
  memset(fill, 0, (size_t)(n + 1) * 4);
  for (int i = 0; i < n; i++) {
    const int p = par[3 * i];
    if (p < 0) continue;
    int* a = j->kids + 3 * (size_t)j->kid_at[p];
    int k = fill[p]++;
    for (; k > 0 && a[3 * (k - 1) + 1] > par[3 * i + 1]; k--) memcpy(a + 3 * k, a + 3 * (k - 1), 12);
    a[3 * k] = i;
    a[3 * k + 1] = par[3 * i + 1];
    a[3 * k + 2] = par[3 * i + 2];
  }
  free(own);
  free(who);
  free(par);
  return 1;
}

// ------------------------------------------------------------- entry points

// Steps 1 to the skeleton. [rgba]: the photo, w x h, worked at src_w x src_h;
// [board]: its paper version when it is a blackboard (else NULL). [inv]: 3x3
// straightening, output W0 x H0 -> source (NULL: none). [to_src]: working
// sheet -> photo; [polys]: [n_polys] convex outlines, each n then x y, on a
// grid kx, ky times the photo: ink off all of them goes. [opt]: pen_px,
// max_side, print_min. Null when the memory or a net fails.
CE_EXPORT void ce_photo_close(void* h);

static void fit(trace* t, double width, double ref) {
  const double side = imax(t->work.w, t->work.h);
  const double s = fmin(ref / side * fmax(0.5 * 1600 / ref, t->pen_px / fmax(width, 1)), t->max_side / side);
  t->W = imax(1, rnd(t->work.w * s));
  t->H = imax(1, rnd(t->work.h * s));
  t->W += t->W & 1;
  t->H += t->H & 1;
}

static int classes(trace* t, int w, int h, uint8_t* cls) {
  rgb p = resize_rgb(t, &t->raw, w, h, 1);
  if (t->a.bad) return 0;
#ifdef CE_CACHE
  uint64_t key = 1469598103934665603u + (uint64_t)w * 100003 + h;
  char name[600] = "";
  for (int c = 0; c < 3; c++)
    for (int i = 0; i < w * h; i++) {
      uint32_t v;
      memcpy(&v, &p.c[c][i], 4);
      key = (key ^ v) * 1099511628211u;
    }
  if (getenv("PI_CACHE")) snprintf(name, sizeof name, "%s/%016llx", getenv("PI_CACHE"), (unsigned long long)key);
  FILE* f = *name ? fopen(name, "rb") : NULL;
  if (f) {
    const size_t got = fread(cls, 1, (size_t)4 * w * h, f);
    fclose(f);
    if (got == (size_t)4 * w * h) {
      drop_rgb(t, &p);
      return 1;
    }
  }
#endif
  const int ok = abnn_inkseg(t->net, p.c[0], p.c[1], p.c[2], w, h, cls) == 0;
#ifdef CE_CACHE
  if (ok && *name && (f = fopen(name, "wb"))) {
    fwrite(cls, 1, (size_t)4 * w * h, f);
    fclose(f);
  }
#endif
  drop_rgb(t, &p);
  return ok;
}

typedef struct {
  trace* t;
  const double *m, *polys;
  int n;
  double kx, ky;
} clear_job;

static int inside(const double* p, int n, double x, double y) {
  int pos = 0, neg = 0;
  for (int i = 0, j = n - 1; i < n; j = i++) {
    const double c = (p[2 * i] - p[2 * j]) * (y - p[2 * j + 1]) - (p[2 * i + 1] - p[2 * j + 1]) * (x - p[2 * j]);
    pos |= c > 1e-6;
    neg |= c < -1e-6;
    if (pos && neg) return 0;
  }
  return 1;
}

static void clear_outside(void* c, int lo, int hi) {
  clear_job* j = (clear_job*)c;
  const int W = j->t->W;
  const double* m = j->m;
  for (int y = lo; y < hi; y++)
    for (int x = 0; x < W; x++) {
      uint8_t* q = j->t->cls + (size_t)y * W + x;
      if (!*q) continue;
      const double z = m[6] * x + m[7] * y + m[8];
      const double px = (m[0] * x + m[1] * y + m[2]) / z * j->kx, py = (m[3] * x + m[4] * y + m[5]) / z * j->ky;
      const double* p = j->polys;
      int in = 0;
      for (int k = 0; k < j->n && !in; k++) {
        in = inside(p + 1, (int)p[0], px, py);
        p += 1 + 2 * (int)p[0];
      }
      if (!in) *q = 0;
    }
}

CE_EXPORT void* ce_photo_open(void* net, void* print, const uint8_t* rgba, const uint8_t* board, int w, int h, int src_w,
                              int src_h, const double* inv, int W0, int H0, const double* to_src, const double* polys,
                              int n_polys, double kx, double ky, const double* opt) {
  if (!net || !rgba || w < 1 || h < 1 || src_w < 1 || src_h < 1) return NULL;
  trace* t = (trace*)calloc(1, sizeof(trace));
  if (!t) return NULL;
  tables();
  lap(NULL);
  t->net = net;
  t->pen_px = opt[0];
  t->max_side = (int)opt[1];
  t->print_min = opt[2];
  t->board = board != NULL;
  t->rectified = inv != NULL;
  t->raw = load_planes(t, rgba, w, h, src_w, src_h, inv, W0, H0);
  t->work = board ? load_planes(t, board, w, h, src_w, src_h, inv, W0, H0) : t->raw;
  lap("load");
  if (t->a.bad) goto fail;
  const int ww = t->work.w, wh = t->work.h, side = imax(ww, wh);
  t->yw = (float*)get(&t->a, (size_t)ww * wh * 4);
  if (!t->yw) goto fail;
  for (size_t i = 0; i < (size_t)ww * wh; i++)
    t->yw[i] = 0.299f * t->work.c[0][i] + 0.587f * t->work.c[1][i] + 0.114f * t->work.c[2][i];

  lap("luma");
  // The pen's width at a reference scale, on all that is dark.
  double width0 = 3;
  {
    const int bw = imax(1, rnd(ww * 1600.0 / side)), bh = imax(1, rnd(wh * 1600.0 / side));
    float *yb = resize(t, t->yw, ww, wh, bw, bh, 0), *pb = (float*)get(&t->a, (size_t)bw * bh * 4);
    uint8_t* m = (uint8_t*)get(&t->a, (size_t)bw * bh);
    float* v = (float*)get(&t->a, (size_t)bw * bh * 4);
    if (t->a.bad || !closing(t->net, yb, pb, bw, bh, imax(15, imax(bw, bh) / 60) | 1)) goto fail;
    int n = 0;
    for (int i = 0; i < bw * bh; i++) {
      const float d = 1 - yb[i] / fmaxf(fmaxf(pb[i], yb[i]), 1);
      pb[i] = d < 0 ? 0 : d;
      if (pb[i] > 0.12f) v[n++] = pb[i];
    }
    double lvl = 0.5;
    if (n >= 50) {
      lvl = nth(v, n, rnd(0.9 * (n - 1)));
    }
    for (int i = 0; i < bw * bh; i++) m[i] = pb[i] >= 0.55 * lvl;
    float* d = chamfer(t, m, bw, bh);
    if (!d) goto fail;
    const double half = half_width(t, d, bw, bh, 51);
    if (half > 0) width0 = 2 * half - 1;
    drop(&t->a, d);
    drop(&t->a, v);
    drop(&t->a, m);
    drop(&t->a, pb);
    drop(&t->a, yb);
  }
  fit(t, width0, 1600);
  lap("scale");
  // The net's first look: the pen among the ink alone.
  if (!t->board) {
    const double ps = 1200 * fmin(1, 1.5 * t->pen_px / (width0 * 2 * 1200 / 1600));
    const int pw = imax(1, rnd(ww * ps / side)), ph = imax(1, rnd(wh * ps / side)), W = 2 * pw, H = 2 * ph;
    uint8_t* c = (uint8_t*)get(&t->a, (size_t)W * H);
    if (!c) goto fail;
    if (classes(t, pw, ph, c)) {
      int64_t area = 0, edge = 0;
      for (int i = 0; i < W * H; i++) c[i] = (c[i] & 3) == 1;
      for (int y = 1; y < H - 1; y++)
        for (int x = 1; x < W - 1; x++) {
          const uint8_t* q = c + (size_t)y * W + x;
          if (!*q) continue;
          area++;
          edge += 4 - q[-1] - q[1] - q[-W] - q[W];
        }
      const double pen = area < 200 ? 0 : 2 * area / (edge * M_PI / 4);
      if (pen > 0) fit(t, sqrt(fmax(1, pen * pen - 9)) / 1.3, 2 * ps);
    }
    drop(&t->a, c);
  }
  lap("probe");
  const int W = t->W, H = t->H, n = W * H;
  t->cls = (uint8_t*)get(&t->a, n);
  if (!t->cls || !classes(t, W / 2, H / 2, t->cls)) goto fail;
  lap("net");
  if (n_polys > 0) {
    const double sx = (double)ww / W, sy = (double)wh / H;
    const double m[9] = {to_src[0] * sx, to_src[1] * sy, to_src[2], to_src[3] * sx, to_src[4] * sy,
                         to_src[5],      to_src[6] * sx, to_src[7] * sy, to_src[8]};
    clear_job j = {t, m, polys, n_polys, kx, ky};
    abnn_parallel(net, clear_outside, &j, H, 32);
  }
  if (t->board) drop_rgb(t, &t->raw);

  lap("outside");
  // Paper level on a smaller copy; wider for highlighter bands.
  {
    const int k = imax(15, (int)(6 * t->pen_px)) | 1;
    t->f = imax(1, k / 8);
    t->sw = imax(1, rnd((double)W / t->f));
    t->sh = imax(1, rnd((double)H / t->f));
    const int ks = imax(3, rnd((double)k / t->f) | 1);
    t->small = resize_rgb(t, &t->work, t->sw, t->sh, 0);
    const size_t sn = (size_t)t->sw * t->sh;
    t->py = (float*)get(&t->a, sn * 4);
    for (int c = 0; c < 3; c++) {
      t->pr[c] = (float*)get(&t->a, sn * 4);
      t->qr[c] = (float*)get(&t->a, sn * 4);
      if (t->a.bad || !closing(net, t->small.c[c], t->pr[c], t->sw, t->sh, ks) ||
          !closing(net, t->small.c[c], t->qr[c], t->sw, t->sh, 3 * ks))
        goto fail;
    }
    for (size_t i = 0; i < sn; i++) t->py[i] = 0.299f * t->pr[0][i] + 0.587f * t->pr[1][i] + 0.114f * t->pr[2][i];
  }
  lap("level");
  {
    t->ink = (uint8_t*)get(&t->a, n);
    t->hl = (uint8_t*)get(&t->a, (size_t)t->sw * t->sh);
    ink_job j = {t, (uint32_t*)get(&t->a, (size_t)t->sw * t->sh * 8)};
    if (t->a.bad) goto fail;
    abnn_parallel(net, net_ink, &j, t->sh, 16);
    for (int i = 0; i < t->sw * t->sh; i++) t->hl[i] = j.cnt[2 * i] > 0 && 2 * j.cnt[2 * i + 1] >= j.cnt[2 * i];
    drop(&t->a, j.cnt);
  }
  lap("ink");
  uint8_t* printed = print && !t->board ? split_printed(t, print) : NULL;
  if (t->a.bad) goto fail;
  if (printed) {
    // The handwriting as split, before its clean-up.
    t->ink_printed = (uint8_t*)get(&t->a, n);
    if (!t->ink_printed) goto fail;
    memcpy(t->ink_printed, t->ink, n);
    printed_pictures(t, printed);
    if (t->a.bad) goto fail;
    drop(&t->a, t->dark);
    t->dark = NULL;
  }

  lap("print");
  // Clean-up, what to thin, the skeleton.
  float* d0 = chamfer(t, t->ink, W, H);
  if (!d0) goto fail;
  const double half0 = half_width(t, d0, W, H, 50);
  drop(&t->a, d0);
  const double pen = t->pen = half0 == 0 ? t->pen_px : dclamp(line_width(half0), 2, t->pen_px);
  if (pen >= 4.5) {
    uint8_t* m = (uint8_t*)get(&t->a, n);
    if (!m) goto fail;
    void* v[3] = {t->ink, m, t};
    abnn_parallel(net, majority, v, H, 64);
    drop(&t->a, t->ink);
    t->ink = m;
  }
  flip_small(t, t->ink, W, H, 0, imax(2, (int)(0.6 * pen * pen)) + 1);
  flip_small(t, t->ink, W, H, 1, imax(4, (int)(0.5 * pen * pen)));
  if (t->a.bad || !(t->dist = chamfer(t, t->ink, W, H))) goto fail;
  lap("clean");
  uint8_t* sk = centre_lines(t, half0);
  if (t->a.bad) goto fail;
  if (!sk) {
    // A model without centre lines (or none seen): the Dart code carves loops.
    if (memchr(t->ink, 1, n) || !(sk = (uint8_t*)get(&t->a, n))) goto fail;
  }
  lap("centre");
  thin(t, sk, W, H);
  unstair(t, sk, W, H);
  lap("thin");
  drop_touching(t, t->ink, sk, pen);
  clear_frame(sk, W, H, imax(2, rnd(0.5 * pen)));
  lap("edge");
  if (t->a.bad || !trace_skeleton(t, sk, W, H, imax(2, (int)(0.8 * pen)), (int)(1.7 * pen), &t->px, &t->paths, &t->n_paths)) goto fail;
  drop(&t->a, sk);
  lap("trace");
  t->half = fmax(1, half_width(t, t->dist, W, H, 50));

  // Highlighter, on the small copy.
  {
    const int hp = imax(1, rnd(2 * t->pen_px / t->f)) | 1, sw = t->sw, sh = t->sh;
    uint8_t* e = erode(t, t->hl, sw, sh, hp, hp);
    uint8_t* hm = e ? dilate(t, e, sw, sh, hp, hp) : NULL;
    if (!hm) goto fail;
    flip_small(t, hm, sw, sh, 1, (int)ceil(30 * t->pen_px * t->pen_px / (t->f * t->f)));
    if (memchr(hm, 1, (size_t)sw * sh)) {
      t->hdist = chamfer(t, hm, sw, sh);
      thin(t, hm, sw, sh);
      unstair(t, hm, sw, sh);
      clear_frame(hm, sw, sh, 2);
      if (t->a.bad || !trace_skeleton(t, hm, sw, sh, imax(2, rnd(4 * t->pen_px / t->f)), 0, &t->hpx, &t->hpaths, &t->n_hpaths))
        goto fail;
    }
  }
  lap("hl");
  if (t->a.bad) goto fail;
  return t;
fail:
  ce_photo_close(t);
  return NULL;
}

// The strokes, again for other options: [splice] in half pen widths x 2,
// [stiff] and [thin] as PhotoInkOptions. Returns the doubles written at
// *out (the handle's, until the next emit): per stroke highlighter (0/1),
// width, ARGB, n, then x y f per point (f: 0 for highlighter). -1: failed.
CE_EXPORT int ce_photo_emit(void* h, double splice_len, double stiff, double thin_eps, const double** out) {
  trace* t = (trace*)h;
  const int n = t->n_paths, total = n ? t->paths[n - 1].first + t->paths[n - 1].n : 0;
  emit_job j = {t, stiff, thin_eps, (pt*)malloc((size_t)(total + 1) * sizeof(pt)), (double*)malloc((size_t)(n + 1) * 8),
                (double*)malloc((size_t)(n + 1) * 8), (uint32_t*)malloc((size_t)(n + 1) * 4), (int*)calloc(n + 2, 4),
                (int*)malloc((size_t)(n + 1) * 12), (uint8_t*)calloc(n + 1, 1), (double**)calloc(n + 1, sizeof(void*)), 0};
  int rc = -1, size = 0;
  lap(NULL);
  double* o = NULL;
  if (!j.pts || !j.width || !j.len || !j.argb || !j.kid_at || !j.kids || !j.joined || !j.res) goto end;
  abnn_parallel(t->net, emit_lines, &j, n, 16);
  lap("lines");
  if (j.bad || !splice(&j, splice_len * 2 * t->half, t->half + 1.5)) goto end;
  lap("splice");
  abnn_parallel(t->net, finish_lines, &j, n, 16);
  lap("finish");
  if (j.bad) goto end;
  for (int i = 0; i < n; i++)
    if (j.res[i]) size += 4 + 3 * (int)j.res[i][0];
  for (int i = 0; i < t->n_hpaths; i++) size += 4 + 3 * t->hpaths[i].n;
  o = (double*)malloc((size_t)(size + 1) * 8);
  if (!o) goto end;
  rc = 0;
  for (int i = 0; i < n; i++) {
    if (!j.res[i]) continue;
    const int m = (int)j.res[i][0];
    o[rc] = 0;
    o[rc + 1] = j.width[i];
    o[rc + 2] = j.argb[i];
    o[rc + 3] = m;
    memcpy(o + rc + 4, j.res[i] + 1, (size_t)3 * m * 8);
    rc += 4 + 3 * m;
  }
  const double hx = (double)t->work.w / t->sw, hy = (double)t->work.h / t->sh;
  for (int i = 0; i < t->n_hpaths; i++) {
    const path* q = &t->hpaths[i];
    const int* px = t->hpx + q->first;
    pt *a = (pt*)malloc((size_t)q->n * 2 * sizeof(pt)), *b = a + q->n;
    float* v = (float*)malloc((size_t)q->n * 4);
    uint8_t* keep = (uint8_t*)malloc(q->n);
    if (a && v && keep) {
      for (int k = 0; k < q->n; k++) a[k].x = px[k] % t->sw + 0.5, a[k].y = px[k] / t->sw + 0.5, v[k] = t->hdist[px[k]];
      smooth(a, b, q->n, 4.5 / t->f, 0);
      thin_out(b, NULL, q->n, 0, 1.0 / t->f, keep);
      double col[3];
      o[rc] = 1;
      o[rc + 1] = 2 * nth(v, q->n, q->n / 2) * hx;
      for (int c = 0; c < 3; c++) {
        for (int k = 0; k < q->n; k++) v[k] = fminf(1, t->small.c[c][px[k]] / fmaxf(t->qr[c][px[k]], 1));
        col[c] = nth(v, q->n, q->n / 2);
      }
      o[rc + 2] = argb_of(col);
      int m = 0;
      for (int k = 0; k < q->n; k++)
        if (keep[k]) {
          double* r = o + rc + 4 + 3 * m++;
          r[0] = b[k].x * hx;
          r[1] = b[k].y * hy;
          r[2] = 0;
        }
      o[rc + 3] = m;
      rc += 4 + 3 * m;
    }
    free(a);
    free(v);
    free(keep);
  }
  free(t->out);
  t->out = o;
  *out = o;
  o = NULL;
end:
  for (int i = 0; j.res && i < n; i++) free(j.res[i]);
  free(o);
  free(j.pts);
  free(j.width);
  free(j.len);
  free(j.argb);
  free(j.kid_at);
  free(j.kids);
  free(j.joined);
  free(j.res);
  return rc;
}

// The output space (the straightened sheet or the photo): w, h, pictures.
CE_EXPORT void ce_photo_info(void* h, int* out) {
  const trace* t = (trace*)h;
  out[0] = t->work.w;
  out[1] = t->work.h;
  out[2] = t->n_pics;
}

// Printed picture [i]: x y w h pw ph; returns its RGBA (the handle's).
CE_EXPORT const uint8_t* ce_photo_picture(void* h, int i, double* out) {
  const trace* t = (trace*)h;
  if (i < 0 || i >= t->n_pics) return NULL;
  memcpy(out, t->pics + 6 * i, 48);
  return t->pics_rgba[i];
}

CE_EXPORT void ce_photo_close(void* h) {
  trace* t = (trace*)h;
  if (!t) return;
  drop_all(&t->a);
  free(t->out);
  free(t);
}

// ------------------------------------------------------------- scanner

typedef struct {
  const uint8_t* s;
  uint8_t* o;
  const double* m;
  int w, h, W;
} warp8_job;

static void warp8(void* c, int lo, int hi) {
  const warp8_job* j = (warp8_job*)c;
  const double* m = j->m;
  const int w = j->w, h = j->h;
  for (int y = lo; y < hi; y++) {
    uint8_t* o = j->o + (size_t)4 * y * j->W;
    for (int x = 0; x < j->W; x++, o += 4) {
      const double px = x + 0.5, py = y + 0.5, z = m[6] * px + m[7] * py + m[8];
      const double sx = dclamp((m[0] * px + m[1] * py + m[2]) / z - 0.5, 0, w - 1.0);
      const double sy = dclamp((m[3] * px + m[4] * py + m[5]) / z - 0.5, 0, h - 1.0);
      const int x0 = (int)sx, y0 = (int)sy, x1 = imin(x0 + 1, w - 1), y1 = imin(y0 + 1, h - 1);
      const float tx = (float)(sx - x0), ty = (float)(sy - y0);
      const uint8_t *a = j->s + (size_t)4 * y0 * w, *b = j->s + (size_t)4 * y1 * w;
      for (int k = 0; k < 3; k++) {
        const float u = a[4 * x0 + k] * (1 - tx) + a[4 * x1 + k] * tx, v = b[4 * x0 + k] * (1 - tx) + b[4 * x1 + k] * tx;
        o[k] = (uint8_t)(u * (1 - ty) + v * ty + 0.5f);
      }
      o[3] = 255;
    }
  }
}

// straightenRgba: [inv] takes an output pixel's middle to the source.
CE_EXPORT void ce_photo_warp(const uint8_t* rgba, int w, int h, const double* inv, uint8_t* out, int W, int H) {
  warp8_job j = {rgba, out, inv, w, h, W};
  abnn_parallel(NULL, warp8, &j, H, 32);
}

typedef struct {
  const rgb* s;
  float* const* lvl;
  uint8_t* o;
} look_job;

static void look(void* c, int lo, int hi) {
  const look_job* j = (look_job*)c;
  const int w = j->s->w;
  for (size_t i = (size_t)lo * w; i < (size_t)hi * w; i++) {
    for (int k = 0; k < 3; k++) {
      const float l = j->lvl[k][i], v = j->s->c[k][i] / (l > 1 ? l : 1) / 0.94f;
      const float q = 255 * (1 - 1.25f * (1 - (v < 1 ? v : 1)));
      j->o[4 * i + k] = (uint8_t)(q < 0 ? 0 : q + 0.5f);
    }
    j->o[4 * i + 3] = 255;
  }
}

// scanLook on paper: the paper evened out to white. 0 on success.
CE_EXPORT int ce_photo_look(const uint8_t* rgba, int w, int h, uint8_t* out) {
  trace t = {0};
  const int k = imax(15, imax(w, h) / 60) | 1, f = imax(1, k / 8);
  const int sw = imax(1, rnd((double)w / f)), sh = imax(1, rnd((double)h / f)), ks = imax(3, rnd((double)k / f) | 1);
  rgb s = load_planes(&t, rgba, w, h, w, h, NULL, 0, 0);
  float* lvl[3] = {0};
  if (!t.a.bad) {
    rgb small = resize_rgb(&t, &s, sw, sh, 0);
    float* q[3];
    for (int c = 0; c < 3; c++) {
      q[c] = (float*)get(&t.a, (size_t)sw * sh * 4);
      if (t.a.bad || !closing(NULL, small.c[c], q[c], sw, sh, ks)) t.a.bad = 1;
    }
    for (int c = 0; c < 3 && !t.a.bad; c++) lvl[c] = resize(&t, q[c], sw, sh, w, h, 0);
  }
  if (!t.a.bad) {
    look_job j = {&s, lvl, out};
    abnn_parallel(NULL, look, &j, h, 32);
  }
  const int bad = t.a.bad;
  drop_all(&t.a);
  return bad;
}
