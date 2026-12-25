import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'libc.dart';

/// Whether the Mac app the server came in is gone (A539; platform.md,
/// *macOS*): its bundle isn't where the server started from, and is in the
/// Trash or nowhere.
///
/// An update that takes the app away for a moment never counts, nor does an
/// app you moved to another folder, which [standsAt] finds by the bundle
/// itself, whatever it's named now. One a login started from the Trash
/// counts from its start.
final class AppGone {
  AppGone({
    required this.app,
    required this.exists,
    required this.standsAt,
    this.every = const Duration(seconds: 10),
    this.after = 6,
  });

  /// The bundle whose server [executable] is,
  /// `Contents/Resources/server/bundle/bin/main` in it, as the disk has it,
  /// held open from now on, so that it's found where it goes.
  factory AppGone.of(String executable) {
    var app = File(executable).parent;
    for (var up = 0; up < 5; up++) {
      app = app.parent;
    }
    final bundle = OpenFolder.at(app.path);
    return AppGone(
      app: app.path,
      exists: (path) => FileSystemEntity.typeSync(path) != _none,
      standsAt: () => bundle?.path,
    );
  }

  static const _none = FileSystemEntityType.notFound;

  /// The bundle's path as the server started.
  final String app;

  /// Whether anything is at a path.
  final bool Function(String path) exists;

  /// Where the bundle the server started from is now; null once it's
  /// deleted.
  final String? Function() standsAt;

  /// How often it looks.
  final Duration every;

  /// How many looks in a row must find it gone: a minute's. Looks, not the
  /// clock, so that a Mac that slept through the minute has it start again.
  final int after;

  Timer? _timer;
  var _looks = 0;

  /// Calls [gone] once the app is.
  void watch(void Function() gone) {
    _timer ??= Timer.periodic(every, (timer) {
      _looks = _isGone() ? _looks + 1 : 0;
      if (_looks < after) return;
      timer.cancel();
      gone();
    });
  }

  void close() => _timer?.cancel();

  bool _isGone() {
    if (exists(app) && !inTrash(app)) return false;
    final now = standsAt();
    return now == null || inTrash(now) || !exists(now);
  }

  /// Whether [path] is in a Trash: yours, or another disk's.
  static bool inTrash(String path) =>
      path.split('/').any((part) => part == '.Trash' || part == '.Trashes');
}

/// What the server the Mac app carries does once that app is gone (A539), in
/// this order: its agents end, each as Pause all pauses it; its command
/// goes; the server stops, as a planned stop does; and launchd lets go of its
/// job, so that nothing starts it from an app that isn't there. Your data
/// stays, for the day Ruddr is put in again, and the pairing with it. hc, its
/// core and your agents' own commands stay too: they're yours to use without
/// Ruddr.
///
/// The login item itself stays in macOS's list: only the app can take it
/// out, and it registers it anew once it's back (ServerLoginItem).
Future<void> leaveWithApp({
  required Future<void> Function() stopAgents,
  required String cli,
  required Future<void> Function() stop,
  required Future<void> Function() letGo,
  required void Function(String message) log,
}) async {
  Future<void> step(String what, Future<void> Function() does) async {
    try {
      await does();
    } on Object catch (error) {
      log('$what failed: $error');
    }
  }

  await step('ending the agents', stopAgents);
  await step('taking $cli away', () async {
    final file = File(cli);
    if (await file.exists()) await file.delete();
  });
  await step('stopping', stop);
  await step('leaving launchd', letGo);
}

/// Has launchd let go of the server's job, [job], of [userId]'s own, which
/// ends the process it runs, this one.
Future<void> bootOut(String job, {required int userId}) async {
  final ran = await Process.run('/bin/launchctl', [
    'bootout',
    'gui/$userId/$job',
  ]);
  if (ran.exitCode != 0) throw StateError('${ran.stderr}'.trim());
}

/// A folder held open, which macOS then finds wherever it goes.
final class OpenFolder {
  OpenFolder._(this._descriptor);

  /// The folder at [path], held open; null where it can't be, and off a Mac,
  /// whose call this is.
  static OpenFolder? at(String path) {
    if (!Platform.isMacOS) return null;
    final name = cString(path);
    try {
      final descriptor = _open(name, _readOnly | _closeOnExec);
      return descriptor < 0 ? null : OpenFolder._(descriptor);
    } finally {
      freeC(name);
    }
  }

  final int _descriptor;

  /// Where it is now (`fcntl`'s F_GETPATH); null once it's deleted.
  String? get path {
    final room = cString(' ' * _longest);
    try {
      return _fcntl(_descriptor, _getPath, room) < 0 ? null : cText(room);
    } finally {
      freeC(room);
    }
  }

  // macOS's fcntl.h and syslimits.h.
  static const _readOnly = 0x0;
  static const _closeOnExec = 0x1000000;
  static const _getPath = 50;
  static const _longest = 1024;

  static final _system = DynamicLibrary.process();

  static final _open = _system
      .lookupFunction<
        Int32 Function(Pointer<Uint8>, Int32),
        int Function(Pointer<Uint8>, int)
      >('open');

  // Its third argument goes as a variable one's does, which Apple's own
  // processors pass apart from the others.
  static final _fcntl = _system
      .lookupFunction<
        Int32 Function(Int32, Int32, VarArgs<(Pointer<Uint8>,)>),
        int Function(int, int, Pointer<Uint8>)
      >('fcntl');
}
