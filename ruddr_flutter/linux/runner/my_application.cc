#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#include <pwd.h>
#include <unistd.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif
#ifdef GDK_WINDOWING_WAYLAND
#include <gdk/gdkwayland.h>
#endif

#include "../../windows/runner/closed_window.h"
#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  FlMethodChannel* notifications;
  FlMethodChannel* closed_channel;
  FlMethodChannel* clipboard;
  // The app's window, or null once it's gone.
  GtkWindow* window;
  // What closing it does (closed_window.h).
  ClosedWindow* closed;
  // Who has the app's place on the session's bus, once another took it; and
  // what takes it back for this one, where that one went and this one is here
  // still.
  guint place_watch;
  guint place_left;
  GtkApplication* place;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// What Reopen starts the new app with, for it to take the running one's place
// (reopen.dart, InstalledApp.replaces).
static const gchar kReplaces[] = "--replaces-running";

// What it starts the new app with, after that, for its window to stay closed as
// this one's is (reopen.dart, InstalledApp.startsClosed). The app has it too.
static const gchar kClosed[] = "--closed";

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  if (g_strv_contains(self->dart_entrypoint_arguments, kClosed)) return;
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// The window has shown, or is hidden: tells the app which (window_system.dart,
// ClosedWindow).
static void turned_cb(MyApplication* self) {
  if (self->window == nullptr) return;
  const bool visible = gtk_widget_get_visible(GTK_WIDGET(self->window));
  if (!self->closed->Tells(visible) || self->closed_channel == nullptr) return;
  g_autoptr(FlValue) closed = fl_value_new_bool(!visible);
  fl_method_channel_invoke_method(self->closed_channel, "closed", closed,
                                  nullptr, nullptr, nullptr);
}

// Tells Flutter that the pointer has left the window, as nothing does while
// it's hidden: the ✕ you close it by would open again lit, with its tip.
static void pointer_leaves(GtkWidget* window) {
  GtkWidget* view = gtk_bin_get_child(GTK_BIN(window));
  g_autoptr(GList) parts = gtk_container_get_children(GTK_CONTAINER(view));
  for (GList* part = parts; part != nullptr; part = part->next) {
    // The part of its view that Flutter hears the pointer by.
    if (!GTK_IS_EVENT_BOX(part->data)) continue;
    GtkWidget* hears = GTK_WIDGET(part->data);
    GdkWindow* on = gtk_widget_get_window(hears);
    if (on == nullptr) continue;
    g_autoptr(GdkEvent) left = gdk_event_new(GDK_LEAVE_NOTIFY);
    left->crossing.window = GDK_WINDOW(g_object_ref(on));
    left->crossing.time = g_get_monotonic_time() / 1000;
    left->crossing.mode = GDK_CROSSING_NORMAL;
    GdkSeat* seat =
        gdk_display_get_default_seat(gtk_widget_get_display(hears));
    gdk_event_set_device(left, gdk_seat_get_pointer(seat));
    gtk_widget_event(hears, left);
  }
}

// The desktop, or the app, asks to close the window, which is hidden where
// Ruddr goes on without it. X11's window managers place one that shows again
// where they like, unless it asks for its place.
static gboolean delete_event_cb(MyApplication* self) {
  GtkWidget* window = GTK_WIDGET(self->window);
  if (!self->closed->Hides(gtk_widget_get_visible(window))) return FALSE;
  gint x, y;
  gtk_window_get_position(self->window, &x, &y);
  pointer_leaves(window);
  gtk_widget_hide(window);
  gtk_window_move(self->window, x, y);
  return TRUE;
}

// Opens the window in front, shown again where it was closed: one not drawn
// yet shows by itself, once it is.
static void open_window(MyApplication* self) {
  if (self->window == nullptr) return;
  if (self->closed->Opens()) gtk_window_present(self->window);
}

// Has Flutter draw nothing, as it does for a window that's hidden: one that
// never showed counts as shown (fl_window_state_monitor.cc).
static void draw_nothing(FlBinaryMessenger* messenger) {
  g_autoptr(FlStringCodec) codec = fl_string_codec_new();
  g_autoptr(FlValue) state = fl_value_new_string("AppLifecycleState.hidden");
  g_autoptr(GBytes) message = fl_message_codec_encode_message(
      FL_MESSAGE_CODEC(codec), state, nullptr);
  fl_binary_messenger_send_on_channel(messenger, "flutter/lifecycle", message,
                                      nullptr, nullptr, nullptr);
}

// The app's `ruddr/closed` (window_system.dart, ClosedWindow).
static void closed_call_cb(FlMethodChannel* channel, FlMethodCall* call,
                           gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  const gchar* name = fl_method_call_get_name(call);
  FlValue* arguments = fl_method_call_get_args(call);
  const bool yes = fl_value_get_type(arguments) == FL_VALUE_TYPE_BOOL &&
                   fl_value_get_bool(arguments);
  if (self->window == nullptr) {
    fl_method_call_respond_error(call, "closed", "The window is gone.", nullptr,
                                 nullptr);
  } else if (g_strcmp0(name, "goesOn") == 0) {
    self->closed->GoesOn(yes);
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else if (g_strcmp0(name, "drawn") == 0) {
    const bool opened = self->closed->Drawn();
    if (!opened) {
      // GTK keeps it for when it shows.
      if (yes) gtk_window_maximize(self->window);
      GtkWidget* view = gtk_bin_get_child(GTK_BIN(self->window));
      draw_nothing(
          fl_engine_get_binary_messenger(fl_view_get_engine(FL_VIEW(view))));
    }
    g_autoptr(FlValue) result = fl_value_new_bool(opened);
    fl_method_call_respond_success(call, result, nullptr);
  } else if (g_strcmp0(name, "open") == 0) {
    open_window(self);
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else if (g_strcmp0(name, "closed") == 0) {
    g_autoptr(FlValue) closed =
        fl_value_new_bool(!gtk_widget_get_visible(GTK_WIDGET(self->window)));
    fl_method_call_respond_success(call, closed, nullptr);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
  }
}

// Takes the token a notification's click brings (linux_notifications.dart),
// which GTK gives the desktop as the window next comes forward: Wayland leaves
// a window with none behind. X11 needs none.
static void notifications_call_cb(FlMethodChannel* channel, FlMethodCall* call,
                                  gpointer user_data) {
  FlValue* token = fl_method_call_get_args(call);
  if (g_strcmp0(fl_method_call_get_name(call), "token") != 0 ||
      fl_value_get_type(token) != FL_VALUE_TYPE_STRING) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
#ifdef GDK_WINDOWING_WAYLAND
  GdkDisplay* display = gdk_display_get_default();
  if (GDK_IS_WAYLAND_DISPLAY(display)) {
    gdk_wayland_display_set_startup_notification_id(
        display, fl_value_get_string(token));
  }
#endif
  fl_method_call_respond_success(call, nullptr, nullptr);
}

// Answers `holdsPicture` by the kinds what you copied comes in, which the
// clipboard lists with none of it read: a picture's, or files', any of which
// may be one.
static void copied_kinds_cb(GtkClipboard* clipboard, GdkAtom* kinds, gint count,
                            gpointer user_data) {
  g_autoptr(FlMethodCall) call = FL_METHOD_CALL(user_data);
  g_autoptr(FlValue) picture = fl_value_new_bool(
      kinds != nullptr && (gtk_targets_include_image(kinds, count, FALSE) ||
                           gtk_targets_include_uri(kinds, count)));
  fl_method_call_respond_success(call, picture, nullptr);
}

// Whether what you copied is a picture, for a box's menu to offer Paste
// (composer_images.dart).
static void clipboard_call_cb(FlMethodChannel* channel, FlMethodCall* call,
                              gpointer user_data) {
  if (g_strcmp0(fl_method_call_get_name(call), "holdsPicture") != 0) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  gtk_clipboard_request_targets(
      gtk_clipboard_get_default(gdk_display_get_default()), copied_kinds_cb,
      g_object_ref(call));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  // Opened again while it runs, its window comes forward (platform.md, One
  // Ruddr a person), with the click's token, which GTK has taken by now.
  if (self->window != nullptr) {
    open_window(self);
    return;
  }
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  g_set_weak_pointer(&self->window, window);
  g_signal_connect_swapped(window, "show", G_CALLBACK(turned_cb), self);
  g_signal_connect_swapped(window, "hide", G_CALLBACK(turned_cb), self);
  // Before Flutter's own and window_manager's, which would end the app.
  g_signal_connect_swapped(window, "delete-event", G_CALLBACK(delete_event_cb),
                           self);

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
    gtk_header_bar_set_title(header_bar, "Ruddr");
    // With none of GTK's own buttons, as the app hides this bar and draws its
    // own (window_bar.dart): GTK would load a picture for each as it measures
    // the bar, and end the app where the system can't load one (L632).
    gtk_header_bar_set_show_close_button(header_bar, FALSE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Ruddr");
  }

  gtk_window_set_default_size(window, 1280, 800);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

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
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->notifications = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "ruddr/notifications", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->notifications, notifications_call_cb, nullptr, nullptr);
  self->closed_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)), "ruddr/closed",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->closed_channel,
                                            closed_call_cb, self, nullptr);
  self->clipboard = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "ruddr/clipboard", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->clipboard, clipboard_call_cb,
                                            nullptr, nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  // Reopen's new app takes the place of the one that started it, which then
  // closes itself: without this it would bring that one forward and end.
  if (self->dart_entrypoint_arguments[0] != nullptr &&
      g_strcmp0(self->dart_entrypoint_arguments[0], kReplaces) == 0) {
    g_strfreev(self->dart_entrypoint_arguments);
    self->dart_entrypoint_arguments = g_strdupv(*arguments + 2);
    g_application_set_flags(
        application, static_cast<GApplicationFlags>(
                         g_application_get_flags(application) |
                         G_APPLICATION_REPLACE));
  }

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// GLib would end an application that loses its place at once.
static gboolean stays_cb() { return TRUE; }

// The new version that took this one's place has gone, having not started
// (reopen.dart): this one takes it back, for the next start of Ruddr to find
// it. GLib takes a place for an application only as it registers, so another
// has it for this one, and hands on each start.
static gboolean take_back_cb(gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  self->place_left = 0;
  g_clear_object(&self->place);
  g_autoptr(GtkApplication) place = gtk_application_new(
      g_application_get_application_id(G_APPLICATION(self)),
      G_APPLICATION_ALLOW_REPLACEMENT);
  g_signal_connect_swapped(place, "activate", G_CALLBACK(open_window), self);
  g_signal_connect(place, "name-lost", G_CALLBACK(stays_cb), nullptr);
  g_autoptr(GError) error = nullptr;
  if (!g_application_register(G_APPLICATION(place), nullptr, &error)) {
    g_warning("Failed to take its place back: %s", error->message);
  } else if (!g_application_get_is_remote(G_APPLICATION(place))) {
    self->place = GTK_APPLICATION(g_steal_pointer(&place));
  }
  return G_SOURCE_REMOVE;
}

// GLib says that the place was left where another takes it from this one too,
// and at once who has it then. Registering would wait for that one, which may
// hang.
static void place_left_cb(GDBusConnection* connection, const gchar* id,
                          gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (self->place_left == 0) self->place_left = g_idle_add(take_back_cb, self);
}

static void place_taken_cb(GDBusConnection* connection, const gchar* id,
                           const gchar* owner, gpointer user_data) {
  g_clear_handle_id(&MY_APPLICATION(user_data)->place_left, g_source_remove);
}

// Implements GApplication::name_lost: Reopen's new app has taken this one's
// place. This one ends itself once that one is up, having kept its view, or
// goes on where it doesn't start (reopen.dart).
static gboolean my_application_name_lost(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (self->place_watch == 0) {
    self->place_watch = g_bus_watch_name_on_connection(
        g_application_get_dbus_connection(application),
        g_application_get_application_id(application),
        G_BUS_NAME_WATCHER_FLAGS_NONE, place_taken_cb, place_left_cb, self,
        nullptr);
  }
  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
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
  g_clear_object(&self->notifications);
  g_clear_object(&self->closed_channel);
  g_clear_object(&self->clipboard);
  g_clear_handle_id(&self->place_watch, g_bus_unwatch_name);
  g_clear_handle_id(&self->place_left, g_source_remove);
  g_clear_object(&self->place);
  g_clear_weak_pointer(&self->window);
  delete self->closed;
  self->closed = nullptr;
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->name_lost = my_application_name_lost;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {
  self->closed = new ClosedWindow();
}

// The id one Ruddr alone holds on the session's bus: the app's own, for the
// places it keeps in your home (window_place.dart, keptFileHere). A build that
// runs from places of its own has another, by their folder, and so stands
// beside it.
static gchar* id_of_places() {
  const gchar* state = g_getenv("XDG_STATE_HOME");
  g_autofree gchar* folder =
      state != nullptr
          ? g_canonicalize_filename(state, nullptr)
          : g_build_filename(g_get_home_dir(), ".local", "state", nullptr);
  const struct passwd* person = getpwuid(getuid());
  if (person != nullptr) {
    g_autofree gchar* own =
        g_build_filename(person->pw_dir, ".local", "state", nullptr);
    if (g_strcmp0(folder, own) == 0) return g_strdup(APPLICATION_ID);
  }
  g_autofree gchar* sum =
      g_compute_checksum_for_string(G_CHECKSUM_SHA256, folder, -1);
  return g_strdup_printf("%s.places%.16s", APPLICATION_ID, sum);
}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  g_autofree gchar* id = id_of_places();
  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", id, "flags",
                                     G_APPLICATION_ALLOW_REPLACEMENT, nullptr));
}
