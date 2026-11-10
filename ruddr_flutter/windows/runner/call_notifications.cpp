#include "call_notifications.h"

#include <flutter/standard_method_codec.h>
#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Notifications.h>

#include <string>
#include <variant>

namespace {

using winrt::Windows::Data::Xml::Dom::XmlDocument;
using winrt::Windows::UI::Notifications::ToastNotification;
using winrt::Windows::UI::Notifications::ToastNotificationManager;

// The one group every call's notification is in.
constexpr wchar_t kGroup[] = L"calls";

// The string [name] holds in [arguments], or empty.
std::string ArgumentOf(const flutter::EncodableValue* arguments,
                       const char* name) {
  const auto* map = std::get_if<flutter::EncodableMap>(arguments);
  if (!map) return {};
  const auto found = map->find(flutter::EncodableValue(name));
  if (found == map->end()) return {};
  const auto* value = std::get_if<std::string>(&found->second);
  return value ? *value : std::string();
}

}  // namespace

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
CallNotificationsChannel(flutter::BinaryMessenger* messenger) {
  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "ruddr/notifications",
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        const auto* arguments = call.arguments();
        const auto app = winrt::to_hstring(ArgumentOf(arguments, "app"));
        const auto tag = winrt::to_hstring(ArgumentOf(arguments, "tag"));
        try {
          if (call.method_name() == "show") {
            XmlDocument xml;
            xml.LoadXml(winrt::to_hstring(ArgumentOf(arguments, "xml")));
            ToastNotification toast(xml);
            toast.Tag(tag);
            toast.Group(kGroup);
            ToastNotificationManager::CreateToastNotifier(app).Show(toast);
            result->Success();
          } else if (call.method_name() == "remove") {
            ToastNotificationManager::History().Remove(tag, kGroup, app);
            result->Success();
          } else {
            result->NotImplemented();
          }
        } catch (const winrt::hresult_error& error) {
          result->Error("windows", winrt::to_string(error.message()));
        }
      });
  return channel;
}
