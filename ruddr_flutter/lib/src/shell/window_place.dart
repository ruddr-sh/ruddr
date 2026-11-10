import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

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

/// The file a desktop's window keeps its place in on this machine.
class PlaceFile {
  PlaceFile(this.file);

  final File file;

  /// The window's place on this machine: `ruddr\window.json` in Windows'
  /// local app data, which stays on the machine, and elsewhere
  /// `ruddr/window.json` in XDG's state folder. None without either.
  static PlaceFile? here() {
    final environment = Platform.environment;
    final home = environment['HOME'];
    final folder = Platform.isWindows
        ? environment['LOCALAPPDATA']
        : environment['XDG_STATE_HOME'] ??
              (home == null ? null : '$home/.local/state');
    if (folder == null || folder.isEmpty) return null;
    final slash = Platform.pathSeparator;
    return PlaceFile(File('$folder${slash}ruddr${slash}window.json'));
  }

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

  /// Keeps [place], whole or not at all: it is written beside the file,
  /// then takes its place.
  Future<void> write(WindowPlace place) async {
    await file.parent.create(recursive: true);
    final next = File('${file.path}.new');
    await next.writeAsString(
      jsonEncode({
        'x': place.bounds.left,
        'y': place.bounds.top,
        'width': place.bounds.width,
        'height': place.bounds.height,
        'maximized': place.maximized,
      }),
      flush: true,
    );
    await next.rename(file.path);
  }
}
