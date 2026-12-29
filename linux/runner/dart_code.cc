#include "dart_code.h"

#include <sys/mman.h>
#include <sys/syscall.h>
#include <unistd.h>

#include <atomic>
#include <cinttypes>
#include <cstdint>
#include <cstdio>
#include <cstring>

// An engine that goes unmaps its own copy of libapp.so at once, while the
// background isolates of its window (compute) may still be running that code:
// the whole app crashed, and the other windows lost their last strokes. The
// embedder has no way to wait for them (fl_engine_dispose, CollectAOTData), so
// the mapping stays, as it does on Android. It is a clean mapping of the file:
// it costs addresses, not memory.

namespace {

struct Kept {
  uintptr_t start, end;
  const Kept* next;
};

// Only ever grows, so any thread can walk it.
std::atomic<const Kept*> kept{nullptr};

bool is_kept(uintptr_t start, uintptr_t end) {
  for (const Kept* k = kept.load(std::memory_order_acquire); k != nullptr;
       k = k->next) {
    if (start < k->end && k->start < end) return true;
  }
  return false;
}

}  // namespace

void dart_code_keep() {
  FILE* maps = fopen("/proc/self/maps", "re");
  if (maps == nullptr) return;
  char line[4352];
  while (fgets(line, sizeof line, maps) != nullptr) {
    line[strcspn(line, "\n")] = '\0';
    const char* name = strrchr(line, '/');
    uintptr_t start, end;
    if (name == nullptr || strcmp(name, "/libapp.so") != 0 ||
        sscanf(line, "%" SCNxPTR "-%" SCNxPTR, &start, &end) != 2 ||
        is_kept(start, end)) {
      continue;
    }
    kept.store(new Kept{start, end, kept.load(std::memory_order_relaxed)},
               std::memory_order_release);
  }
  fclose(maps);
}

// Found before the C library's by every library of the process, the engine
// included.
extern "C" __attribute__((visibility("default"))) int munmap(
    void* address, size_t length) noexcept {
  const uintptr_t start = reinterpret_cast<uintptr_t>(address);
  if (is_kept(start, start + length)) return 0;
  return static_cast<int>(syscall(SYS_munmap, address, length));
}
