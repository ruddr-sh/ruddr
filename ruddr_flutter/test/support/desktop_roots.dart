import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart' show DemoBand;
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/desktop_roots.dart';
import 'package:ruddr_flutter/src/shell/first_minutes.dart';
import 'package:ruddr_flutter/src/shell/in_turn.dart' show turnsProvider;
import 'package:ruddr_flutter/src/shell/time.dart' show clockProvider;
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart' show onPhoneProvider;
import 'package:ruddr_flutter/src/theme/reduced_motion.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import 'app.dart' show FakeFrame, deliver, drawingClock, startsOnPhone;
import 'captures.dart' show setDesktopDrawingSize;
import 'first_minutes.dart' show firstButton;
import 'machine_fixtures.dart' show MachinePage;
import 'motion.dart' show motionLimit;

// The desktop's two roots as the tests start them and move between them
// (A402; startup.md, *The first minutes*): a first start's window on its
// server, and the demo's, which Try a demo opens from its stops and Leave
// ends.

/// Starts the window's two roots, the window's on [backend], where no
/// build of Ruddr ran before, at a desktop drawing's size, or [window]'s,
/// at the time the shell page's figures were read, around [frame], a
/// [FakeFrame] unless given, the window's root with any other
/// [overrides]; the demo's on the drawing's clock. In both a chat opens whole
/// in its first frame, by [turnsProvider]. Answers each demo
/// Try a demo makes, in order, each ended as the test ends.
Future<List<DemoBackend>> startFirstRoots(
  WidgetTester tester,
  FakeBackend backend, {
  WindowFrame? frame,
  Size? window,
  List<Override> overrides = const [],
  ValueListenable<bool>? motion,
}) async {
  setDesktopDrawingSize(tester);
  if (window != null) tester.view.physicalSize = window;
  final demos = <DemoBackend>[];
  addTearDown(() {
    for (final demo in demos) {
      demo.end();
    }
  });
  await tester.pumpWidget(
    ReducedMotion(
      system: motion,
      child: DesktopRoots(
        frame: frame ?? FakeFrame(),
        alike: [
          turnsProvider.overrideWithValue(null),
          clockProvider.overrideWithValue(drawingClock(MachinePage.readAt)),
          onPhoneProvider.overrideWithValue(startsOnPhone(tester)),
        ],
        overrides: [
          backendProvider.overrideWithValue(backend),
          changesAtStartProvider.overrideWithValue(
            const KnownChanges(awaitsServer: true),
          ),
          ...overrides,
        ],
        demo: () {
          final demo = DemoBackend(clock: drawingClock());
          demos.add(demo);
          return demo;
        },
        child: const RuddrApp(),
      ),
    ),
  );
  await tester.pump();
  await deliver(tester);
  return demos;
}

/// Try a demo, in the stop that shows.
Finder get tryDemo => firstButton(FirstMinutesView.tryDemoLabel);

/// The demo's band, in the status bar's place.
Finder get demoBand => find.byType(DemoBand);

/// Leave, on the demo's band.
Finder get leave => find.descendant(
  of: demoBand,
  matching: find.widgetWithText(Button, DemoBand.leaveLabel),
);

/// Feedback, on the demo's band, before Leave.
Finder get bandFeedback => find.descendant(
  of: demoBand,
  matching: find.widgetWithText(Button, DemoBand.feedbackLabel),
);

/// Lets what a click moved between the roots come and end: the demo's
/// first frame, then the motion that follows. The demo's chats at work move
/// for as long as they work, so nothing waits for its window to rest.
Future<void> letTheRootsMove(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await deliver(tester);
}

/// Clicks Try a demo, and lets the demo come.
Future<void> tryTheDemo(WidgetTester tester) async {
  await tester.tap(tryDemo);
  await letTheRootsMove(tester);
}

/// Clicks Leave on the demo's band, and lets the window's stop come back.
Future<void> leaveTheDemo(WidgetTester tester) async {
  await tester.tap(leave);
  await letTheRootsMove(tester);
}

/// The container of the root that shows: the demo's once it has come.
ProviderContainer shownContainer(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));
