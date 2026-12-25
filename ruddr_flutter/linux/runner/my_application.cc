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

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  FlMethodChannel* notifications;
  // The app's window, or null once it's gone.
  GtkWindow* window;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// What Reopen starts the new app with, for it to take the running one's place
// (reopen.dart, InstalledApp.replaces).
static const gchar kReplaces[] = "--replaces-running";

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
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

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  // Opened again while it runs, its window comes forward (platform.md, One
  // Ruddr a person), with the click's token, which GTK has taken by now. One
  // that hasn't shown yet shows by itself, once it's drawn.
  if (self->window != nullptr) {
    if (gtk_widget_get_visible(GTK_WIDGET(self->window))) {
      gtk_window_present(self->window);
    }
    return;
  }
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  g_set_weak_pointer(&self->window, window);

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

// Implements GApplication::name_lost: Reopen's new app has taken this one's
// place. This one closes itself, having kept its view (reopen.dart), where
// GLib would end it at once.
static gboolean my_application_name_lost(GApplication* application) {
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
  g_clear_weak_pointer(&self->window);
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

static void my_application_init(MyApplication* self) {}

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
