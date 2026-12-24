#include "web_resource_error.h"

#include <gio/gio.h>
#include <wpe/webkit.h>

#include "../utils/flutter.h"

namespace flutter_inappwebview_plugin {

WebResourceError::WebResourceError(const std::string& description, const std::string& type)
    : description(description), type(type) {}

WebResourceError::WebResourceError(FlValue* map)
    : description(get_fl_map_value<std::string>(map, "description", "")),
      type(get_fl_map_value<std::string>(map, "type", "UNKNOWN")) {}

// Ruddr (A485)
std::string WebResourceError::typeOf(const GError* error) {
  if (error == nullptr) {
    return "UNKNOWN";
  }
  // A load that another took the place of, or that WebKit let go.
  if (g_error_matches(error, WEBKIT_NETWORK_ERROR, WEBKIT_NETWORK_ERROR_CANCELLED) ||
      g_error_matches(error, WEBKIT_POLICY_ERROR,
                      WEBKIT_POLICY_ERROR_FRAME_LOAD_INTERRUPTED_BY_POLICY_CHANGE) ||
      g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) {
    return "CANCELLED";
  }
  if (g_error_matches(error, WEBKIT_NETWORK_ERROR, WEBKIT_NETWORK_ERROR_UNKNOWN_PROTOCOL)) {
    return "UNSUPPORTED_SCHEME";
  }
  if (g_error_matches(error, WEBKIT_NETWORK_ERROR, WEBKIT_NETWORK_ERROR_FILE_DOES_NOT_EXIST)) {
    return "FILE_NOT_FOUND";
  }
  if (error->domain == G_TLS_ERROR) {
    return "SECURE_CONNECTION_FAILED";
  }
  if (error->domain == g_quark_from_static_string("soup-session-error-quark")) {
    // SOUP_SESSION_ERROR_TOO_MANY_REDIRECTS
    return error->code == 5 ? "TOO_MANY_REDIRECTS" : "UNKNOWN";
  }
  const bool named = error->domain == G_RESOLVER_ERROR ||
                     g_error_matches(error, G_IO_ERROR, G_IO_ERROR_HOST_NOT_FOUND);
  const bool reached = !g_error_matches(error, G_IO_ERROR, G_IO_ERROR_NETWORK_UNREACHABLE);
  if (named || !reached) {
    return reached && g_network_monitor_get_network_available(g_network_monitor_get_default())
               ? "HOST_LOOKUP"
               : "NOT_CONNECTED_TO_INTERNET";
  }
  if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CONNECTION_REFUSED) ||
      g_error_matches(error, G_IO_ERROR, G_IO_ERROR_HOST_UNREACHABLE)) {
    return "CANNOT_CONNECT_TO_HOST";
  }
  if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_TIMED_OUT)) {
    return "TIMEOUT";
  }
  if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CONNECTION_CLOSED) ||
      g_error_matches(error, G_IO_ERROR, G_IO_ERROR_PARTIAL_INPUT)) {
    return "NETWORK_CONNECTION_LOST";
  }
  return "UNKNOWN";
}

FlValue* WebResourceError::toFlValue() const {
  return to_fl_map({
      {"description", make_fl_value(description)},
      {"type", make_fl_value(type)},
  });
}

}  // namespace flutter_inappwebview_plugin
