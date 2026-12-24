import 'package:flutter/services.dart';

/// How Windows marks the networks this PC is on, Public or Private, as its
/// firewall goes by them: the rule the app's package holds lets a phone in on
/// one marked Private, or a workplace's, alone (A410), and the app listens
/// nowhere else, since Windows would ask of itself (A444).
abstract interface class NetworkMarks {
  /// The interfaces, by their index, whose network is marked Private, or is
  /// a workplace's: a network Windows doesn't know yet, which it takes for
  /// Public, isn't among them. Null when Windows can't say.
  Future<Set<int>?> private();
}

/// Windows' own marks, which only its COM's network list tells, so the
/// runner reads them (`windows/runner/network_marks.cpp`).
final class WindowsNetworkMarks implements NetworkMarks {
  const WindowsNetworkMarks();

  static const _channel = MethodChannel('ruddr/networks');

  @override
  Future<Set<int>?> private() async {
    try {
      return {...?await _channel.invokeListMethod<int>('private')};
    } on PlatformException {
      return null;
    }
  }
}
