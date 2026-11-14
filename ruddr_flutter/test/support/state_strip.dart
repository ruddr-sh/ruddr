import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_strip.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/shown_fade.dart';

import 'app.dart';
import 'captures.dart';
import 'motion.dart';
import 'phone.dart';
import 'quiet_fixtures.dart';

/// Starts the app on [backend] in a desktop window the size of the quiet
/// page's, or [window] when given, at one pixel a point, at [at], the time
/// its states at rest were drawn unless given, and opens Round 2, letting
/// it come in with its state.
Future<void> showRound2(
  WidgetTester tester,
  FakeBackend backend, {
  DateTime? at,
  Size window = desktopDrawing,
}) async {
  setDesktopDrawingSize(tester);
  tester.view.physicalSize = window;
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(at ?? QuietPage.restAt),
  );
  await readDecisions(tester);
  await showChat(tester, QuietPage.round2.id);
  // Its state comes a frame after it, and its strip opens in.
  await letMotionEnd(tester);
}

/// Pumps the frames that let a motion that started end: the one that
/// moves it past its time, and the one after.
Future<void> letMotionEnd(WidgetTester tester) async {
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Tells [backend]'s watches of Round 2's state [state], as the server tells
/// each change, and lets what it opens or folds end.
Future<void> tellRound2(
  WidgetTester tester,
  FakeBackend backend,
  StateView state,
) async {
  backend.tellState(QuietPage.round2.id, state);
  await deliver(tester);
  await letMotionEnd(tester);
}

/// Starts the app on [backend] at the phone drawing's size, at the time the
/// quiet page's phone was drawn, and lets Home read the decisions.
Future<void> showPhoneHome(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(QuietPage.phoneAt),
  );
  await readDecisions(tester);
}

/// Starts the app as [showPhoneHome] does, and pushes Round 2 over Home,
/// letting it slide in with its state.
Future<void> showRound2OnPhone(WidgetTester tester, FakeBackend backend) async {
  await showPhoneHome(tester, backend);
  await showChat(tester, QuietPage.round2.id);
  await letMotionEnd(tester);
}

/// The state's strip under the chat's header.
Finder get stateStrip => find.byType(StateStrip);

/// Finds what [finder] finds in the state's strip.
Finder onStrip(Finder finder) =>
    find.descendant(of: find.byType(StateStrip), matching: finder);

/// Finds what [finder] finds in the state open over the thread.
Finder inState(Finder finder) =>
    find.descendant(of: find.byType(StatePanel), matching: finder);

/// Finds what [finder] finds in the chat's thread, under the state.
Finder inThread(Finder finder) =>
    find.descendant(of: find.byType(ThreadView), matching: finder);

/// Taps [finder] and lets what it starts end.
Future<void> tapAndLetEnd(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await letMotionEnd(tester);
}

/// Opens the state from its strip, and lets it grow.
Future<void> openState(WidgetTester tester) => tapAndLetEnd(tester, stateStrip);

/// The words of the state's strip that show: one, or two as they
/// cross-fade.
Finder get stripWordsShown => find.descendant(
  of: onStrip(find.byType(AnimatedSwitcher)),
  matching: find.byType(RichText),
);

/// The words of the state's strip, as it draws them.
String stripWords(WidgetTester tester) =>
    tester.widget<RichText>(stripWordsShown).text.toPlainText();

/// What the state's strip's words say in bold.
String stripBold(WidgetTester tester) {
  final bold = StringBuffer();
  tester.widget<RichText>(stripWordsShown).text.visitChildren((span) {
    if (span is TextSpan && span.style?.fontWeight == FontWeight.w600) {
      bold.write(span.text ?? '');
    }
    return true;
  });
  return bold.toString();
}

/// The row of the block titled [title] in the state.
Finder blockRow(String title) => find
    .ancestor(of: inState(find.text(title)), matching: find.byType(Row))
    .first;

/// The dot of the block titled [title], which marks it changed.
Finder dotOf(String title) => find.descendant(
  of: find.descendant(of: blockRow(title), matching: find.byType(ShownFade)),
  matching: find.byType(Container),
);

/// The state's place over the thread, under the strip, as tall as it shows
/// as it opens and closes.
Finder get statePlace => find
    .ancestor(
      of: find.byType(StatePanel),
      matching: find.byType(SizeTransition),
    )
    .first;

/// How tall the state shows over the thread, as it grows and folds.
double stateHeight(WidgetTester tester) => tester.getSize(statePlace).height;

/// How far what [finder] finds has opened in, from nothing to whole: as far
/// as each fold it sits in has.
double openedOf(WidgetTester tester, Finder finder) => tester
    .widgetList<SizeTransition>(
      find.ancestor(
        of: finder,
        matching: find.byWidgetPredicate((widget) => widget is SizeTransition),
      ),
    )
    .fold(1.0, (opened, fold) => opened * fold.sizeFactor.value);

/// The tops of [texts] in the state, in the order given.
List<double> topsInState(WidgetTester tester, List<String> texts) => [
  for (final text in texts) tester.getTopLeft(inState(find.text(text))).dy,
];
