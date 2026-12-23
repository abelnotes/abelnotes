#include "flatpak_update.h"

namespace {
constexpr char kName[] = "org.freedesktop.portal.Flatpak";
constexpr char kPath[] = "/org/freedesktop/portal/Flatpak";
constexpr char kMonitor[] = "org.freedesktop.portal.Flatpak.UpdateMonitor";

// Progress "status" values of the portal.
constexpr guint32 kStatusEmpty = 1;
constexpr guint32 kStatusDone = 2;
constexpr guint32 kStatusFailed = 3;
}  // namespace

struct _FlatpakUpdate {
  FlatpakUpdateFunc func;
  gpointer user_data;
  GCancellable* cancellable;
  GDBusConnection* bus;
  guint signal_id;
  gchar* monitor;
};

static void on_signal(GDBusConnection* bus, const gchar* sender,
                      const gchar* path, const gchar* interface,
                      const gchar* signal, GVariant* params,
                      gpointer user_data) {
  FlatpakUpdate* self = static_cast<FlatpakUpdate*>(user_data);
  if (!g_variant_is_of_type(params, G_VARIANT_TYPE("(a{sv})"))) return;
  g_autoptr(GVariant) info = g_variant_get_child_value(params, 0);
  if (g_strcmp0(signal, "UpdateAvailable") == 0) {
    const gchar* local = "";
    const gchar* remote = "";
    g_variant_lookup(info, "local-commit", "&s", &local);
    g_variant_lookup(info, "remote-commit", "&s", &remote);
    // Already installed by the system while the app was open.
    const gboolean installed = *local != '\0' && g_strcmp0(local, remote) == 0;
    self->func(installed ? FLATPAK_UPDATE_INSTALLED : FLATPAK_UPDATE_AVAILABLE,
               self->user_data);
  } else if (g_strcmp0(signal, "Progress") == 0) {
    guint32 status = 0;
    if (!g_variant_lookup(info, "status", "u", &status)) return;
    if (status == kStatusDone || status == kStatusEmpty) {
      self->func(FLATPAK_UPDATE_INSTALLED, self->user_data);
    } else if (status == kStatusFailed) {
      const gchar* message = "";
      g_variant_lookup(info, "error_message", "&s", &message);
      g_warning("Flatpak update failed: %s", message);
      self->func(FLATPAK_UPDATE_FAILED, self->user_data);
    }
  }
}

static void on_monitor_created(GObject* source, GAsyncResult* result,
                               gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(GVariant) reply = g_dbus_connection_call_finish(
      G_DBUS_CONNECTION(source), result, &error);
  // Cancelled means freed: user_data is gone.
  if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) return;
  if (reply == nullptr) {
    g_warning("No Flatpak update monitor: %s", error->message);
    return;
  }
  FlatpakUpdate* self = static_cast<FlatpakUpdate*>(user_data);
  g_variant_get(reply, "(o)", &self->monitor);
}

static void on_bus(GObject* source, GAsyncResult* result, gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  GDBusConnection* bus = g_bus_get_finish(result, &error);
  if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) return;
  if (bus == nullptr) {
    g_warning("No session bus: %s", error->message);
    return;
  }
  FlatpakUpdate* self = static_cast<FlatpakUpdate*>(user_data);
  self->bus = bus;
  // The portal sends these only to the app that made the monitor. Subscribed
  // first, so an update known already is not missed.
  self->signal_id = g_dbus_connection_signal_subscribe(
      bus, kName, kMonitor, nullptr, nullptr, nullptr, G_DBUS_SIGNAL_FLAGS_NONE,
      on_signal, self, nullptr);
  g_dbus_connection_call(bus, kName, kPath, kName, "CreateUpdateMonitor",
                         g_variant_new("(a{sv})", nullptr),
                         G_VARIANT_TYPE("(o)"), G_DBUS_CALL_FLAGS_NONE, -1,
                         self->cancellable, on_monitor_created, self);
}

FlatpakUpdate* flatpak_update_new(FlatpakUpdateFunc func, gpointer user_data) {
  if (!g_file_test("/.flatpak-info", G_FILE_TEST_EXISTS)) return nullptr;
  FlatpakUpdate* self = g_new0(FlatpakUpdate, 1);
  self->func = func;
  self->user_data = user_data;
  self->cancellable = g_cancellable_new();
  g_bus_get(G_BUS_TYPE_SESSION, self->cancellable, on_bus, self);
  return self;
}

static void on_update_started(GObject* source, GAsyncResult* result,
                              gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(GVariant) reply = g_dbus_connection_call_finish(
      G_DBUS_CONNECTION(source), result, &error);
  if (reply != nullptr ||
      g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) {
    return;
  }
  g_warning("Flatpak update refused: %s", error->message);
  FlatpakUpdate* self = static_cast<FlatpakUpdate*>(user_data);
  self->func(FLATPAK_UPDATE_FAILED, self->user_data);
}

void flatpak_update_install(FlatpakUpdate* self) {
  if (self->monitor == nullptr) {
    self->func(FLATPAK_UPDATE_FAILED, self->user_data);
    return;
  }
  self->func(FLATPAK_UPDATE_RUNNING, self->user_data);
  g_dbus_connection_call(self->bus, kName, self->monitor, kMonitor, "Update",
                         g_variant_new("(sa{sv})", "", nullptr), nullptr,
                         G_DBUS_CALL_FLAGS_NONE, -1, self->cancellable,
                         on_update_started, self);
}

void flatpak_update_free(FlatpakUpdate* self) {
  if (self == nullptr) return;
  g_cancellable_cancel(self->cancellable);
  g_object_unref(self->cancellable);
  if (self->bus != nullptr) {
    if (self->signal_id != 0) {
      g_dbus_connection_signal_unsubscribe(self->bus, self->signal_id);
    }
    if (self->monitor != nullptr) {
      g_dbus_connection_call(self->bus, kName, self->monitor, kMonitor, "Close",
                             nullptr, nullptr, G_DBUS_CALL_FLAGS_NONE, -1,
                             nullptr, nullptr, nullptr);
    }
    g_object_unref(self->bus);
  }
  g_free(self->monitor);
  g_free(self);
}
