import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'window_place.dart';

/// Which of its widths the side panel takes, by what it shows, with Threads'
/// lane beside it (shell.md, *One side panel*; `PanelKind.size`); alone beside
/// the chat, it has the one for all ([SideWidths.sizeIn]).
enum PanelSize {
  /// What holds short lines beside the chat: a decision, Decisions' list,
  /// Threads, Routines and the chat's Find.
  narrow,

  /// What you read at size: a page, a review, an issue, a PR, a file, a site
  /// or the live app, and the list each opens from.
  wide,

  /// A chat's terminals: as wide, but they keep the chat its least in the
  /// app's own points, the panel taking the rest (A257; terminal.md, *A
  /// chat's own terminals*).
  terminals,
}

/// A window's width between Android's bars: in its own [pixels], which a
/// drawing's width is compared with, and in the app's [points], fewer under
/// the desktop's zoom.
typedef WindowWidth = ({double pixels, double points});

/// How wide the rail and the side panel are on a desktop's window (shell.md,
/// *One side panel*), in the app's points: as drawn until a drag on the line
/// between either and the chat sets them, and as they were left since, which
/// the window keeps between starts. The panel keeps two, one for each
/// [PanelSize], a decision's own counting only with Threads' lane beside it
/// ([sizeIn]). And how wide a page's margin is beside
/// it, as the line between them leaves it (L95), one for every page; and a
/// review's list beside its code, as the line between them leaves it, one
/// for every review (review.md, *The code*).
@immutable
class SideWidths {
  const SideWidths({
    this.rail = drawnRail,
    this.decision = drawnPanel,
    this.panel,
    this.lane = laneLeast,
    this.margin = drawnMargin,
    this.reviewList = drawnReviewList,
  });

  /// How wide the rail is drawn (app.css's `.rail`), as a double click on
  /// its line brings it back.
  static const drawnRail = 272.0;

  /// How wide the panel is drawn beside the chat (app.css's `.side`), as a
  /// double click on its line brings a decision's back, and the least a wide
  /// one is drawn ([drawnWide]).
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

  /// The least a drag leaves Threads' lane between the chat and the panel,
  /// and how wide it's drawn, as a double click on its line brings it back
  /// (threads.md, *A lane on a wide window*).
  static const laneLeast = 400.0;

  /// How wide a page's margin is drawn beside it (design page 9's
  /// `.margin`), as a double click on the line between them brings it back.
  static const drawnMargin = 376.0;

  /// The least a drag leaves a page's margin, and what it keeps in a panel
  /// too narrow for both its least and the page's.
  static const marginLeast = 240.0;

  /// The least the margin's width leaves the page beside it.
  static const pageLeast = 200.0;

  /// How wide a review's list is drawn beside its code (round 4's
  /// `.rv-list`), as a double click on the line between them brings it
  /// back. A drag leaves it within the rail's own least and most, the
  /// rail drawn as wide.
  static const drawnReviewList = 272.0;

  final double rail;

  /// How wide the panel is for a decision and all that's as [PanelSize.narrow],
  /// with Threads' lane beside it.
  final double decision;

  /// How wide it is for all that needs room ([PanelSize.wide]), and alone beside
  /// the chat for whatever it shows, as a drag left it; null for as drawn
  /// ([drawnWide]).
  final double? panel;

  /// How wide Threads' lane is, for every chat.
  final double lane;

  final double margin;
  final double reviewList;

  /// [width] for a page's margin in a pane [room] wide: from its least to
  /// what leaves the page its least ([pageLeast]), or its least alone in a
  /// pane too narrow for both.
  static double marginWithin(double width, {required double room}) =>
      clampDouble(width, marginLeast, math.max(marginLeast, room - pageLeast));

  /// How wide a window is at the least, in its own pixels, for the panel to
  /// sit beside the chat: the rail, the panel's least and the chat's, 1144
  /// beside the rail as drawn. In the window's pixels under the desktop's
  /// zoom too, so that a window as wide as a drawing keeps the panel drawn
  /// beside the chat.
  double get besideFrom => rail + panelLeast + chatLeast;

  /// Whether a window [room] wide, in its own pixels, holds the panel
  /// beside the chat: [besideFrom] wide or wider, to within floating
  /// point's error. Whatever the panel shows, as it takes what room there is
  /// ([panelIn]), so that what it goes to show never moves it over the chat.
  bool fitIn(double room) => room - besideFrom >= -precisionErrorTolerance;

  /// Whether a window [points] wide in the app's own has room for Threads'
  /// lane between the chat and the panel: the rail as drawn, the chat, the
  /// lane and the panel at their least each, 1544, however narrow you left the
  /// rail; and as much more as you left that wider, so that the chat keeps its
  /// own. In points, as each of them is.
  bool laneFitsIn(double points) =>
      points - math.max(rail, drawnRail) - chatLeast - laneLeast - panelLeast >=
      -precisionErrorTolerance;

  /// [width] for Threads' lane, beside a rail [rail] wide in a window [points]
  /// wide in the app's own: from its least to what leaves the chat its least,
  /// and the panel its own, where one is open [besidePanel].
  static double laneWithin(
    double width, {
    required double rail,
    required double points,
    required bool besidePanel,
  }) => clampDouble(
    width,
    laneLeast,
    math.max(
      laneLeast,
      points - rail - chatLeast - (besidePanel ? panelLeast : 0),
    ),
  );

  /// Which width the panel stands at for what takes [size], and a drag of its
  /// line sets: its own with Threads' [lane] beside it; alone, a decision takes
  /// the wide one, so that the panel keeps its width whatever it goes to show
  /// (shell.md, *One side panel*; A793).
  static PanelSize sizeIn(PanelSize size, {required bool lane}) =>
      size == PanelSize.narrow && !lane ? PanelSize.wide : size;

  /// How wide the panel stands beside the chat for what takes [size], in a
  /// window [room] wide, with Threads' lane [lane] wide between them, 0 for
  /// none: as it was left, or as drawn, or what there is in a window too
  /// narrow for that ([panelWithin]).
  double panelIn(
    PanelSize size, {
    required WindowWidth room,
    double lane = 0,
  }) => panelWithin(
    switch (sizeIn(size, lane: lane > 0)) {
      PanelSize.narrow => decision,
      PanelSize.wide ||
      PanelSize.terminals => panel ?? drawnWide(rail: rail, room: room),
    },
    size: size,
    rail: rail,
    room: room,
    lane: lane,
  );

  /// How wide the panel is drawn for what needs room, beside a rail [rail]
  /// wide in a window [room] wide: half of what's beside the rail, and
  /// [drawnPanel] at the least.
  static double drawnWide({required double rail, required WindowWidth room}) =>
      math.max(drawnPanel, (room.points - rail) / 2);

  /// [width] for the rail, from its least to its most.
  static double railWithin(double width) =>
      clampDouble(width, railLeast, railMost);

  /// [width] for a review's list beside its code, where the room leaves it
  /// [most] at the most beside the code's own least: from the rail's least,
  /// or the list's own [least] where its keys take more, to the rail's
  /// most, and never past [most], so that a drag never folds the list away;
  /// its least alone where [most] is under it.
  static double reviewListWithin(
    double width, {
    required double most,
    double least = railLeast,
  }) => clampDouble(width, least, math.max(least, math.min(railMost, most)));

  /// The most the panel takes for [size] beside a rail [rail] wide, in a
  /// window [room] wide: what leaves the chat its least, in the window's own
  /// pixels ([fitIn]), or in the app's points beside a terminal, and beside
  /// Threads' lane, [lane] wide.
  static double panelMost(
    PanelSize size, {
    required double rail,
    required WindowWidth room,
    double lane = 0,
  }) =>
      switch (size) {
        PanelSize.narrow || PanelSize.wide when lane == 0 => room.pixels,
        _ => room.points,
      } -
      rail -
      lane -
      chatLeast;

  /// [width] for the panel, showing what takes [size], beside a rail [rail]
  /// wide in a window [room] wide: from its least to its most there
  /// ([panelMost]).
  static double panelWithin(
    double width, {
    required PanelSize size,
    required double rail,
    required WindowWidth room,
    double lane = 0,
  }) => clampDouble(
    width,
    panelLeast,
    math.max(panelLeast, panelMost(size, rail: rail, room: room, lane: lane)),
  );

  /// These, the panel [width] wide for what takes [size]; null for as drawn.
  SideWidths withPanel(PanelSize size, double? width) => SideWidths(
    rail: rail,
    decision: size == PanelSize.narrow ? width ?? drawnPanel : decision,
    panel: size == PanelSize.narrow ? panel : width,
    lane: lane,
    margin: margin,
    reviewList: reviewList,
  );

  SideWidths copyWith({
    double? rail,
    double? lane,
    double? margin,
    double? reviewList,
  }) => SideWidths(
    rail: rail ?? this.rail,
    decision: decision,
    panel: panel,
    lane: lane ?? this.lane,
    margin: margin ?? this.margin,
    reviewList: reviewList ?? this.reviewList,
  );

  @override
  bool operator ==(Object other) =>
      other is SideWidths &&
      other.rail == rail &&
      other.decision == decision &&
      other.panel == panel &&
      other.lane == lane &&
      other.margin == margin &&
      other.reviewList == reviewList;

  @override
  int get hashCode =>
      Object.hash(rail, decision, panel, lane, margin, reviewList);

  @override
  String toString() =>
      'SideWidths(rail: $rail, decision: $decision, panel: $panel, lane: $lane, '
      'margin: $margin, reviewList: $reviewList)';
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
  /// as them. One kept before the margin's (L95) gives the margin drawn,
  /// one kept before a review's list's, the list drawn, one kept before a
  /// decision's own (A712), a decision's drawn, and one kept before Threads'
  /// lane's (A713), the lane drawn. The panel's is the wide one, `wide`, null
  /// while no drag set it, whatever its number. One kept before A712 has that
  /// of the only panel, `panel`, there [SideWidths.drawnPanel] while no drag set
  /// it.
  Future<SideWidths?> read() async {
    try {
      if (jsonDecode(await file.readAsString())
          case {'rail': final num rail, 'panel': final num panel} &&
              final Map<String, Object?> kept when rail > 0 && panel > 0) {
        return SideWidths(
          rail: rail.toDouble(),
          decision: switch (kept['decision']) {
            final num decision when decision > 0 => decision.toDouble(),
            _ => SideWidths.drawnPanel,
          },
          panel: kept.containsKey('wide')
              ? switch (kept['wide']) {
                  final num wide when wide > 0 => wide.toDouble(),
                  _ => null,
                }
              : panel == SideWidths.drawnPanel
              ? null
              : panel.toDouble(),
          lane: switch (kept['lane']) {
            final num lane when lane > 0 => lane.toDouble(),
            _ => SideWidths.laneLeast,
          },
          margin: switch (kept['margin']) {
            final num margin when margin > 0 => margin.toDouble(),
            _ => SideWidths.drawnMargin,
          },
          reviewList: switch (kept['reviewList']) {
            final num list when list > 0 => list.toDouble(),
            _ => SideWidths.drawnReviewList,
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

  /// Keeps [widths], whole or not at all ([writeWhole]). `panel` always has a
  /// number, by which a Ruddr before A712 knows them for widths, and `wide`
  /// says whether a drag set it, as one to [SideWidths.drawnPanel] does too.
  Future<void> write(SideWidths widths) => writeWhole(
    file,
    jsonEncode({
      'rail': widths.rail,
      'panel': widths.panel ?? SideWidths.drawnPanel,
      'wide': widths.panel,
      'decision': widths.decision,
      'lane': widths.lane,
      'margin': widths.margin,
      'reviewList': widths.reviewList,
    }),
  );
}
