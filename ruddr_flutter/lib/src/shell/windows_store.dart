import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ruddr_client/baked_changes.dart' show newestVersion;

import '../model/change.dart';
import 'next_versions.dart';
import 'reopen.dart';

// Ruddr's next versions from the Microsoft Store (A456; platform.md, *How
// people get it*): the app asks the Store for each and downloads it by
// itself, then Reopen turns gold, and a click has Windows install it and
// open it where you were.

/// The Microsoft Store as the app asks it for its own next version, through
/// Windows' StoreContext (`windows/runner/store_updates.h`), which knows
/// only an app the Store installed. Each call throws a [PlatformException]
/// when the Store can't answer.
final class WindowsStore {
  const WindowsStore();

  static const _channel = MethodChannel('ruddr/store');

  /// The package the Store has to replace this app's, by its version as
  /// Windows names one, `1.1.0.0`; null while it has none.
  Future<String?> next() => _channel.invokeMethod<String>('next');

  /// Whether Windows lets the app download and install it with no window of
  /// Windows' own: never with the Store's automatic updates off, nor on a
  /// metered network.
  Future<bool> quiet() async =>
      await _channel.invokeMethod<bool>('quiet') ?? false;

  /// Downloads what [next] found, with no window: whether it's all there.
  Future<bool> download() async =>
      await _channel.invokeMethod<bool>('download') ?? false;

  /// Installs what [next] found, with no window, or [asking] you first, in
  /// Windows' own. Windows ends the app to replace it, and opens the new one,
  /// so this answers only when the app still runs: whether it went in.
  /// The new one opens with [args].
  Future<bool> install({
    required bool asking,
    List<String> args = const [],
  }) async =>
      await _channel.invokeMethod<bool>('install', {
        'asking': asking,
        'args': args.join(' '),
      }) ??
      false;
}

/// The app as the Microsoft Store installed it. The build installed there is
/// the Store's next one from when Reopen can open it: once it's downloaded,
/// or found, where Windows won't download it by itself and asks you as you
/// click.
final class StoreInstall implements Install {
  StoreInstall({
    required this.running,
    this.store = const WindowsStore(),
    this.releases = newestReleaseAt,
  });

  /// The running app's version, as `1.0.0`.
  final String running;

  final WindowsStore store;

  /// Where the newest release's files are, which say what it brings.
  final String releases;

  /// How long Windows wants an app to have run to open it again after an
  /// update (RegisterApplicationRestart). A click before that would close
  /// Ruddr and leave it closed, so Reopen turns gold no sooner.
  static const opensAgainAfter = Duration(seconds: 60);

  late final _looks = NextVersions.by(_look);
  final _opensAgain = Completer<void>();
  Timer? _ran;

  /// The package Reopen opens, by its version as Windows names it.
  String? _next;
  final _nexts = StreamController<String?>.broadcast();

  /// Looks for the next version as the app starts, and from now on.
  void lookFromNow() {
    _ran = Timer(opensAgainAfter, _opensAgain.complete);
    _looks.start();
  }

  void close() {
    _ran?.cancel();
    _looks.close();
  }

  Future<void> _look() async {
    final next = await store.next();
    if (next == _next) return;
    if (next != null) {
      if (await store.quiet() && !await store.download()) return;
      await _opensAgain.future;
    }
    _next = next;
    _nexts.add(next);
  }

  @override
  Stream<String?> get build => Stream.multi((listener) {
    listener.add(_next);
    final later = _nexts.stream.listen(listener.add);
    listener.onCancel = later.cancel;
  });

  /// The next version as people read it, without the fourth part Windows
  /// adds. None when the package names one no newer than the running app's:
  /// Microsoft doesn't say whether it names the version that comes or the
  /// one it replaces, and Reopen never names a wrong one.
  @override
  Future<String?> version() async {
    final next = _next?.split('.').take(3).join('.');
    return next == null || _newer(next, running) == running ? null : next;
  }

  /// What the next version brings, as the newest release on GitHub says:
  /// that release's file holds each one's changes, and leaves out here those
  /// after the next version, which still wait for Microsoft's check. None
  /// when it doesn't hold the next version's.
  @override
  Future<List<Change>> changes() async {
    final next = await version();
    if (next == null) return const [];
    try {
      final release = await newestRelease(at: releases);
      final brings = [
        for (final change in changesOf(release?.changes ?? const []))
          if (change.version case final version?
              when _newer(version, next) == next)
            change,
      ];
      return brings.any((c) => c.version == next) ? brings : const [];
    } on Exception {
      return const [];
    }
  }

  static String _newer(String a, String b) => newestVersion([a, b])!;

  /// Has Windows put the next version in, and open it, which finds the view
  /// where every window keeps it ([HandedView]). It asks you first where it
  /// won't do it by itself, or couldn't.
  @override
  Future<StartingApp?> start(List<String> args, {bool closed = false}) async {
    if (!await _installsQuietly(closed: closed) && !closed) {
      await store.install(asking: true);
    }
    // Windows would have ended this app.
    return null;
  }

  /// Whether the next version went in with no window: not when Windows
  /// won't, says it couldn't, or fails, for whatever reason.
  Future<bool> _installsQuietly({required bool closed}) async {
    try {
      return await store.quiet() &&
          await store.install(
            asking: false,
            args: [if (closed) InstalledApp.startsClosed],
          );
    } on PlatformException {
      return false;
    }
  }
}
