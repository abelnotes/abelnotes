// Encryption of the app's files on this device: XChaCha20-Poly1305
// (RFC 8439, draft-irtf-cfrg-xchacha), one call per segment of a file.
// Format and reasons: lib/core/vault/README.md.
//
// The key lives here, once per process, so every Dart isolate (and every
// window of the Android app) shares it without it being passed around.
// No secret-dependent branch or table index anywhere below.
#include <stdint.h>
#include <string.h>

#ifdef _WIN32
#define CE_EXPORT __declspec(dllexport)
#else
#define CE_EXPORT __attribute__((visibility("default")))
#endif

#define ROTL(v, n) (((v) << (n)) | ((v) >> (32 - (n))))
#define LANES 8

static uint32_t rd32(const uint8_t* p) {
  return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24;
}
static void wr32(uint8_t* p, uint32_t v) {
  p[0] = (uint8_t)v;
  p[1] = (uint8_t)(v >> 8);
  p[2] = (uint8_t)(v >> 16);
  p[3] = (uint8_t)(v >> 24);
}
static void wipe(void* p, size_t n) {
  volatile uint8_t* v = (volatile uint8_t*)p;
  while (n--) *v++ = 0;
}

#define QR(a, b, c, d)                   \
  a += b, d ^= a, d = ROTL(d, 16);       \
  c += d, b ^= c, b = ROTL(b, 12);       \
  a += b, d ^= a, d = ROTL(d, 8);        \
  c += d, b ^= c, b = ROTL(b, 7)

static void rounds1(uint32_t x[16]) {
  for (int i = 0; i < 10; i++) {
    QR(x[0], x[4], x[8], x[12]);
    QR(x[1], x[5], x[9], x[13]);
    QR(x[2], x[6], x[10], x[14]);
    QR(x[3], x[7], x[11], x[15]);
    QR(x[0], x[5], x[10], x[15]);
    QR(x[1], x[6], x[11], x[12]);
    QR(x[2], x[7], x[8], x[13]);
    QR(x[3], x[4], x[9], x[14]);
  }
}

static void init_state(uint32_t s[16], const uint8_t key[32]) {
  s[0] = 0x61707865;
  s[1] = 0x3320646e;
  s[2] = 0x79622d32;
  s[3] = 0x6b206574;
  for (int i = 0; i < 8; i++) s[4 + i] = rd32(key + 4 * i);
}

static void hchacha20(uint8_t out[32], const uint8_t key[32], const uint8_t in[16]) {
  uint32_t x[16];
  init_state(x, key);
  for (int i = 0; i < 4; i++) x[12 + i] = rd32(in + 4 * i);
  rounds1(x);
  for (int i = 0; i < 4; i++) {
    wr32(out + 4 * i, x[i]);
    wr32(out + 16 + 4 * i, x[12 + i]);
  }
  wipe(x, sizeof x);
}

// LANES blocks side by side: eight 32-bit lanes as one register with AVX2,
// two with SSE2 or NEON. MSVC has no such type and goes block by block.
#if defined(__GNUC__) && defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
#define WIDE 1
typedef uint32_t v8 __attribute__((vector_size(32), aligned(4), may_alias));
#if defined(__x86_64__) && !defined(__clang__) && !defined(_WIN32) && !defined(__APPLE__) && !defined(__ANDROID__)
#define HOT __attribute__((target_clones("avx2", "default")))
#else
#define HOT
#endif
#if defined(__clang__)
#define SHUF32(a, b, ...) __builtin_shufflevector(a, b, __VA_ARGS__)
#else
#define SHUF32(a, b, ...) __builtin_shuffle(a, b, (v8){__VA_ARGS__})
#endif
#define LO32(a, b) SHUF32(a, b, 0, 8, 1, 9, 4, 12, 5, 13)
#define HI32(a, b) SHUF32(a, b, 2, 10, 3, 11, 6, 14, 7, 15)
#define LO64(a, b) SHUF32(a, b, 0, 1, 8, 9, 4, 5, 12, 13)
#define HI64(a, b) SHUF32(a, b, 2, 3, 10, 11, 6, 7, 14, 15)
#define LO128(a, b) SHUF32(a, b, 0, 1, 2, 3, 8, 9, 10, 11)
#define HI128(a, b) SHUF32(a, b, 4, 5, 6, 7, 12, 13, 14, 15)

// Whole groups of LANES blocks; returns the bytes done.
HOT static size_t xor_wide(uint8_t* dst, const uint8_t* src, size_t n, uint32_t s[16]) {
  const size_t whole = n - n % (64 * LANES);
  v8 v[16];
  for (int i = 0; i < 16; i++) v[i] = (v8){s[i], s[i], s[i], s[i], s[i], s[i], s[i], s[i]};
  v[12] += (v8){0, 1, 2, 3, 4, 5, 6, 7};
  for (size_t at = 0; at < whole; at += 64 * LANES) {
    v8 x[16];
    memcpy(x, v, sizeof x);
    for (int r = 0; r < 10; r++) {
      QR(x[0], x[4], x[8], x[12]);
      QR(x[1], x[5], x[9], x[13]);
      QR(x[2], x[6], x[10], x[14]);
      QR(x[3], x[7], x[11], x[15]);
      QR(x[0], x[5], x[10], x[15]);
      QR(x[1], x[6], x[11], x[12]);
      QR(x[2], x[7], x[8], x[13]);
      QR(x[3], x[4], x[9], x[14]);
    }
    for (int i = 0; i < 16; i++) x[i] += v[i];
    // Lanes back to bytes: an 8x8 transpose of each half.
    for (int h = 0; h < 2; h++) {
      const v8* q = x + 8 * h;
      const v8 a0 = LO32(q[0], q[1]), a1 = HI32(q[0], q[1]), a2 = LO32(q[2], q[3]), a3 = HI32(q[2], q[3]);
      const v8 a4 = LO32(q[4], q[5]), a5 = HI32(q[4], q[5]), a6 = LO32(q[6], q[7]), a7 = HI32(q[6], q[7]);
      const v8 b0 = LO64(a0, a2), b1 = HI64(a0, a2), b2 = LO64(a1, a3), b3 = HI64(a1, a3);
      const v8 b4 = LO64(a4, a6), b5 = HI64(a4, a6), b6 = LO64(a5, a7), b7 = HI64(a5, a7);
      const v8 out[8] = {LO128(b0, b4), LO128(b1, b5), LO128(b2, b6), LO128(b3, b7),
                         HI128(b0, b4), HI128(b1, b5), HI128(b2, b6), HI128(b3, b7)};
      for (int l = 0; l < LANES; l++) {
        v8 w;
        const size_t o = at + 64 * (size_t)l + 32 * (size_t)h;
        memcpy(&w, src + o, 32);
        w ^= out[l];
        memcpy(dst + o, &w, 32);
      }
    }
    v[12] += LANES;
  }
  s[12] += (uint32_t)(whole / 64);
  return whole;
}
#endif

static void block(uint8_t out[64], const uint32_t s[16]) {
  uint32_t x[16];
  memcpy(x, s, sizeof x);
  rounds1(x);
  for (int i = 0; i < 16; i++) wr32(out + 4 * i, x[i] + s[i]);
  wipe(x, sizeof x);
}

// [s] is at the first block to use; the caller keeps n under 2^32 blocks.
static void chacha_xor(uint8_t* dst, const uint8_t* src, size_t n, uint32_t s[16]) {
#ifdef WIDE
  const size_t done = xor_wide(dst, src, n, s);
  dst += done;
  src += done;
  n -= done;
#endif
  uint8_t k[64];
  while (n > 0) {
    const size_t m = n < 64 ? n : 64;
    block(k, s);
    s[12]++;
    for (size_t i = 0; i < m; i++) dst[i] = src[i] ^ k[i];
    dst += m;
    src += m;
    n -= m;
  }
  wipe(k, sizeof k);
}

#ifdef __SIZEOF_INT128__
// Poly1305 in 44-bit limbs where the CPU has 64x64->128 products.
typedef unsigned __int128 u128;
typedef struct {
  uint64_t r[3], h[3];
  uint8_t pad[16];
} poly;
#define M44 0xfffffffffffull
#define M42 0x3ffffffffffull

static uint64_t rd64(const uint8_t* p) { return rd32(p) | (uint64_t)rd32(p + 4) << 32; }

static void poly_init(poly* p, const uint8_t k[32]) {
  const uint64_t a = rd64(k), b = rd64(k + 8);
  p->r[0] = a & 0xffc0fffffffull;
  p->r[1] = (a >> 44 | b << 20) & 0xfffffc0ffffull;
  p->r[2] = (b >> 24) & 0x00ffffffc0full;
  memset(p->h, 0, sizeof p->h);
  memcpy(p->pad, k + 16, 16);
}

static void poly_blocks(poly* p, const uint8_t* m, size_t n, uint32_t hibit) {
  const uint64_t r0 = p->r[0], r1 = p->r[1], r2 = p->r[2], s1 = r1 * 20, s2 = r2 * 20;
  const uint64_t hi = (uint64_t)hibit << 16;
  uint64_t h0 = p->h[0], h1 = p->h[1], h2 = p->h[2];
  for (; n >= 16; m += 16, n -= 16) {
    const uint64_t a = rd64(m), b = rd64(m + 8);
    h0 += a & M44;
    h1 += (a >> 44 | b << 20) & M44;
    h2 += (b >> 24 & M42) | hi;
    const u128 d0 = (u128)h0 * r0 + (u128)h1 * s2 + (u128)h2 * s1;
    u128 d1 = (u128)h0 * r1 + (u128)h1 * r0 + (u128)h2 * s2;
    u128 d2 = (u128)h0 * r2 + (u128)h1 * r1 + (u128)h2 * r0;
    h0 = (uint64_t)d0 & M44;
    d1 += (uint64_t)(d0 >> 44);
    h1 = (uint64_t)d1 & M44;
    d2 += (uint64_t)(d1 >> 44);
    h2 = (uint64_t)d2 & M42;
    h0 += (uint64_t)(d2 >> 42) * 5;
    h1 += h0 >> 44;
    h0 &= M44;
  }
  p->h[0] = h0, p->h[1] = h1, p->h[2] = h2;
}

static void poly_tag(poly* p, uint8_t tag[16]) {
  uint64_t h0 = p->h[0], h1 = p->h[1], h2 = p->h[2], c;
  for (int i = 0; i < 2; i++) {
    c = h1 >> 44, h1 &= M44;
    h2 += c, c = h2 >> 42, h2 &= M42;
    h0 += c * 5, c = h0 >> 44, h0 &= M44;
    h1 += c;
  }
  // h - (2^130 - 5), taken when it is not negative.
  uint64_t g0 = h0 + 5;
  c = g0 >> 44, g0 &= M44;
  uint64_t g1 = h1 + c;
  c = g1 >> 44, g1 &= M44;
  const uint64_t g2 = h2 + c - (1ull << 42);
  const uint64_t take = (g2 >> 63) - 1;
  h0 = (h0 & ~take) | (g0 & take);
  h1 = (h1 & ~take) | (g1 & take);
  h2 = (h2 & ~take) | (g2 & take);
  const u128 lo = (u128)(h0 | h1 << 44) + rd64(p->pad);
  const uint64_t top = (h1 >> 20 | h2 << 24) + rd64(p->pad + 8) + (uint64_t)(lo >> 64);
  wr32(tag, (uint32_t)lo), wr32(tag + 4, (uint32_t)((uint64_t)lo >> 32));
  wr32(tag + 8, (uint32_t)top), wr32(tag + 12, (uint32_t)(top >> 32));
}
#else
// Poly1305 in 26-bit limbs: 32x32->64 products only, so it builds the same
// on every compiler and CPU the app ships on.
typedef struct {
  uint32_t r[5], h[5];
  uint8_t pad[16];
} poly;

static void poly_init(poly* p, const uint8_t k[32]) {
  p->r[0] = rd32(k) & 0x3ffffff;
  p->r[1] = (rd32(k + 3) >> 2) & 0x3ffff03;
  p->r[2] = (rd32(k + 6) >> 4) & 0x3ffc0ff;
  p->r[3] = (rd32(k + 9) >> 6) & 0x3f03fff;
  p->r[4] = (rd32(k + 12) >> 8) & 0x00fffff;
  memset(p->h, 0, sizeof p->h);
  memcpy(p->pad, k + 16, 16);
}

static void poly_blocks(poly* p, const uint8_t* m, size_t n, uint32_t hibit) {
  const uint32_t r0 = p->r[0], r1 = p->r[1], r2 = p->r[2], r3 = p->r[3], r4 = p->r[4];
  const uint32_t s1 = r1 * 5, s2 = r2 * 5, s3 = r3 * 5, s4 = r4 * 5;
  uint32_t h0 = p->h[0], h1 = p->h[1], h2 = p->h[2], h3 = p->h[3], h4 = p->h[4];
  for (; n >= 16; m += 16, n -= 16) {
    h0 += rd32(m) & 0x3ffffff;
    h1 += (rd32(m + 3) >> 2) & 0x3ffffff;
    h2 += (rd32(m + 6) >> 4) & 0x3ffffff;
    h3 += (rd32(m + 9) >> 6) & 0x3ffffff;
    h4 += (rd32(m + 12) >> 8) | hibit;
    uint64_t d0 = (uint64_t)h0 * r0 + (uint64_t)h1 * s4 + (uint64_t)h2 * s3 + (uint64_t)h3 * s2 + (uint64_t)h4 * s1;
    uint64_t d1 = (uint64_t)h0 * r1 + (uint64_t)h1 * r0 + (uint64_t)h2 * s4 + (uint64_t)h3 * s3 + (uint64_t)h4 * s2;
    uint64_t d2 = (uint64_t)h0 * r2 + (uint64_t)h1 * r1 + (uint64_t)h2 * r0 + (uint64_t)h3 * s4 + (uint64_t)h4 * s3;
    uint64_t d3 = (uint64_t)h0 * r3 + (uint64_t)h1 * r2 + (uint64_t)h2 * r1 + (uint64_t)h3 * r0 + (uint64_t)h4 * s4;
    uint64_t d4 = (uint64_t)h0 * r4 + (uint64_t)h1 * r3 + (uint64_t)h2 * r2 + (uint64_t)h3 * r1 + (uint64_t)h4 * r0;
    uint64_t c = d0 >> 26;
    h0 = (uint32_t)d0 & 0x3ffffff;
    d1 += c, c = d1 >> 26, h1 = (uint32_t)d1 & 0x3ffffff;
    d2 += c, c = d2 >> 26, h2 = (uint32_t)d2 & 0x3ffffff;
    d3 += c, c = d3 >> 26, h3 = (uint32_t)d3 & 0x3ffffff;
    d4 += c, c = d4 >> 26, h4 = (uint32_t)d4 & 0x3ffffff;
    c = h0 + c * 5;
    h0 = (uint32_t)c & 0x3ffffff;
    h1 += (uint32_t)(c >> 26);
  }
  p->h[0] = h0, p->h[1] = h1, p->h[2] = h2, p->h[3] = h3, p->h[4] = h4;
}

static void poly_tag(poly* p, uint8_t tag[16]) {
  uint32_t h0 = p->h[0], h1 = p->h[1], h2 = p->h[2], h3 = p->h[3], h4 = p->h[4], c;
  c = h1 >> 26, h1 &= 0x3ffffff;
  h2 += c, c = h2 >> 26, h2 &= 0x3ffffff;
  h3 += c, c = h3 >> 26, h3 &= 0x3ffffff;
  h4 += c, c = h4 >> 26, h4 &= 0x3ffffff;
  h0 += c * 5, c = h0 >> 26, h0 &= 0x3ffffff;
  h1 += c;
  // h - (2^130 - 5), taken when it is not negative.
  uint32_t g0 = h0 + 5;
  c = g0 >> 26, g0 &= 0x3ffffff;
  uint32_t g1 = h1 + c;
  c = g1 >> 26, g1 &= 0x3ffffff;
  uint32_t g2 = h2 + c;
  c = g2 >> 26, g2 &= 0x3ffffff;
  uint32_t g3 = h3 + c;
  c = g3 >> 26, g3 &= 0x3ffffff;
  const uint32_t g4 = h4 + c - (1u << 26);
  const uint32_t take = (g4 >> 31) - 1;
  h0 = (h0 & ~take) | (g0 & take);
  h1 = (h1 & ~take) | (g1 & take);
  h2 = (h2 & ~take) | (g2 & take);
  h3 = (h3 & ~take) | (g3 & take);
  h4 = (h4 & ~take) | (g4 & take);
  const uint32_t w[4] = {h0 | h1 << 26, h1 >> 6 | h2 << 20, h2 >> 12 | h3 << 14, h3 >> 18 | h4 << 8};
  uint64_t f = 0;
  for (int i = 0; i < 4; i++) {
    f = (uint64_t)w[i] + rd32(p->pad + 4 * i) + (f >> 32);
    wr32(tag + 4 * i, (uint32_t)f);
  }
}
#endif

// [m] padded with zeros to 16 bytes, as the AEAD wants each of its parts.
static void poly_padded(poly* p, const uint8_t* m, size_t n) {
  const size_t whole = n & ~(size_t)15;
  poly_blocks(p, m, whole, 1u << 24);
  if (n > whole) {
    uint8_t last[16] = {0};
    memcpy(last, m + whole, n - whole);
    poly_blocks(p, last, 16, 1u << 24);
  }
}

static void mac_of(uint8_t tag[16], const uint32_t s0[16], const uint8_t* ad, size_t adn, const uint8_t* ct, size_t n) {
  uint8_t k[64], len[16];
  block(k, s0);
  poly p;
  poly_init(&p, k);
  poly_padded(&p, ad, adn);
  poly_padded(&p, ct, n);
  wr32(len, (uint32_t)adn), wr32(len + 4, (uint32_t)((uint64_t)adn >> 32));
  wr32(len + 8, (uint32_t)n), wr32(len + 12, (uint32_t)((uint64_t)n >> 32));
  poly_blocks(&p, len, 16, 1u << 24);
  poly_tag(&p, tag);
  wipe(k, sizeof k);
  wipe(&p, sizeof p);
}

static void start(uint32_t s[16], const uint8_t key[32], const uint8_t nonce[24]) {
  uint8_t sub[32];
  hchacha20(sub, key, nonce);
  init_state(s, sub);
  s[12] = 0;
  s[13] = 0;
  s[14] = rd32(nonce + 16);
  s[15] = rd32(nonce + 20);
  wipe(sub, sizeof sub);
}

// dst gets n + 16 bytes: the ciphertext, then the tag. Exported for tests.
CE_EXPORT void ce_aead_seal(uint8_t* dst, const uint8_t* src, int64_t n, const uint8_t* ad, int64_t adn,
                            const uint8_t* nonce, const uint8_t* key) {
  uint32_t s[16];
  start(s, key, nonce);
  s[12] = 1;
  chacha_xor(dst, src, (size_t)n, s);
  s[12] = 0;
  mac_of(dst + n, s, ad, (size_t)adn, dst, (size_t)n);
  wipe(s, sizeof s);
}

// n counts the tag. 0 = fine; -1 = refused, dst untouched.
CE_EXPORT int32_t ce_aead_open(uint8_t* dst, const uint8_t* src, int64_t n, const uint8_t* ad, int64_t adn,
                               const uint8_t* nonce, const uint8_t* key) {
  if (n < 16) return -1;
  const size_t m = (size_t)n - 16;
  uint32_t s[16];
  uint8_t tag[16], diff = 0;
  start(s, key, nonce);
  mac_of(tag, s, ad, (size_t)adn, src, m);
  for (int i = 0; i < 16; i++) diff |= tag[i] ^ src[m + i];
  if (diff == 0) {
    s[12] = 1;
    chacha_xor(dst, src, m, s);
  }
  wipe(s, sizeof s);
  return diff ? -1 : 0;
}

// The process's key. Set before anything is sealed and never cleared: files
// sealed with it stay readable after sealing is switched off.
static uint8_t vault_key[32];
static volatile int32_t vault_has_key, vault_sealing;

// NULL forgets it (tests only: every isolate shares it).
CE_EXPORT void ce_vault_key(const uint8_t* key) {
  if (!key) {
    vault_has_key = vault_sealing = 0;
    memset(vault_key, 0, 32);
    return;
  }
  memcpy(vault_key, key, 32);
  vault_has_key = 1;
}
CE_EXPORT void ce_vault_sealing(int32_t on) { vault_sealing = on && vault_has_key; }
// Bit 0: there is a key. Bit 1: new files are sealed.
CE_EXPORT int32_t ce_vault_state(void) { return vault_has_key | vault_sealing << 1; }

// A key of its own for file names, which are sealed in Dart.
CE_EXPORT int32_t ce_vault_names_key(uint8_t* out) {
  static const uint8_t label[16] = "abelnotes names";
  if (!vault_has_key) return -2;
  hchacha20(out, vault_key, label);
  return 0;
}

// Segment [index] of a file: its own nonce, and whether it is the last.
static void segment(uint8_t nonce[24], uint8_t* ad, const uint8_t* base, int64_t index, int32_t last) {
  memcpy(nonce, base, 24);
  for (int i = 0; i < 8; i++) nonce[16 + i] ^= (uint8_t)((uint64_t)index >> (8 * i));
  *ad = last ? 1 : 0;
}

CE_EXPORT int32_t ce_vault_seal(uint8_t* dst, const uint8_t* src, int64_t n, const uint8_t* base, int64_t index,
                                int32_t last) {
  if (!vault_has_key) return -2;
  uint8_t nonce[24], ad;
  segment(nonce, &ad, base, index, last);
  ce_aead_seal(dst, src, n, &ad, 1, nonce, vault_key);
  return 0;
}

CE_EXPORT int32_t ce_vault_open(uint8_t* dst, const uint8_t* src, int64_t n, const uint8_t* base, int64_t index,
                                int32_t last) {
  if (!vault_has_key) return -2;
  uint8_t nonce[24], ad;
  segment(nonce, &ad, base, index, last);
  return ce_aead_open(dst, src, n, &ad, 1, nonce, vault_key);
}
