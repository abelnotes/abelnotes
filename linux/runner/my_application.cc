#include "my_application.h"

#include <epoxy/egl.h>
#include <epoxy/gl.h>
#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "dart_code.h"
#include "flatpak_update.h"
#include "flutter/generated_plugin_registrant.h"

// One window of the app. Each runs a Flutter engine of its own in this one
// process, as on Android (AppWindows.kt): Dart state is never shared, what
// is on disk is, so the windows agree through the "abelnotes/windows" channel.
struct AppWindow {
  MyApplication* app;  // not owned
  GtkWindow* window;   // owned by the application
  // Pen-pressure bridge. Flutter's Linux GTK embedder never reads the
  // stylus axes, so PointerEvent.pressure is always 0 on Linux (see
  // flutter/flutter#63209). We observe GDK motion events ourselves, pull
  // GDK_AXIS_PRESSURE / XTILT / YTILT, and stream them to Dart over this
  // channel. The Dart side (LinuxPenPressure) caches the latest sample and
  // the canvas pointer handlers use it to override the missing pressure.
  FlMethodChannel* pen_channel;  // owned
  GtkGesture* pen_drag;          // owned
  // Window-control bridge (fullscreen for presentation mode). Kept in the
  // runner instead of the window_manager plugin: that plugin hooks GTK
  // window signals and raced the embedder during teardown, crashing on
  // app close with "invalid unclassed pointer in cast to 'FlView'".
  FlMethodChannel* window_channel;  // owned
  // Notebook files a later launch hands over ("abelnotes/file_open", the
  // channel the Windows runner uses for the same purpose).
  FlMethodChannel* file_open_channel;  // owned
  // Update notice of Flatpak installs (see flatpak_update.h).
  FlMethodChannel* update_channel;   // owned
  FlMethodChannel* windows_channel;  // owned
  gchar* launch_notebook;  // owned, what "takeLaunchNotebook" answers once
  gboolean closing;        // Dart is saving, or has saved
  gboolean saved;          // nothing left to wait for
  guint close_timer;
};

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GList* windows;          // AppWindow*, oldest first
  GHashTable* notebooks;   // notebook id -> AppWindow* that may write it
  FlatpakUpdate* flatpak_update;  // owned, null outside Flatpak
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static AppWindow* app_window_new(MyApplication* app, const gchar* notebook,
                                 char** dart_arguments);

// Forward one stylus sample (pressure + tilt) to Dart over the pen channel.
static void send_pen_sample(AppWindow* self, gdouble x, gdouble y,
                            gdouble pressure, gdouble tilt_x, gdouble tilt_y) {
  if (self->pen_channel == nullptr) return;

  g_autoptr(FlValue) args = fl_value_new_map();
  fl_value_set_string_take(args, "x", fl_value_new_float(x));
  fl_value_set_string_take(args, "y", fl_value_new_float(y));
  fl_value_set_string_take(args, "pressure", fl_value_new_float(pressure));
  fl_value_set_string_take(args, "tiltX", fl_value_new_float(tilt_x));
  fl_value_set_string_take(args, "tiltY", fl_value_new_float(tilt_y));
  fl_value_set_string_take(
      args, "t", fl_value_new_int(g_get_monotonic_time() / 1000));  // ms
  fl_method_channel_invoke_method(self->pen_channel, "penSample", args,
                                  nullptr, nullptr, nullptr);
}

// Permission-free pressure via the display server.
//
// Not GtkGestureStylus: in GTK 3 its handler returns TRUE for every event
// carrying a device tool (Wacom on X11, any pen on Wayland), which in the
// CAPTURE phase stops the event before FlView sees it. GDK builds each device's
// axis list from its XInput2 valuators (X11) or the tablet-v2 protocol
// (Wayland), independently of the source-type heuristic — so the "Abs
// Pressure" axis is readable straight off the raw event with
// gdk_event_get_axis(). The X server already owns the device, so this needs
// NO /dev/input access, NO 'input' group, and works for any user on a fresh
// install (the same mechanism Krita/Xournal++ use).
//
// We use a plain GtkGestureDrag (NOT GtkGestureStylus): it is concrete and
// source-agnostic, so it tracks the pen-contact sequence even when GDK labels
// the tablet as a generic pointer. In the CAPTURE phase it observes the
// stream without ever claiming the sequence, so Flutter still gets the normal
// PointerEvent with its correct coordinates. We pull the pressure axis off the
// gesture's last event.
static void forward_drag_pressure(GtkGesture* gesture, gpointer user_data) {
  GdkEventSequence* seq =
      gtk_gesture_single_get_current_sequence(GTK_GESTURE_SINGLE(gesture));
  const GdkEvent* ev = gtk_gesture_get_last_event(gesture, seq);
  if (ev == nullptr) return;
  gdouble pressure = -1.0;
  if (!gdk_event_get_axis(ev, GDK_AXIS_PRESSURE, &pressure)) {
    return;  // device has no pressure axis (e.g. a real mouse)
  }
  gdouble x = 0.0, y = 0.0, tilt_x = 0.0, tilt_y = 0.0;
  gtk_gesture_get_point(gesture, seq, &x, &y);
  gdk_event_get_axis(ev, GDK_AXIS_XTILT, &tilt_x);
  gdk_event_get_axis(ev, GDK_AXIS_YTILT, &tilt_y);
  send_pen_sample(static_cast<AppWindow*>(user_data), x, y, pressure, tilt_x, tilt_y);
}

// "drag-begin" (start_x, start_y) and "drag-update" (offset_x, offset_y) both
// pass two gdoubles then the user_data; we ignore them and read live state off
// the gesture, so one handler serves both.
static void on_pen_drag(GtkGestureDrag* drag, gdouble a, gdouble b,
                        gpointer user_data) {
  (void)a;
  (void)b;
  forward_drag_pressure(GTK_GESTURE(drag), user_data);
}

// Pen lifted: report zero so the cached pressure can't linger into the next
// stroke (mirrors the evdev path's lift-zeroing). Guard on the pressure axis
// so an ordinary mouse drag-end does NOT clamp _pressure to 0 — for a mouse we
// must leave it at -1 so the canvas keeps its velocity-synth width.
static void on_pen_drag_end(GtkGestureDrag* drag, gdouble offset_x,
                            gdouble offset_y, gpointer user_data) {
  (void)offset_x;
  (void)offset_y;
  GtkGesture* g = GTK_GESTURE(drag);
  GdkEventSequence* seq =
      gtk_gesture_single_get_current_sequence(GTK_GESTURE_SINGLE(g));
  const GdkEvent* ev = gtk_gesture_get_last_event(g, seq);
  gdouble pressure = -1.0;
  if (ev == nullptr || !gdk_event_get_axis(ev, GDK_AXIS_PRESSURE, &pressure)) {
    return;  // not a pressure device (e.g. a mouse) — leave _pressure as-is
  }
  send_pen_sample(static_cast<AppWindow*>(user_data), 0.0, 0.0, 0.0, 0.0, 0.0);
}

// GDK merges queued motion events into the newest one while the app is
// busy. For a pen that drops samples mid-curve, so turn it off.
static void keep_every_motion_event(GdkWindow* window) {
  if (window == nullptr) return;
  gdk_window_set_event_compression(window, FALSE);
  GList* children = gdk_window_get_children(window);
  for (GList* c = children; c != nullptr; c = c->next) {
    keep_every_motion_event(GDK_WINDOW(c->data));
  }
  g_list_free(children);
}

// Called when first Flutter frame received.
static void first_frame_cb(AppWindow* self, FlView* view) {
  GtkWidget* toplevel = gtk_widget_get_toplevel(GTK_WIDGET(view));
  gtk_widget_show(toplevel);
  // The view's event windows exist only once the window is shown.
  keep_every_motion_event(gtk_widget_get_window(toplevel));
}

// Wayland reports a pen leaving range only as GDK_PROXIMITY_OUT, which FlView
// ignores (no pointer-removed): tell Dart so the eraser hover preview hides.
static gboolean on_pen_proximity_out(GtkWidget* widget, GdkEvent* event,
                                     gpointer user_data) {
  AppWindow* self = static_cast<AppWindow*>(user_data);
  if (self->pen_channel != nullptr) {
    fl_method_channel_invoke_method(self->pen_channel, "penProximityOut",
                                    nullptr, nullptr, nullptr, nullptr);
  }
  return FALSE;
}

// Handles calls on the "handwriter/window" channel. setFullScreen (answers
// whether the window was fullscreen before) and toggleFullScreen —
// plain gtk_window_fullscreen/unfullscreen on the asking window, nothing
// attached to the window's lifecycle (see window_channel comment above).
static void window_method_cb(FlMethodChannel* channel,
                             FlMethodCall* method_call, gpointer user_data) {
  AppWindow* self = static_cast<AppWindow*>(user_data);
  const gchar* name = fl_method_call_get_name(method_call);
  const gboolean toggle = g_strcmp0(name, "toggleFullScreen") == 0;
  if (!toggle && g_strcmp0(name, "setFullScreen") != 0) {
    fl_method_call_respond_not_implemented(method_call, nullptr);
    return;
  }
  FlValue* args = fl_method_call_get_args(method_call);
  gboolean enable = fl_value_get_type(args) == FL_VALUE_TYPE_BOOL &&
                    fl_value_get_bool(args);
  // Asked each time: the window manager can change it behind our back.
  GdkWindow* gdk_window = gtk_widget_get_window(GTK_WIDGET(self->window));
  const gboolean was =
      gdk_window != nullptr &&
      (gdk_window_get_state(gdk_window) & GDK_WINDOW_STATE_FULLSCREEN) != 0;
  if (toggle) enable = !was;
  if (enable) {
    gtk_window_fullscreen(self->window);
  } else {
    gtk_window_unfullscreen(self->window);
  }
  g_autoptr(FlValue) result = fl_value_new_bool(was);
  fl_method_call_respond_success(method_call, result, nullptr);
}

static void on_flatpak_update(FlatpakUpdateState state, gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  static const char* const kNames[] = {"available", "running", "installed",
                                       "failed"};
  g_autoptr(FlValue) arg = fl_value_new_string(kNames[state]);
  for (GList* l = self->windows; l != nullptr; l = l->next) {
    fl_method_channel_invoke_method(
        static_cast<AppWindow*>(l->data)->update_channel, "state", arg, nullptr,
        nullptr, nullptr);
  }
}

// "watch" starts looking for updates, "install" installs the one found.
static void update_method_cb(FlMethodChannel* channel,
                             FlMethodCall* method_call, gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  const gchar* name = fl_method_call_get_name(method_call);
  if (g_strcmp0(name, "watch") == 0) {
    if (self->flatpak_update == nullptr) {
      self->flatpak_update = flatpak_update_new(on_flatpak_update, self);
    }
  } else if (g_strcmp0(name, "install") == 0) {
    if (self->flatpak_update != nullptr) {
      flatpak_update_install(self->flatpak_update);
    }
  } else {
    fl_method_call_respond_not_implemented(method_call, nullptr);
    return;
  }
  fl_method_call_respond_success(method_call, nullptr, nullptr);
}

static gboolean held_elsewhere(AppWindow* self, const gchar* id) {
  gpointer holder = g_hash_table_lookup(self->app->notebooks, id);
  return holder != nullptr && holder != self;
}

// The "abelnotes/windows" channel: the same calls as AppWindows.kt.
static void windows_method_cb(FlMethodChannel* channel,
                              FlMethodCall* method_call, gpointer user_data) {
  AppWindow* self = static_cast<AppWindow*>(user_data);
  MyApplication* app = self->app;
  const gchar* name = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);
  const gchar* id = args != nullptr &&
                            fl_value_get_type(args) == FL_VALUE_TYPE_STRING
                        ? fl_value_get_string(args)
                        : nullptr;
  g_autoptr(FlValue) result = nullptr;
  if (g_strcmp0(name, "claim") == 0) {
    const gboolean free = id == nullptr || !held_elsewhere(self, id);
    if (free && id != nullptr) {
      g_hash_table_insert(app->notebooks, g_strdup(id), self);
    }
    result = fl_value_new_bool(free);
  } else if (g_strcmp0(name, "release") == 0) {
    if (id != nullptr && g_hash_table_lookup(app->notebooks, id) == self) {
      g_hash_table_remove(app->notebooks, id);
    }
  } else if (g_strcmp0(name, "heldElsewhere") == 0) {
    result = fl_value_new_bool(id != nullptr && held_elsewhere(self, id));
  } else if (g_strcmp0(name, "isLeader") == 0) {
    result = fl_value_new_bool(app->windows != nullptr &&
                               app->windows->data == self);
  } else if (g_strcmp0(name, "count") == 0) {
    result = fl_value_new_int(g_list_length(app->windows));
  } else if (g_strcmp0(name, "notifySaved") == 0) {
    for (GList* l = app->windows; id != nullptr && l != nullptr; l = l->next) {
      AppWindow* other = static_cast<AppWindow*>(l->data);
      if (other == self) continue;
      fl_method_channel_invoke_method(other->windows_channel, "saved", args,
                                      nullptr, nullptr, nullptr);
    }
  } else if (g_strcmp0(name, "openInNewWindow") == 0) {
    app_window_new(app, id, nullptr);
    result = fl_value_new_bool(TRUE);
  } else if (g_strcmp0(name, "closeWindow") == 0) {
    gtk_window_close(self->window);  // as its close button
  } else if (g_strcmp0(name, "takeLaunchNotebook") == 0) {
    if (self->launch_notebook != nullptr) {
      result = fl_value_new_string(self->launch_notebook);
      g_clear_pointer(&self->launch_notebook, g_free);
    }
  } else {
    fl_method_call_respond_not_implemented(method_call, nullptr);
    return;
  }
  fl_method_call_respond_success(method_call, result, nullptr);
}

// An engine that goes calls eglTerminate, and the display is the same for the
// whole process: the other windows lost their contexts with it and crashed.
// The display goes with the process instead.
static EGLBoolean keep_egl_display(EGLDisplay display) { return EGL_TRUE; }

// A view that goes also makes its EGL context current on this thread, to
// delete two objects that die with the context anyway, and leaves it there.
// On X11, where GTK draws with GLX, the next frame of another window is then
// an X error, which ends the app. Refused there from the first closed window
// on, but for a view being made. On Wayland GTK itself draws with EGL.
static gboolean on_x11(GtkWindow* window) {
#ifdef GDK_WINDOWING_X11
  return GDK_IS_X11_SCREEN(gtk_window_get_screen(window));
#else
  return FALSE;
#endif
}

static PFNEGLMAKECURRENTPROC real_make_current = nullptr;
static gboolean making_view = FALSE;
static EGLBoolean make_current_unless_leaving(EGLDisplay display,
                                              EGLSurface draw, EGLSurface read,
                                              EGLContext context) {
  if (context != EGL_NO_CONTEXT && !making_view &&
      g_main_context_is_owner(g_main_context_default())) {
    return EGL_FALSE;
  }
  return real_make_current(display, draw, read, context);
}

// Refused, the view still deletes its framebuffer. Without a context that does
// nothing, but epoxy ends the app when it has to look a function up then, and
// a window that was never resized has not called these before.
static void resolve_deletes() {
  const auto set = [](auto* function, const char* name) {
    const auto found =
        reinterpret_cast<std::remove_reference_t<decltype(*function)>>(
            eglGetProcAddress(name));
    if (found != nullptr) *function = found;
  };
  set(&epoxy_glDeleteFramebuffers, "glDeleteFramebuffers");
  set(&epoxy_glDeleteTextures, "glDeleteTextures");
  set(&epoxy_glDeleteRenderbuffers, "glDeleteRenderbuffers");
}

// The saving is over: let the window go. From the main loop, not from inside
// a message of the engine that goes with it.
static gboolean finish_close(gpointer user_data) {
  AppWindow* self = static_cast<AppWindow*>(user_data);
  self->close_timer = 0;
  self->saved = TRUE;
  if (self->app->windows->next == nullptr) {
    gtk_window_close(self->window);  // the last one: the embedder's own way out
  } else {
    if (on_x11(self->window)) {
      if (real_make_current == nullptr) {
        real_make_current = epoxy_eglMakeCurrent;
        epoxy_eglMakeCurrent = make_current_unless_leaving;
        resolve_deletes();
      }
      // Nor may it delete by number in the context of another window.
      gdk_gl_context_clear_current();
    }
    gtk_widget_destroy(GTK_WIDGET(self->window));
  }
  return G_SOURCE_REMOVE;
}

static void on_close_answer(GObject* object, GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(FlMethodResponse) response = fl_method_channel_invoke_method_finish(
      FL_METHOD_CHANNEL(object), result, &error);
  MyApplication* app = MY_APPLICATION(g_application_get_default());
  // The window can be gone by now.
  if (app == nullptr || g_list_find(app->windows, user_data) == nullptr) return;
  AppWindow* self = static_cast<AppWindow*>(user_data);
  if (self->close_timer == 0) return;
  g_source_remove(self->close_timer);
  FlValue* value = response != nullptr && FL_IS_METHOD_SUCCESS_RESPONSE(response)
                       ? fl_method_response_get_result(response, nullptr)
                       : nullptr;
  if (value != nullptr && fl_value_get_type(value) == FL_VALUE_TYPE_BOOL &&
      !fl_value_get_bool(value)) {
    // The disk refused the last changes: Dart asks the user what to do.
    self->close_timer = 0;
    self->closing = FALSE;
    gtk_window_present(self->window);
    return;
  }
  self->close_timer = g_idle_add(finish_close, self);
}

// Before the embedder's handler, which quits the whole app at any window's
// close button. Dart writes what is pending first, for the last window too.
static gboolean on_delete_event(GtkWidget* widget, GdkEvent* event,
                                gpointer user_data) {
  AppWindow* self = static_cast<AppWindow*>(user_data);
  if (self->saved) return FALSE;
  if (self->closing) return TRUE;
  self->closing = TRUE;
  gtk_widget_hide(widget);
  self->close_timer = g_timeout_add_seconds(8, finish_close, self);
  fl_method_channel_invoke_method(self->windows_channel, "close", nullptr,
                                  nullptr, on_close_answer, self);
  return TRUE;
}

static gboolean holds_notebook(gpointer id, gpointer window, gpointer self) {
  return window == self;
}

static void on_window_destroy(GtkWidget* widget, gpointer user_data) {
  AppWindow* self = static_cast<AppWindow*>(user_data);
  self->app->windows = g_list_remove(self->app->windows, self);
  g_hash_table_foreach_remove(self->app->notebooks, holds_notebook, self);
  if (self->close_timer != 0) g_source_remove(self->close_timer);
  g_signal_handlers_disconnect_by_data(self->pen_drag, self);
  g_clear_object(&self->pen_drag);
  g_clear_object(&self->pen_channel);
  g_clear_object(&self->window_channel);
  g_clear_object(&self->file_open_channel);
  g_clear_object(&self->update_channel);
  g_clear_object(&self->windows_channel);
  g_free(self->launch_notebook);
  g_free(self);
}

// Set the window (and taskbar) icon from the bundled Flutter asset.
// Resolves data/flutter_assets/assets/icon/app_icon.png relative to the
// running executable so it works from both the build tree and an installed
// bundle. All failures are non-fatal — the shell just keeps its placeholder.
static void set_window_icon(GtkWindow* window) {
  g_autofree gchar* exe_path = g_file_read_link("/proc/self/exe", nullptr);
  if (exe_path == nullptr) return;
  g_autofree gchar* exe_dir = g_path_get_dirname(exe_path);
  g_autofree gchar* icon_path = g_build_filename(
      exe_dir, "data", "flutter_assets", "assets", "icon", "app_icon.png",
      nullptr);
  if (!g_file_test(icon_path, G_FILE_TEST_EXISTS)) return;
  gtk_window_set_icon_from_file(window, icon_path, nullptr);
}

// Opens a window, on [notebook] when given.
static AppWindow* app_window_new(MyApplication* app, const gchar* notebook,
                                 char** dart_arguments) {
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(app)));
  AppWindow* self = g_new0(AppWindow, 1);
  self->app = app;
  self->window = window;
  self->launch_notebook = g_strdup(notebook);
  app->windows = g_list_append(app->windows, self);

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "AbelNotes");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "AbelNotes");
  }

  // Taskbar / window icon. Flutter's Linux embedder sets none and
  // flutter_launcher_icons doesn't target Linux, so without this the shell
  // shows a generic placeholder. We load the bundled PNG (added to the
  // Flutter asset manifest, see pubspec.yaml) from its path relative to the
  // running executable — works for both the build tree and an installed
  // bundle. Best-effort: a missing file just leaves the placeholder.
  set_window_icon(window);

  gtk_window_set_default_size(window, 1280, 720);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, dart_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  // Before realizing: the view connects its own handler there.
  g_signal_connect(window, "delete-event", G_CALLBACK(on_delete_event), self);
  g_signal_connect(window, "destroy", G_CALLBACK(on_window_destroy), self);
  // The view's own context can't be made current over another window's.
  gdk_gl_context_clear_current();
  making_view = TRUE;
  gtk_widget_realize(GTK_WIDGET(view));
  making_view = FALSE;
  dart_code_keep();

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  // ── Pen-pressure bridge ──────────────────────────────────────────────
  // Register the method channel on the engine's messenger, then observe
  // GDK motion events on the FlView to forward stylus pressure/tilt that
  // Flutter's embedder drops. The view is realized above, so its GdkWindow
  // exists and we can extend its event mask to receive motion + axes.
  FlEngine* engine = fl_view_get_engine(view);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->pen_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), "handwriter/pen_input_linux",
      FL_METHOD_CODEC(codec));

  // Window-control channel (fullscreen for presentation mode).
  self->window_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), "handwriter/window",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->window_channel,
                                            window_method_cb, self, nullptr);
  self->file_open_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), "abelnotes/file_open",
      FL_METHOD_CODEC(codec));
  self->update_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), "abelnotes/flatpak_update",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->update_channel,
                                            update_method_cb, app, nullptr);
  self->windows_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), "abelnotes/windows",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->windows_channel,
                                            windows_method_cb, self, nullptr);
  // Permission-free pressure path: a source-agnostic GtkGestureDrag that
  // reads the GDK pressure axis off its events (see forward_drag_pressure).
  // CAPTURE phase + never claiming = observe without stealing the event from
  // Flutter. Button 0 = react to any contact button.
  GtkGesture* pen_drag = gtk_gesture_drag_new(GTK_WIDGET(view));
  self->pen_drag = pen_drag;
  gtk_event_controller_set_propagation_phase(GTK_EVENT_CONTROLLER(pen_drag),
                                             GTK_PHASE_CAPTURE);
  gtk_gesture_single_set_button(GTK_GESTURE_SINGLE(pen_drag), 0);
  g_signal_connect(pen_drag, "drag-begin", G_CALLBACK(on_pen_drag), self);
  g_signal_connect(pen_drag, "drag-update", G_CALLBACK(on_pen_drag), self);
  g_signal_connect(pen_drag, "drag-end", G_CALLBACK(on_pen_drag_end), self);
  // On the toplevel: Wayland delivers proximity to the surface, not FlView.
  gtk_widget_add_events(GTK_WIDGET(window), GDK_PROXIMITY_OUT_MASK);
  g_signal_connect(window, "proximity-out-event",
                   G_CALLBACK(on_pen_proximity_out), self);

  gtk_widget_grab_focus(GTK_WIDGET(view));
  return self;
}

// The window used last, for what a later launch asks. Not one that is hidden
// and saving: it is about to go.
static AppWindow* current_window(MyApplication* self) {
  GtkWindow* active = gtk_application_get_active_window(GTK_APPLICATION(self));
  AppWindow* oldest = nullptr;
  for (GList* l = self->windows; l != nullptr; l = l->next) {
    AppWindow* w = static_cast<AppWindow*>(l->data);
    if (w->closing) continue;
    if (w->window == active) return w;
    if (oldest == nullptr) oldest = w;
  }
  return oldest;
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  // A later launch shows the window that is there; "--new-window" opens one.
  AppWindow* current = current_window(self);
  if (current != nullptr) {
    gtk_window_present(current->window);
  } else {
    app_window_new(self, nullptr, self->dart_entrypoint_arguments);
  }
}

static void on_new_window(GSimpleAction* action, GVariant* parameter,
                          gpointer user_data) {
  app_window_new(MY_APPLICATION(user_data), nullptr, nullptr);
}

// Implements GApplication::open: notebook files from a later launch.
static void my_application_open(GApplication* application, GFile** files,
                                gint n_files, const gchar* hint) {
  MyApplication* self = MY_APPLICATION(application);
  if (current_window(self) == nullptr) my_application_activate(application);
  AppWindow* current = current_window(self);
  for (gint i = 0; i < n_files; i++) {
    g_autofree gchar* path = g_file_get_path(files[i]);
    if (path == nullptr) continue;
    g_autoptr(FlValue) arg = fl_value_new_string(path);
    fl_method_channel_invoke_method(current->file_open_channel, "open", arg,
                                    nullptr, nullptr, nullptr);
  }
  gtk_window_present(current->window);
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }
  *exit_status = 0;
  gboolean new_window = FALSE;
  for (gchar** arg = *arguments + 1; *arg != nullptr; arg++) {
    if (g_strcmp0(*arg, "--new-window") == 0) new_window = TRUE;
  }

  // Another instance is running: two processes writing one local store
  // corrupt it, so hand over the files (or just raise it) and quit.
  if (g_application_get_is_remote(application)) {
    g_autoptr(GPtrArray) files = g_ptr_array_new_with_free_func(g_object_unref);
    for (gchar** arg = *arguments + 1; *arg != nullptr; arg++) {
      if ((*arg)[0] == '-') continue;
      g_ptr_array_add(files, g_file_new_for_commandline_arg(*arg));
    }
    if (files->len > 0) {
      g_application_open(application,
                         reinterpret_cast<GFile**>(files->pdata), files->len,
                         "");
    } else if (new_window) {
      g_action_group_activate_action(G_ACTION_GROUP(application), "new-window",
                                     nullptr);
    } else {
      g_application_activate(application);
    }
    return TRUE;
  }

  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);
  g_application_activate(application);
  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
  // What a second process sends for "--new-window".
  g_autoptr(GSimpleAction) action = g_simple_action_new("new-window", nullptr);
  g_signal_connect(action, "activate", G_CALLBACK(on_new_window), application);
  g_action_map_add_action(G_ACTION_MAP(application), G_ACTION(action));
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_pointer(&self->flatpak_update, flatpak_update_free);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->open = my_application_open;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {
  epoxy_eglTerminate = keep_egl_display;
  self->notebooks =
      g_hash_table_new_full(g_str_hash, g_str_equal, g_free, nullptr);
}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_HANDLES_OPEN, nullptr));
}
