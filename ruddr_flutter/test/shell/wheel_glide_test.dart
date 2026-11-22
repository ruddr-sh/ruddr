import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'file_line_test.dart' show callOn;
import 'queue_test.dart' show inThread;
import 'team_lines_test.dart' show clipboardOf, openThread;
import 'thread_view_test.dart' show messages;
import 'to_the_latest_test.dart' show scrolledUp;

/// Turns the mouse's wheel over the open chat's thread a notch, one that
/// scrolls it [by] up.
Future<void> turnWheel(WidgetTester tester, double by) async {
  final wheel = TestPointer(1, PointerDeviceKind.mouse)
    ..hover(tester.getCenter(find.byType(ThreadView)));
  await tester.sendEventToBinding(wheel.scroll(Offset(0, -by)));
}

/// Spins the mouse's wheel over the open chat's thread: [notches] notches,
/// each scrolling it [by] up, [apart] from each other, with a frame each
/// [frame] between them, and gives how far it moves up at each frame from
/// its second notch to its last.
Future<List<double>> spin(
  WidgetTester tester, {
  required int notches,
  required double by,
  required Duration apart,
  required Duration frame,
}) async {
  final moves = <double>[];
  for (var notch = 1; notch < notches; notch++) {
    await turnWheel(tester, by);
    if (notch == 1) await tester.pump();
    for (var passed = Duration.zero; passed < apart; passed += frame) {
      final before = scrolledUp(tester);
      await tester.pump(frame);
      if (notch > 1) moves.add(scrolledUp(tester) - before);
    }
  }
  await turnWheel(tester, by);
  return moves;
}

/// Whether the open chat's thread is still scrolling.
bool gliding(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(Scrollable),
      ),
    )
    .position
    .isScrollingNotifier
    .value;

/// What you asked Design pages once it read the file, its thread's last
/// message.
final askedAfter = YourMessage(
  id: 'after',
  at: DateTime(2026, 11, 6, 14, 13),
  text: "Now at the phone's width.",
);

void main() {
  group('Given Search open on a long thread,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(40)},
      ),
    );

    testWidgets('when a notch of the wheel scrolls it 100 up, '
        'then it starts gliding up.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await turnWheel(tester, 100);
      await tester.pump();
      await tester.pump(midMotion);

      expect(scrolledUp(tester), inExclusiveRange(0, 100));
    });

    testWidgets('when a notch of the wheel scrolls it 100 up, '
        'then within the limit it rests 100 up.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await turnWheel(tester, 100);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(scrolledUp(tester), 100);
    });

    testWidgets('when a notch of the wheel scrolls it 100 up, '
        'and a second one as the first glides, '
        'then it rests 200 up.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await turnWheel(tester, 100);
      await tester.pump();
      await tester.pump(midMotion);
      await turnWheel(tester, 100);
      await settle(tester);

      expect(scrolledUp(tester), 200);
    });

    testWidgets('when the wheel spins 10 notches of 50 up, 40 ms apart, '
        'then each frame from its second notch to its last moves it within '
        "a quarter of the spin's mean.", (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      final moves = await spin(
        tester,
        notches: 10,
        by: 50,
        apart: const Duration(milliseconds: 40),
        frame: const Duration(milliseconds: 10),
      );

      final mean = moves.reduce((a, b) => a + b) / moves.length;
      expect(moves, everyElement(inInclusiveRange(mean * 0.75, mean * 1.25)));
    });

    testWidgets('when the wheel spins 10 notches of 50 up, 40 ms apart, '
        'then within Motion.short after its last notch it rests 500 up.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await spin(
        tester,
        notches: 10,
        by: 50,
        apart: const Duration(milliseconds: 40),
        frame: const Duration(milliseconds: 10),
      );

      await tester.pump(Motion.full.short);

      expect((scrolledUp(tester), gliding(tester)), (500, false));
    });

    testWidgets('when a notch of the wheel scrolls it 100 up, '
        'and one 100 down as the first glides, '
        'then at the next frame it moves down.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await turnWheel(tester, 100);
      await tester.pump();
      await tester.pump(midMotion);
      final before = scrolledUp(tester);

      await turnWheel(tester, -100);
      await tester.pump(const Duration(milliseconds: 10));

      expect(scrolledUp(tester), lessThan(before));
    });

    testWidgets("when a trackpad's two fingers scroll it 50 up, "
        'then it follows them at once.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final over = tester.getCenter(find.byType(ThreadView));
      final fingers = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      addTearDown(fingers.panZoomEnd);

      // Past the drag's slop first, so the 50 moves the thread whole.
      await fingers.panZoomStart(over);
      await fingers.panZoomUpdate(over, pan: const Offset(0, 40));
      await tester.pump();
      final before = scrolledUp(tester);
      await fingers.panZoomUpdate(over, pan: const Offset(0, 90));
      await tester.pump();

      expect(scrolledUp(tester) - before, 50);
    });
  });

  testWidgets('Given Search open on a long thread, '
      "the system's animations off, "
      'when a notch of the wheel scrolls it 100 up, '
      'then at the next frame it rests 100 up.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(40)},
      ),
    );
    await showChat(tester, ChatState.search.id);

    await turnWheel(tester, 100);
    await tester.pump();

    expect(scrolledUp(tester), 100);
  });

  testWidgets('Given Design pages open on a long thread, its Read of '
      'ruddr_flutter/lib/src/shell/thread_view.dart above your last message, '
      'when a notch of the wheel scrolls it 50 up, '
      "and the Read's line is clicked as it glides, "
      'then the whole path is copied.', (tester) async {
    const path =
        '${FileState.folder}/ruddr_flutter/lib/src/shell/thread_view.dart';
    await openThread(tester, FileState.designPages.id, [
      ...messages(40),
      callOn('Read', path),
      askedAfter,
    ], chats: FileState.chats);
    final copied = clipboardOf(tester);

    await turnWheel(tester, 50);
    await tester.pump();
    await tester.pump(midMotion);
    await tester.tap(inThread('thread_view.dart'));
    await settle(tester);

    expect(copied, [path]);
  });
}
