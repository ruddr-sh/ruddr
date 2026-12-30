import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:ruddr_flutter/src/shell/thread_view.dart' show MessageWords;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show debugOnProfilePaint;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stack_trace/stack_trace.dart' show Chain;

import 'captures.dart' show PaintedWindow;
import 'drawn_type.dart';

/// A moment inside any transition: half the shortest of motion.md's durations.
final midMotion = Motion.full.short ~/ 2;

/// motion.md's limit: every transition has ended this long after it started.
const motionLimit = Duration(milliseconds: 300);

/// The tests' binding (flutter_test_config.dart), which tells the callbacks
/// waiting for the next frame that asked for it from those that asked for
/// none. Every ticker asks for the frame itself, whoever owns it, a state, a
/// hook or a render object, right before it waits for it, and waits with
/// `scheduleNewFrame: false`. `OverlayPortal.overlayChildLayoutBuilder`
/// waits the same way after each frame while what it floats shows
/// (Floating's menus and cards, a tooltip), to follow its anchor whenever a
/// frame comes, but asks for none.
///
/// It builds the semantics tree only for a file or a test that reads it
/// ([readsSemantics]), as building it each frame costs a test about a tenth
/// of its time (A325, item 4).
///
/// It reads the type of every word of the app a test draws, and fails the
/// test on one the app gave no style ([DrawnType]).
///
/// It keeps no chain of stacks while a test runs, but where [chainsAsked]:
/// `flutter test` asks for one always, which reads a whole stack for every
/// callback a future or a stream takes, 5 to 10% of a test's CPU (A581,
/// L695). A failure's stack then stops at the first await it crosses. To
/// read its whole way, run its file again so:
///
///     RUDDR_TEST_CHAINS=1 flutter test test/shell/chat_list_test.dart
///
/// tool/ci/app.sh asks for it itself where it runs again what failed.
class MotionBinding extends AutomatedTestWidgetsFlutterBinding {
  MotionBinding._();

  static MotionBinding? _instance;

  /// Whether a failure's stack goes on through each await to what started it.
  static final chainsAsked = Platform.environment['RUDDR_TEST_CHAINS'] == '1';

  /// The binding, made once.
  static MotionBinding ensureInitialized() => _instance ??= MotionBinding._();

  /// Whether every test of the file builds the semantics tree
  /// ([readsSemantics]).
  var semanticsInEveryTest = false;

  /// The semantics tree, asked for by a test as it runs, or by `testWidgets`
  /// itself before each test, which it asks for unless told not to. Before
  /// the test it is built only for a file that reads it
  /// ([semanticsInEveryTest]); a test reading it in any other file turns it
  /// on itself, with `tester.ensureSemantics()`. Without it,
  /// `find.bySemanticsLabel`, `tester.getSemantics` and `tester.semantics`
  /// throw, and `find.semantics` finds nothing.
  @override
  SemanticsHandle ensureSemantics() => inTest || semanticsInEveryTest
      ? super.ensureSemantics()
      : const _NoSemantics();

  /// What reads the type of the words the running test draws; null between
  /// tests, whose own messages flutter_test draws in no type of the app's.
  DrawnType? _type;

  @override
  Future<void> runTest(
    Future<void> Function() testBody,
    VoidCallback invariantTester, {
    String description = '',
  }) => Chain.disable(
    when: !chainsAsked,
    () => super.runTest(
      () async {
        _type = DrawnType();
        try {
          await testBody();
        } finally {
          _type = null;
        }
      },
      invariantTester,
      description: description,
    ),
  );

  @override
  void drawFrame() {
    final type = _type;
    if (type == null) return super.drawFrame();
    // A test that counts what's painted hears each too (workUnder).
    final heard = debugOnProfilePaint;
    debugOnProfilePaint = (drawn) {
      type.read(drawn);
      heard?.call(drawn);
    };
    try {
      super.drawFrame();
    } finally {
      debugOnProfilePaint = heard;
    }
    type.tell();
  }

  /// What builds the app: the binding's own, but that it says when it's what
  /// asks for a frame ([_Builds.takes]).
  late final _builds = _Builds(focusManager: super.buildOwner!.focusManager);

  @override
  BuildOwner get buildOwner => _builds;

  @override
  FocusManager get focusManager => _builds.focusManager;

  /// The callbacks waiting for the next frame that move nothing: those that
  /// asked for none, and those of a [LayoutBuilder] that has something in it
  /// to build anew, which waits for a frame of its own where a frame has just
  /// ended.
  final _quiet = <int>{};

  /// Whether a frame was asked for since the last callback started waiting,
  /// in this phase of the frame.
  var _asked = false;

  /// How many callbacks wait for the next frame that asked for it.
  int get asking => transientCallbackCount - _quiet.length;

  @override
  void scheduleFrame() {
    super.scheduleFrame();
    _asked = true;
  }

  @override
  void scheduleForcedFrame() {
    super.scheduleForcedFrame();
    _asked = true;
  }

  @override
  int scheduleFrameCallback(
    FrameCallback callback, {
    bool rescheduling = false,
    bool scheduleNewFrame = true,
  }) {
    final asked = !_builds.takes && (scheduleNewFrame || _asked);
    _asked = false;
    final id = super.scheduleFrameCallback(
      callback,
      rescheduling: rescheduling,
      scheduleNewFrame: scheduleNewFrame,
    );
    if (!asked) _quiet.add(id);
    return id;
  }

  @override
  void cancelFrameCallbackWithId(int id) {
    _quiet.remove(id);
    super.cancelFrameCallbackWithId(id);
  }

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    // The frame takes every callback that waited for it, and what asked for
    // it before is answered.
    _quiet.clear();
    _asked = false;
    super.handleBeginFrame(rawTimeStamp);
  }

  @override
  void handleDrawFrame() {
    // What the frame lays out floats after this, and asks for nothing.
    _asked = false;
    super.handleDrawFrame();
  }
}

/// Builds the app as [BuildOwner] does, and says when it's taking something to
/// build anew.
class _Builds extends BuildOwner {
  _Builds({super.focusManager});

  var takes = false;

  @override
  void scheduleBuildFor(Element element) {
    takes = true;
    try {
      super.scheduleBuildFor(element);
    } finally {
      takes = false;
    }
  }
}

/// The handle of a semantics tree `testWidgets` asked for before a test of
/// a file that reads none ([MotionBinding.ensureSemantics]): none is built.
class _NoSemantics implements SemanticsHandle {
  const _NoSemantics();

  @override
  void dispose() {}
}

/// Whether anything moves: whether a callback waits for the next frame
/// that asked for it ([MotionBinding]). [WidgetTester.hasRunningAnimations]
/// counts those that asked for none too.
bool moving(WidgetTester tester) =>
    MotionBinding.ensureInitialized().asking > 0;

/// How far what [finder] finds has grown from where it floats from: how
/// tall it is drawn, of its height.
double grownOf(WidgetTester tester, Finder finder) =>
    tester.getRect(finder).height / tester.getSize(finder).height;

/// Pumps frames [midMotion] apart for as long as anything moves, then the
/// frames that follow with nothing moving, and returns how long it moved.
/// Those last frames don't count: a scroll view takes one to report its new
/// size. A motion that never ends throws after ten seconds, as
/// [WidgetTester.pumpAndSettle] does.
Future<Duration> settle(WidgetTester tester) async {
  const loop = Duration(seconds: 10);
  var moved = Duration.zero;
  while (moving(tester)) {
    if (moved >= loop) {
      throw FlutterError(
        'Still moving after $loop: settle measures only a motion that ends.',
      );
    }
    await tester.pump(midMotion);
    moved += midMotion;
  }
  await tester.pumpAndSettle();
  return moved;
}

/// Pumps frames, no time passing between them, until [finder] finds what
/// an action brings some frames on, as the lines a read lands: what moves
/// as it comes starts in the frame after. One never found throws after
/// [most] frames.
Future<void> framesUntilFound(
  WidgetTester tester,
  Finder finder, {
  int most = 20,
}) async {
  for (var frame = 0; finder.evaluate().isEmpty; frame++) {
    if (frame == most) {
      throw StateError('Not found after $most frames: $finder');
    }
    await tester.pump();
  }
}

/// Pumps one frame after another, a screen's frame apart, until [time] has
/// passed, and gives back what [read] reads after each, in turn.
Future<List<T>> eachFrame<T>(
  WidgetTester tester,
  Duration time,
  T Function() read,
) async {
  const frame = Duration(milliseconds: 16);
  final seen = <T>[];
  for (var passed = Duration.zero; passed < time; passed += frame) {
    await tester.pump(frame);
    seen.add(read());
  }
  return seen;
}

/// Matches what a motion reads at each of its frames, from its first: each
/// one a step past the one before toward [end], until one stands at [end],
/// with at least one between the first and [end]. One that stands still a
/// frame, or leaps to its end, skips the way motion.md's tests ask it to
/// show (*Tests*: halfway through, it lies between its start and its end).
Matcher stepsEachFrameTo(double end) => _StepsEachFrameTo(end);

class _StepsEachFrameTo extends Matcher {
  const _StepsEachFrameTo(this.end);

  final double end;

  @override
  bool matches(Object? item, Map<Object?, Object?> matchState) {
    if (item is! List<double> || item.isEmpty) return false;
    final arrives = item.indexWhere(
      (each) => (each - end).abs() <= precisionErrorTolerance,
    );
    if (arrives < 2) return false;
    final toward = (end - item.first).sign;
    for (var at = 1; at <= arrives; at++) {
      if ((item[at] - item[at - 1]) * toward <= 0) return false;
    }
    return true;
  }

  @override
  Description describe(Description description) => description.add(
    'a step toward $end at each frame until one stands there, '
    'at least one between the first and it',
  );
}

/// Matches what a view that goes reads at each of its frames, null once
/// it's gone: each one a step toward 0 past the one before, at least two of
/// them drawn, then gone for good, as a switcher lets a view go the frame
/// its fade ends. One that goes at once, or stands still a frame, skips the
/// way motion.md's tests ask it to show.
const Matcher fadesEachFrameAway = _FadesEachFrameAway();

class _FadesEachFrameAway extends Matcher {
  const _FadesEachFrameAway();

  @override
  bool matches(Object? item, Map<Object?, Object?> matchState) {
    if (item is! List<double?>) return false;
    final gone = item.indexOf(null);
    if (gone < 2 || item.skip(gone).any((each) => each != null)) return false;
    for (var at = 1; at < gone; at++) {
      if (item[at]! >= item[at - 1]!) return false;
    }
    return true;
  }

  @override
  Description describe(Description description) => description.add(
    'a step toward 0 at each frame, at least two drawn, then gone',
  );
}

/// The ground of the line [lineReaching] gives.
const groundKey = ValueKey('ground');

/// The colour that ground is drawn in.
const lineGround = Color(0xFF000000);

/// A line whose ground reaches [past] it, as a line's ground under the
/// pointer does.
Widget lineReaching(EdgeInsets past) => SizedBox(
  height: 40,
  child: Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        left: -past.left,
        top: -past.top,
        right: -past.right,
        bottom: -past.bottom,
        child: const ColoredBox(key: groundKey, color: lineGround),
      ),
    ],
  ),
);

/// What [painted] shows where [ground] reaches past [view], the room the
/// line it's drawn under stands in: midway into what it reaches past each
/// of the view's edges, across from its middle; null on an edge it doesn't
/// reach past, as one it ends at, however its sums round.
({Color? start, Color? end, Color? top, Color? bottom}) pastEdgesOf(
  PaintedWindow painted, {
  required Rect ground,
  required Rect view,
}) => (
  start: view.left - ground.left > precisionErrorTolerance
      ? painted.at(Offset((ground.left + view.left) / 2, ground.center.dy))
      : null,
  end: ground.right - view.right > precisionErrorTolerance
      ? painted.at(Offset((ground.right + view.right) / 2, ground.center.dy))
      : null,
  top: view.top - ground.top > precisionErrorTolerance
      ? painted.at(Offset(ground.center.dx, (ground.top + view.top) / 2))
      : null,
  bottom: ground.bottom - view.bottom > precisionErrorTolerance
      ? painted.at(Offset(ground.center.dx, (ground.bottom + view.bottom) / 2))
      : null,
);

/// What the clips around what [finder] finds leave of it to draw, on the
/// screen, as a fold cuts what it holds: everywhere when nothing cuts it.
Rect uncutOf(WidgetTester tester, Finder finder) {
  var uncut = Rect.largest;
  RenderObject child = tester.renderObject(finder);
  for (var parent = child.parent; parent != null; parent = parent.parent) {
    if (parent.describeApproximatePaintClip(child) case final clip?) {
      uncut = uncut.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    child = parent;
  }
  return uncut;
}

/// How much of what [finder] finds the clips around it leave to draw, of
/// its height, as a sheet rising from under an edge shows.
double drawnShareOf(WidgetTester tester, Finder finder) {
  final rect = tester.getRect(finder);
  final shown = uncutOf(tester, finder).intersect(rect);
  return shown.height <= 0 ? 0 : shown.height / rect.height;
}

/// How many frames the app asks for while [time] passes, looking every
/// millisecond and drawing each frame as it is asked: one a step while a
/// working avatar moves (avatars.md, *Light on the GPU*), none while nothing
/// moves, and one every millisecond for what moves at every frame.
Future<int> framesAskedOver(WidgetTester tester, Duration time) async {
  const look = Duration(milliseconds: 1);
  var asked = 0;
  for (var passed = Duration.zero; passed < time; passed += look) {
    await tester.binding.delayed(look);
    if (tester.binding.hasScheduledFrame) {
      asked++;
      await tester.pump();
    }
  }
  return asked;
}

/// How far what [finder] finds is drawn turned, in rounds from 0 up to 1,
/// through every transform around it: 0 where it stands upright.
double turnOf(WidgetTester tester, Finder finder) {
  final drawn = tester.renderObject(finder).getTransformTo(null);
  final round =
      math.atan2(drawn.entry(1, 0), drawn.entry(0, 0)) / (2 * math.pi);
  return round < 0 ? round + 1 : round;
}

/// How opaque what [finder] finds is drawn, through every fade and every
/// opacity around it.
double drawnOpacityOf(WidgetTester tester, Finder finder) {
  var opacity = opacityOf(tester, finder);
  tester.element(finder).visitAncestorElements((ancestor) {
    if (ancestor.widget case Opacity(opacity: final value)) opacity *= value;
    return true;
  });
  return opacity;
}

/// How opaque what [finder] finds is drawn, through every fade around it.
double opacityOf(WidgetTester tester, Finder finder) {
  final element = tester.element(finder);
  var opacity = 1.0;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is FadeTransition) opacity *= widget.opacity.value;
    return true;
  });
  return opacity;
}

/// The fold around what [finder] finds that opens and folds the piece it is
/// in: the nearest, past the folds of a message's own blocks, each of which
/// opens only as it joins its message (L325).
Finder foldAround(Finder finder) => find
    .ancestor(
      of: finder,
      matching: find.byElementPredicate(
        (element) =>
            element.widget is SizeTransition && !_inMessageWords(element),
      ),
    )
    .first;

bool _inMessageWords(Element element) {
  var inside = false;
  element.visitAncestorElements((ancestor) {
    inside = ancestor.widget is MessageWords;
    return !inside;
  });
  return inside;
}

/// Pumps frames [midMotion] apart until [sheet] stands lower than it did as
/// this was called, on its way down the screen, and what closed it has
/// reached what it reads. A sheet that never goes down, or that has gone,
/// throws.
Future<void> untilGoingDown(WidgetTester tester, Finder sheet) async {
  final top = tester.getTopLeft(sheet).dy;
  for (var at = Duration.zero; at < motionLimit; at += midMotion) {
    await tester.pump(midMotion);
    if (tester.getTopLeft(sheet).dy > top) return tester.pump(midMotion);
  }
  throw FlutterError('$sheet never went down.');
}
