import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/thread_view.dart';
import 'package:command_flutter/src/shell/window_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'queue_test.dart' as queue;

/// The earlier of the run's two calls, which shows only while it is open.
const earlier = 'cmdr agent ls';

/// The run's last call, the line it rests on.
const latest = 'cmdr agent start prototyper';

/// Opens Search at rest, its thread ending with a run of two calls, in the
/// window's [frame].
Future<void> openSearchWithRun(WidgetTester tester, WindowFrame frame) async {
  final backend = FakeBackend(
    chats: ChatState.atRest,
    threads: {
      ChatState.search.id: [
        queue.asked('Draw the Projects view.'),
        queue.bash('list', earlier),
        queue.bash('start', latest),
      ],
    },
  );
  await pumpApp(tester, backend: backend, frame: frame);
  await queue.showChat(tester, ChatState.search.id);
}

/// How far the line that says [command] has opened in its run, from 0 to 1,
/// while it is drawn at no height too.
double lineOpened(WidgetTester tester, String command) => tester
    .widget<SizeTransition>(
      find
          .ancestor(
            of: find.descendant(
              of: find.byType(ThreadView),
              matching: find.text(command, skipOffstage: false),
              skipOffstage: false,
            ),
            matching: find.byType(SizeTransition, skipOffstage: false),
          )
          .first,
    )
    .sizeFactor
    .value;

/// Pumps a frame at a time, at 60 Hz, until the line that says [command]
/// is [halfway] through, so that a capture catches it midway. It stops at
/// motion.md's limit.
Future<void> pumpUntil(
  WidgetTester tester,
  String command,
  bool Function(double opened) halfway,
) async {
  const frame = Duration(milliseconds: 16);
  var moving = Duration.zero;
  while (!halfway(lineOpened(tester, command)) && moving < motionLimit) {
    await tester.pump(frame);
    moving += frame;
  }
}

void main() {
  testWidgets(
    'Given a resting run of two calls at Search\'s end, in the light theme, '
    'when you open it and the window is captured with its earlier line half open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openSearchWithRun(tester, FakeFrame());

      await tester.tap(queue.inThread(latest));
      await tester.pump();
      await pumpUntil(tester, earlier, (opened) => opened >= .5);
      final size = await captureWindow(tester, 'run-opening-midway.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a resting run of two calls at Search\'s end, in the dark theme, '
    'when you open it and the window is captured with its earlier line half open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openSearchWithRun(tester, FakeFrame());

      await tester.tap(queue.inThread(latest));
      await tester.pump();
      await pumpUntil(tester, earlier, (opened) => opened >= .5);
      final size = await captureWindow(tester, 'run-opening-midway.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given an open run of two calls at Search\'s end, in the light theme, '
    'when you close it and the window is captured with its earlier line half folded, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openSearchWithRun(tester, FakeFrame());
      await tester.tap(queue.inThread(latest));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tap(queue.inThread(latest));
      await tester.pump();
      await pumpUntil(tester, earlier, (opened) => opened <= .5);
      final size = await captureWindow(tester, 'run-closing-midway.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given an open run of two calls at Search\'s end, in the dark theme, '
    'when you close it and the window is captured with its earlier line half folded, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openSearchWithRun(tester, FakeFrame());
      await tester.tap(queue.inThread(latest));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tap(queue.inThread(latest));
      await tester.pump();
      await pumpUntil(tester, earlier, (opened) => opened <= .5);
      final size = await captureWindow(tester, 'run-closing-midway.dark');

      expect(size, desktopDrawing);
    },
  );
}
