// Winsock's own header before Windows', which else brings an older one, and
// both before C++/WinRT's, for it to reach COM's interfaces.
#include <winsock2.h>
#include <ws2ipdef.h>
#include <windows.h>
#include <unknwn.h>

#include "network_marks.h"

#include <flutter/standard_method_codec.h>
#include <iphlpapi.h>
#include <netioapi.h>
#include <netlistmgr.h>
#include <winrt/base.h>

#include <cstdint>

namespace {

// The index of [connection]'s interface when its network is marked Private,
// or is a workplace's; 0, which is no interface's, for one marked Public, and
// for one that went while it was read.
NET_IFINDEX PrivateInterfaceOf(INetworkConnection* connection) {
  winrt::com_ptr<INetwork> network;
  NLM_NETWORK_CATEGORY category = NLM_NETWORK_CATEGORY_PUBLIC;
  GUID adapter{};
  if (FAILED(connection->GetNetwork(network.put())) ||
      FAILED(network->GetCategory(&category)) ||
      category == NLM_NETWORK_CATEGORY_PUBLIC ||
      FAILED(connection->GetAdapterId(&adapter))) {
    return 0;
  }
  NET_LUID luid{};
  NET_IFINDEX index = 0;
  if (::ConvertInterfaceGuidToLuid(&adapter, &luid) != NO_ERROR ||
      ::ConvertInterfaceLuidToIndex(&luid, &index) != NO_ERROR) {
    return 0;
  }
  return index;
}

flutter::EncodableList PrivateInterfaces() {
  const auto manager = winrt::create_instance<INetworkListManager>(
      __uuidof(NetworkListManager), CLSCTX_ALL);
  winrt::com_ptr<IEnumNetworkConnections> connections;
  winrt::check_hresult(manager->GetNetworkConnections(connections.put()));
  flutter::EncodableList interfaces;
  while (true) {
    winrt::com_ptr<INetworkConnection> connection;
    if (connections->Next(1, connection.put(), nullptr) != S_OK) break;
    if (const auto index = PrivateInterfaceOf(connection.get())) {
      interfaces.emplace_back(static_cast<std::int64_t>(index));
    }
  }
  return interfaces;
}

}  // namespace

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
NetworkMarksChannel(flutter::BinaryMessenger* messenger) {
  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "ruddr/networks",
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != "private") {
          result->NotImplemented();
          return;
        }
        try {
          result->Success(flutter::EncodableValue(PrivateInterfaces()));
        } catch (const winrt::hresult_error& error) {
          result->Error("windows", winrt::to_string(error.message()));
        }
      });
  return channel;
}
