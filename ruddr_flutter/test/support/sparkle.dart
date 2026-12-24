import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mac_next_version.dart';

/// Sparkle as the app hears it, in place of the runner's channel over it
/// (`macos/Runner/NextVersionChannel.swift`), which runs on a Mac alone.
class FakeSparkle {
  FakeSparkle(this._messenger, {this.starts = true, this.goesIn = true}) {
    _messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel('ruddr/next_version');

  final TestDefaultBinaryMessenger _messenger;

  /// Whether it can look at all: never in an app whose signature broke.
  final bool starts;

  /// Whether a version you click for goes in.
  bool goesIn;

  /// How many times the app had it look from then on.
  var looks = 0;

  /// The version macOS replaced the app with, which ended it; null while the
  /// app still runs.
  WaitingVersion? replacedBy;

  WaitingVersion? _waits;

  /// Has [next] down and checked, for Reopen to open; null as the one that
  /// waited no longer can go in.
  Future<void> has(WaitingVersion? next) async {
    _waits = next;
    await _messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(
        MethodCall(
          'waits',
          next == null
              ? null
              : {
                  'number': next.number,
                  'version': next.version,
                  'brings': next.brings,
                },
        ),
      ),
      (_) {},
    );
  }

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'look':
        if (!starts) throw PlatformException(code: 'look');
        looks++;
        return null;
      case 'open':
        if (goesIn) {
          replacedBy = _waits;
          // macOS ended the app: no answer reaches it.
          return Completer<Object?>().future;
        }
        await has(null);
        return null;
      default:
        throw MissingPluginException(call.method);
    }
  }
}
