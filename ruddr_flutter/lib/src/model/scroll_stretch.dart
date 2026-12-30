import 'package:flutter/foundation.dart';

/// The view a scroll was of, by a name of ours, never yours.
enum ScrolledView {
  chat,

  /// A thread, or a list of them: a chat's, and what stands beside a page or a
  /// decision.
  thread,
  decision,

  /// A page, which its web view draws.
  page,

  /// What a sheet holds, where it's none of the others.
  sheet,

  /// What a review shows in its code's place: its code, its conversation, its
  /// tests.
  reviewCode,

  /// A review's list, its Overview.
  reviewList,
  files,

  /// The list of your chats, on either device.
  home,

  /// A project's lists: what it holds, its decisions, its notes, its work.
  projectList,
  state,

  /// A phone's screen that Android's swipe back moves, from the finger's start
  /// until it's gone or back in its place (A789).
  swipeBack,

  /// Any other that scrolls, so that a slow one with no name here shows too.
  other,
}

/// Where a sheet stood by what scrolled: a phone's, or one over the desktop's
/// window.
enum SheetOver {
  /// Over it, as a page's threads over the page on a phone.
  over,

  /// Under it: what scrolled is the sheet's own.
  under,
}

/// One stretch of scrolling on this device, from your finger, your wheel or a
/// fling's start to its rest, or of a swipe back, and what its frames took
/// (A746).
@immutable
class ScrollStretch {
  const ScrollStretch({
    required this.view,
    this.sheet,
    required this.refreshRate,
    required this.frames,
    required this.late,
    this.longestBuild,
    this.longestRaster,
    this.longestFrame,
    required this.took,
  });

  /// A page's, its web view's own frames: how many of them [stood] how long until
  /// the next, in milliseconds. One is late that stood more than half a refresh
  /// past its own.
  factory ScrollStretch.ofPage(
    Map<int, int> stood, {
    SheetOver? sheet,
    required double refreshRate,
    required Duration took,
  }) {
    var frames = 0;
    var late = 0;
    var longest = 0;
    for (final MapEntry(key: long, value: times) in stood.entries) {
      frames += times;
      if (long * refreshRate > 1500) late += times;
      if (long > longest) longest = long;
    }
    return ScrollStretch(
      view: ScrolledView.page,
      sheet: sheet,
      refreshRate: refreshRate,
      frames: frames,
      late: late,
      longestFrame: Duration(milliseconds: longest),
      took: took,
    );
  }

  final ScrolledView view;

  /// Null with no sheet over it nor around it.
  final SheetOver? sheet;

  /// How many times a second its screen draws.
  final double refreshRate;

  /// The frames that moved it, and those of them that came late.
  final int frames;
  final int late;

  /// The longest one took to build, and to draw; null for a page, whose web
  /// view tells neither.
  final Duration? longestBuild;
  final Duration? longestRaster;

  /// The longest one took in all, from the screen's tick, what held the app
  /// before its build included; a page's, the longest one stood until the next.
  final Duration? longestFrame;

  /// From the start of its first frame to the end of its last: a scroll of one
  /// frame, as a notch of the wheel with motion off, took as long as that one.
  final Duration took;

  @override
  bool operator ==(Object other) =>
      other is ScrollStretch &&
      other.view == view &&
      other.sheet == sheet &&
      other.refreshRate == refreshRate &&
      other.frames == frames &&
      other.late == late &&
      other.longestBuild == longestBuild &&
      other.longestRaster == longestRaster &&
      other.longestFrame == longestFrame &&
      other.took == took;

  @override
  int get hashCode => Object.hash(
    view,
    sheet,
    refreshRate,
    frames,
    late,
    longestBuild,
    longestRaster,
    longestFrame,
    took,
  );

  @override
  String toString() =>
      'ScrollStretch(${view.name}, sheet: ${sheet?.name}, $refreshRate Hz, '
      '$late of $frames late, build: $longestBuild, raster: $longestRaster, '
      'frame: $longestFrame, took: $took)';
}
