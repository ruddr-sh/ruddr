import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/pause_all.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/hold_button.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import 'app.dart';
import 'fixtures.dart' show Projects;
import 'motion.dart';
import 'pause_all_fixtures.dart';

/// A server that takes Resume all and brings no agent back yet, answering
/// with the chats Pause all holds, as the server answers before any of
/// them is back.
class LateResumeAll extends FakeBackend {
  LateResumeAll(List<Chat> chats, Clock clock)
    : super(chats: chats, projects: Projects.all, clock: clock);

  @override
  Future<List<ChatId>> resumeAll() async {
    resumeAlls++;
    return [
      for (final chat in chats)
        if (chat.inPauseAll) chat.id,
    ];
  }
}

/// [paused], every agent held by Pause all, once Resume all let go of each
/// and the terminals of [back] joined, as the server tells it: those back
/// each in its own terminal, the others still on their way, resuming.
List<Chat> returnedOf(List<Chat> paused, {required Set<ChatId> back}) => [
  for (final chat in paused)
    back.contains(chat.id)
        ? chat.copyWith(
            agentId: 't${chat.id.value}',
            pausedAt: null,
            inPauseAll: false,
            resuming: false,
          )
        : chat.copyWith(inPauseAll: false, resuming: true),
];

/// The hold button that reads [label] at rest, as Pause all or Resume all.
Finder holdButton(String label) => find.byWidgetPredicate(
  (widget) => widget is HoldButton && widget.label == label,
);

/// What [button], a hold button, says now: its words, or its hint's.
String holdSays(WidgetTester tester, Finder button) => tester
    .widget<Button>(find.descendant(of: button, matching: find.byType(Button)))
    .label;

/// How much of [button]'s ground its hold has filled.
double fillOf(WidgetTester tester, Finder button) => tester
    .widget<Button>(find.descendant(of: button, matching: find.byType(Button)))
    .fill;

/// Presses [button] with the mouse, or a finger on the phone, and holds it.
Future<TestGesture> pressOn(
  WidgetTester tester,
  Finder button, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) => tester.startGesture(tester.getCenter(button), kind: kind);

/// Holds [button] for its whole second, lets go, and lets what it opens
/// come over the frames that follow, as long as a sheet takes to open.
Future<void> pullHold(
  WidgetTester tester,
  Finder button, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  final press = await pressOn(tester, button, kind: kind);
  await tester.pump(Motion.holdFor);
  await press.up();
  await opens(tester);
}

/// Holds [button] for its whole second with [kind] of pointer, lets go, and
/// lets frames come until [shows] finds what the hold opens, its motion
/// starting.
Future<void> holdUntilShows(
  WidgetTester tester,
  Finder button,
  Finder shows, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  final press = await pressOn(tester, button, kind: kind);
  await tester.pump(Motion.holdFor);
  await press.up();
  for (var frame = 0; shows.evaluate().isEmpty; frame++) {
    if (frame == 6) throw StateError('nothing shows after the hold');
    await tester.pump();
  }
}

/// Holds [button], on the phone, for its whole second with a finger at the
/// top of the room it takes for touch, above what it draws, lets go and
/// lets what it opens come, as [pullHold] does. Answers whether that
/// point lies outside what the button draws.
Future<bool> holdAboveDrawn(WidgetTester tester, Finder button) async {
  final target = tester.renderObject<RenderTouchTarget>(
    find.descendant(of: button, matching: find.byType(TouchTarget)).first,
  );
  final point = target.localToGlobal(
    Offset(target.touch.center.dx, target.touch.top + .5),
  );
  // What it draws before its hold, which takes it away once it pulls.
  final drawn = tester.getRect(button);
  final press = await tester.startGesture(point, kind: PointerDeviceKind.touch);
  await tester.pump(Motion.holdFor);
  await press.up();
  await opens(tester);
  return !drawn.contains(point);
}

/// How much of what [finder] finds the clips around it let show, as a
/// fold's, of its height: 0 shut, 1 whole.
double openOf(WidgetTester tester, Finder finder) {
  final drawn = tester.getRect(finder);
  final shown = uncutOf(tester, finder).intersect(drawn);
  return math.max(0, shown.height) / drawn.height;
}

/// Lets what an action opens come: its first frames, then as long as the
/// longest motion takes, as a sheet over the window enters a frame after
/// it is asked for.
Future<void> opens(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Pause all's sheet of its steps.
Finder get pausingSheet => find.byType(PausingSheet);

/// What blocks Pause all, as it opens while an agent is blocked.
Finder get pauseWaits => find.byType(PauseWaits);

/// The machine's line at the phone's foot, which its figures fill.
Finder get machineLine => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == 'Machine',
);

/// What the status bar says of Pause all, [words], as it says them.
Finder barSays(String words) =>
    find.descendant(of: find.byType(StatusBar), matching: find.text(words));

/// The rows of Pause all's sheet, in order: each one's name, as its row
/// reads it, its project's after a chat's, its step and how long its
/// session has run.
List<String> sheetRows(WidgetTester tester) => [
  for (final row in tester.widgetList<PausingRow>(
    find.descendant(of: pausingSheet, matching: find.byType(PausingRow)),
  ))
    [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byWidget(row), matching: find.byType(Text)),
      ))
        // A gap in the words, as after Stopped's check, reads as a space.
        (text.textSpan?.toPlainText() ?? text.data ?? '')
            .replaceAll('￼', ' ')
            .trim(),
    ].where((words) => words.isNotEmpty).join(' | '),
];

/// Starts the app on [chats], the projects too, at the time Pause all is
/// pulled ([PauseAllPage.drawnAt]), in a desktop window when it has a
/// [frame], and answers its backend.
Future<FakeBackend> showPauseAll(
  WidgetTester tester,
  List<Chat> chats, {
  FakeBackend Function(List<Chat> chats, Clock clock)? backend,
  WindowFrame? frame,
}) async {
  final clock = drawingClock(PauseAllPage.drawnAt);
  final made = (backend ?? PauseAllPage.backend)(chats, clock);
  await pumpApp(tester, backend: made, clock: clock, frame: frame);
  await deliver(tester);
  return made;
}
