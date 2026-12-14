import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Android 17's ask to reach devices on the Wi-Fi (phone.md, *On your own
/// Wi-Fi*; A315): `ACCESS_LOCAL_NETWORK`, which Android asks for once, as
/// Scan or Type it first reaches the network, through MainActivity's
/// channel. Before API 37, or once you allowed it, it asks nothing.
abstract interface class LocalNetwork {
  /// Asks to reach devices on the Wi-Fi, where Android asks, and waits for
  /// your answer: once a start of the app, at the most.
  Future<void> ask();
}

/// The phone's, through MainActivity's `ruddr/local_network` channel; none
/// away from Android.
final localNetworkProvider = Provider<LocalNetwork?>(
  (ref) => defaultTargetPlatform == TargetPlatform.android
      ? AndroidLocalNetwork()
      : null,
);

/// [LocalNetwork] through MainActivity's channel, which asks Android on
/// API 37 and later while it isn't allowed.
final class AndroidLocalNetwork implements LocalNetwork {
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
      // Android answered nothing: the pairing finds what it finds.
    }
  }
}
