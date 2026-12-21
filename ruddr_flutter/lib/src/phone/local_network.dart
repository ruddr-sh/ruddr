import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/phone_platform.dart';

/// The phone's ask to reach devices on the Wi-Fi (phone.md, *On your own
/// Wi-Fi*; A315), which it asks for once, as Scan or Type it first reaches
/// the network, through its runner's channel: Android 17's
/// `ACCESS_LOCAL_NETWORK`, through MainActivity's, and iOS's local network,
/// through the iOS runner's (S548). Before API 37, or once you answered, it
/// asks nothing.
abstract interface class LocalNetwork {
  /// Asks to reach devices on the Wi-Fi, where the phone asks, and waits for
  /// your answer: once a start of the app, at the most.
  Future<void> ask();
}

/// The phone's, through its runner's `ruddr/local_network` channel; none
/// away from the phone.
final localNetworkProvider = Provider<LocalNetwork?>(
  (ref) => isPhone(defaultTargetPlatform) ? PhoneLocalNetwork() : null,
);

/// [LocalNetwork] through the runner's channel: MainActivity's on Android,
/// which asks Android on API 37 and later while it isn't allowed, and the
/// iOS runner's (`ios/Runner/LocalNetworkAsk.swift`), which reaches the
/// Wi-Fi so that iOS asks, and answers once you did.
final class PhoneLocalNetwork implements LocalNetwork {
  static const _channel = MethodChannel('ruddr/local_network');

  /// The ask of this start, once made.
  Future<void>? _asked;

  @override
  Future<void> ask() => _asked ??= _ask();

  Future<void> _ask() async {
    try {
      await _channel.invokeMethod<bool>('ask');
    } on MissingPluginException {
      // A build without the channel, as a test's, has nothing to ask.
    } on PlatformException {
      // The phone answered nothing: the pairing finds what it finds.
    }
  }
}
