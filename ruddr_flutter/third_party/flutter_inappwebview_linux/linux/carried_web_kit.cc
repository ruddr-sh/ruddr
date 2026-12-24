// Ruddr (A485): what the app links of this plugin. It loads the plugin itself,
// and the WebKit the app carries, once the app asks (linux_web_kit.dart), so
// that the app starts where no WebKit can, with nothing of it in its memory.

#include "include/flutter_inappwebview_linux/flutter_inappwebview_linux_plugin.h"

#include <dlfcn.h>
#include <flutter_linux/flutter_linux.h>

#include <string>

namespace {

// What this plugin is given as the app starts, which lasts as long as the app.
struct CarriedWebKit {
  FlPluginRegistrar* registrar;
  FlMethodChannel* channel;
  bool loaded = false;
};

// The folder of the program that runs, wherever it is by now: a new version
// that goes in sets it aside, with its lib/ (linux/install.sh).
std::string ProgramFolder() {
  g_autofree gchar* program = g_file_read_link("/proc/self/exe", nullptr);
  if (program == nullptr) return "";
  g_autofree gchar* folder = g_path_get_dirname(program);
  return folder;
}

// WebKit hands the app the certificates it reads, which GIO holds by a module
// that a system may lack (glib-networking): the one beside WebKit serves there.
void HaveTls(const std::string& folder) {
  // GIO looks for its modules as it's first asked for what one gives.
  g_vfs_get_default();
  GIOExtensionPoint* point =
      g_io_extension_point_lookup(G_TLS_BACKEND_EXTENSION_POINT_NAME);
  GList* found =
      point == nullptr ? nullptr : g_io_extension_point_get_extensions(point);
  for (; found != nullptr; found = found->next) {
    // GIO's own, which holds none.
    auto* extension = static_cast<GIOExtension*>(found->data);
    if (g_strcmp0(g_io_extension_get_name(extension), "dummy") != 0) return;
  }
  g_io_modules_scan_all_in_directory((folder + "/gio").c_str());
}

// Opens the library at path, or says why it didn't open.
void* Open(const std::string& path, std::string* why) {
  void* library = dlopen(path.c_str(), RTLD_LAZY | RTLD_LOCAL);
  if (library == nullptr) *why = dlerror();
  return library;
}

// Loads the WebKit in folder and the plugin that draws with it, and registers
// that one, as the app would have. Says why when it can't, with none of it
// registered.
std::string Load(CarriedWebKit* carried, const std::string& folder) {
  std::string why;
  HaveTls(folder);
  // By its path, before the plugin asks for it by its name.
  if (Open(folder + "/libWPEWebKit-2.0.so.1", &why) == nullptr) return why;
  void* plugin = Open(ProgramFolder() + "/lib/libruddr_web_view.so", &why);
  if (plugin == nullptr) return why;
  auto registered = reinterpret_cast<void (*)(FlPluginRegistrar*)>(dlsym(
      plugin, "flutter_inappwebview_linux_plugin_register_with_registrar"));
  if (registered == nullptr) return dlerror();
  registered(carried->registrar);
  carried->loaded = true;
  return "";
}

// "load", with the folder of the WebKit to load, by its full path.
void OnCall(FlMethodChannel*, FlMethodCall* call, gpointer data) {
  auto* carried = static_cast<CarriedWebKit*>(data);
  FlValue* folder = fl_method_call_get_args(call);
  if (g_strcmp0(fl_method_call_get_name(call), "load") != 0 ||
      folder == nullptr || fl_value_get_type(folder) != FL_VALUE_TYPE_STRING) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  std::string why =
      carried->loaded ? "" : Load(carried, fl_value_get_string(folder));
  if (why.empty()) {
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else {
    fl_method_call_respond_error(call, "not-loaded", why.c_str(), nullptr,
                                 nullptr);
  }
}

}  // namespace

void flutter_inappwebview_linux_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  auto* carried = new CarriedWebKit;
  carried->registrar = FL_PLUGIN_REGISTRAR(g_object_ref(registrar));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  carried->channel =
      fl_method_channel_new(fl_plugin_registrar_get_messenger(registrar),
                            "ruddr/web_kit", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(carried->channel, OnCall, carried,
                                            nullptr);
}
