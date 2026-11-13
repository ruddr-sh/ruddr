import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'window_place.dart';

/// How wide the rail and the side panel are on a desktop's window (shell.md,
/// *One side panel*), in the app's points: as drawn until a drag on the line
/// between either and the chat sets them, and as they were left since, which
/// the window keeps between starts. And how wide a page's margin is beside
/// it, as the line between them leaves it (L95), one for every page.
@immutable
class SideWidths {
  const SideWidths({
    this.rail = drawnRail,
    this.panel = drawnPanel,
    this.margin = drawnMargin,
  });

  /// How wide the rail is drawn (app.css's `.rail`), as a double click on
  /// its line brings it back.
  static const drawnRail = 272.0;

  /// How wide the panel is drawn beside the chat (app.css's `.side`), as a
  /// double click on its line brings it back.
  static const drawnPanel = 472.0;

  /// The least a drag leaves the rail.
  static const railLeast = 220.0;

  /// The most a drag gives the rail.
  static const railMost = 400.0;

  /// The least a drag leaves the panel. Its most is what leaves the chat
  /// its own least beside it ([panelMost]).
  static const panelLeast = 400.0;

  /// How wide the chat stays at the least beside the panel: as wide as the
  /// panel is drawn.
  static const chatLeast = 472.0;

  /// How wide a page's margin is drawn beside it (design page 9's
  /// `.margin`), as a double click on the line between them brings it back.
  static const drawnMargin = 376.0;

  /// The least a drag leaves a page's margin, and what it keeps in a panel
  /// too narrow for both its least and the page's.
  static const marginLeast = 240.0;

  /// The least the margin's width leaves the page beside it.
  static const pageLeast = 200.0;

  final double rail;
  final double panel;
  final double margin;

  /// [width] for a page's margin in a pane [room] wide: from its least to
  /// what leaves the page its least ([pageLeast]), or its least alone in a
  /// pane too narrow for both.
  static double marginWithin(double width, {required double room}) =>
      clampDouble(width, marginLeast, math.max(marginLeast, room - pageLeast));

  /// How wide a window is at the least, in its own pixels, for the panel to
  /// sit beside the chat: the rail, the panel and the chat's least, as the
  /// page draws them, 1216 at the widths drawn. In the window's pixels under
  /// the desktop's zoom too, so that a window as wide as a drawing keeps the
  /// panel drawn beside the chat.
  double get besideFrom => rail + panel + chatLeast;

  /// Whether a window [room] wide, in its own pixels, holds the panel
  /// beside the chat: [besideFrom] wide or wider, to within floating
  /// point's error, so that a panel dragged to its most still sits there.
  bool fitIn(double room) => room - besideFrom >= -precisionErrorTolerance;

  /// [width] for the rail, from its least to its most.
  static double railWithin(double width) =>
      clampDouble(width, railLeast, railMost);

  /// The most a drag gives the panel beside a rail [rail] wide, in a window
  /// [room] wide in its own pixels: what leaves the chat its least ([fitIn]).
  static double panelMost({required double rail, required double room}) =>
      room - rail - chatLeast;

  /// [width] for the panel beside a rail [rail] wide, in a window [room]
  /// wide in its own pixels: from its least to its most there.
  static double panelWithin(
    double width, {
    required double rail,
    required double room,
  }) => clampDouble(
    width,
    panelLeast,
    math.max(panelLeast, panelMost(rail: rail, room: room)),
  );

  SideWidths copyWith({double? rail, double? panel, double? margin}) =>
      SideWidths(
        rail: rail ?? this.rail,
        panel: panel ?? this.panel,
        margin: margin ?? this.margin,
      );

  @override
  bool operator ==(Object other) =>
      other is SideWidths &&
      other.rail == rail &&
      other.panel == panel &&
      other.margin == margin;

  @override
  int get hashCode => Object.hash(rail, panel, margin);

  @override
  String toString() =>
      'SideWidths(rail: $rail, panel: $panel, margin: $margin)';
}

/// The file a desktop's window keeps the rail's and the panel's widths in
/// on this machine, beside its place ([PlaceFile]).
class SideWidthsFile {
  SideWidthsFile(this.file);

  final File file;

  /// `widths.json` beside the window's place ([keptFileHere]). None without
  /// a folder for it.
  static SideWidthsFile? here() => switch (keptFileHere('widths.json')) {
    final file? => SideWidthsFile(file),
    null => null,
  };

  /// The widths kept, or null while none are, or what's kept can't be read
  /// as them. One kept before the margin's (L95) gives the margin drawn.
  Future<SideWidths?> read() async {
    try {
      if (jsonDecode(await file.readAsString())
          case {'rail': final num rail, 'panel': final num panel} &&
              final Map<String, Object?> kept when rail > 0 && panel > 0) {
        return SideWidths(
          rail: rail.toDouble(),
          panel: panel.toDouble(),
          margin: switch (kept['margin']) {
            final num margin when margin > 0 => margin.toDouble(),
            _ => SideWidths.drawnMargin,
          },
        );
      }
    } on FileSystemException {
      // None kept yet.
    } on FormatException {
      // Not widths.
    }
    return null;
  }

  /// Keeps [widths], whole or not at all ([writeWhole]).
  Future<void> write(SideWidths widths) => writeWhole(
    file,
    jsonEncode({
      'rail': widths.rail,
      'panel': widths.panel,
      'margin': widths.margin,
    }),
  );
}
