import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'windows_package.dart';

/// How big a desktop's window first opens, or less on a smaller screen.
const firstWindow = Size(1280, 800);

/// Where a desktop's window stands and whether it is maximized: what it
/// keeps between starts on one machine. [bounds] are where it stands when
/// it isn't maximized, which it restores to, in the screen's logical
/// pixels.
@immutable
class WindowPlace {
  const WindowPlace(this.bounds, {this.maximized = false});

  final Rect bounds;
  final bool maximized;

  @override
  bool operator ==(Object other) =>
      other is WindowPlace &&
      other.bounds == bounds &&
      other.maximized == maximized;

  @override
  int get hashCode => Object.hash(bounds, maximized);

  @override
  String toString() => 'WindowPlace($bounds${maximized ? ', maximized' : ''})';
}

/// Where the window opens: where it was [kept], inside the work area of the
/// screen it stood on most, the part of it no taskbar covers, or inside the
/// primary screen's once that screen is gone; on the first start, with no
/// place kept, centred in the primary screen's work area at [firstWindow]
/// or less. [screens] are every screen's work area, and [primary] the
/// primary screen's.
WindowPlace placeOf(
  WindowPlace? kept, {
  required List<Rect> screens,
  required Rect primary,
}) {
  if (kept == null) {
    final width = math.min(firstWindow.width, primary.width);
    final height = math.min(firstWindow.height, primary.height);
    return WindowPlace(
      Rect.fromLTWH(
        (primary.left + (primary.width - width) / 2).roundToDouble(),
        (primary.top + (primary.height - height) / 2).roundToDouble(),
        width,
        height,
      ),
    );
  }
  final screen = _mostOf(kept.bounds, screens) ?? primary;
  final width = math.min(kept.bounds.width, screen.width);
  final height = math.min(kept.bounds.height, screen.height);
  return WindowPlace(
    Rect.fromLTWH(
      kept.bounds.left.clamp(screen.left, screen.right - width),
      kept.bounds.top.clamp(screen.top, screen.bottom - height),
      width,
      height,
    ),
    maximized: kept.maximized,
  );
}

/// Of [screens], the one [bounds] stands on most, or null when it stands on
/// none.
Rect? _mostOf(Rect bounds, List<Rect> screens) {
  Rect? most;
  var mostArea = 0.0;
  for (final screen in screens) {
    final on = bounds.intersect(screen);
    if (on.width <= 0 || on.height <= 0) continue;
    final area = on.width * on.height;
    if (area > mostArea) {
      most = screen;
      mostArea = area;
    }
  }
  return most;
}

/// The file [name] the app keeps on this device: in `ruddr` in Windows'
/// local app data, which stays on the machine, or in the package's own
/// folder there for an app run from one ([windowsKeepsIn]); on Android in
/// `files/ruddr` in the app's own folder, beside the cache folder Flutter
/// gives as the system's temporary one; on an iPhone in
/// `Library/Application Support/ruddr` in the app's own folder, beside that
/// temporary one (S548); and elsewhere in `ruddr` in XDG's state folder.
/// None without any.
File? keptFileHere(String name) {
  final environment = Platform.environment;
  final home = environment['HOME'];
  final slash = Platform.pathSeparator;
  final own = Directory.systemTemp.parent.path;
  final folder = Platform.isWindows
      ? windowsKeepsIn(environment['LOCALAPPDATA'], WindowsPackage.here)
      : Platform.isAndroid
      ? '$own${slash}files'
      : Platform.isIOS
      ? '$own${slash}Library${slash}Application Support'
      : environment['XDG_STATE_HOME'] ??
            (home == null ? null : '$home/.local/state');
  if (folder == null || folder.isEmpty) return null;
  return File('$folder${slash}ruddr$slash$name');
}

/// Writes [contents] to [file], whole or not at all: beside it, then in its
/// place. With [yoursAlone], on a Mac or on Linux, you alone can read it,
/// from before it holds anything (A537).
///
/// Throws [FileSystemException] for what failed.
Future<void> writeWhole(
  File file,
  String contents, {
  bool yoursAlone = false,
}) async {
  await file.parent.create(recursive: true);
  final next = File('${file.path}.new');
  if (yoursAlone) {
    await next.writeAsString('');
    final chmod = await Process.run('chmod', ['600', next.path]);
    if (chmod.exitCode != 0) {
      throw FileSystemException('chmod 600: ${chmod.stderr}', next.path);
    }
  }
  await next.writeAsString(contents, flush: true);
  await next.rename(file.path);
}

/// A file this device keeps a value in, whole ([write]), and what the
/// launch kept in it last, which it holds as it keeps it, outside the app's
/// roots: a root made after the launch's first, as the phone's pairing or
/// its reset makes one, starts from what it [held] as it stands then,
/// written to the file yet or not (A387). Each value goes to the file in
/// turn, whichever root kept it.
mixin KeptWhole<T extends Object> {
  /// What the file holds; null, or what holds none, where it holds nothing.
  Future<T?> read();

  /// Writes [value] to the file, whole or not at all.
  Future<void> write(T value);

  /// What the launch kept last; null while it kept none.
  T? get held => _held;
  T? _held;

  /// The writing of each value kept so far, in turn; none before the first.
  /// It starts with the first keep, in its zone, as a notifier's own chain
  /// did: a test's fake clock runs only what starts in its own zone.
  Future<void>? _keeping;

  /// Holds [value] as the launch's, and writes it to the file after every
  /// value kept before; one that can't be written is held all the same.
  void keep(T value) {
    _held = value;
    final before = _keeping;
    _keeping =
        (before == null ? write(value) : before.then((_) => write(value)))
            .catchError((Object _) {});
  }

  /// Once every value kept so far is in the file.
  Future<void> get written => _keeping ?? Future.value();
}

/// The file a desktop's window keeps its place in on this machine.
class PlaceFile {
  PlaceFile(this.file);

  final File file;

  /// The window's place on this machine: `ruddr\window.json` in Windows'
  /// local app data, and elsewhere `ruddr/window.json` in XDG's state
  /// folder ([keptFileHere]). None without either.
  static PlaceFile? here() => switch (keptFileHere('window.json')) {
    final file? => PlaceFile(file),
    null => null,
  };

  /// The place kept, or null while none is, or what's kept can't be read
  /// as one.
  Future<WindowPlace?> read() async {
    try {
      if (jsonDecode(await file.readAsString()) case {
        'x': final num x,
        'y': final num y,
        'width': final num width,
        'height': final num height,
        'maximized': final bool maximized,
      } when width > 0 && height > 0) {
        return WindowPlace(
          Rect.fromLTWH(
            x.toDouble(),
            y.toDouble(),
            width.toDouble(),
            height.toDouble(),
          ),
          maximized: maximized,
        );
      }
    } on FileSystemException {
      // None kept yet.
    } on FormatException {
      // Not a place.
    }
    return null;
  }

  /// Keeps [place], whole or not at all ([writeWhole]).
  Future<void> write(WindowPlace place) => writeWhole(
    file,
    jsonEncode({
      'x': place.bounds.left,
      'y': place.bounds.top,
      'width': place.bounds.width,
      'height': place.bounds.height,
      'maximized': place.maximized,
    }),
  );
}
