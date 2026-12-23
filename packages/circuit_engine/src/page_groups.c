// A page's strokes -> blocks (text, formula, circuit, drawing, mark): stroke
// graph, the page net, and the cut (lib/features/latex/page_groups.dart).
// Features and cut mirror the training code; every stroke has 16 neighbours,
// so the work is in the edges, done stroke by stroke on several threads.

#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#define CE_EXPORT __declspec(dllexport)
#else
#define CE_EXPORT __attribute__((visibility("default")))
#endif

// abnn.c, circuit_engine.c
typedef void (*job_fn)(void* ctx, int lo, int hi);
void abnn_parallel(void* m, job_fn fn, void* ctx, int total, int chunk);
void ce_linear(const float* x, const float* w, const float* bias, float* out, int m, int k, int n);

enum { NN = 34, NE = 18, KN = 16, NC = 5, RS = 12 };

static inline float fmin2(float a, float b) { return a < b ? a : b; }
static inline float fmax2(float a, float b) { return a > b ? a : b; }
static inline float fclamp(float v, float a, float b) { return v < a ? a : v > b ? b : v; }

// ---- net ----

typedef struct {
  const float *hi, *hib, *hj, *e, *m, *mb, *u, *ub, *ua;
} round_w;

typedef struct {
  int d, e, r;  // widths of a stroke and of an edge, rounds
  float* w;
  const float *in1, *in1b, *in2, *in2b, *e1, *e1b, *qs, *qsb, *qd, *qe, *q2, *q2b, *k1, *k1b, *k2, *k2b;
  round_w* rounds;
} pages;

CE_EXPORT void ce_pages_close(void* h) {
  pages* p = (pages*)h;
  if (!p) return;
  free(p->w);
  free(p->rounds);
  free(p);
}

// [w]: every tensor one after the other, in the order taken below.
CE_EXPORT void* ce_pages_open(const float* w, int32_t n, int32_t d, int32_t e, int32_t r) {
  const int64_t D = d, E = e;
  const int64_t round = 2 * D * E + 2 * E * E + D * D + D * E + 2 * E + D;
  const int64_t want = NN * D + D + D * D + D + NE * E + E + r * round + 2 * D * E + E + E * E + 2 * E + 2 + D * D + D + NC * D + NC;
  if (d <= 0 || e <= 0 || r <= 0 || n != want) return NULL;
  pages* p = (pages*)calloc(1, sizeof(pages));
  if (!p) return NULL;
  p->d = d;
  p->e = e;
  p->r = r;
  p->w = (float*)malloc(sizeof(float) * (size_t)n);
  p->rounds = (round_w*)calloc((size_t)r, sizeof(round_w));
  if (!p->w || !p->rounds) {
    ce_pages_close(p);
    return NULL;
  }
  memcpy(p->w, w, sizeof(float) * (size_t)n);
  const float* at = p->w;
#define TAKE(field, count) (field) = at, at += (count)
  TAKE(p->in1, NN * D);
  TAKE(p->in1b, D);
  TAKE(p->in2, D * D);
  TAKE(p->in2b, D);
  TAKE(p->e1, NE * E);
  TAKE(p->e1b, E);
  for (int i = 0; i < r; i++) {
    round_w* q = &p->rounds[i];
    TAKE(q->hi, D * E);
    TAKE(q->hib, E);
    TAKE(q->hj, D * E);
    TAKE(q->e, E * E);
    TAKE(q->m, E * E);
    TAKE(q->mb, E);
    TAKE(q->u, D * D);
    TAKE(q->ub, D);
    TAKE(q->ua, D * E);
  }
  TAKE(p->qs, D * E);
  TAKE(p->qsb, E);
  TAKE(p->qd, D * E);
  TAKE(p->qe, E * E);
  TAKE(p->q2, 2 * E);
  TAKE(p->q2b, 2);
  TAKE(p->k1, D * D);
  TAKE(p->k1b, D);
  TAKE(p->k2, NC * D);
  TAKE(p->k2b, NC);
#undef TAKE
  return p;
}

typedef struct {
  const pages* p;
  const round_w* q;
  int n, k;
  const float *node, *edge;
  const int32_t* nb;
  float *h, *h2, *ef, *hi, *hj, *same, *kind;
  int failed;
} net_job;

static inline void relu(float* v, int n) {
  for (int i = 0; i < n; i++) v[i] = v[i] > 0 ? v[i] : 0;
}

static void job_in(void* ctx, int lo, int hi) {
  net_job* j = (net_job*)ctx;
  const pages* p = j->p;
  const int d = p->d, e = p->e, m = hi - lo, k = j->k;
  float* t = (float*)malloc(sizeof(float) * (size_t)m * d);
  if (!t) {
    j->failed = 1;
    return;
  }
  ce_linear(j->node + (size_t)lo * NN, p->in1, p->in1b, t, m, NN, d);
  relu(t, m * d);
  ce_linear(t, p->in2, p->in2b, j->h + (size_t)lo * d, m, d, d);
  relu(j->h + (size_t)lo * d, m * d);
  float* ef = j->ef + (size_t)lo * k * e;
  ce_linear(j->edge + (size_t)lo * k * NE, p->e1, p->e1b, ef, m * k, NE, e);
  relu(ef, m * k * e);
  free(t);
}

static void job_ends(void* ctx, int lo, int hi) {
  net_job* j = (net_job*)ctx;
  const int d = j->p->d, e = j->p->e;
  ce_linear(j->h + (size_t)lo * d, j->q->hi, j->q->hib, j->hi + (size_t)lo * e, hi - lo, d, e);
  ce_linear(j->h + (size_t)lo * d, j->q->hj, NULL, j->hj + (size_t)lo * e, hi - lo, d, e);
}

static void job_round(void* ctx, int lo, int hi) {
  net_job* j = (net_job*)ctx;
  const int d = j->p->d, e = j->p->e, k = j->k;
  float* t = (float*)malloc(sizeof(float) * ((size_t)2 * k * e + e + 2 * d));
  if (!t) {
    j->failed = 1;
    return;
  }
  float *m = t, *add = m + (size_t)k * e, *pool = add + (size_t)k * e, *u = pool + e, *ua = u + d;
  for (int i = lo; i < hi; i++) {
    float* ef = j->ef + (size_t)i * k * e;
    const float* hi_ = j->hi + (size_t)i * e;
    ce_linear(ef, j->q->e, NULL, m, k, e, e);
    for (int a = 0; a < k; a++) {
      const float* hj = j->hj + (size_t)j->nb[(size_t)i * k + a] * e;
      float* ma = m + (size_t)a * e;
      for (int c = 0; c < e; c++) ma[c] = fmax2(ma[c] + hi_[c] + hj[c], 0);
    }
    ce_linear(m, j->q->m, j->q->mb, add, k, e, e);
    memset(pool, 0, sizeof(float) * (size_t)e);
    for (int a = 0; a < k; a++) {
      float* ea = ef + (size_t)a * e;
      const float* aa = add + (size_t)a * e;
      for (int c = 0; c < e; c++) {
        ea[c] += fmax2(aa[c], 0);
        pool[c] += ea[c];
      }
    }
    for (int c = 0; c < e; c++) pool[c] /= (float)k;
    const float* h = j->h + (size_t)i * d;
    float* o = j->h2 + (size_t)i * d;
    ce_linear(h, j->q->u, j->q->ub, u, 1, d, d);
    ce_linear(pool, j->q->ua, NULL, ua, 1, e, d);
    for (int c = 0; c < d; c++) o[c] = h[c] + fmax2(u[c] + ua[c], 0);
  }
  free(t);
}

// hi: qs of each stroke; qs of the sum of two is the sum of theirs.
static void job_kind(void* ctx, int lo, int hi) {
  net_job* j = (net_job*)ctx;
  const pages* p = j->p;
  const int d = p->d, m = hi - lo;
  const float* h = j->h + (size_t)lo * d;
  ce_linear(h, p->qs, NULL, j->hi + (size_t)lo * p->e, m, d, p->e);
  float* t = (float*)malloc(sizeof(float) * (size_t)m * d);
  if (!t) {
    j->failed = 1;
    return;
  }
  ce_linear(h, p->k1, p->k1b, t, m, d, d);
  relu(t, m * d);
  float* out = j->kind + (size_t)lo * NC;
  ce_linear(t, p->k2, p->k2b, out, m, d, NC);
  for (int i = 0; i < m; i++, out += NC) {
    float top = out[0], sum = 0;
    for (int c = 1; c < NC; c++) top = fmax2(top, out[c]);
    for (int c = 0; c < NC; c++) sum += out[c] = expf(out[c] - top);
    for (int c = 0; c < NC; c++) out[c] /= sum;
  }
  free(t);
}

static void job_same(void* ctx, int lo, int hi) {
  net_job* j = (net_job*)ctx;
  const pages* p = j->p;
  const int d = p->d, e = p->e, k = j->k;
  float* t = (float*)malloc(sizeof(float) * (size_t)k * (d + 2 * e + 2));
  if (!t) {
    j->failed = 1;
    return;
  }
  float *dif = t, *z = dif + (size_t)k * d, *ze = z + (size_t)k * e, *two = ze + (size_t)k * e;
  for (int i = lo; i < hi; i++) {
    const float *h = j->h + (size_t)i * d, *s = j->hi + (size_t)i * e;
    const int32_t* nb = j->nb + (size_t)i * k;
    for (int a = 0; a < k; a++) {
      const float* o = j->h + (size_t)nb[a] * d;
      float* q = dif + (size_t)a * d;
      for (int c = 0; c < d; c++) q[c] = (h[c] - o[c]) * (h[c] - o[c]);
    }
    ce_linear(dif, p->qd, NULL, z, k, d, e);
    ce_linear(j->ef + (size_t)i * k * e, p->qe, NULL, ze, k, e, e);
    for (int a = 0; a < k; a++) {
      const float* o = j->hi + (size_t)nb[a] * e;
      float *q = z + (size_t)a * e, *r = ze + (size_t)a * e;
      for (int c = 0; c < e; c++) q[c] = fmax2(q[c] + r[c] + s[c] + o[c] + p->qsb[c], 0);
    }
    ce_linear(z, p->q2, p->q2b, two, k, e, 2);
    for (int a = 0; a < k; a++) j->same[(size_t)i * k + a] = two[2 * a + 1] - two[2 * a];
  }
  free(t);
}

// ---- features ----

typedef struct {
  float l, t, r, b, size, len;
} span;

typedef struct {
  const float* xy;
  const int32_t* starts;
  int n, np, k;
  span* s;
  float* rs;  // [n, RS, 2] points evenly along each stroke
  float u;    // the usual size of a letter on this page
  float *node, *edge;
  int32_t* nb;
  int failed;
} feat_job;

static void measure(void* ctx, int lo, int hi) {
  feat_job* f = (feat_job*)ctx;
  for (int i = lo; i < hi; i++) {
    const int a = f->starts[i], m = (i + 1 < f->n ? f->starts[i + 1] : f->np) - a;
    const float* p = f->xy + (size_t)2 * a;
    span q = {1e9f, 1e9f, -1e9f, -1e9f, 0, 0};
    for (int k = 0; k < m; k++) {
      q.l = fmin2(q.l, p[2 * k]);
      q.r = fmax2(q.r, p[2 * k]);
      q.t = fmin2(q.t, p[2 * k + 1]);
      q.b = fmax2(q.b, p[2 * k + 1]);
      if (k) q.len += hypotf(p[2 * k] - p[2 * k - 2], p[2 * k + 1] - p[2 * k - 1]);
    }
    q.size = fmax2(q.r - q.l, q.b - q.t);
    f->s[i] = q;
    float *o = f->rs + (size_t)2 * RS * i, at = 0;
    for (int k = 0, j = 1; k < RS; k++) {
      if (m < 2) {
        o[2 * k] = p[0];
        o[2 * k + 1] = p[1];
        continue;
      }
      const float want = q.len * k / (RS - 1);
      for (;; j++) {
        const float *c = p + 2 * j - 2, d = hypotf(c[2] - c[0], c[3] - c[1]);
        if (at + d >= want || j + 1 == m) {
          const float g = d > 0 ? fclamp((want - at) / d, 0, 1) : 0;
          o[2 * k] = c[0] + g * (c[2] - c[0]);
          o[2 * k + 1] = c[1] + g * (c[3] - c[1]);
          break;
        }
        at += d;
      }
    }
  }
}

typedef struct {
  float d;
  int j;
} near_t;

static inline int nearer(near_t a, near_t b) { return a.d < b.d || (a.d == b.d && a.j < b.j); }

static void features(void* ctx, int lo, int hi) {
  feat_job* f = (feat_job*)ctx;
  const int n = f->n, K = f->k;
  const float u = f->u;
  for (int i = lo; i < hi; i++) {
    const span a = f->s[i];
    const float *p = f->rs + (size_t)2 * RS * i, m = fmax2(a.size, 1e-3f), cx = (a.l + a.r) / 2, cy = (a.t + a.b) / 2;
    float* x = f->node + (size_t)i * NN;
    x[0] = asinhf((a.r - a.l) / u);
    x[1] = asinhf((a.b - a.t) / u);
    x[2] = asinhf(a.len / u);
    x[3] = hypotf(p[2 * RS - 2] - p[0], p[2 * RS - 1] - p[1]) / fmax2(a.len, 1e-3f);
    x[4] = fclamp(logf(m / u), -4, 4);
    x[5] = (a.r - a.l) / m;
    x[6] = (a.b - a.t) / m;
    for (int k = 0; k < RS; k++) {
      x[7 + 2 * k] = 2 * (p[2 * k] - cx) / m;
      x[8 + 2 * k] = 2 * (p[2 * k + 1] - cy) / m;
    }
    // Crowding: strokes within one and three letters, and in the same row.
    int c1 = 0, c3 = 0, row = 0, got = 0;
    near_t best[KN];
    for (int j = 0; j < n; j++) {
      if (j == i) continue;
      const span b = f->s[j];
      const float gx = fmax2(a.l, b.l) - fmin2(a.r, b.r), gy = fmax2(a.t, b.t) - fmin2(a.b, b.b);
      c1 += gx < u && gy < u;
      c3 += gx < 3 * u && gy < 3 * u;
      row += gy < 0;
      // Writing runs sideways: a gap in the row counts less. The strokes
      // written just before and after always come first.
      near_t q = {-1, j};
      if (j < i - 1 || j > i + 1)
        q.d = 0.4f * fmax2(gx, 0) + fmax2(gy, 0) + 0.02f * (fabsf(a.l + a.r - b.l - b.r) / 2) +
              0.05f * (fabsf(a.t + a.b - b.t - b.b) / 2);
      if (got == K && !nearer(q, best[K - 1])) continue;
      int at = got < K ? got++ : K - 1;
      for (; at > 0 && nearer(q, best[at - 1]); at--) best[at] = best[at - 1];
      best[at] = q;
    }
    x[31] = log1pf((float)c1) / 2;
    x[32] = log1pf((float)c3) / 3;
    x[33] = log1pf((float)row) / 3;
    for (int k = 0; k < K; k++) {
      const int j = best[k].j;
      const span b = f->s[j];
      const float* o = f->rs + (size_t)2 * RS * j;
      const float gx = fmax2(a.l, b.l) - fmin2(a.r, b.r), gy = fmax2(a.t, b.t) - fmin2(a.b, b.b);
      f->nb[(size_t)i * K + k] = j;
      float md = 1e18f;
      for (int v = 0; v < RS; v++)
        for (int w = 0; w < RS; w++) {
          const float dx = p[2 * v] - o[2 * w], dy = p[2 * v + 1] - o[2 * w + 1];
          md = fmin2(md, dx * dx + dy * dy);
        }
      float* e = f->edge + ((size_t)i * K + k) * NE;
      e[0] = asinhf(gx / u);
      e[1] = asinhf(gy / u);
      e[2] = asinhf((b.l - a.l) / u);
      e[3] = asinhf((b.r - a.r) / u);
      e[4] = asinhf((b.t - a.t) / u);
      e[5] = asinhf((b.b - a.b) / u);
      e[6] = asinhf((b.l + b.r - a.l - a.r) / 2 / u);
      e[7] = asinhf((b.t + b.b - a.t - a.b) / 2 / u);
      e[8] = asinhf(sqrtf(md) / u);
      e[9] = fclamp(-gx / fmax2(fmin2(a.r - a.l, b.r - b.l), 0.1f * u), -1, 1);
      e[10] = fclamp(-gy / fmax2(fmin2(a.b - a.t, b.b - b.t), 0.1f * u), -1, 1);
      e[11] = fclamp(logf(fmax2(b.size, 1e-3f) / fmax2(a.size, 1e-3f)), -3, 3);
      e[12] = asinhf((float)(j - i)) / 2;
      e[13] = asinhf(fabsf((float)(j - i))) / 2;
      e[14] = j == i + 1;
      e[15] = j == i - 1;
      e[16] = (float)k / KN;
      e[17] = gx <= 0 && gy <= 0;
    }
  }
}

static int cmp_f(const void* a, const void* b) {
  const float x = *(const float*)a, y = *(const float*)b;
  return (x > y) - (x < y);
}

// ---- cut ----

typedef struct {
  int j;
  float s;
} tie;

typedef struct {
  tie* v;
  int n, cap;
} ties;

typedef struct {
  float s;
  int a, b, va, vb;
} cand;

typedef struct {
  cand* v;
  int n, cap;
} heap;

static int add_tie(ties* t, int j, float s) {
  for (int i = 0; i < t->n; i++)
    if (t->v[i].j == j) {
      t->v[i].s += s;
      return 0;
    }
  if (t->n == t->cap) {
    const int c = t->cap ? 2 * t->cap : 24;
    tie* v = (tie*)realloc(t->v, sizeof(tie) * (size_t)c);
    if (!v) return -1;
    t->v = v;
    t->cap = c;
  }
  t->v[t->n++] = (tie){j, s};
  return 0;
}

static void drop_tie(ties* t, int j) {
  for (int i = 0; i < t->n; i++)
    if (t->v[i].j == j) {
      t->v[i] = t->v[--t->n];
      return;
    }
}

static inline int before(const cand* x, const cand* y) {
  if (x->s != y->s) return x->s > y->s;
  return x->a != y->a ? x->a < y->a : x->b < y->b;
}

static int push(heap* h, cand c) {
  if (h->n == h->cap) {
    const int n = h->cap ? 2 * h->cap : 1024;
    cand* v = (cand*)realloc(h->v, sizeof(cand) * (size_t)n);
    if (!v) return -1;
    h->v = v;
    h->cap = n;
  }
  int i = h->n++;
  for (; i > 0 && before(&c, &h->v[(i - 1) / 2]); i = (i - 1) / 2) h->v[i] = h->v[(i - 1) / 2];
  h->v[i] = c;
  return 0;
}

static cand pop(heap* h) {
  const cand top = h->v[0], last = h->v[--h->n];
  int i = 0;
  for (;;) {
    int c = 2 * i + 1;
    if (c >= h->n) break;
    if (c + 1 < h->n && before(&h->v[c + 1], &h->v[c])) c++;
    if (!before(&h->v[c], &last)) break;
    h->v[i] = h->v[c];
    i = c;
  }
  if (h->n) h->v[i] = last;
  return top;
}

// Greedy merge, strongest tie first, ties of the parts added up: two groups
// join only while their members agree on the whole. [id]: a stroke that
// stands for the group of each. [same] is read with [bias] added.
CE_EXPORT int32_t ce_pages_cut(int32_t n, int32_t k, const int32_t* nb, const float* same, float bias, int32_t* id) {
  ties* w = (ties*)calloc((size_t)n, sizeof(ties));
  int* ver = (int*)calloc((size_t)n, sizeof(int));
  heap q = {0};
  int rc = w && ver ? 0 : -1;
  for (int i = 0; i < n; i++) id[i] = i;
  for (int i = 0; i < n && !rc; i++)
    for (int a = 0; a < k && !rc; a++) {
      const int j = nb[(size_t)i * k + a];
      const float s = fclamp(same[(size_t)i * k + a] + bias, -6, 6);
      rc = add_tie(&w[i], j, s) | add_tie(&w[j], i, s);
    }
  for (int i = 0; i < n && !rc; i++)
    for (int a = 0; a < w[i].n && !rc; a++)
      if (i < w[i].v[a].j && w[i].v[a].s > 0) rc = push(&q, (cand){w[i].v[a].s, i, w[i].v[a].j, 0, 0});
  while (q.n && !rc) {
    const cand e = pop(&q);
    if (ver[e.a] != e.va || ver[e.b] != e.vb) continue;  // merged, or its ties changed since
    const int swap = w[e.a].n < w[e.b].n, a = swap ? e.b : e.a, b = swap ? e.a : e.b;
    id[b] = a;
    ver[b] = -1;
    drop_tie(&w[a], b);
    for (int i = 0; i < w[b].n && !rc; i++) {
      const tie t = w[b].v[i];
      if (t.j == a) continue;
      drop_tie(&w[t.j], b);
      rc = add_tie(&w[a], t.j, t.s) | add_tie(&w[t.j], a, t.s);
    }
    w[b].n = 0;
    ver[a]++;
    for (int i = 0; i < w[a].n && !rc; i++)
      if (w[a].v[i].s > 0) rc = push(&q, (cand){w[a].v[i].s, a, w[a].v[i].j, ver[a], ver[w[a].v[i].j]});
  }
  for (int i = 0; i < n; i++) {
    int r = i;
    while (id[r] != r) r = id[r];
    id[i] = r;
  }
  if (w)
    for (int i = 0; i < n; i++) free(w[i].v);
  free(w);
  free(ver);
  free(q.v);
  return rc;
}

// ---- page ----

// [ns] strokes of at least one point, at least two of them. [id]: the block of
// each (see ce_pages_cut); [kind]: ns x 5 probabilities.
CE_EXPORT int32_t ce_pages_run(void* handle, const float* xy, const int32_t* starts, int32_t ns, int32_t np,
                               float bias, int32_t* id, float* kind) {
  const pages* p = (const pages*)handle;
  if (!p || ns < 2) return -1;
  const int k = ns - 1 < KN ? ns - 1 : KN;
  const size_t n = (size_t)ns, ne = n * k, d = (size_t)p->d, e = (size_t)p->e;
  span* s = (span*)malloc(sizeof(span) * n);
  int32_t* near = (int32_t*)malloc(sizeof(int32_t) * ne);
  float* mem = (float*)malloc(sizeof(float) * (n * (2 * RS + 1 + NN + 2 * d + 2 * e) + ne * (NE + e + 1)));
  int32_t rc = -1;
  if (s && near && mem) {
    float *rs = mem, *size = rs + 2 * RS * n, *node = size + n, *h = node + NN * n, *h2 = h + d * n, *hi = h2 + d * n,
          *hj = hi + e * n, *edge = hj + e * n, *ef = edge + NE * ne, *same = ef + e * ne;
    feat_job f = {xy, starts, ns, np, k, s, rs, 1, node, edge, near, 0};
    measure(&f, 0, ns);
    for (size_t i = 0; i < n; i++) size[i] = s[i].size;
    qsort(size, n, sizeof(float), cmp_f);
    f.u = fmax2(size[n / 2], 1e-3f);
    abnn_parallel(NULL, features, &f, ns, 16);
    net_job j = {p, NULL, ns, k, node, edge, near, h, h2, ef, hi, hj, same, kind, 0};
    abnn_parallel(NULL, job_in, &j, ns, 16);
    for (int r = 0; r < p->r; r++) {
      j.q = &p->rounds[r];
      job_ends(&j, 0, ns);
      abnn_parallel(NULL, job_round, &j, ns, 8);
      float* t = j.h;
      j.h = j.h2;
      j.h2 = t;
    }
    job_kind(&j, 0, ns);
    abnn_parallel(NULL, job_same, &j, ns, 8);
    rc = j.failed ? -1 : ce_pages_cut(ns, k, near, same, bias, id);
  }
  free(s);
  free(near);
  free(mem);
  return rc;
}
