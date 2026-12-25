#include "include/desktop_drop/desktop_drop_plugin.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>
#include <stdlib.h>
#include <string.h>
#include <sys/utsname.h>

#define DESKTOP_DROP_PLUGIN(obj) \
  (G_TYPE_CHECK_INSTANCE_CAST((obj), desktop_drop_plugin_get_type(), \
                              DesktopDropPlugin))

struct _DesktopDropPlugin {
  GObject parent_instance;
};

static gboolean isKDE = FALSE;
static gboolean ignoreNext = FALSE;

G_DEFINE_TYPE(DesktopDropPlugin, desktop_drop_plugin, g_object_get_type())

// Ruddr (A541): what's taken, the first of these the source gives: files and
// addresses; a picture's own bytes, as Chrome gives them, their type naming
// the file; or the address Chrome gives for the rest. No words.
static const char *kUris = "text/uri-list";
static const char *kBytes = "application/octet-stream;name=";
static const char *kAddress = "text/x-moz-url";

static GdkAtom taken_from(GdkDragContext *context) {
  if (!(gdk_drag_context_get_actions(context) & GDK_ACTION_COPY)) return GDK_NONE;
  GdkAtom bytes = GDK_NONE;
  GdkAtom address = GDK_NONE;
  for (GList *each = gdk_drag_context_list_targets(context); each != nullptr; each = each->next) {
    auto target = GDK_POINTER_TO_ATOM(each->data);
    g_autofree gchar *name = gdk_atom_name(target);
    if (g_strcmp0(name, kUris) == 0) return target;
    if (g_str_has_prefix(name, kBytes)) bytes = target;
    if (g_strcmp0(name, kAddress) == 0) address = target;
  }
  return bytes != GDK_NONE ? bytes : address;
}

// Ruddr (A541): the name in `...;name="<name>"`, with no folder of its own.
static gchar *name_in(const gchar *type) {
  g_autofree gchar *quoted = g_strdup(type + strlen(kBytes));
  auto length = strlen(quoted);
  auto *name = quoted;
  if (length >= 2 && quoted[0] == '"' && quoted[length - 1] == '"') {
    quoted[length - 1] = 0;
    name++;
  }
  auto *out = g_string_new(nullptr);
  for (; *name != 0; name++) {
    if (*name == '\\' && name[1] != 0) name++;
    g_string_append_c(out, *name == '/' ? '_' : *name);
  }
  if (out->len == 0 || g_strcmp0(out->str, ".") == 0 || g_strcmp0(out->str, "..") == 0) {
    g_string_assign(out, "dropped");
  }
  return g_string_free(out, FALSE);
}

// Ruddr (A541): what was dropped, as a `text/uri-list` names it: bytes are
// written into a folder of their own first. Null for nothing.
static gchar *uris_of(GtkSelectionData *sdata) {
  auto *data = gtk_selection_data_get_data(sdata);
  auto length = gtk_selection_data_get_length(sdata);
  if (data == nullptr || length <= 0) return nullptr;
  g_autofree gchar *type = gdk_atom_name(gtk_selection_data_get_target(sdata));
  if (g_str_has_prefix(type, kBytes)) {
    g_autofree gchar *folder = g_dir_make_tmp("ruddr-drop-XXXXXX", nullptr);
    if (folder == nullptr) return nullptr;
    g_autofree gchar *name = name_in(type);
    g_autofree gchar *path = g_build_filename(folder, name, nullptr);
    if (!g_file_set_contents(path, reinterpret_cast<const gchar *>(data), length, nullptr)) return nullptr;
    return g_filename_to_uri(path, nullptr, nullptr);
  }
  if (g_strcmp0(type, kAddress) == 0) {
    // The address, a line's end, then its title, in UTF-16.
    gchar *both = g_utf16_to_utf8(reinterpret_cast<const gunichar2 *>(data), length / 2, nullptr, nullptr, nullptr);
    if (both != nullptr) both[strcspn(both, "\r\n")] = 0;
    return both;
  }
  return g_strndup(reinterpret_cast<const gchar *>(data), length);
}

void on_drag_data_received(GtkWidget *widget, GdkDragContext *drag_context,
                           gint x, gint y, GtkSelectionData *sdata, guint info,
                           guint time, gpointer user_data) {
  auto *channel = static_cast<FlMethodChannel *>(user_data);
  // Ruddr (A541): a source that gives nothing after all.
  g_autofree gchar *uris = uris_of(sdata);
  gtk_drag_finish(drag_context, uris != nullptr, FALSE, time);
  if (uris == nullptr) return;
  double point[] = {double(x), double(y)};
  g_autoptr(FlValue) args = fl_value_new_list();
  fl_value_append_take(args, fl_value_new_string(uris));
  fl_value_append_take(args, fl_value_new_float_list(point, 2));
  fl_method_channel_invoke_method(channel, "performOperation_linux", args,
                                  nullptr, nullptr, nullptr);
}

// Ruddr (A541): GTK's own way takes types named beforehand alone, and the
// type of a picture's bytes holds its name.
gboolean on_drag_motion(GtkWidget *widget, GdkDragContext *drag_context,
                        gint x, gint y, guint time, gpointer user_data) {
  if (taken_from(drag_context) == GDK_NONE) {
    gdk_drag_status(drag_context, static_cast<GdkDragAction>(0), time);
    return FALSE;
  }
  gdk_drag_status(drag_context, GDK_ACTION_COPY, time);
  if (ignoreNext) {
    ignoreNext = FALSE;
    return TRUE;
  }

  auto *channel = static_cast<FlMethodChannel *>(user_data);
  double point[] = {double(x), double(y)};
  g_autoptr(FlValue) args = fl_value_new_float_list(point, 2);
  fl_method_channel_invoke_method(channel, "updated", args,
                                  nullptr, nullptr, nullptr);
  return TRUE;
}

// Ruddr (A541): asks for what it brings, which on_drag_data_received hears.
gboolean on_drag_drop(GtkWidget *widget, GdkDragContext *drag_context,
                      gint x, gint y, guint time, gpointer user_data) {
  auto target = taken_from(drag_context);
  if (target == GDK_NONE) return FALSE;
  gtk_drag_get_data(widget, drag_context, target, time);
  return TRUE;
}

void on_drag_leave(GtkWidget *widget, GdkDragContext *drag_context, guint time, gpointer user_data) {
  auto *channel = static_cast<FlMethodChannel *>(user_data);
  fl_method_channel_invoke_method(channel, "exited", nullptr,
                                  nullptr, nullptr, nullptr);
}

// Called when a method call is received from Flutter.
static void desktop_drop_plugin_handle_method_call(
    DesktopDropPlugin *self,
    FlMethodCall *method_call) {
  fl_method_call_respond_not_implemented(method_call, nullptr);
}

static void desktop_drop_plugin_dispose(GObject *object) {
  G_OBJECT_CLASS(desktop_drop_plugin_parent_class)->dispose(object);
}

static void desktop_drop_plugin_class_init(DesktopDropPluginClass *klass) {
  G_OBJECT_CLASS(klass)->dispose = desktop_drop_plugin_dispose;
}

static void desktop_drop_plugin_init(DesktopDropPlugin *self) {
  const char * desktopEnv = getenv("XDG_CURRENT_DESKTOP");
  if (desktopEnv) {
    const char * lowercaseDesktopEnv = g_ascii_strdown(desktopEnv, -1);

    if (strcmp(lowercaseDesktopEnv, "kde") == 0 || strcmp(lowercaseDesktopEnv, "plasma") == 0) {
        isKDE = TRUE;
    }
  }
}

static gboolean on_focus_in_event(GtkWidget *widget, GdkEventFocus *event, gpointer user_data) {
  if (isKDE) {
    ignoreNext = TRUE;
  }
  return FALSE;
}

static void method_call_cb(FlMethodChannel *channel, FlMethodCall *method_call,
                           gpointer user_data) {
  DesktopDropPlugin *plugin = DESKTOP_DROP_PLUGIN(user_data);
  desktop_drop_plugin_handle_method_call(plugin, method_call);
}

void desktop_drop_plugin_register_with_registrar(FlPluginRegistrar *registrar) {
  DesktopDropPlugin *plugin = DESKTOP_DROP_PLUGIN(
      g_object_new(desktop_drop_plugin_get_type(), nullptr));

  auto *fl_view = fl_plugin_registrar_get_view(registrar);
  // Ruddr (A541): what it takes is on_drag_motion's to say.
  gtk_drag_dest_set(GTK_WIDGET(fl_view), static_cast<GtkDestDefaults>(0), nullptr, 0, GDK_ACTION_COPY);

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel *channel =
      fl_method_channel_new(fl_plugin_registrar_get_messenger(registrar),
                            "desktop_drop",
                            FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, method_call_cb,
                                            g_object_ref(plugin),
                                            g_object_unref);

  g_signal_connect(fl_view, "drag-motion",
                   G_CALLBACK(on_drag_motion), channel);
  g_signal_connect(fl_view, "drag-drop",
                   G_CALLBACK(on_drag_drop), channel);
  g_signal_connect(GTK_WIDGET(fl_view), "drag-data-received",
                   G_CALLBACK(on_drag_data_received), channel);
  g_signal_connect(GTK_WIDGET(fl_view), "drag-leave",
                   G_CALLBACK(on_drag_leave), channel);
  g_signal_connect(fl_view, "focus-in-event",
                   G_CALLBACK(on_focus_in_event), nullptr);

  g_object_unref(plugin);
}
