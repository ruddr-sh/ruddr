import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/handed_view.dart';

/// The Microsoft Store and Windows as the app asks them for its next
/// version, in place of the runner's channel over Windows' StoreContext
/// (`windows/runner/store_updates.cpp`), which knows only an app the Store
/// installed.
class FakeWindowsStore {
  FakeWindowsStore(
    TestDefaultBinaryMessenger messenger, {
    required this.has,
    this.quiet = true,
    this.inReach = true,
    this.downloads = true,
    this.installsQuietly = true,
    this.installFails = false,
    this.youAllow = true,
  }) {
    messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel('ruddr/store');

  /// The package it has to replace the app's, by its version as Windows
  /// names one; none while null.
  String? has;

  /// Whether Windows lets the app download and install with no window, as
  /// with the Store's automatic updates on.
  bool quiet;

  /// Whether the Store can be reached.
  bool inReach;

  /// Whether a download comes whole.
  bool downloads;

  /// Whether an install with no window goes in.
  bool installsQuietly;

  /// Whether an install with no window fails outright, as Windows' own
  /// error, rather than say it didn't go in.
  bool installFails;

  /// What you answer when Windows asks.
  bool youAllow;

  /// The packages downloaded with no window, in order.
  final downloaded = <String>[];

  /// How many times Windows asked you.
  var asked = 0;

  /// The package Windows replaced the app with, which ended it; null while
  /// the app still runs.
  String? replacedBy;

  Future<Object?> _handle(MethodCall call) async {
    if (!inReach) throw PlatformException(code: 'store');
    switch (call.method) {
      case 'next':
        return has;
      case 'quiet':
        return quiet;
      case 'download':
        if (downloads) downloaded.add(has!);
        return downloads;
      case 'install':
        final asking = call.arguments! as bool;
        if (asking) asked++;
        if (installFails && !asking) throw PlatformException(code: 'store');
        if (!(asking ? youAllow : installsQuietly)) return false;
        replacedBy = has;
        // Windows ended the app: no answer reaches it.
        return Completer<Object?>().future;
      default:
        throw MissingPluginException(call.method);
    }
  }
}

/// The view kept for the next start, in memory.
class FakeHandedView implements HandedView {
  /// The arguments kept; null while none are.
  List<String>? kept;

  @override
  Never get file => throw UnsupportedError('kept in memory');

  @override
  Future<void> keep(List<String> args) async => kept = args;

  @override
  Future<List<String>> take() async {
    final args = kept ?? const <String>[];
    kept = null;
    return args;
  }

  @override
  Future<void> drop() async => kept = null;
}
