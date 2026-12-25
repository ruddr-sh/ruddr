#ifndef RUNNER_STORE_UPDATES_H_
#define RUNNER_STORE_UPDATES_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Services.Store.h>

#include <functional>
#include <map>
#include <memory>

// The Microsoft Store as the app asks it for its own next version (A456;
// lib/src/shell/windows_store.dart, which holds the rules): Windows'
// StoreContext, which knows only an app the Store installed.
//
// On `ruddr/store`: `next` answers the version of the package the Store has
// to replace this one, or null; `quiet` whether Windows lets the app
// download and install it with no window; `download` whether it's all there;
// and `install`, given whether to ask you first, whether it went in, once
// the app still runs, since Windows ends it to replace it and opens the new
// one. What Windows refuses, or the Store can't answer, is an error.
class StoreUpdates {
 public:
  // [window] owns what Windows asks.
  StoreUpdates(flutter::BinaryMessenger* messenger, HWND window);
  ~StoreUpdates();

  StoreUpdates(const StoreUpdates&) = delete;
  StoreUpdates& operator=(const StoreUpdates&) = delete;

  // Goes on with what waited for an answer of the Store's, when [message],
  // the window's, says one came; false for any other message.
  bool HandleMessage(UINT message, WPARAM wparam);

 private:
  using Result = std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>;
  using Updates = winrt::Windows::Foundation::Collections::IVectorView<
      winrt::Windows::Services::Store::StorePackageUpdate>;

  void Handle(const flutter::MethodCall<flutter::EncodableValue>& call,
              const Result& result);
  void Next(const Result& result);
  void Download(const Result& result);
  void Install(bool asking, const std::string& arguments,
               const Result& result);

  // The Store's side of this app, asked once.
  winrt::Windows::Services::Store::StoreContext& Context();

  // Runs [then] on the window's thread once [operation] ends, as Windows
  // ends it on another. What it throws is [result]'s error.
  template <typename Operation>
  void Once(const Operation& operation, const Result& result,
            std::function<void()> then);

  const HWND window_;
  winrt::Windows::Services::Store::StoreContext context_{nullptr};

  // What the last `next` found, which `download` and `install` take.
  Updates updates_{nullptr};

  // What waits for an answer, by the number its message carries.
  std::map<WPARAM, std::function<void()>> waiting_;
  WPARAM last_ = 0;

  flutter::MethodChannel<flutter::EncodableValue> channel_;
};

#endif  // RUNNER_STORE_UPDATES_H_
