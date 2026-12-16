// abnn: a small runtime for the ONNX subset our recognizers use (no deps).
//
// Model file ("ABNN" v1), little endian:
//   magic "ABNN", u32 version, u32 n_values, u32 n_inits, u32 n_nodes,
//   i32 input, i32 output
// v2 (models with several inputs, e.g. the region router): after n_nodes,
//   u32 n_inputs, i32 input[n_inputs], i32 output
//   inits:  i32 id, u8 dtype (0 f32, 1 i64, 2 q8, 3 f16), u8 ndim, i64 dims[ndim], data
//           q8 data: u8 axis, f32 scale[dims[axis]], i8 q[n] (w = q * scale of its channel)
//           f16 data: u16 h[n]; both are widened to f32 once here (ml/quantize.py)
//   nodes:  u8 op, u8 n_in, i32 in[n_in] (-1 = absent), u8 n_out, i32 out[n_out],
//           u8 n_attr, attrs: u8 key, u8 type (0 int, 1 ints, 2 float),
//           int: i64 | ints: u8 n, i64[n] | float: f32
// Values are tensors of up to 6 dims, f32 or i64. Batch is always 1 here, but
// nothing assumes it. Tensors are freed after their last use.

#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
// WebAssembly (the web app) runs on one thread.
#ifdef __wasm__
#define AB_NO_THREADS 1
#endif
#ifdef _WIN32
#include <windows.h>
#elif !defined(AB_NO_THREADS)
#include <pthread.h>
#include <unistd.h>
#endif

#ifdef _WIN32
#define AB_EXPORT __declspec(dllexport)
#else
#define AB_EXPORT __attribute__((visibility("default")))
#endif

enum {
  OP_CONV, OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_ERF, OP_RELU, OP_SIGMOID, OP_CLIP,
  OP_SOFTMAX, OP_LAYERNORM, OP_REDUCEMEAN, OP_GEMM, OP_MATMUL, OP_TRANSPOSE,
  OP_RESHAPE, OP_SLICE, OP_SQUEEZE, OP_UNSQUEEZE, OP_CONCAT, OP_GATHER,
  OP_SHAPE, OP_MAXPOOL, OP_AVGPOOL, OP_IDENTITY, OP_POW, OP_SQRT, OP_HARDSIGMOID,
  OP_UPSAMPLE,  // nearest, integer factors in strides (ink segmentation net)
  OP_COUNT,
  OP_MOVE  // load-time only: a Relu folded into its producer, passes the tensor on
};

enum {
  A_AXIS, A_AXES, A_PERM, A_KERNEL, A_STRIDES, A_PADS, A_GROUP, A_EPS, A_ALPHA,
  A_BETA, A_TRANS_A, A_TRANS_B, A_KEEPDIMS, A_MIN, A_MAX, A_DILATIONS,
  A_CEIL, A_COUNT_PAD, A_COUNT
};

#define MAXD 6
#define MAXIN 8

// ---- thread pool: one job at a time, chunks handed out by a counter ----

typedef void (*job_fn)(void* ctx, int lo, int hi);

#ifdef AB_NO_THREADS
typedef struct pool {
  int n;
} pool;

static pool* pool_new(int n) {
  (void)n;
  pool* p = (pool*)calloc(1, sizeof(pool));
  p->n = 1;
  return p;
}

static void pool_run(pool* p, job_fn fn, void* ctx, int total, int chunk) {
  (void)p, (void)chunk;
  if (total > 0) fn(ctx, 0, total);
}

static void pool_free(pool* p) { free(p); }
#else
typedef struct pool pool;
struct pool {
  int n;
#ifdef _WIN32
  HANDLE* th;
  CRITICAL_SECTION mu;
  CONDITION_VARIABLE go, done;
#else
  pthread_t* th;
  pthread_mutex_t mu;
  pthread_cond_t go, done;
#endif
  job_fn fn;
  void* ctx;
  int total, chunk, next, busy, gen, quit;
};

static void lock(pool* p) {
#ifdef _WIN32
  EnterCriticalSection(&p->mu);
#else
  pthread_mutex_lock(&p->mu);
#endif
}
static void unlock(pool* p) {
#ifdef _WIN32
  LeaveCriticalSection(&p->mu);
#else
  pthread_mutex_unlock(&p->mu);
#endif
}
static void wait_go(pool* p) {
#ifdef _WIN32
  SleepConditionVariableCS(&p->go, &p->mu, INFINITE);
#else
  pthread_cond_wait(&p->go, &p->mu);
#endif
}
static void wait_done(pool* p) {
#ifdef _WIN32
  SleepConditionVariableCS(&p->done, &p->mu, INFINITE);
#else
  pthread_cond_wait(&p->done, &p->mu);
#endif
}
static void wake_all(pool* p) {
#ifdef _WIN32
  WakeAllConditionVariable(&p->go);
#else
  pthread_cond_broadcast(&p->go);
#endif
}
static void signal_done(pool* p) {
#ifdef _WIN32
  WakeAllConditionVariable(&p->done);
#else
  pthread_cond_broadcast(&p->done);
#endif
}

// Takes chunks until none are left; returns with the lock held.
static void drain(pool* p) {
  while (p->next < p->total) {
    const int lo = p->next;
    const int hi = lo + p->chunk < p->total ? lo + p->chunk : p->total;
    p->next = hi;
    p->busy++;
    unlock(p);
    p->fn(p->ctx, lo, hi);
    lock(p);
    p->busy--;
  }
}

#ifdef _WIN32
static DWORD WINAPI worker(LPVOID arg) {
#else
static void* worker(void* arg) {
#endif
  pool* p = (pool*)arg;
  int seen = 0;
  lock(p);
  for (;;) {
    while (!p->quit && p->gen == seen) wait_go(p);
    if (p->quit) break;
    seen = p->gen;
    drain(p);
    if (p->busy == 0) signal_done(p);
  }
  unlock(p);
  return 0;
}

static pool* pool_new(int n) {
  pool* p = (pool*)calloc(1, sizeof(pool));
  p->n = n;
#ifdef _WIN32
  InitializeCriticalSection(&p->mu);
  InitializeConditionVariable(&p->go);
  InitializeConditionVariable(&p->done);
  p->th = (HANDLE*)calloc(n, sizeof(HANDLE));
  for (int i = 0; i < n - 1; i++) p->th[i] = CreateThread(NULL, 0, worker, p, 0, NULL);
#else
  pthread_mutex_init(&p->mu, NULL);
  pthread_cond_init(&p->go, NULL);
  pthread_cond_init(&p->done, NULL);
  p->th = (pthread_t*)calloc(n, sizeof(pthread_t));
  for (int i = 0; i < n - 1; i++) pthread_create(&p->th[i], NULL, worker, p);
#endif
  return p;
}

// Runs fn over [0, total) in chunks on all threads, the caller included.
static void pool_run(pool* p, job_fn fn, void* ctx, int total, int chunk) {
  if (total <= 0) return;
  if (p->n <= 1 || total <= chunk) {
    fn(ctx, 0, total);
    return;
  }
  lock(p);
  p->fn = fn;
  p->ctx = ctx;
  p->total = total;
  p->chunk = chunk < 1 ? 1 : chunk;
  p->next = 0;
  p->gen++;
  wake_all(p);
  drain(p);
  while (p->busy > 0 || p->next < p->total) wait_done(p);
  unlock(p);
}

static void pool_free(pool* p) {
  lock(p);
  p->quit = 1;
  wake_all(p);
  unlock(p);
  for (int i = 0; i < p->n - 1; i++) {
#ifdef _WIN32
    WaitForSingleObject(p->th[i], INFINITE);
    CloseHandle(p->th[i]);
#else
    pthread_join(p->th[i], NULL);
#endif
  }
  free(p->th);
  free(p);
}
#endif  // AB_NO_THREADS

static int core_count(void) {
#if defined(AB_NO_THREADS)
  return 1;
#elif defined(_WIN32)
  SYSTEM_INFO si;
  GetSystemInfo(&si);
  const int n = (int)si.dwNumberOfProcessors;
#else
  const int n = (int)sysconf(_SC_NPROCESSORS_ONLN);
#endif
#if !defined(AB_NO_THREADS)
  return n < 1 ? 1 : (n > 8 ? 8 : n);
#endif
}

typedef struct {
  int dtype;  // 0 f32, 1 i64
  int nd;
  int64_t d[MAXD];
  void* p;
  int owned;
} tens;

typedef struct {
  int has;
  int type;
  int64_t i;
  int n;
  int64_t v[8];
  float f;
} attr;

typedef struct {
  int op, n_in, n_out;
  int in[8], out[4];
  attr a[A_COUNT];
  int relu;  // a following Relu folded in at load (Conv, Add)
} node;

typedef struct {
  int n_values, n_nodes, n_inputs, output;
  int inputs[MAXIN];
  tens* vals;    // runtime values
  tens* inits;   // constant values (same ids), dtype<0 if none
  node* nodes;
  int* last_use;
  pool* pool;
  struct spare* spare;
} model;

// Big tensors' buffers are kept from one op (and tile) to the next: fresh
// pages cost more than the sums done on them. Every block has a 64-byte head
// with its size. [run]: the model running on this thread.
enum { SPARES = 24, HEAD = 64, KEEP_FROM = 1 << 16 };
#define KEEP_UPTO ((size_t)192 << 20)
typedef struct spare {
  char* p[SPARES];
  size_t n[SPARES], total;
} spare;

#ifdef _MSC_VER
static __declspec(thread) model* run;
#else
static _Thread_local model* run;
#endif

static void* block_get(size_t bytes) {
  spare* s = run ? run->spare : NULL;
  if (s && bytes >= KEEP_FROM) {
    int best = -1;
    for (int i = 0; i < SPARES; i++)
      if (s->p[i] && s->n[i] >= bytes && s->n[i] <= 2 * bytes && (best < 0 || s->n[i] < s->n[best])) best = i;
    if (best >= 0) {
      char* q = s->p[best];
      s->p[best] = NULL;
      s->total -= s->n[best];
      return q + HEAD;
    }
  }
  char* q = (char*)malloc(bytes + HEAD);
  if (!q) return NULL;
  memcpy(q, &bytes, sizeof bytes);
  return q + HEAD;
}

static void block_free(void* v) {
  if (!v) return;
  char* q = (char*)v - HEAD;
  size_t n;
  memcpy(&n, q, sizeof n);
  spare* s = run ? run->spare : NULL;
  if (s && n >= KEEP_FROM && s->total + n <= KEEP_UPTO)
    for (int i = 0; i < SPARES; i++)
      if (!s->p[i]) {
        s->p[i] = q;
        s->n[i] = n;
        s->total += n;
        return;
      }
  free(q);
}

static int64_t numel(const tens* t) {
  int64_t n = 1;
  for (int i = 0; i < t->nd; i++) n *= t->d[i];
  return n;
}

static int alloc_t(tens* t, int dtype, int nd, const int64_t* d) {
  t->dtype = dtype;
  t->nd = nd;
  for (int i = 0; i < nd; i++) t->d[i] = d[i];
  int64_t n = numel(t);
  t->p = block_get((size_t)(n > 0 ? n : 1) * (dtype ? 8 : 4));
  t->owned = 1;
  return t->p != NULL;
}

static void free_t(tens* t) {
  if (t->owned) block_free(t->p);
  memset(t, 0, sizeof(*t));
}

// ---- reading ----

typedef struct {
  const uint8_t* p;
  size_t n, at;
  int bad;
} rd;

static int rd_n(rd* r, void* out, size_t k) {
  if (r->at + k > r->n) {
    r->bad = 1;
    return 0;
  }
  memcpy(out, r->p + r->at, k);
  r->at += k;
  return 1;
}

static uint32_t ru32(rd* r) { uint32_t v = 0; rd_n(r, &v, 4); return v; }
static int32_t ri32(rd* r) { int32_t v = 0; rd_n(r, &v, 4); return v; }
static int64_t ri64(rd* r) { int64_t v = 0; rd_n(r, &v, 8); return v; }
static uint8_t ru8(rd* r) { uint8_t v = 0; rd_n(r, &v, 1); return v; }
static float rf32(rd* r) { float v = 0; rd_n(r, &v, 4); return v; }

static float h2f(uint16_t h) {
  uint32_t s = (uint32_t)(h & 0x8000) << 16, e = (h >> 10) & 31, m = h & 0x3ff, b;
  if (!e) {
    float f = ldexpf((float)m, -24);
    return s ? -f : f;
  }
  b = s | (e == 31 ? 0x7f800000 | (m << 13) : ((e + 112) << 23) | (m << 13));
  float f;
  memcpy(&f, &b, 4);
  return f;
}

// q8 / f16 storage into the f32 tensor t.
static int rd_narrow(rd* r, tens* t, int dt) {
  const int64_t n = numel(t);
  float* o = (float*)t->p;
  if (dt == 3) {
    if (r->at + (size_t)n * 2 > r->n) return r->bad = 1, 0;
    for (int64_t i = 0; i < n; i++) {
      uint16_t h;
      memcpy(&h, r->p + r->at + i * 2, 2);
      o[i] = h2f(h);
    }
    r->at += (size_t)n * 2;
    return 1;
  }
  const int axis = ru8(r);
  if (axis >= t->nd) return 0;
  const int64_t ch = t->d[axis];
  int64_t inner = 1;
  for (int i = axis + 1; i < t->nd; i++) inner *= t->d[i];
  if (r->at + (size_t)ch * 4 + (size_t)n > r->n) return r->bad = 1, 0;
  const uint8_t* sc = r->p + r->at;
  const int8_t* q = (const int8_t*)(sc + ch * 4);
  for (int64_t k = 0; k < n; k += inner) {
    float s;
    memcpy(&s, sc + ((k / inner) % ch) * 4, 4);
    for (int64_t j = 0; j < inner; j++) o[k + j] = (float)q[k + j] * s;
  }
  r->at += (size_t)ch * 4 + (size_t)n;
  return 1;
}

AB_EXPORT void abnn_free(model* m);

// A Relu whose input is used by nothing else is done by the Conv or Add that
// makes it (same values, one pass less); the Relu node then only hands it on.
static int fuse_relu(model* m) {
  int* uses = calloc((size_t)m->n_values, sizeof(int));
  int* prod = malloc((size_t)m->n_values * sizeof(int));
  if (!uses || !prod) {
    free(uses);
    free(prod);
    return 0;
  }
  for (int i = 0; i < m->n_values; i++) prod[i] = -1;
  uses[m->output]++;
  for (int k = 0; k < m->n_nodes; k++) {
    const node* n = &m->nodes[k];
    for (int i = 0; i < n->n_in; i++)
      if (n->in[i] >= 0) uses[n->in[i]]++;
    for (int i = 0; i < n->n_out; i++) prod[n->out[i]] = k;
  }
  for (int k = 0; k < m->n_nodes; k++) {
    node* r = &m->nodes[k];
    if (r->op != OP_RELU || r->n_in != 1 || r->n_out != 1) continue;
    const int id = r->in[0];
    if (id < 0 || uses[id] != 1 || m->inits[id].dtype >= 0 || prod[id] < 0) continue;
    node* a = &m->nodes[prod[id]];
    if ((a->op != OP_CONV && a->op != OP_ADD) || a->n_out != 1 || a->relu) continue;
    a->relu = 1;
    r->op = OP_MOVE;
  }
  free(uses);
  free(prod);
  return 1;
}

AB_EXPORT model* abnn_load(const uint8_t* buf, size_t len) {
  rd r = {buf, len, 0, 0};
  char magic[4];
  if (!rd_n(&r, magic, 4) || memcmp(magic, "ABNN", 4) != 0) return NULL;
  const uint32_t version = ru32(&r);
  if (version != 1 && version != 2) return NULL;
  model* m = calloc(1, sizeof(model));
  if (!m) return NULL;
  m->n_values = (int)ru32(&r);
  int n_inits = (int)ru32(&r);
  m->n_nodes = (int)ru32(&r);
  m->n_inputs = version == 1 ? 1 : (int)ru32(&r);
  if (m->n_inputs < 1 || m->n_inputs > MAXIN) {
    free(m);
    return NULL;
  }
  for (int i = 0; i < m->n_inputs; i++) m->inputs[i] = ri32(&r);
  m->output = ri32(&r);
  if (m->n_values <= 0 || m->n_values > 100000 || m->n_nodes <= 0 || m->n_nodes > 100000) {
    free(m);
    return NULL;
  }
  m->vals = calloc((size_t)m->n_values, sizeof(tens));
  m->inits = calloc((size_t)m->n_values, sizeof(tens));
  m->nodes = calloc((size_t)m->n_nodes, sizeof(node));
  m->last_use = calloc((size_t)m->n_values, sizeof(int));
  if (!m->vals || !m->inits || !m->nodes || !m->last_use) goto fail;
  for (int i = 0; i < m->n_values; i++) m->inits[i].dtype = -1;
  for (int k = 0; k < n_inits; k++) {
    int id = ri32(&r);
    int dt = ru8(&r), nd = ru8(&r);
    if (id < 0 || id >= m->n_values || nd > MAXD || dt > 3) goto fail;
    int64_t d[MAXD];
    for (int i = 0; i < nd; i++) d[i] = ri64(&r);
    tens* t = &m->inits[id];
    if (!alloc_t(t, dt == 1, nd, d)) goto fail;
    if (dt >= 2 ? !rd_narrow(&r, t, dt) : !rd_n(&r, t->p, (size_t)numel(t) * (dt ? 8 : 4)))
      goto fail;
  }
  for (int k = 0; k < m->n_nodes; k++) {
    node* n = &m->nodes[k];
    n->op = ru8(&r);
    n->n_in = ru8(&r);
    if (n->op >= OP_COUNT || n->n_in > 8) goto fail;
    for (int i = 0; i < n->n_in; i++) n->in[i] = ri32(&r);
    n->n_out = ru8(&r);
    if (n->n_out > 4) goto fail;
    for (int i = 0; i < n->n_out; i++) n->out[i] = ri32(&r);
    int na = ru8(&r);
    for (int i = 0; i < na; i++) {
      int key = ru8(&r), type = ru8(&r);
      if (key >= A_COUNT) goto fail;
      attr* a = &n->a[key];
      a->has = 1;
      a->type = type;
      if (type == 0) a->i = ri64(&r);
      else if (type == 1) {
        a->n = ru8(&r);
        if (a->n > 8) goto fail;
        for (int j = 0; j < a->n; j++) a->v[j] = ri64(&r);
      } else a->f = rf32(&r);
    }
    for (int i = 0; i < n->n_in; i++) {
      int id = n->in[i];
      if (id >= m->n_values) goto fail;
      if (id >= 0) m->last_use[id] = k;
    }
    for (int i = 0; i < n->n_out; i++)
      if (n->out[i] < 0 || n->out[i] >= m->n_values) goto fail;
  }
  if (r.bad || m->output < 0 || m->output >= m->n_values) goto fail;
  for (int i = 0; i < m->n_inputs; i++)
    if (m->inputs[i] < 0 || m->inputs[i] >= m->n_values) goto fail;
  m->last_use[m->output] = m->n_nodes;
  if (!fuse_relu(m)) goto fail;
  m->pool = pool_new(core_count());
  m->spare = (spare*)calloc(1, sizeof(spare));
  return m;
fail:
  abnn_free(m);
  return NULL;
}

AB_EXPORT void abnn_free(model* m) {
  if (!m) return;
  if (m->vals)
    for (int i = 0; i < m->n_values; i++) free_t(&m->vals[i]);
  if (m->inits)
    for (int i = 0; i < m->n_values; i++)
      if (m->inits[i].dtype >= 0) free_t(&m->inits[i]);
  free(m->vals);
  free(m->inits);
  free(m->nodes);
  free(m->last_use);
  if (m->pool) pool_free(m->pool);
  if (m->spare)
    for (int i = 0; i < SPARES; i++) free(m->spare->p[i]);
  free(m->spare);
  free(m);
}

// ---- helpers ----

static const tens* in_t(model* m, int id) {
  if (id < 0) return NULL;
  if (m->inits[id].dtype >= 0) return &m->inits[id];
  return m->vals[id].p ? &m->vals[id] : NULL;
}

static int64_t ival(const tens* t, int64_t i) {
  return t->dtype ? ((int64_t*)t->p)[i] : (int64_t)((float*)t->p)[i];
}

static int norm_axis(int64_t a, int nd) { return (int)(a < 0 ? a + nd : a); }

static inline float f_op(int op, float x, float z) {
  switch (op) {
    case OP_ADD: return x + z;
    case OP_SUB: return x - z;
    case OP_MUL: return x * z;
    case OP_DIV: return x / z;
    default: return powf(x, z);
  }
}

// Common float cases without per-element index maths: same shape, scalar on
// either side, or b varying along one axis only (per-channel / last-dim).
static int fast_binop(int op, const tens* a, const tens* b, tens* y, int nd,
                      const int64_t* da, const int64_t* db, const int64_t* dy) {
  const float* A = a->p;
  const float* B = b->p;
  float* Y = y->p;
  int64_t n = numel(y), na = numel(a), nb = numel(b);
  if (na == n && nb == n) {
    for (int64_t i = 0; i < n; i++) Y[i] = f_op(op, A[i], B[i]);
    return 1;
  }
  if (na == n && nb == 1) {
    const float z = B[0];
    for (int64_t i = 0; i < n; i++) Y[i] = f_op(op, A[i], z);
    return 1;
  }
  if (nb == n && na == 1) {
    const float x = A[0];
    for (int64_t i = 0; i < n; i++) Y[i] = f_op(op, x, B[i]);
    return 1;
  }
  if (na == n) {
    // b non-1 on exactly one axis k: Y[o, j, in] = A[...] op B[j]
    int k = -1;
    for (int i = 0; i < nd; i++)
      if (db[i] != 1) {
        if (k >= 0 || db[i] != dy[i]) return 0;
        k = i;
      }
    if (k < 0) return 0;
    int64_t inner = 1, outer = 1, L = dy[k];
    for (int i = k + 1; i < nd; i++) inner *= dy[i];
    for (int i = 0; i < k; i++) outer *= dy[i];
    for (int64_t o = 0; o < outer; o++)
      for (int64_t j = 0; j < L; j++) {
        const float z = B[j];
        const float* ar = A + (o * L + j) * inner;
        float* yr = Y + (o * L + j) * inner;
        for (int64_t i = 0; i < inner; i++) yr[i] = f_op(op, ar[i], z);
      }
    return 1;
  }
  (void)da;
  return 0;
}

// Elementwise jobs of big tensors, on the running model's threads.
typedef struct {
  const float *a, *b;
  float* y;
  int relu;
  int64_t W, fh, fw;
} flat_job;
enum { FLAT = 16384 };

static void add_flat(void* ctx, int lo, int hi) {
  const flat_job* j = (const flat_job*)ctx;
  const int64_t n = (int64_t)(hi - lo) * FLAT;
  const float *a = j->a + (int64_t)lo * FLAT, *b = j->b + (int64_t)lo * FLAT;
  float* y = j->y + (int64_t)lo * FLAT;
  if (j->relu)
    for (int64_t i = 0; i < n; i++) {
      const float v = a[i] + b[i];
      y[i] = v > 0 ? v : 0;
    }
  else
    for (int64_t i = 0; i < n; i++) y[i] = a[i] + b[i];
}

// y = a + b of one shape (then Relu); the tail is the caller's.
static int64_t add_threads(pool* p, const float* a, const float* b, float* y, int64_t n, int relu) {
  flat_job j = {a, b, y, relu, 0, 0, 0};
  pool_run(p, add_flat, &j, (int)(n / FLAT), 1);
  return n / FLAT * FLAT;
}

// Broadcast elementwise binary op (numpy rules).
static int binop(int op, const tens* a, const tens* b, tens* y) {
  int nd = a->nd > b->nd ? a->nd : b->nd;
  int64_t da[MAXD], db[MAXD], dy[MAXD];
  for (int i = 0; i < nd; i++) {
    int ia = i - (nd - a->nd), ib = i - (nd - b->nd);
    da[i] = ia >= 0 ? a->d[ia] : 1;
    db[i] = ib >= 0 ? b->d[ib] : 1;
    if (da[i] != db[i] && da[i] != 1 && db[i] != 1) return -1;
    dy[i] = da[i] > db[i] ? da[i] : db[i];
  }
  int dt = a->dtype && b->dtype;
  if (!alloc_t(y, dt, nd, dy)) return -1;
  if (!a->dtype && !b->dtype && fast_binop(op, a, b, y, nd, da, db, dy)) return 0;
  int64_t sa[MAXD], sb[MAXD], acc_a = 1, acc_b = 1;
  for (int i = nd - 1; i >= 0; i--) {
    sa[i] = da[i] == 1 ? 0 : acc_a;
    sb[i] = db[i] == 1 ? 0 : acc_b;
    acc_a *= da[i];
    acc_b *= db[i];
  }
  int64_t n = numel(y), idx[MAXD] = {0};
  for (int64_t k = 0; k < n; k++) {
    int64_t oa = 0, ob = 0;
    for (int i = 0; i < nd; i++) {
      oa += idx[i] * sa[i];
      ob += idx[i] * sb[i];
    }
    if (dt) {
      int64_t x = ival(a, oa), z = ival(b, ob), r = 0;
      switch (op) {
        case OP_ADD: r = x + z; break;
        case OP_SUB: r = x - z; break;
        case OP_MUL: r = x * z; break;
        case OP_DIV: r = z ? x / z : 0; break;
      }
      ((int64_t*)y->p)[k] = r;
    } else {
      float x = a->dtype ? (float)ival(a, oa) : ((float*)a->p)[oa];
      float z = b->dtype ? (float)ival(b, ob) : ((float*)b->p)[ob];
      float r = 0;
      switch (op) {
        case OP_ADD: r = x + z; break;
        case OP_SUB: r = x - z; break;
        case OP_MUL: r = x * z; break;
        case OP_DIV: r = x / z; break;
        case OP_POW: r = powf(x, z); break;
      }
      ((float*)y->p)[k] = r;
    }
    for (int i = nd - 1; i >= 0; i--) {
      if (++idx[i] < dy[i]) break;
      idx[i] = 0;
    }
  }
  return 0;
}

static int unop(int op, const tens* x, tens* y, const node* n, model* m) {
  if (x->dtype) return -1;
  if (!alloc_t(y, 0, x->nd, x->d)) return -1;
  int64_t len = numel(x);
  const float* a = x->p;
  float* o = y->p;
  float lo = -INFINITY, hi = INFINITY;
  if (op == OP_CLIP) {
    const tens* tmin = n->n_in > 1 ? in_t(m, n->in[1]) : NULL;
    const tens* tmax = n->n_in > 2 ? in_t(m, n->in[2]) : NULL;
    if (tmin) lo = ((float*)tmin->p)[0];
    if (tmax) hi = ((float*)tmax->p)[0];
    if (n->a[A_MIN].has) lo = n->a[A_MIN].f;
    if (n->a[A_MAX].has) hi = n->a[A_MAX].f;
  }
  float al = n->a[A_ALPHA].has ? n->a[A_ALPHA].f : 0.2f;
  float be = n->a[A_BETA].has ? n->a[A_BETA].f : 0.5f;
  for (int64_t i = 0; i < len; i++) {
    float v = a[i];
    switch (op) {
      case OP_ERF: v = erff(v); break;
      case OP_RELU: v = v > 0 ? v : 0; break;
      case OP_SIGMOID: v = 1.0f / (1.0f + expf(-v)); break;
      case OP_CLIP: v = v < lo ? lo : (v > hi ? hi : v); break;
      case OP_SQRT: v = sqrtf(v); break;
      case OP_HARDSIGMOID: v = al * v + be; v = v < 0 ? 0 : (v > 1 ? 1 : v); break;
    }
    o[i] = v;
  }
  return 0;
}

// Conv2d NCHW, groups, strides, dilations, pads [t, l, b, r]. Every output
// adds bias, then input channel by channel, kernel row by row: the same order
// in every path here, so blocking and threading never change a bit.
typedef struct {
  const float *X, *Wt, *B;
  float* Y;
  int64_t N, C, H, W, M, CG, KH, KW, G, sh, sw, dh, dw, pt, pl, OH, OW;
  int relu;
  float* tmp;  // stride-2 rows split into even / odd columns, per thread slot
} conv_job;

#ifdef _MSC_VER
#define AB_INLINE static __forceinline
#else
#define AB_INLINE static inline __attribute__((always_inline))
#endif

AB_INLINE float relu_if(float v, int on) { return on ? (v > 0 ? v : 0) : v; }

// GCC / Clang vector extensions (SSE, NEON, wasm SIMD128); plain loops elsewhere.
#if (defined(__GNUC__) || defined(__clang__)) && !defined(AB_NO_VEC)
#define AB_VEC 1
typedef float v4f __attribute__((vector_size(16)));

typedef int32_t v4i __attribute__((vector_size(16)));

// v > 0 ? v : 0 per lane (NaN and -0 give +0, as the scalar form).
static inline v4f relu4(v4f v) {
  const v4f z = {0, 0, 0, 0};
  return (v4f)((v4i)v & (v4i)(v > z));
}

// x86 desktops: the same sums 8 at a time where the processor can (no fused
// multiply-add, so every bit stays the same).
#if (defined(__x86_64__) || defined(__i386__)) && !defined(__wasm__)
#define AB_AVX2 1
#define AVX2 __attribute__((target("avx2")))
typedef float v8f __attribute__((vector_size(32)));
typedef int32_t v8i __attribute__((vector_size(32)));

static int has_avx2(void) {
  static int known;  // 1 no, 2 yes
  if (!known) {
    __builtin_cpu_init();
    known = __builtin_cpu_supports("avx2") ? 2 : 1;
  }
  return known == 2;
}

// Four outputs x 16 pixels of a 1x1 convolution, [x] in planes 64 apart.
AVX2 static void px16_avx2(const float* x, const float* w, int64_t C, const float* b, float* y, int64_t HW, int relu) {
  const float *w0 = w, *w1 = w + C, *w2 = w1 + C, *w3 = w2 + C;
#define ALL(v) {v, v, v, v, v, v, v, v}
  v8f a[8] = {ALL(b[0]), ALL(b[0]), ALL(b[1]), ALL(b[1]), ALL(b[2]), ALL(b[2]), ALL(b[3]), ALL(b[3])};
  v8f a0 = a[0], a1 = a[1], a2 = a[2], a3 = a[3], a4 = a[4], a5 = a[5], a6 = a[6], a7 = a[7];
  for (int64_t c = 0; c < C; c++, x += 64) {
    v8f l, h;
    memcpy(&l, x, 32);
    memcpy(&h, x + 8, 32);
    const v8f c0 = ALL(w0[c]), c1 = ALL(w1[c]);
    a0 += c0 * l; a1 += c0 * h; a2 += c1 * l; a3 += c1 * h;
    const v8f c2 = ALL(w2[c]), c3 = ALL(w3[c]);
    a4 += c2 * l; a5 += c2 * h; a6 += c3 * l; a7 += c3 * h;
  }
#undef ALL
  a[0] = a0; a[1] = a1; a[2] = a2; a[3] = a3; a[4] = a4; a[5] = a5; a[6] = a6; a[7] = a7;
  const v8f z = {0, 0, 0, 0, 0, 0, 0, 0};
  for (int k = 0; k < 8; k++) {
    if (relu) a[k] = (v8f)((v8i)a[k] & (v8i)(a[k] > z));
    memcpy(y + (k >> 1) * HW + (k & 1) * 8, &a[k], 32);
  }
}
#endif

static inline void store8(float* y, v4f lo, v4f hi, int relu) {
  if (relu) lo = relu4(lo), hi = relu4(hi);
  memcpy(y, &lo, 16);
  memcpy(y + 4, &hi, 16);
}
#endif

// 1x1, stride 1, no pad, dense: the input of a block of pixels is first
// packed channel after channel (planes are often a power of two apart, which
// thrashes the cache), then 4 outputs x 8 pixels are summed in registers.
#define PX_BLOCK 64
static void conv1x1_px(void* ctx, int lo, int hi) {
  const conv_job* j = ctx;
  const int64_t HW = j->H * j->W, C = j->C, M = j->M;
  const int64_t nb = (HW + PX_BLOCK - 1) / PX_BLOCK;
  float* pk = malloc((size_t)C * PX_BLOCK * sizeof(float));
  if (!pk) return;
  for (int u = lo; u < hi; u++) {
    const int64_t nn = u / nb, p0 = (u % nb) * PX_BLOCK;
    const int64_t np = p0 + PX_BLOCK < HW ? PX_BLOCK : HW - p0;
    const float* X = j->X + nn * C * HW + p0;
    float* Y = j->Y + nn * M * HW + p0;
    for (int64_t c = 0; c < C; c++) memcpy(pk + c * PX_BLOCK, X + c * HW, (size_t)np * sizeof(float));
    int64_t m = 0;
    for (; m + 4 <= M; m += 4) {
      const float* w0 = j->Wt + m * C;
      const float* w1 = w0 + C;
      const float* w2 = w1 + C;
      const float* w3 = w2 + C;
      const float b0 = j->B ? j->B[m] : 0.0f, b1 = j->B ? j->B[m + 1] : 0.0f;
      const float b2 = j->B ? j->B[m + 2] : 0.0f, b3 = j->B ? j->B[m + 3] : 0.0f;
      int64_t p = 0;
#ifdef AB_AVX2
      if (has_avx2()) {
        const float bs[4] = {b0, b1, b2, b3};
        for (; p + 16 <= np; p += 16) px16_avx2(pk + p, w0, C, bs, Y + m * HW + p, HW, j->relu);
      }
#endif
#ifdef AB_VEC
      // Same sums as below, in 4-wide vector registers (2 per output row).
      for (; p + 8 <= np; p += 8) {
        v4f a0l = {b0, b0, b0, b0}, a0h = a0l, a1l = {b1, b1, b1, b1}, a1h = a1l;
        v4f a2l = {b2, b2, b2, b2}, a2h = a2l, a3l = {b3, b3, b3, b3}, a3h = a3l;
        const float* xr = pk + p;
        for (int64_t c = 0; c < C; c++, xr += PX_BLOCK) {
          v4f xl, xh;
          memcpy(&xl, xr, 16);
          memcpy(&xh, xr + 4, 16);
          const v4f c0 = {w0[c], w0[c], w0[c], w0[c]}, c1 = {w1[c], w1[c], w1[c], w1[c]};
          const v4f c2 = {w2[c], w2[c], w2[c], w2[c]}, c3 = {w3[c], w3[c], w3[c], w3[c]};
          a0l += c0 * xl; a0h += c0 * xh; a1l += c1 * xl; a1h += c1 * xh;
          a2l += c2 * xl; a2h += c2 * xh; a3l += c3 * xl; a3h += c3 * xh;
        }
        float* y0 = Y + m * HW + p;
        store8(y0, a0l, a0h, j->relu);
        store8(y0 + HW, a1l, a1h, j->relu);
        store8(y0 + 2 * HW, a2l, a2h, j->relu);
        store8(y0 + 3 * HW, a3l, a3h, j->relu);
      }
#endif
      for (; p + 8 <= np; p += 8) {
        float a0[8], a1[8], a2[8], a3[8];
        for (int i = 0; i < 8; i++) a0[i] = b0, a1[i] = b1, a2[i] = b2, a3[i] = b3;
        const float* xr = pk + p;
        for (int64_t c = 0; c < C; c++, xr += PX_BLOCK) {
          const float c0 = w0[c], c1 = w1[c], c2 = w2[c], c3 = w3[c];
          for (int i = 0; i < 8; i++) {
            const float v = xr[i];
            a0[i] += c0 * v; a1[i] += c1 * v; a2[i] += c2 * v; a3[i] += c3 * v;
          }
        }
        float* y0 = Y + m * HW + p;
        for (int i = 0; i < 8; i++) {
          y0[i] = relu_if(a0[i], j->relu);
          y0[HW + i] = relu_if(a1[i], j->relu);
          y0[2 * HW + i] = relu_if(a2[i], j->relu);
          y0[3 * HW + i] = relu_if(a3[i], j->relu);
        }
      }
      for (; p < np; p++) {
        float a0 = b0, a1 = b1, a2 = b2, a3 = b3;
        for (int64_t c = 0; c < C; c++) {
          const float v = pk[c * PX_BLOCK + p];
          a0 += w0[c] * v; a1 += w1[c] * v; a2 += w2[c] * v; a3 += w3[c] * v;
        }
        Y[m * HW + p] = relu_if(a0, j->relu);
        Y[(m + 1) * HW + p] = relu_if(a1, j->relu);
        Y[(m + 2) * HW + p] = relu_if(a2, j->relu);
        Y[(m + 3) * HW + p] = relu_if(a3, j->relu);
      }
    }
    for (; m < M; m++) {
      const float* w = j->Wt + m * C;
      const float b = j->B ? j->B[m] : 0.0f;
      int64_t p = 0;
      for (; p + 8 <= np; p += 8) {
        float a[8];
        for (int i = 0; i < 8; i++) a[i] = b;
        for (int64_t c = 0; c < C; c++) {
          const float wc = w[c];
          for (int i = 0; i < 8; i++) a[i] += wc * pk[c * PX_BLOCK + p + i];
        }
        for (int i = 0; i < 8; i++) Y[m * HW + p + i] = relu_if(a[i], j->relu);
      }
      for (; p < np; p++) {
        float a = b;
        for (int64_t c = 0; c < C; c++) a += w[c] * pk[c * PX_BLOCK + p];
        Y[m * HW + p] = relu_if(a, j->relu);
      }
    }
  }
  free(pk);
}

// Any other conv, one output row at a time (rows of all channels shared out
// between threads). Stride 2 reads its input row split into even and odd
// columns, so every kernel tap is a contiguous run.
// Valid output columns of one kernel column: 0 <= ow * sw + iw0 < W.
AB_INLINE void tap_range(int64_t iw0, int64_t sw, int64_t W, int64_t OW, int64_t* a, int64_t* b) {
  *a = iw0 < 0 ? (-iw0 + sw - 1) / sw : 0;
  *b = iw0 < W ? (W - 1 - iw0) / sw + 1 : 0;
  if (*b > OW) *b = OW;
}

AB_INLINE void conv_rows_any(void* ctx, int lo, int hi) {
  const conv_job* j = ctx;
  const int64_t MG = j->M / j->G, OW = j->OW, W = j->W, half = W / 2 + 2;
  float* ev = NULL;  // per kernel row: even columns, then odd
  if (j->sw == 2) {
    ev = malloc((size_t)half * 2 * (j->KH < 3 ? 3 : j->KH) * sizeof(float));
    if (!ev) return;
  }
  const int k33 = j->KH == 3 && j->KW == 3 && (j->sw == 1 || j->sw == 2);
  for (int r = lo; r < hi; r++) {
    const int64_t oh = r % j->OH, nm = r / j->OH, nn = nm / j->M, m = nm % j->M, g = m / MG;
    float* yr = j->Y + (nm * j->OH + oh) * OW;
    const float bias = j->B ? j->B[m] : 0.0f;
    for (int64_t i = 0; i < OW; i++) yr[i] = bias;
    for (int64_t c = 0; c < j->CG; c++) {
      const float* xi = j->X + ((nn * j->C + g * j->CG + c) * j->H) * W;
      const float* wk = j->Wt + ((m * j->CG + c) * j->KH) * j->KW;
      const float* rows[8] = {0};
      int all = j->KH <= 8;
      for (int64_t kh = 0; kh < j->KH && kh < 8; kh++) {
        const int64_t ih = oh * j->sh - j->pt + kh * j->dh;
        if (ih < 0 || ih >= j->H) all = 0;
        else rows[kh] = xi + ih * W;
      }
      if (j->sw == 2)
        for (int64_t kh = 0; kh < j->KH && kh < 8; kh++) {
          if (!rows[kh]) continue;
          float* e = ev + kh * 2 * half;
          float* o = e + half;
          for (int64_t i = 0; 2 * i < W; i++) e[i] = rows[kh][2 * i];
          for (int64_t i = 0; 2 * i + 1 < W; i++) o[i] = rows[kh][2 * i + 1];
        }
      if (k33 && all) {
        // 3x3, all rows inside: the nine taps in one pass where all columns
        // are inside, tap by tap at the edges; same order either way.
        const float* q[9];
        int64_t A = 0, B = OW, ta[3], tb[3];
        for (int kw = 0; kw < 3; kw++) {
          const int64_t iw0 = -j->pl + kw * j->dw;
          tap_range(iw0, j->sw, W, OW, &ta[kw], &tb[kw]);
          if (ta[kw] > A) A = ta[kw];
          if (tb[kw] < B) B = tb[kw];
          for (int kh = 0; kh < 3; kh++) {
            if (j->sw == 1) {
              q[kh * 3 + kw] = rows[kh] + iw0;
            } else {
              const float* e = ev + kh * 2 * half;
              q[kh * 3 + kw] = ((iw0 & 1) ? e + half : e) + ((iw0 & 1) ? (iw0 - 1) / 2 : iw0 / 2);
            }
          }
        }
        if (B < A) B = A;
        const float w0 = wk[0], w1 = wk[1], w2 = wk[2], w3 = wk[3], w4 = wk[4], w5 = wk[5], w6 = wk[6], w7 = wk[7],
                    w8 = wk[8];
        const float *q0 = q[0], *q1 = q[1], *q2 = q[2], *q3 = q[3], *q4 = q[4], *q5 = q[5], *q6 = q[6], *q7 = q[7],
                    *q8 = q[8];
        for (int64_t ow = A; ow < B; ow++) {
          float y = yr[ow];
          y += w0 * q0[ow]; y += w1 * q1[ow]; y += w2 * q2[ow];
          y += w3 * q3[ow]; y += w4 * q4[ow]; y += w5 * q5[ow];
          y += w6 * q6[ow]; y += w7 * q7[ow]; y += w8 * q8[ow];
          yr[ow] = y;
        }
        for (int64_t ow = 0; ow < OW; ow++) {
          if (ow == A) ow = B;
          if (ow >= OW) break;
          float y = yr[ow];
          for (int t = 0; t < 9; t++)
            if (ow >= ta[t % 3] && ow < tb[t % 3]) y += wk[t] * q[t][ow];
          yr[ow] = y;
        }
        continue;
      }
      for (int64_t kh = 0; kh < j->KH; kh++) {
        const int64_t ih = oh * j->sh - j->pt + kh * j->dh;
        if (ih < 0 || ih >= j->H) continue;
        const float* row = xi + ih * W;
        if (j->sw == 2 && kh >= 8) {
          for (int64_t i = 0; 2 * i < W; i++) ev[i] = row[2 * i];
          for (int64_t i = 0; 2 * i + 1 < W; i++) ev[half + i] = row[2 * i + 1];
        }
        const float* e = j->sw == 2 ? ev + (kh < 8 ? kh : 0) * 2 * half : NULL;
        for (int64_t kw = 0; kw < j->KW; kw++) {
          const float wv = wk[kh * j->KW + kw];
          const int64_t iw0 = -j->pl + kw * j->dw;
          int64_t a, b;
          tap_range(iw0, j->sw, W, OW, &a, &b);
          if (j->sw == 1) {
            for (int64_t ow = a; ow < b; ow++) yr[ow] += wv * row[ow + iw0];
          } else if (j->sw == 2) {
            // iw = 2 ow + iw0: even columns when iw0 is even, else odd.
            const float* s = (iw0 & 1) ? e + half : e;
            const int64_t off = (iw0 & 1) ? (iw0 - 1) / 2 : iw0 / 2;
            for (int64_t ow = a; ow < b; ow++) yr[ow] += wv * s[ow + off];
          } else {
            for (int64_t ow = a; ow < b; ow++) yr[ow] += wv * row[ow * j->sw + iw0];
          }
        }
      }
    }
    if (j->relu)
      for (int64_t i = 0; i < OW; i++) yr[i] = yr[i] > 0 ? yr[i] : 0;
  }
  free(ev);
}

static void conv_rows(void* ctx, int lo, int hi) { conv_rows_any(ctx, lo, hi); }
#ifdef AB_AVX2
AVX2 static void conv_rows_avx2(void* ctx, int lo, int hi) { conv_rows_any(ctx, lo, hi); }
#endif

static int conv(pool* pl_, const tens* x, const tens* w, const tens* b, const node* n, tens* y) {
  if (x->nd != 4 || w->nd != 4 || x->dtype || w->dtype) return -1;
  conv_job j;
  j.N = x->d[0]; j.C = x->d[1]; j.H = x->d[2]; j.W = x->d[3];
  j.M = w->d[0]; j.CG = w->d[1]; j.KH = w->d[2]; j.KW = w->d[3];
  j.G = n->a[A_GROUP].has ? n->a[A_GROUP].i : 1;
  j.sh = j.sw = j.dh = j.dw = 1;
  j.pt = j.pl = 0;
  j.relu = n->relu;
  j.tmp = NULL;
  int64_t pb = 0, pr = 0;
  if (n->a[A_STRIDES].has) { j.sh = n->a[A_STRIDES].v[0]; j.sw = n->a[A_STRIDES].v[1]; }
  if (n->a[A_DILATIONS].has) { j.dh = n->a[A_DILATIONS].v[0]; j.dw = n->a[A_DILATIONS].v[1]; }
  if (n->a[A_PADS].has) {
    j.pt = n->a[A_PADS].v[0]; j.pl = n->a[A_PADS].v[1];
    pb = n->a[A_PADS].v[2]; pr = n->a[A_PADS].v[3];
  }
  if (j.C != j.CG * j.G || j.M % j.G || j.sh < 1 || j.sw < 1) return -1;
  j.OH = (j.H + j.pt + pb - j.dh * (j.KH - 1) - 1) / j.sh + 1;
  j.OW = (j.W + j.pl + pr - j.dw * (j.KW - 1) - 1) / j.sw + 1;
  int64_t dy[4] = {j.N, j.M, j.OH, j.OW};
  if (j.OH <= 0 || j.OW <= 0 || !alloc_t(y, 0, 4, dy)) return -1;
  j.X = x->p; j.Wt = w->p; j.B = b ? b->p : NULL; j.Y = y->p;
  int dense1 = j.G == 1 && j.KH == 1 && j.KW == 1 && j.sh == 1 && j.sw == 1 &&
               j.pt == 0 && j.pl == 0 && pb == 0 && pr == 0;
  if (dense1) {
    const int64_t units = j.N * ((j.H * j.W + PX_BLOCK - 1) / PX_BLOCK);
    pool_run(pl_, conv1x1_px, &j, (int)units, 16);
  } else {
    const int64_t rows = j.N * j.M * j.OH, row_work = j.CG * j.KH * j.KW * j.OW;
    const int chunk = (int)(row_work >= 8192 ? 1 : 8192 / (row_work > 0 ? row_work : 1));
#ifdef AB_AVX2
    pool_run(pl_, has_avx2() ? conv_rows_avx2 : conv_rows, &j, (int)rows, chunk);
#else
    pool_run(pl_, conv_rows, &j, (int)rows, chunk);
#endif
  }
  return 0;
}

static int pool2d(int op, const tens* x, const node* n, tens* y) {
  if (x->nd != 4 || x->dtype) return -1;
  int64_t N = x->d[0], C = x->d[1], H = x->d[2], W = x->d[3];
  int64_t kh = n->a[A_KERNEL].v[0], kw = n->a[A_KERNEL].v[1];
  int64_t sh = kh, sw = kw, pt = 0, pl = 0, pb = 0, pr = 0;
  if (n->a[A_STRIDES].has) { sh = n->a[A_STRIDES].v[0]; sw = n->a[A_STRIDES].v[1]; }
  if (n->a[A_PADS].has) {
    pt = n->a[A_PADS].v[0]; pl = n->a[A_PADS].v[1];
    pb = n->a[A_PADS].v[2]; pr = n->a[A_PADS].v[3];
  }
  int ceil_mode = n->a[A_CEIL].has && n->a[A_CEIL].i;
  int count_pad = n->a[A_COUNT_PAD].has && n->a[A_COUNT_PAD].i;
  int64_t OH = ceil_mode ? (H + pt + pb - kh + sh - 1) / sh + 1 : (H + pt + pb - kh) / sh + 1;
  int64_t OW = ceil_mode ? (W + pl + pr - kw + sw - 1) / sw + 1 : (W + pl + pr - kw) / sw + 1;
  int64_t dy[4] = {N, C, OH, OW};
  if (OH <= 0 || OW <= 0 || !alloc_t(y, 0, 4, dy)) return -1;
  const float* X = x->p;
  float* Y = y->p;
  for (int64_t c = 0; c < N * C; c++)
    for (int64_t oh = 0; oh < OH; oh++)
      for (int64_t ow = 0; ow < OW; ow++) {
        float acc = op == OP_MAXPOOL ? -INFINITY : 0.0f;
        int cnt = 0;
        for (int64_t i = 0; i < kh; i++)
          for (int64_t j = 0; j < kw; j++) {
            int64_t ih = oh * sh - pt + i, iw = ow * sw - pl + j;
            if (ih < 0 || ih >= H || iw < 0 || iw >= W) {
              if (count_pad && ih < H + pb && iw < W + pr) cnt++;
              continue;
            }
            float v = X[(c * H + ih) * W + iw];
            if (op == OP_MAXPOOL) acc = v > acc ? v : acc;
            else acc += v;
            cnt++;
          }
        Y[(c * OH + oh) * OW + ow] = op == OP_MAXPOOL ? acc : (cnt ? acc / cnt : 0.0f);
      }
  return 0;
}

// y = alpha * A' B' + beta * C, A' = A or A^T (2D).
static int gemm(const tens* a, const tens* b, const tens* c, const node* n, tens* y) {
  if (a->nd != 2 || b->nd != 2 || a->dtype || b->dtype) return -1;
  int ta = n->a[A_TRANS_A].has && n->a[A_TRANS_A].i;
  int tb = n->a[A_TRANS_B].has && n->a[A_TRANS_B].i;
  float al = n->a[A_ALPHA].has ? n->a[A_ALPHA].f : 1.0f;
  float be = n->a[A_BETA].has ? n->a[A_BETA].f : 1.0f;
  int64_t M = ta ? a->d[1] : a->d[0], K = ta ? a->d[0] : a->d[1];
  int64_t K2 = tb ? b->d[1] : b->d[0], N = tb ? b->d[0] : b->d[1];
  if (K != K2) return -1;
  int64_t dy[2] = {M, N};
  if (!alloc_t(y, 0, 2, dy)) return -1;
  const float* A = a->p;
  const float* B = b->p;
  float* Y = y->p;
  for (int64_t i = 0; i < M; i++)
    for (int64_t j = 0; j < N; j++) {
      float s = 0;
      for (int64_t k = 0; k < K; k++) {
        float av = ta ? A[k * M + i] : A[i * K + k];
        float bv = tb ? B[j * K + k] : B[k * N + j];
        s += av * bv;
      }
      float cv = 0;
      if (c) {
        if (c->nd == 1) cv = ((float*)c->p)[c->d[0] == 1 ? 0 : j];
        else if (c->nd == 2) cv = ((float*)c->p)[(c->d[0] == 1 ? 0 : i) * c->d[1] + (c->d[1] == 1 ? 0 : j)];
        else cv = ((float*)c->p)[0];
      }
      Y[i * N + j] = al * s + be * cv;
    }
  return 0;
}

// Batched matmul with broadcast over leading dims.
static int matmul(const tens* a, const tens* b, tens* y) {
  if (a->dtype || b->dtype || a->nd < 2 || b->nd < 2) return -1;
  int64_t M = a->d[a->nd - 2], K = a->d[a->nd - 1];
  int64_t K2 = b->d[b->nd - 2], N = b->d[b->nd - 1];
  if (K != K2) return -1;
  int nb = (a->nd > b->nd ? a->nd : b->nd) - 2;
  int64_t ba[MAXD], bb[MAXD], dy[MAXD];
  for (int i = 0; i < nb; i++) {
    int ia = i - (nb - (a->nd - 2)), ib = i - (nb - (b->nd - 2));
    ba[i] = ia >= 0 ? a->d[ia] : 1;
    bb[i] = ib >= 0 ? b->d[ib] : 1;
    if (ba[i] != bb[i] && ba[i] != 1 && bb[i] != 1) return -1;
    dy[i] = ba[i] > bb[i] ? ba[i] : bb[i];
  }
  dy[nb] = M;
  dy[nb + 1] = N;
  if (!alloc_t(y, 0, nb + 2, dy)) return -1;
  int64_t batches = 1;
  for (int i = 0; i < nb; i++) batches *= dy[i];
  int64_t idx[MAXD] = {0};
  for (int64_t t = 0; t < batches; t++) {
    int64_t oa = 0, ob = 0, sa = 1, sb = 1;
    for (int i = nb - 1; i >= 0; i--) {
      oa += (ba[i] == 1 ? 0 : idx[i]) * sa;
      ob += (bb[i] == 1 ? 0 : idx[i]) * sb;
      sa *= ba[i];
      sb *= bb[i];
    }
    const float* A = (const float*)a->p + oa * M * K;
    const float* B = (const float*)b->p + ob * K * N;
    float* Y = (float*)y->p + t * M * N;
    for (int64_t i = 0; i < M; i++) {
      float* yr = Y + i * N;
      for (int64_t j = 0; j < N; j++) yr[j] = 0;
      for (int64_t k = 0; k < K; k++) {
        float av = A[i * K + k];
        const float* br = B + k * N;
        for (int64_t j = 0; j < N; j++) yr[j] += av * br[j];
      }
    }
    for (int i = nb - 1; i >= 0; i--) {
      if (++idx[i] < dy[i]) break;
      idx[i] = 0;
    }
  }
  return 0;
}

static int softmax(const tens* x, const node* n, tens* y) {
  if (x->dtype) return -1;
  int ax = norm_axis(n->a[A_AXIS].has ? n->a[A_AXIS].i : -1, x->nd);
  if (!alloc_t(y, 0, x->nd, x->d)) return -1;
  int64_t inner = 1, outer = 1, L = x->d[ax];
  for (int i = ax + 1; i < x->nd; i++) inner *= x->d[i];
  for (int i = 0; i < ax; i++) outer *= x->d[i];
  const float* X = x->p;
  float* Y = y->p;
  for (int64_t o = 0; o < outer; o++)
    for (int64_t in = 0; in < inner; in++) {
      const float* xr = X + o * L * inner + in;
      float* yr = Y + o * L * inner + in;
      float mx = -INFINITY, s = 0;
      for (int64_t k = 0; k < L; k++) mx = xr[k * inner] > mx ? xr[k * inner] : mx;
      for (int64_t k = 0; k < L; k++) s += (yr[k * inner] = expf(xr[k * inner] - mx));
      for (int64_t k = 0; k < L; k++) yr[k * inner] /= s;
    }
  return 0;
}

static int layernorm(const tens* x, const tens* sc, const tens* bi, const node* n, tens* y) {
  if (x->dtype) return -1;
  int ax = norm_axis(n->a[A_AXIS].has ? n->a[A_AXIS].i : -1, x->nd);
  float eps = n->a[A_EPS].has ? n->a[A_EPS].f : 1e-5f;
  if (!alloc_t(y, 0, x->nd, x->d)) return -1;
  int64_t L = 1, outer = 1;
  for (int i = ax; i < x->nd; i++) L *= x->d[i];
  for (int i = 0; i < ax; i++) outer *= x->d[i];
  const float* X = x->p;
  float* Y = y->p;
  for (int64_t o = 0; o < outer; o++) {
    const float* xr = X + o * L;
    float* yr = Y + o * L;
    double mu = 0, var = 0;
    for (int64_t k = 0; k < L; k++) mu += xr[k];
    mu /= L;
    for (int64_t k = 0; k < L; k++) var += (xr[k] - mu) * (xr[k] - mu);
    var /= L;
    float inv = (float)(1.0 / sqrt(var + eps));
    for (int64_t k = 0; k < L; k++) {
      float v = (float)(xr[k] - mu) * inv;
      if (sc) v *= ((float*)sc->p)[k];
      if (bi) v += ((float*)bi->p)[k];
      yr[k] = v;
    }
  }
  return 0;
}

static int read_axes(const node* n, model* m, int idx, int64_t* axes, int* na) {
  *na = 0;
  if (n->a[A_AXES].has) {
    *na = n->a[A_AXES].n;
    for (int i = 0; i < *na; i++) axes[i] = n->a[A_AXES].v[i];
    return 0;
  }
  const tens* t = n->n_in > idx ? in_t(m, n->in[idx]) : NULL;
  if (!t) return 0;
  *na = (int)numel(t);
  if (*na > MAXD) return -1;
  for (int i = 0; i < *na; i++) axes[i] = ival(t, i);
  return 0;
}

static int reducemean(const tens* x, const node* n, model* m, tens* y) {
  if (x->dtype) return -1;
  int64_t axes[MAXD];
  int na;
  if (read_axes(n, m, 1, axes, &na)) return -1;
  int keep = n->a[A_KEEPDIMS].has ? (int)n->a[A_KEEPDIMS].i : 1;
  int red[MAXD] = {0};
  if (na == 0)
    for (int i = 0; i < x->nd; i++) red[i] = 1;
  for (int i = 0; i < na; i++) red[norm_axis(axes[i], x->nd)] = 1;
  int64_t dk[MAXD];
  for (int i = 0; i < x->nd; i++) dk[i] = red[i] ? 1 : x->d[i];
  tens full;
  if (!alloc_t(&full, 0, x->nd, dk)) return -1;
  int64_t nout = numel(&full), cnt = numel(x) / (nout ? nout : 1);
  float* acc = full.p;
  for (int64_t i = 0; i < nout; i++) acc[i] = 0;
  int64_t idx[MAXD] = {0}, len = numel(x);
  const float* X = x->p;
  for (int64_t k = 0; k < len; k++) {
    int64_t o = 0;
    for (int i = 0; i < x->nd; i++) o = o * dk[i] + (red[i] ? 0 : idx[i]);
    acc[o] += X[k];
    for (int i = x->nd - 1; i >= 0; i--) {
      if (++idx[i] < x->d[i]) break;
      idx[i] = 0;
    }
  }
  for (int64_t i = 0; i < nout; i++) acc[i] /= (float)cnt;
  if (keep) {
    *y = full;
    return 0;
  }
  int64_t dy[MAXD];
  int nd = 0;
  for (int i = 0; i < x->nd; i++)
    if (!red[i]) dy[nd++] = x->d[i];
  y->dtype = 0;
  y->nd = nd;
  for (int i = 0; i < nd; i++) y->d[i] = dy[i];
  y->p = full.p;
  y->owned = 1;
  return 0;
}

static int transpose(const tens* x, const node* n, tens* y) {
  int nd = x->nd, perm[MAXD];
  for (int i = 0; i < nd; i++) perm[i] = n->a[A_PERM].has ? (int)n->a[A_PERM].v[i] : nd - 1 - i;
  int64_t dy[MAXD], sx[MAXD], acc = 1;
  for (int i = nd - 1; i >= 0; i--) {
    sx[i] = acc;
    acc *= x->d[i];
  }
  for (int i = 0; i < nd; i++) dy[i] = x->d[perm[i]];
  if (!alloc_t(y, x->dtype, nd, dy)) return -1;
  int64_t len = numel(y), idx[MAXD] = {0};
  size_t es = x->dtype ? 8 : 4;
  for (int64_t k = 0; k < len; k++) {
    int64_t o = 0;
    for (int i = 0; i < nd; i++) o += idx[i] * sx[perm[i]];
    memcpy((char*)y->p + k * es, (const char*)x->p + o * es, es);
    for (int i = nd - 1; i >= 0; i--) {
      if (++idx[i] < dy[i]) break;
      idx[i] = 0;
    }
  }
  return 0;
}

// y = x with dims d; takes x's buffer instead of copying when x dies here (own).
static int copy_shape(const tens* x, int nd, const int64_t* d, tens* y, tens* own) {
  int64_t n = 1;
  for (int i = 0; i < nd; i++) n *= d[i];
  if (n != numel(x)) return -1;
  if (own && own == x && own->owned) {
    int64_t dd[MAXD];
    for (int i = 0; i < nd; i++) dd[i] = d[i];  // d may point into own
    *y = *own;
    memset(own, 0, sizeof(*own));
    y->nd = nd;
    for (int i = 0; i < nd; i++) y->d[i] = dd[i];
    return 0;
  }
  if (!alloc_t(y, x->dtype, nd, d)) return -1;
  memcpy(y->p, x->p, (size_t)n * (x->dtype ? 8 : 4));
  return 0;
}

static int reshape(const tens* x, const tens* s, tens* y, tens* own) {
  int nd = (int)numel(s);
  if (nd > MAXD) return -1;
  int64_t d[MAXD], known = 1;
  int neg = -1;
  for (int i = 0; i < nd; i++) {
    d[i] = ival(s, i);
    if (d[i] == 0) d[i] = x->d[i];
    if (d[i] == -1) neg = i;
    else known *= d[i];
  }
  if (neg >= 0) d[neg] = known ? numel(x) / known : 0;
  return copy_shape(x, nd, d, y, own);
}

static int squeeze(int op, const tens* x, const node* n, model* m, tens* y, tens* own) {
  int64_t axes[MAXD];
  int na;
  if (read_axes(n, m, 1, axes, &na)) return -1;
  int64_t d[MAXD];
  int nd = 0;
  if (op == OP_SQUEEZE) {
    int drop[MAXD] = {0};
    for (int i = 0; i < na; i++) drop[norm_axis(axes[i], x->nd)] = 1;
    for (int i = 0; i < x->nd; i++)
      if (!(na ? drop[i] : x->d[i] == 1)) d[nd++] = x->d[i];
  } else {
    int out_nd = x->nd + na, ins[MAXD] = {0};
    if (out_nd > MAXD) return -1;
    for (int i = 0; i < na; i++) ins[norm_axis(axes[i], out_nd)] = 1;
    int j = 0;
    for (int i = 0; i < out_nd; i++) d[nd++] = ins[i] ? 1 : x->d[j++];
  }
  return copy_shape(x, nd, d, y, own);
}

static int slice(const tens* x, const node* n, model* m, tens* y) {
  const tens* ts = in_t(m, n->in[1]);
  const tens* te = in_t(m, n->in[2]);
  const tens* ta = n->n_in > 3 ? in_t(m, n->in[3]) : NULL;
  const tens* tp = n->n_in > 4 ? in_t(m, n->in[4]) : NULL;
  if (!ts || !te) return -1;
  int64_t st[MAXD], en[MAXD], sp[MAXD];
  for (int i = 0; i < x->nd; i++) {
    st[i] = 0;
    en[i] = x->d[i];
    sp[i] = 1;
  }
  int64_t k = numel(ts);
  for (int64_t i = 0; i < k; i++) {
    int ax = norm_axis(ta ? ival(ta, i) : i, x->nd);
    int64_t D = x->d[ax], s = ival(ts, i), e = ival(te, i), p = tp ? ival(tp, i) : 1;
    if (s < 0) s += D;
    if (e < 0) e += D;
    if (p > 0) {
      s = s < 0 ? 0 : (s > D ? D : s);
      e = e < 0 ? 0 : (e > D ? D : e);
    } else {
      s = s < 0 ? -1 : (s > D - 1 ? D - 1 : s);
      e = e < -1 ? -1 : (e > D - 1 ? D - 1 : e);
    }
    st[ax] = s;
    en[ax] = e;
    sp[ax] = p;
  }
  int64_t d[MAXD];
  for (int i = 0; i < x->nd; i++) {
    int64_t len = sp[i] > 0 ? (en[i] - st[i] + sp[i] - 1) / sp[i] : (st[i] - en[i] - sp[i] - 1) / -sp[i];
    d[i] = len > 0 ? len : 0;
  }
  if (!alloc_t(y, x->dtype, x->nd, d)) return -1;
  int64_t sx[MAXD], acc = 1;
  for (int i = x->nd - 1; i >= 0; i--) {
    sx[i] = acc;
    acc *= x->d[i];
  }
  int64_t len = numel(y), idx[MAXD] = {0};
  size_t es = x->dtype ? 8 : 4;
  for (int64_t q = 0; q < len; q++) {
    int64_t o = 0;
    for (int i = 0; i < x->nd; i++) o += (st[i] + idx[i] * sp[i]) * sx[i];
    memcpy((char*)y->p + q * es, (const char*)x->p + o * es, es);
    for (int i = x->nd - 1; i >= 0; i--) {
      if (++idx[i] < d[i]) break;
      idx[i] = 0;
    }
  }
  return 0;
}

static int concat(const node* n, model* m, tens* y) {
  const tens* first = in_t(m, n->in[0]);
  if (!first) return -1;
  int nd = first->nd, ax = norm_axis(n->a[A_AXIS].i, nd);
  int64_t d[MAXD];
  for (int i = 0; i < nd; i++) d[i] = first->d[i];
  d[ax] = 0;
  for (int k = 0; k < n->n_in; k++) {
    const tens* t = in_t(m, n->in[k]);
    if (!t || t->nd != nd || t->dtype != first->dtype) return -1;
    d[ax] += t->d[ax];
  }
  if (!alloc_t(y, first->dtype, nd, d)) return -1;
  int64_t outer = 1, inner = 1;
  for (int i = 0; i < ax; i++) outer *= d[i];
  for (int i = ax + 1; i < nd; i++) inner *= d[i];
  size_t es = first->dtype ? 8 : 4;
  char* Y = y->p;
  for (int64_t o = 0; o < outer; o++)
    for (int k = 0; k < n->n_in; k++) {
      const tens* t = in_t(m, n->in[k]);
      size_t chunk = (size_t)(t->d[ax] * inner) * es;
      memcpy(Y, (const char*)t->p + o * chunk, chunk);
      Y += chunk;
    }
  return 0;
}

static int gather(const tens* x, const tens* ix, const node* n, tens* y) {
  if (!ix->dtype) return -1;
  int ax = norm_axis(n->a[A_AXIS].has ? n->a[A_AXIS].i : 0, x->nd);
  int64_t ni = numel(ix), d[MAXD];
  int nd = 0;
  for (int i = 0; i < ax; i++) d[nd++] = x->d[i];
  for (int i = 0; i < ix->nd; i++) d[nd++] = ix->d[i];
  for (int i = ax + 1; i < x->nd; i++) d[nd++] = x->d[i];
  if (nd > MAXD || !alloc_t(y, x->dtype, nd, d)) return -1;
  int64_t outer = 1, inner = 1, D = x->d[ax];
  for (int i = 0; i < ax; i++) outer *= x->d[i];
  for (int i = ax + 1; i < x->nd; i++) inner *= x->d[i];
  size_t es = x->dtype ? 8 : 4;
  char* Y = y->p;
  for (int64_t o = 0; o < outer; o++)
    for (int64_t k = 0; k < ni; k++) {
      int64_t j = ((int64_t*)ix->p)[k];
      if (j < 0) j += D;
      if (j < 0 || j >= D) return -1;
      memcpy(Y, (const char*)x->p + ((o * D + j) * inner) * es, (size_t)inner * es);
      Y += inner * es;
    }
  return 0;
}

static void upsample_rows(void* ctx, int lo, int hi) {
  const flat_job* j = (const flat_job*)ctx;
  const int64_t W = j->W, fh = j->fh, fw = j->fw, OW = W * fw;
  for (int64_t r = lo; r < hi; r++) {
    const float* xr = j->a + r * W;
    float* yr = j->y + r * fh * OW;
    if (fw == 2)
      for (int64_t i = 0; i < W; i++) yr[2 * i] = yr[2 * i + 1] = xr[i];
    else
      for (int64_t i = 0; i < OW; i++) yr[i] = xr[i / fw];
    for (int64_t k = 1; k < fh; k++) memcpy(yr + k * OW, yr, (size_t)OW * sizeof(float));
  }
}

// Nearest-neighbour upsampling of NCHW by integer factors (strides).
static int upsample(const tens* x, const node* n, tens* y) {
  if (x->nd != 4 || x->dtype || !n->a[A_STRIDES].has || n->a[A_STRIDES].n != 2) return -1;
  const int64_t fh = n->a[A_STRIDES].v[0], fw = n->a[A_STRIDES].v[1];
  if (fh < 1 || fw < 1) return -1;
  const int64_t H = x->d[2], W = x->d[3], OW = W * fw;
  int64_t d[4] = {x->d[0], x->d[1], H * fh, OW};
  if (!alloc_t(y, 0, 4, d)) return -1;
  flat_job j = {x->p, NULL, y->p, 0, W, fh, fw};
  pool_run(run->pool, upsample_rows, &j, (int)(x->d[0] * x->d[1] * H), 64);
  return 0;
}

// Input i's tensor when this node (k) is its last use and nothing else holds
// it: an op that only relabels dims may take its buffer.
static tens* dying(model* m, const node* n, int k, int i) {
  const int id = n->in[i];
  if (id < 0 || id == m->output || m->inits[id].dtype >= 0 || m->last_use[id] != k) return NULL;
  for (int j = 0; j < n->n_in; j++)
    if (j != i && n->in[j] == id) return NULL;
  return m->vals[id].p ? &m->vals[id] : NULL;
}

static int run_node(model* m, const node* n, int k) {
  const tens* x = in_t(m, n->in[0]);
  tens* y = &m->vals[n->out[0]];
  free_t(y);
  if (!x && n->op != OP_CONCAT) return -1;
  switch (n->op) {
    case OP_CONV: return conv(m->pool, x, in_t(m, n->in[1]), n->n_in > 2 ? in_t(m, n->in[2]) : NULL, n, y);
    case OP_ADD: case OP_SUB: case OP_MUL: case OP_DIV: case OP_POW: {
      const tens* b = in_t(m, n->in[1]);
      if (b && n->op == OP_ADD && !x->dtype && !b->dtype && x->nd == b->nd &&
          !memcmp(x->d, b->d, (size_t)x->nd * sizeof(int64_t))) {
        if (!alloc_t(y, 0, x->nd, x->d)) return -1;
        const float *A = x->p, *B = b->p;
        float* Y = y->p;
        const int64_t len = numel(y);
        for (int64_t i = add_threads(m->pool, A, B, Y, len, n->relu); i < len; i++) Y[i] = relu_if(A[i] + B[i], n->relu);
        return 0;
      }
      if (!b || binop(n->op, x, b, y)) return -1;
      if (n->relu && !y->dtype) {
        float* v = y->p;
        for (int64_t i = 0, len = numel(y); i < len; i++) v[i] = v[i] > 0 ? v[i] : 0;
      }
      return 0;
    }
    case OP_UPSAMPLE: return upsample(x, n, y);
    case OP_MOVE: return copy_shape(x, x->nd, x->d, y, dying(m, n, k, 0));
    case OP_ERF: case OP_RELU: case OP_SIGMOID: case OP_CLIP: case OP_SQRT: case OP_HARDSIGMOID:
      return unop(n->op, x, y, n, m);
    case OP_SOFTMAX: return softmax(x, n, y);
    case OP_LAYERNORM:
      return layernorm(x, n->n_in > 1 ? in_t(m, n->in[1]) : NULL, n->n_in > 2 ? in_t(m, n->in[2]) : NULL, n, y);
    case OP_REDUCEMEAN: return reducemean(x, n, m, y);
    case OP_GEMM: return gemm(x, in_t(m, n->in[1]), n->n_in > 2 ? in_t(m, n->in[2]) : NULL, n, y);
    case OP_MATMUL: return matmul(x, in_t(m, n->in[1]), y);
    case OP_TRANSPOSE: return transpose(x, n, y);
    case OP_RESHAPE: {
      const tens* s = in_t(m, n->in[1]);
      return s ? reshape(x, s, y, dying(m, n, k, 0)) : -1;
    }
    case OP_SLICE: return slice(x, n, m, y);
    case OP_SQUEEZE: case OP_UNSQUEEZE: return squeeze(n->op, x, n, m, y, dying(m, n, k, 0));
    case OP_CONCAT: return concat(n, m, y);
    case OP_GATHER: {
      const tens* ix = in_t(m, n->in[1]);
      return ix ? gather(x, ix, n, y) : -1;
    }
    case OP_SHAPE: {
      int64_t d1[1] = {x->nd};
      if (!alloc_t(y, 1, 1, d1)) return -1;
      for (int i = 0; i < x->nd; i++) ((int64_t*)y->p)[i] = x->d[i];
      return 0;
    }
    case OP_MAXPOOL: case OP_AVGPOOL: return pool2d(n->op, x, n, y);
    case OP_IDENTITY: return copy_shape(x, x->nd, x->d, y, dying(m, n, k, 0));
  }
  return -1;
}

// Runs the model on its n float inputs (input k has shape nds[k] dims, the
// dims of all inputs back to back in dims). On success returns 0 and points
// *out at the output (valid until the next run or abnn_free).
static int run_n(model* m, int n, const float* const* inputs, const int* nds,
                 const int64_t* dims, const float** out, int* out_nd,
                 int64_t* out_dims) {
  if (!m || n != m->n_inputs) return -1;
  for (int i = 0; i < m->n_values; i++) free_t(&m->vals[i]);
  for (int k = 0, at = 0; k < n; at += nds[k], k++) {
    if (nds[k] < 0 || nds[k] > MAXD) return -1;
    tens* in = &m->vals[m->inputs[k]];
    if (!alloc_t(in, 0, nds[k], dims + at)) return -1;
    memcpy(in->p, inputs[k], (size_t)numel(in) * 4);
  }
  for (int k = 0; k < m->n_nodes; k++) {
    const node* n = &m->nodes[k];
    if (run_node(m, n, k) != 0) return -(k + 2);
    for (int i = 0; i < n->n_in; i++) {
      int id = n->in[i];
      if (id >= 0 && id != m->output && m->last_use[id] == k && m->inits[id].dtype < 0)
        free_t(&m->vals[id]);
    }
  }
  tens* o = &m->vals[m->output];
  if (!o->p || o->dtype) return -1;
  *out = o->p;
  *out_nd = o->nd;
  for (int i = 0; i < o->nd; i++) out_dims[i] = o->d[i];
  return 0;
}

AB_EXPORT int abnn_run_n(model* m, int n, const float* const* inputs, const int* nds,
                         const int64_t* dims, const float** out, int* out_nd,
                         int64_t* out_dims) {
  run = m;
  const int rc = run_n(m, n, inputs, nds, dims, out, out_nd, out_dims);
  run = NULL;
  return rc;
}

// One-input form of abnn_run_n.
AB_EXPORT int abnn_run(model* m, const float* input, int nd, const int64_t* dims,
                       const float** out, int* out_nd, int64_t* out_dims) {
  return abnn_run_n(m, 1, &input, &nd, dims, out, out_nd, out_dims);
}

// ---- ink line rasteriser (the recognizer's input) ----

// Draws polylines (pixel coordinates; stroke k = points [starts[k],
// starts[k+1]) ) with round caps and anti-aliased edges into a 3 x H x W input
// laid out like training: paper 1, ink -1.
// Max-coverage of the round-capped polylines into cov[H*W] (0 paper .. 1 ink).
void abnn_raster_cov(const float* xy, const int32_t* starts, int n_strokes, int n_points,
                     float lw, int W, int H, float* cov) {
  const float r = lw * 0.5f;
  for (int s = 0; s < n_strokes; s++) {
    int a = starts[s], b = s + 1 < n_strokes ? starts[s + 1] : n_points;
    if (b <= a) continue;
    for (int i = a; i < b; i++) {
      float ax = xy[2 * i], ay = xy[2 * i + 1];
      float bx = i + 1 < b ? xy[2 * i + 2] : ax, by = i + 1 < b ? xy[2 * i + 3] : ay;
      int x0 = (int)floorf(fminf(ax, bx) - r - 1), x1 = (int)ceilf(fmaxf(ax, bx) + r + 1);
      int y0 = (int)floorf(fminf(ay, by) - r - 1), y1 = (int)ceilf(fmaxf(ay, by) + r + 1);
      if (x0 < 0) x0 = 0;
      if (y0 < 0) y0 = 0;
      if (x1 > W - 1) x1 = W - 1;
      if (y1 > H - 1) y1 = H - 1;
      float dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy;
      for (int y = y0; y <= y1; y++)
        for (int x = x0; x <= x1; x++) {
          float px = x + 0.5f - ax, py = y + 0.5f - ay;
          float t = l2 > 0 ? (px * dx + py * dy) / l2 : 0;
          t = t < 0 ? 0 : (t > 1 ? 1 : t);
          float ex = px - t * dx, ey = py - t * dy;
          float c = r + 0.5f - sqrtf(ex * ex + ey * ey);
          c = c < 0 ? 0 : (c > 1 ? 1 : c);
          float* q = &cov[y * W + x];
          if (c > *q) *q = c;
        }
    }
  }
}

AB_EXPORT void abnn_raster(const float* xy, const int32_t* starts, int n_strokes,
                           int n_points, float lw, int W, int H, float* out) {
  float* cov = calloc((size_t)W * H, sizeof(float));
  if (!cov) return;
  abnn_raster_cov(xy, starts, n_strokes, n_points, lw, W, H, cov);
  for (int ch = 0; ch < 3; ch++)
    for (int i = 0; i < W * H; i++) out[ch * W * H + i] = 1.0f - 2.0f * cov[i];
  free(cov);
}

// [fn] over [0, total) on the model's threads, or on new ones without a
// model; photo_trace.c.
void abnn_parallel(void* m, job_fn fn, void* ctx, int total, int chunk) {
  if (m) {
    pool_run(((model*)m)->pool, fn, ctx, total, chunk);
    return;
  }
  pool* p = pool_new(core_count());
  pool_run(p, fn, ctx, total, chunk);
  pool_free(p);
}

// ---- ink segmentation (photo to ink, lib/features/canvas/data/photo_ink) ----

// Rows a0 + [lo, hi) of a tile at (xc, yc): the best class of each sub-pixel.
typedef struct {
  const float* out;
  uint8_t* cls;
  int w, h, tw, th, xc, yc, b0, b1, mid, a0;
} cls_job;

static void classes_rows(void* ctx, int lo, int hi) {
  const cls_job* j = (const cls_job*)ctx;
  const size_t pl = (size_t)j->th * j->tw;
  const int b1 = j->b1 < j->w - j->xc ? j->b1 : j->w - j->xc;
  for (int yy = j->a0 + lo; yy < j->a0 + hi && j->yc + yy < j->h; yy++)
    for (int s = 0; s < 4; s++) {
      const float* q = j->out + s * pl + (size_t)yy * j->tw;
      const float *p1 = q + 4 * pl, *p2 = q + 8 * pl, *pm = q + 12 * pl;
      uint8_t* o = j->cls + (size_t)(2 * (j->yc + yy) + (s >> 1)) * 2 * j->w + 2 * j->xc + (s & 1);
      for (int x = j->b0; x < b1; x++) {
        const float p0 = q[x], v1 = p1[x], v2 = p2[x];
        const int one = v1 > p0, two = v2 > (one ? v1 : p0);
        o[2 * x] = (uint8_t)((two ? 2 : one) | (j->mid && pm[x] > 0 ? 4 : 0));
      }
    }
}

// Runs the ink net on an RGB picture (planes r, g, b of w x h, 0..255) in
// tiles of up to 768 with 64 px overlap (each keeps its middle), edges replicated to
// a multiple of 16. Writes the class of every pixel at twice the size, cls
// (2w x 2h: 0 paper, 1 ink, 2 highlighter), from the net's 12 outputs
// (class c, sub-pixel dy dx in channel 4c + 2dy + dx); a model with 4 more
// also marks the pen lines' centres, as bit 4. Returns 0 on success.
AB_EXPORT int abnn_inkseg(model* m, const float* r, const float* g, const float* b, int w, int h,
                          uint8_t* cls) {
  enum { P = 16, T = 768, OV = 64 };
  if (!m || w < 1 || h < 1) return -1;
  const int W2 = (w + P - 1) / P * P, H2 = (h + P - 1) / P * P;
  // As few tiles as T allows, then no bigger than they need to be.
  const int nx = W2 <= T ? 1 : (W2 - 2 * OV + T - 2 * OV - 1) / (T - 2 * OV);
  const int ny = H2 <= T ? 1 : (H2 - 2 * OV + T - 2 * OV - 1) / (T - 2 * OV);
  const int stepx = ((W2 - 2 * OV + nx - 1) / nx + P - 1) / P * P, stepy = ((H2 - 2 * OV + ny - 1) / ny + P - 1) / P * P;
  const int tw = nx == 1 ? W2 : stepx + 2 * OV, th = ny == 1 ? H2 : stepy + 2 * OV;
  float* in = malloc((size_t)3 * th * tw * sizeof(float));
  if (!in) return -1;
  const float* planes[3] = {r, g, b};
  int rc = 0;
  for (int ty = 0; ty < ny; ty++) {
    for (int tx = 0; tx < nx; tx++) {
      const int yc = ty * stepy < H2 - th ? ty * stepy : H2 - th, xc = tx * stepx < W2 - tw ? tx * stepx : W2 - tw;
      for (int ch = 0; ch < 3; ch++)
        for (int yy = 0; yy < th; yy++) {
          const int sy = yc + yy < h ? yc + yy : h - 1;
          const float* src = planes[ch] + (size_t)sy * w;
          float* dst = in + ((size_t)ch * th + yy) * tw;
          for (int xx = 0; xx < tw; xx++) {
            const int sx = xc + xx < w ? xc + xx : w - 1;
            dst[xx] = (src[sx] / 255.0f - 0.5f) / 0.25f;
          }
        }
      const int64_t dims[4] = {1, 3, th, tw};
      const float* out;
      int nd;
      int64_t od[MAXD];
      if (abnn_run(m, in, 4, dims, &out, &nd, od) != 0 || nd != 4 || (od[1] != 12 && od[1] != 16) || od[2] != th ||
          od[3] != tw) {
        rc = -2;
        goto done;
      }
      const int a0 = yc == 0 ? 0 : OV, a1 = yc + th >= H2 ? th : th - OV;
      const int b0 = xc == 0 ? 0 : OV, b1 = xc + tw >= W2 ? tw : tw - OV;
      cls_job cj = {out, cls, w, h, tw, th, xc, yc, b0, b1, od[1] == 16, a0};
      pool_run(m->pool, classes_rows, &cj, a1 - a0, 16);
    }
  }
done:
  free(in);
  return rc;
}
