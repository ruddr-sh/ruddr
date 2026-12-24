#ifndef FLUTTER_INAPPWEBVIEW_PLUGIN_WEB_RESOURCE_ERROR_H_
#define FLUTTER_INAPPWEBVIEW_PLUGIN_WEB_RESOURCE_ERROR_H_

#include <flutter_linux/flutter_linux.h>
#include <glib.h>

#include <cstdint>
#include <string>

namespace flutter_inappwebview_plugin {

class WebResourceError {
 public:
  const std::string description;
  const std::string type;

  // Ruddr (A485): by the type's own name, WebResourceErrorType's value, in
  // place of a number, which for Linux it has for six of its types alone.
  WebResourceError(const std::string& description, const std::string& type);
  WebResourceError(FlValue* map);

  /// Ruddr (A485): the type of a load's error, by its domain and its code.
  static std::string typeOf(const GError* error);

  ~WebResourceError() = default;

  FlValue* toFlValue() const;
};

}  // namespace flutter_inappwebview_plugin

#endif  // FLUTTER_INAPPWEBVIEW_PLUGIN_WEB_RESOURCE_ERROR_H_
