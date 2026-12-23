#ifndef RUNNER_FLATPAK_UPDATE_H_
#define RUNNER_FLATPAK_UPDATE_H_

#include <gio/gio.h>

// Asks the Flatpak portal whether this app has an update. The portal does the
// checking, on the repository the app was installed from. Does nothing
// outside Flatpak.
typedef struct _FlatpakUpdate FlatpakUpdate;

typedef enum {
  FLATPAK_UPDATE_AVAILABLE,  // can be installed
  FLATPAK_UPDATE_RUNNING,    // being installed
  FLATPAK_UPDATE_INSTALLED,  // on disk, used after a restart
  FLATPAK_UPDATE_FAILED,
} FlatpakUpdateState;

typedef void (*FlatpakUpdateFunc)(FlatpakUpdateState state, gpointer user_data);

// Returns nullptr outside Flatpak.
FlatpakUpdate* flatpak_update_new(FlatpakUpdateFunc func, gpointer user_data);

// Installs the update found; the result arrives through the callback.
void flatpak_update_install(FlatpakUpdate* self);

void flatpak_update_free(FlatpakUpdate* self);

#endif  // RUNNER_FLATPAK_UPDATE_H_
