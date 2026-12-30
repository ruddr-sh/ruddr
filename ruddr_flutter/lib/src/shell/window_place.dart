import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'programs.dart';
import 'windows_package.dart';

/// How big a desktop's window first opens, or less on a smaller screen.
const firstWindow = Size(1280, 800);

/// One of Windows' screens, as Windows had it: the [id] it goes by, wherever
/// it stands among the others, empty for one Windows names none; its top left
/// [corner] there, in real pixels; and its [scale], how many of them make one
/// of the app's.
@immutable
class ScreenMark {
  const ScreenMark(this.id, {required this.corner, required this.scale});

  final String id;
  final Offset corner;
  final double scale;

  /// Whether it's the same screen as [other], wherever each stands and at
  /// whatever scale.
  bool isSame(ScreenMark? other) => id.isNotEmpty && id == other?.id;

  @override
  bool operator ==(Object other) =>
      other is ScreenMark &&
      other.id == id &&
      other.corner == corner &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(id, corner, scale);

  @override
  String toString() => 'ScreenMark($id, $corner, $scale)';
}

/// A screen a window opens on: the [room] a window has there, the part of it
/// no taskbar covers; and on Windows its [mark]. Windows counts in real
/// pixels, one count over all its screens, each at a scale of its own (A548),
/// and its windows have an edge it draws nothing of, for which there's room
/// past the screen's own; macOS and Linux count in the app's own pixels.
@immutable
class DesktopScreen {
  const DesktopScreen(this.room, {this.mark});

  final Rect room;
  final ScreenMark? mark;
}

/// Where a desktop's window stands and whether it is maximized: what it
/// keeps between starts on one machine. [bounds] are where it stands when
/// it isn't maximized, which it restores to, as its system counts
/// ([DesktopScreen]); and [screen] is the one it stands on, on Windows. One
/// Windows' window kept before A548 names none, and is in the app's own
/// pixels, at the scale of the screen it stood on.
@immutable
class WindowPlace {
  const WindowPlace(this.bounds, {this.screen, this.maximized = false});

  final Rect bounds;
  final ScreenMark? screen;
  final bool maximized;

  /// This place, [maximized] or not.
  WindowPlace as({required bool maximized}) =>
      WindowPlace(bounds, screen: screen, maximized: maximized);

  /// Whether a window that stands so stands where [other] does, on a screen
  /// that stands there too, at the same scale: the next start counts from
  /// both ([_boundsOn]).
  bool standsAs(WindowPlace other) =>
      bounds == other.bounds && screen == other.screen;

  @override
  bool operator ==(Object other) =>
      other is WindowPlace &&
      other.bounds == bounds &&
      other.screen == screen &&
      other.maximized == maximized;

  @override
  int get hashCode => Object.hash(bounds, screen, maximized);

  @override
  String toString() =>
      'WindowPlace($bounds${screen == null ? '' : ', on $screen'}'
      '${maximized ? ', maximized' : ''})';
}

/// Where the window opens: where it was [kept], inside the room of the screen
/// it was left on, or inside the primary screen's once that screen is gone; on
/// the first start, with no place kept, centred in the primary screen's room at
/// [firstWindow] or less. [screens] are every screen, and [primary] the
/// primary one.
WindowPlace placeOf(
  WindowPlace? kept, {
  required List<DesktopScreen> screens,
  required DesktopScreen primary,
}) {
  if (kept == null) {
    final room = primary.room;
    final first = firstWindow * (primary.mark?.scale ?? 1);
    final width = math.min(first.width, room.width);
    final height = math.min(first.height, room.height);
    return WindowPlace(
      Rect.fromLTWH(
        (room.left + (room.width - width) / 2).roundToDouble(),
        (room.top + (room.height - height) / 2).roundToDouble(),
        width,
        height,
      ),
      screen: primary.mark,
    );
  }
  final screen = _leftOn(kept, screens) ?? primary;
  final room = screen.room;
  final bounds = _boundsOn(screen, kept);
  final width = math.min(bounds.width, room.width);
  final height = math.min(bounds.height, room.height);
  return WindowPlace(
    Rect.fromLTWH(
      bounds.left.clamp(room.left, room.right - width),
      bounds.top.clamp(room.top, room.bottom - height),
      width,
      height,
    ),
    screen: screen.mark,
    maximized: kept.maximized,
  );
}

/// Of [screens], the one [kept] was left on: the one it names, or else the
/// one that holds the most of it; null when none does.
DesktopScreen? _leftOn(WindowPlace kept, List<DesktopScreen> screens) {
  DesktopScreen? most;
  var mostPart = 0.0;
  for (final screen in screens) {
    if (screen.mark?.isSame(kept.screen) ?? false) return screen;
    final bounds = _boundsOn(screen, kept);
    final on = bounds.intersect(screen.room);
    if (on.width <= 0 || on.height <= 0) continue;
    final part = on.width * on.height / (bounds.width * bounds.height);
    if (part > mostPart) {
      most = screen;
      mostPart = part;
    }
  }
  return most;
}

/// The bounds of [kept] on [screen], as its system counts: as big as it was
/// left in the app's own pixels, whatever the scale of each screen; and on
/// the screen it was left on, as far from its corner, wherever that screen
/// stands among the others now.
Rect _boundsOn(DesktopScreen screen, WindowPlace kept) {
  final now = screen.mark;
  if (now == null) return kept.bounds;
  final then = kept.screen;
  final by = now.scale / (then?.scale ?? 1);
  final corner = then == null
      ? kept.bounds.topLeft * by
      : now.isSame(then)
      ? kept.bounds.topLeft - then.corner + now.corner
      : kept.bounds.topLeft;
  final size = kept.bounds.size * by;
  return Rect.fromLTWH(
    corner.dx.roundToDouble(),
    corner.dy.roundToDouble(),
    size.width.roundToDouble(),
    size.height.roundToDouble(),
  );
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

/// The folder [name] where the system keeps what the app can read again,
/// which it may empty: Android's `cache` and an iPhone's `Caches`, in no
/// backup, the Mac's `Caches` and XDG's cache folder, in `ruddr` there; on
/// Windows, which has none, beside the files the app keeps
/// ([keptFileHere]). None without any.
Directory? cacheFolderHere(String name) {
  final environment = Platform.environment;
  final home = environment['HOME'];
  final own = Directory.systemTemp.parent.path;
  final folder = switch (Platform.operatingSystem) {
    'windows' => keptFileHere(name)?.path,
    'android' => '$own/cache/ruddr/$name',
    'ios' => '$own/Library/Caches/ruddr/$name',
    'macos' when home != null => '$home/Library/Caches/ruddr/$name',
    _ => switch (environment['XDG_CACHE_HOME'] ??
        (home == null ? null : '$home/.cache')) {
      final cache? when cache.isNotEmpty => '$cache/ruddr/$name',
      _ => null,
    },
  };
  return folder == null ? null : Directory(folder);
}

/// The folders a Mac's or a Linux PC's app keeps its files in
/// ([keptFileHere], [cacheFolderHere]): the messages it couldn't send yet,
/// its web view's store, and your chats' pictures. None on another system,
/// which keeps an app's files from everyone else itself.
List<Directory> get ownFoldersHere => Platform.isMacOS || Platform.isLinux
    ? [?keptFileHere('own')?.parent, ?cacheFolderHere('own')?.parent]
    : const [];

/// What [starts] gives, begun once each of [folders] is closed to every other
/// account of this computer (S952): nothing of the app's is read or kept in
/// one that's open still.
Future<T> onceYoursAlone<T>(
  Iterable<Directory> folders,
  Future<T> Function() starts, {
  String chmod = 'chmod',
}) async {
  await closeToOthers(folders, chmod: chmod);
  return starts();
}

/// Closes each of [folders] to every other account of this computer, made
/// first where it isn't there: 700, by [chmod], which a test names its own
/// of. It runs none for one that is closed. One that can't be, as with no
/// [chmod] here or on a drive that takes the mode and keeps its own, stays as
/// it is, and [log] says so: the app goes on.
Future<void> closeToOthers(
  Iterable<Directory> folders, {
  String chmod = 'chmod',
  void Function(String message)? log,
}) async {
  for (final folder in folders) {
    String why;
    try {
      await folder.create(recursive: true);
      if (!await _openToOthers(folder)) continue;
      final ran = await runWithin(chmod, [
        '700',
        folder.path,
      ], within: answersWithin);
      if (!await _openToOthers(folder)) continue;
      why = switch (ran) {
        null => 'chmod gave no answer',
        (code: 0, out: _, err: _) => 'its drive keeps no modes',
        (code: _, out: _, :final err) => err.trim(),
      };
    } on IOException catch (error) {
      why = '$error';
    }
    (log ?? debugPrint)('Other accounts can open ${folder.path}: $why');
  }
}

/// Whether another account may read, write or enter [folder].
Future<bool> _openToOthers(Directory folder) async =>
    (await folder.stat()).mode & 0x3f != 0;

/// Writes [contents] to [file], whole or not at all: beside it, then in its
/// place. With [yoursAlone], on a Mac or on Linux, you alone can read it,
/// from before it holds anything (A537), by [chmod], which a test names its
/// own of.
///
/// Throws [FileSystemException] for what failed.
Future<void> writeWhole(
  File file,
  String contents, {
  bool yoursAlone = false,
  String chmod = 'chmod',
}) async {
  await file.parent.create(recursive: true);
  final next = File('${file.path}.new');
  if (yoursAlone) {
    await next.writeAsString('');
    final ran = await runWithin(chmod, [
      '600',
      next.path,
    ], within: answersWithin);
    if (ran == null || ran.code != 0) {
      throw FileSystemException(
        'chmod 600: ${ran == null ? 'no answer' : ran.err}',
        next.path,
      );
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
      final kept = jsonDecode(await file.readAsString());
      if (kept case {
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
          screen: switch (kept['screen']) {
            {
              'id': final String id,
              'x': final num x,
              'y': final num y,
              'scale': final num scale,
            }
                when scale > 0 =>
              ScreenMark(
                id,
                corner: Offset(x.toDouble(), y.toDouble()),
                scale: scale.toDouble(),
              ),
            _ => null,
          },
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
      if (place.screen case final screen?)
        'screen': {
          'id': screen.id,
          'x': screen.corner.dx,
          'y': screen.corner.dy,
          'scale': screen.scale,
        },
    }),
  );
}
