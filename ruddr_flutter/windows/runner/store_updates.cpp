// Before C++/WinRT's headers, for it to reach IInitializeWithWindow.
#include <windows.h>
#include <unknwn.h>

#include "store_updates.h"

#include <flutter/standard_method_codec.h>
#include <shobjidl_core.h>
#include <winrt/Windows.ApplicationModel.h>

#include <string>
#include <utility>
#include <variant>

namespace {

using winrt::Windows::ApplicationModel::Package;
using winrt::Windows::Foundation::AsyncStatus;
using winrt::Windows::Services::Store::StoreContext;
using winrt::Windows::Services::Store::StorePackageUpdateResult;
using winrt::Windows::Services::Store::StorePackageUpdateState;

// The message that says an answer came, a number of the system's that no
// other window's message has.
UINT AnswerMessage() {
  static const UINT message =
      ::RegisterWindowMessageW(L"Ruddr.StoreUpdates.Answer");
  return message;
}

// [version] as Windows writes one, `1.1.0.0`.
std::string Named(const winrt::Windows::ApplicationModel::PackageVersion& version) {
  return std::to_string(version.Major) + "." + std::to_string(version.Minor) +
         "." + std::to_string(version.Build) + "." +
         std::to_string(version.Revision);
}

bool Completed(const StorePackageUpdateResult& result) {
  return result.OverallState() == StorePackageUpdateState::Completed;
}

}  // namespace

StoreUpdates::StoreUpdates(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window),
      channel_(messenger, "ruddr/store",
               &flutter::StandardMethodCodec::GetInstance()) {
  channel_.SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { Handle(call, Result(std::move(result))); });
}

StoreUpdates::~StoreUpdates() { channel_.SetMethodCallHandler(nullptr); }

bool StoreUpdates::HandleMessage(UINT message, WPARAM wparam) {
  if (message != AnswerMessage()) return false;
  const auto found = waiting_.find(wparam);
  if (found != waiting_.end()) {
    const auto then = std::move(found->second);
    waiting_.erase(found);
    then();
  }
  return true;
}

void StoreUpdates::Handle(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    const Result& result) {
  const std::string& method = call.method_name();
  try {
    if (method == "next") {
      Next(result);
    } else if (method == "quiet") {
      result->Success(flutter::EncodableValue(
          Context().CanSilentlyDownloadStorePackageUpdates()));
    } else if (method == "download") {
      Download(result);
    } else if (method == "install") {
      const auto* asked =
          std::get_if<flutter::EncodableMap>(call.arguments());
      if (!asked) {
        result->Error("store", "It takes whether to ask, and arguments.");
        return;
      }
      Install(std::get<bool>(asked->at(flutter::EncodableValue("asking"))),
              std::get<std::string>(asked->at(flutter::EncodableValue("args"))),
              result);
    } else {
      result->NotImplemented();
    }
  } catch (const winrt::hresult_error& error) {
    result->Error("store", winrt::to_string(error.message()));
  }
}

void StoreUpdates::Next(const Result& result) {
  const auto asked = Context().GetAppAndOptionalStorePackageUpdatesAsync();
  Once(asked, result, [this, asked, result] {
    updates_ = asked.GetResults();
    const auto family = Package::Current().Id().FamilyName();
    for (const auto& update : updates_) {
      const auto id = update.Package().Id();
      if (id.FamilyName() == family) {
        result->Success(flutter::EncodableValue(Named(id.Version())));
        return;
      }
    }
    result->Success();
  });
}

void StoreUpdates::Download(const Result& result) {
  const auto downloading =
      Context().TrySilentDownloadStorePackageUpdatesAsync(updates_);
  Once(downloading, result, [downloading, result] {
    result->Success(
        flutter::EncodableValue(Completed(downloading.GetResults())));
  });
}

void StoreUpdates::Install(bool asking, const std::string& arguments,
                           const Result& result) {
  // Windows opens again an app it ends for an update only when the app asked
  // for it before.
  winrt::check_hresult(::RegisterApplicationRestart(
      winrt::to_hstring(arguments).c_str(),
      RESTART_NO_CRASH | RESTART_NO_HANG | RESTART_NO_REBOOT));
  try {
    const auto installing =
        asking
            ? Context().RequestDownloadAndInstallStorePackageUpdatesAsync(
                  updates_)
            : Context().TrySilentDownloadAndInstallStorePackageUpdatesAsync(
                  updates_);
    Once(installing, result, [installing, result] {
      ::UnregisterApplicationRestart();
      result->Success(
          flutter::EncodableValue(Completed(installing.GetResults())));
    });
  } catch (...) {
    ::UnregisterApplicationRestart();
    throw;
  }
}

StoreContext& StoreUpdates::Context() {
  if (!context_) {
    StoreContext context = StoreContext::GetDefault();
    winrt::check_hresult(
        context.as<::IInitializeWithWindow>()->Initialize(window_));
    context_ = context;
  }
  return context_;
}

template <typename Operation>
void StoreUpdates::Once(const Operation& operation, const Result& result,
                        std::function<void()> then) {
  const WPARAM number = ++last_;
  waiting_[number] = [result, then = std::move(then)] {
    try {
      then();
    } catch (const winrt::hresult_error& error) {
      result->Error("store", winrt::to_string(error.message()));
    }
  };
  // A window gone by then gets no message, and what waited goes with it.
  operation.Completed([window = window_, number](const auto&, AsyncStatus) {
    ::PostMessageW(window, AnswerMessage(), number, 0);
  });
}
