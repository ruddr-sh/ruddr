import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ruddr_client/baked_changes.dart' show bakedChangesIn;

import '../model/change.dart';
import 'handed_view.dart';
import 'reopen.dart';

// Ruddr's next versions on a Mac (A409; platform.md, *How people get it*):
// Sparkle looks for each, downloads it and checks its signature, with no
// window of its own (macos/NextVersion), then Reopen turns gold, and a click
// has it put in and opened where you were. It goes in as you quit, too.

/// A version that's down and checked: its build's number, which no other
/// has; its version, as `1.1.0`; and what it brings, as its release's
/// latest.json says it, none when its entry in the feed has none.
typedef WaitingVersion = ({String number, String version, String? brings});

/// Sparkle as the app's runner keeps it
/// (`macos/Runner/NextVersionChannel.swift`).
final class Sparkle {
  const Sparkle();

  static const _channel = MethodChannel('ruddr/next_version');

  /// Looks for the next version now, and every 6 hours from now on;
  /// [waits] hears each one that can go in, and null once it no longer can.
  Future<void> look(void Function(WaitingVersion? next) waits) {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'waits') return;
      waits(switch (call.arguments) {
        {'number': final String number, 'version': final String version} &&
            final Map<Object?, Object?> next =>
          (number: number, version: version, brings: next['brings'] as String?),
        _ => null,
      });
    });
    return _channel.invokeMethod<void>('look');
  }

  /// Puts in the version that waits, and opens it. macOS ends this app for
  /// it, so this answers only when it didn't go in.
  Future<void> open() => _channel.invokeMethod<void>('open');
}

/// The app in a Mac's Applications folder. The build installed there is the
/// next version from when it's down and checked, for Reopen to open.
final class SparkleInstall implements Install {
  SparkleInstall({required this.handed, this.sparkle = const Sparkle()});

  /// Where the view waits for the version that opens next.
  final HandedView handed;

  final Sparkle sparkle;

  WaitingVersion? _next;
  final _nexts = StreamController<String?>.broadcast();

  /// Looks for the next version as the app starts, and from now on. A Mac
  /// where it can't, as one whose Ruddr was changed since, goes without.
  Future<void> lookFromNow() async {
    try {
      await sparkle.look((next) {
        _next = next;
        _nexts.add(next?.number);
      });
    } on PlatformException {
      // Nothing says so: this Ruddr works on.
    }
  }

  @override
  Stream<String?> get build => Stream.multi((listener) {
    listener.add(_next?.number);
    final later = _nexts.stream.listen(listener.add);
    listener.onCancel = later.cancel;
  });

  @override
  Future<String?> version() async => _next?.version;

  @override
  Future<List<Change>> changes() async {
    final brings = _next?.brings;
    if (brings == null) return const [];
    try {
      return changesOf(bakedChangesIn(brings).changes);
    } on FormatException {
      return const [];
    }
  }

  /// Has Sparkle put the next version in, and open it to the view [args]
  /// name, which waits in [handed].
  @override
  Future<bool> start(List<String> args) async {
    await handed.keep(args);
    try {
      await sparkle.open();
    } finally {
      await handed.drop();
    }
    // macOS would have ended this app.
    return false;
  }
}
