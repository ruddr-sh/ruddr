import 'dart:async';
import 'dart:ui' show FlutterView, FramePhase;

import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show backendProvider, rootReadsProvider;
import '../model/scroll_stretch.dart';
import '../phone/phone_page.dart' show PhoneRoute;
import '../widgets/quiet_scrollbar.dart' show ThumbHoldNotification;
import '../widgets/scrolled_in.dart';
import '../widgets/swiped_back.dart' show ScreenSwiped;
import '../widgets/wheel_glide.dart' show WheelGlidePosition;
import 'changes_state.dart' show installedVersionProvider;
import 'page_web.dart' show PageDrew;
import 'trail.dart' show PlaceHere, PlaceKind;

/// The frames the engine draws, as it numbers and times them.
class DrawnFrames {
  const DrawnFrames();

  /// The number of the frame being drawn, or of the last one drawn.
  int get now =>
      WidgetsBinding.instance.platformDispatcher.frameData.frameNumber;

  /// Tells [heard] what each frame took from here on, until [leave]: in an
  /// installed app a second's at once, so up to a second after they were
  /// drawn. It asks for no frame.
  void hear(TimingsCallback heard) =>
      SchedulerBinding.instance.addTimingsCallback(heard);

  void leave(TimingsCallback heard) =>
      SchedulerBinding.instance.removeTimingsCallback(heard);
}

final drawnFramesProvider = Provider<DrawnFrames>((_) => const DrawnFrames());

/// A page that shows at [at] came to rest from a scroll of yours, which its
/// web view [drew].
class PageScrolled extends Notification {
  const PageScrolled(this.at, this.drew);

  final BuildContext at;
  final PageDrew drew;
}

/// Counts the late frames of each scroll of yours in [child], the whole app,
/// and of each swipe back on Android ([ScreenSwiped]; A789), and tells the
/// server, for us to see which view is slow on which device (A746): once a
/// minute at most, and only when there's something. It drops what it can't tell
/// then. With nothing moving it hears no frame.
class ScrollFrames extends ConsumerStatefulWidget {
  const ScrollFrames({super.key, required this.child});

  final Widget child;

  /// How long it keeps what it counted before it tells it.
  static const tellsEvery = Duration(minutes: 1);

  /// The most stretches it tells at once, which is all the server takes.
  static const most = 120;

  @override
  ConsumerState<ScrollFrames> createState() => _ScrollFramesState();
}

class _ScrollFramesState extends ConsumerState<ScrollFrames> {
  late final _count = _ScrollCount(
    ref.read(drawnFramesProvider),
    refreshRate: _refreshRate,
    onStretch: _keep,
  );

  final _kept = <ScrollStretch>[];
  Timer? _tells;

  /// The window it stands in, whose screen it asks how often it draws.
  late FlutterView _window;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _window = View.of(context);
  }

  /// The screen's own rate; 60 where it says none.
  double _refreshRate() => switch (_window.display.refreshRate) {
    final rate when rate > 0 => rate,
    _ => 60,
  };

  void _keep(ScrollStretch stretch) {
    if (_kept.length < ScrollFrames.most) _kept.add(stretch);
    _tells ??= Timer(ScrollFrames.tellsEvery, _tell);
  }

  void _tell() {
    _tells = null;
    final stretches = [..._kept];
    _kept.clear();
    final backend = ref.read(backendProvider);
    if (!ref.read(rootReadsProvider) || backend.reach.value.lost) return;
    final version = ref.read(installedVersionProvider);
    backend
        .tellScrolled(stretches, version: version.isEmpty ? null : version)
        .ignore();
  }

  @override
  void dispose() {
    _tells?.cancel();
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: _count.hear,
    child: widget.child,
  );
}

/// Each scroll of yours that goes on, and those over whose frames' times are
/// still to come.
class _ScrollCount {
  _ScrollCount(
    this._drawn, {
    required this.refreshRate,
    required this.onStretch,
  });

  final DrawnFrames _drawn;
  final double Function() refreshRate;
  final ValueChanged<ScrollStretch> onStretch;

  /// How long one may stand still, or wait for its frames' times, which come
  /// within a second, before it's over whatever it waits for.
  static const _stands = Duration(seconds: 2);

  /// The scrolls you move now, by where each is, and those whose thumb you hold,
  /// which move by it.
  final _yours = <BuildContext>{};
  final _held = <BuildContext>{};

  /// The screens that Android's swipe back has until they've settled, however
  /// long the finger rests.
  final _swiped = <BuildContext>{};

  final _going = <BuildContext, _Stretch>{};
  final _over = <_Stretch>[];

  /// Those that moved since the last frame.
  final _moved = <_Stretch>{};

  Timer? _look;

  /// Whether it hears the frames' times.
  var _hears = false;
  var _gone = false;

  bool hear(Notification told) {
    switch (told) {
      case UserScrollNotification(:final direction, context: final at?):
        direction == ScrollDirection.idle ? _yours.remove(at) : _yours.add(at);
      case ThumbHoldNotification(held: true, :final at?):
        _held.add(at);
      case ThumbHoldNotification(held: false, :final at?):
        _held.remove(at);
        _end([at]);
      case ScrollUpdateNotification(context: final at?)
          when _held.contains(at) || _yours.contains(at):
        _glidesItself(at) ? _end([at]) : _moves(at);
      // Held, the thumb moves its scroll by jumps, each of which ends at once.
      case ScrollEndNotification(context: final at?) when !_held.contains(at):
        _end([at]);
      case ScreenSwiped(:final at, :final settled):
        if (settled) {
          _swiped.remove(at);
          _end([at]);
        } else {
          _swiped.add(at);
          _moves(at, as: ScrolledView.swipeBack);
        }
      case PageScrolled(:final at, :final drew):
        onStretch(
          ScrollStretch.ofPage(
            drew.stood,
            sheet: _sheetBy(at),
            refreshRate: refreshRate(),
            took: drew.took,
          ),
        );
      default:
    }
    return false;
  }

  void _moves(BuildContext at, {ScrolledView? as}) {
    final stretch = _going[at] ??= _Stretch(as ?? _viewAt(at), _sheetBy(at));
    stretch.moves();
    if (!_hears) {
      _hears = true;
      _drawn.hear(_took);
    }
    _look ??= Timer(_stands, _looks);
    // The frame that draws it: this one, or the next, which it asked for.
    if (_moved.isEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _draws());
    }
    _moved.add(stretch);
  }

  void _draws() {
    final frame = _drawn.now;
    for (final stretch in _moved) {
      stretch.awaits.add(frame);
    }
    _moved.clear();
    _tellThoseIn();
  }

  void _took(List<FrameTiming> timings) {
    final rate = refreshRate();
    for (final timing in timings) {
      for (final stretch in _going.values.followedBy(_over)) {
        stretch.took(timing, rate);
      }
    }
    _tellThoseIn();
  }

  void _end(Iterable<BuildContext> at) {
    for (final each in at) {
      if (_going.remove(each) case final stretch?) _over.add(stretch);
    }
    _tellThoseIn();
  }

  /// Tells those over whose frames' times all came, or [late] ones as they are,
  /// and hears no more once none is left.
  void _tellThoseIn({bool late = false}) {
    if (_gone) return;
    _over.removeWhere((stretch) {
      final waits = stretch.awaits.isNotEmpty || _moved.contains(stretch);
      if (waits && !(late && stretch.stands >= _stands)) return false;
      if (stretch.frames > 0) onStretch(stretch.said(refreshRate()));
      return true;
    });
    if (_going.isEmpty && _over.isEmpty) _rests();
  }

  /// One whose view went as it moved never ends by itself, nor does one kept
  /// out of sight.
  void _looks() {
    _look = null;
    _yours.removeWhere((at) => !at.mounted);
    _held.removeWhere((at) => !at.mounted);
    _swiped.removeWhere((at) => !at.mounted);
    _end([
      for (final MapEntry(key: at, value: stretch) in _going.entries)
        if (!at.mounted || stretch.stands >= _stands && !_swiped.contains(at))
          at,
    ]);
    _tellThoseIn(late: true);
    if (_hears) _look = Timer(_stands, _looks);
  }

  void _rests() {
    _look?.cancel();
    _look = null;
    if (!_hears) return;
    _hears = false;
    _drawn.leave(_took);
  }

  void dispose() {
    _gone = true;
    _rests();
  }

  /// Whether a glide of the app's own took over the scroll at [at].
  static bool _glidesItself(BuildContext at) =>
      switch (Scrollable.maybeOf(at)?.position) {
        WheelGlidePosition(:final glidesItself) => glidesItself,
        _ => false,
      };

  /// The view that scrolls at [at], by its own name, else by the place it
  /// stands in.
  static ScrolledView _viewAt(BuildContext at) =>
      ScrolledIn.of(at) ??
      switch (at.getInheritedWidgetOfExactType<PlaceHere>()?.place) {
        (PlaceKind.home, _) => ScrolledView.home,
        (PlaceKind.chat || PlaceKind.newChat, _) => ScrolledView.chat,
        (PlaceKind.view || PlaceKind.code, _) => ScrolledView.projectList,
        (PlaceKind.file, _) => ScrolledView.files,
        // A page's own is its web view's: what scrolls beside it is its
        // threads.
        (PlaceKind.threads || PlaceKind.page, _) => ScrolledView.thread,
        (PlaceKind.decision || PlaceKind.history || PlaceKind.version, _) =>
          ScrolledView.decision,
        (PlaceKind.review || PlaceKind.reviewAsked, _) =>
          ScrolledView.reviewCode,
        _ => ScrolledView.other,
      };

  static SheetOver? _sheetBy(BuildContext at) {
    if (ScrolledInSheet.of(at)) return SheetOver.under;
    return PhoneRoute.maybeOf(at)?.underSheet ?? false ? SheetOver.over : null;
  }
}

/// A scroll of yours, as its frames come.
class _Stretch {
  _Stretch(this._view, this._sheet);

  final ScrolledView _view;
  final SheetOver? _sheet;

  final _since = clock.stopwatch()..start();
  var _last = Duration.zero;

  /// The frames that moved it whose times are still to come, by their numbers.
  final awaits = <int>{};

  var frames = 0;
  var _late = 0;
  var _build = Duration.zero;
  var _raster = Duration.zero;
  var _whole = Duration.zero;

  /// The tick of its first frame and when its last was drawn, by the engine's
  /// clock, in microseconds.
  int? _from;
  var _to = 0;

  void moves() => _last = _since.elapsed;

  /// How long since it last moved.
  Duration get stands => _since.elapsed - _last;

  /// Counts [timing] when it's a frame of its own. It's late when the app
  /// built it, from the screen's tick, in more than a refresh, or drew it in
  /// more than one.
  void took(FrameTiming timing, double refreshRate) {
    if (!awaits.remove(timing.frameNumber)) return;
    frames++;
    bool late(int micros) =>
        micros * refreshRate > Duration.microsecondsPerSecond;
    final built =
        timing.timestampInMicroseconds(FramePhase.buildFinish) -
        timing.timestampInMicroseconds(FramePhase.vsyncStart);
    if (late(built) || late(timing.rasterDuration.inMicroseconds)) _late++;
    if (timing.buildDuration > _build) _build = timing.buildDuration;
    if (timing.rasterDuration > _raster) _raster = timing.rasterDuration;
    if (timing.totalSpan > _whole) _whole = timing.totalSpan;
    _from ??= timing.timestampInMicroseconds(FramePhase.vsyncStart);
    _to = timing.timestampInMicroseconds(FramePhase.rasterFinish);
  }

  ScrollStretch said(double refreshRate) => ScrollStretch(
    view: _view,
    sheet: _sheet,
    refreshRate: refreshRate,
    frames: frames,
    late: _late,
    longestBuild: _build,
    longestRaster: _raster,
    longestFrame: _whole,
    took: Duration(microseconds: _to - _from!),
  );
}
