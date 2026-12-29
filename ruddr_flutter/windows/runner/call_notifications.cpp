#include "call_notifications.h"

#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.UI.Notifications.h>

#include <string>
#include <utility>
#include <variant>

namespace {

using winrt::Windows::Data::Xml::Dom::XmlDocument;
using winrt::Windows::UI::Notifications::NotificationSetting;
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
CallNotificationsChannel(flutter::BinaryMessenger* messenger,
                         WindowsAsks* asks) {
  return AskingChannel(
      messenger, "ruddr/notifications", asks,
      [](const flutter::MethodCall<flutter::EncodableValue>& call) -> Reply {
        const auto* arguments = call.arguments();
        const auto app = winrt::to_hstring(ArgumentOf(arguments, "app"));
        const auto tag = winrt::to_hstring(ArgumentOf(arguments, "tag"));
        if (call.method_name() == "show") {
          XmlDocument xml;
          xml.LoadXml(winrt::to_hstring(ArgumentOf(arguments, "xml")));
          ToastNotification toast(xml);
          toast.Tag(tag);
          toast.Group(kGroup);
          ToastNotificationManager::CreateToastNotifier(app).Show(toast);
        } else if (call.method_name() == "showing") {
          flutter::EncodableList payloads;
          for (const auto& toast :
               ToastNotificationManager::History().GetHistory(app)) {
            if (toast.Group() != kGroup) continue;
            const auto root = toast.Content().DocumentElement();
            payloads.emplace_back(winrt::to_string(root.GetAttribute(L"launch")));
          }
          return [showing = flutter::EncodableValue(std::move(payloads))](
                     auto& result) { result.Success(showing); };
        } else if (call.method_name() == "remove") {
          ToastNotificationManager::History().Remove(tag, kGroup, app);
        } else if (call.method_name() == "notifies") {
          const bool notifies =
              ToastNotificationManager::CreateToastNotifier(app).Setting() ==
              NotificationSetting::Enabled;
          return [notifies](auto& result) {
            result.Success(flutter::EncodableValue(notifies));
          };
        } else {
          return [](auto& result) { result.NotImplemented(); };
        }
        return [](auto& result) { result.Success(); };
      });
}
