import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'attention_test.dart' as attention;

/// The Bash call Retry fix's Allow? asks about, which Claude wrote 50 ms
/// before its hook asked, stamped with its message's time (SPEC §10), and
/// which the chat hears of after the card came, as the walk saw
/// (`.fidelity/r1/walk/9-attention.png`).
final pushCall = ToolCall(
  id: 'push-call',
  at: DateTime(2026, 11, 6, 14, 29, 59, 950),
  name: 'Bash',
  summary: 'Push the retry fix to its PR branch',
);

/// Opens Retry fix while its hook's Allow? waits, in the window's [frame]
/// if one is given, and lets the call it asks about come after the card,
/// the chat's latest line, as the server's row then says.
Future<FakeBackend> openWithCallAfterCard(
  WidgetTester tester, {
  WindowFrame? frame,
}) async {
  final backend = FakeBackend(
    chats: FailedState.atRest(FailedState.asking),
    threads: {ChatState.retryFix.id: FailedState.thread},
  );
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: Clock.fixed(FailedState.askedAt),
  );
  await attention.showChat(tester, ChatState.retryFix.id);
  backend.write(ChatState.retryFix.id, [pushCall]);
  backend.chats = FailedState.atRest(
    FailedState.asking.copyWith(latestAt: pushCall.at),
  );
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
  return backend;
}

void main() {
  testWidgets('Given Retry fix open while its hook\'s Allow? waits, '
      'when the call it asks about comes after its card, '
      'then the card sits under that call.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await attention.showChat(tester, ChatState.retryFix.id);

    backend.write(ChatState.retryFix.id, [pushCall]);
    backend.chats = FailedState.atRest(
      FailedState.asking.copyWith(latestAt: pushCall.at),
    );
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(
      tester.getTopLeft(attention.inThread('ALLOW?')).dy,
      greaterThan(tester.getTopLeft(attention.inThread(pushCall.summary!)).dy),
    );
  });

  testWidgets('Given Retry fix\'s Allow? waiting under the call it asks about, '
      'when you allow it, '
      'then its line stays under that call.', (tester) async {
    await openWithCallAfterCard(tester);

    await tester.tap(attention.threadButton('Allow'));
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(attention.linesShown(tester), [
      'Bash | Push the retry fix to its PR branch',
      'Allowed | git push origin fix/sync-retry | 14:30',
    ]);
  });

  testWidgets(
    'Given Retry fix\'s Allow? waiting under a call its row hasn\'t heard of yet, '
    'when you allow it, '
    'then its line stays under that call.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(
          FailedState.asking.copyWith(latestAt: DateTime(2026, 11, 6, 14, 29)),
        ),
        threads: {
          ChatState.retryFix.id: [
            ...FailedState.thread,
            ToolCall(
              id: 'test-call',
              at: DateTime(2026, 11, 6, 14, 29, 30),
              name: 'Bash',
              summary: 'Run the sync tests once more',
            ),
          ],
        },
      );
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock.fixed(FailedState.askedAt),
      );
      await attention.showChat(tester, ChatState.retryFix.id);

      await tester.tap(attention.threadButton('Allow'));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(attention.linesShown(tester), [
        'Bash | Run the sync tests once more',
        'Allowed | git push origin fix/sync-retry | 14:30',
      ]);
    },
  );

  testWidgets(
    'Given an Allow? followed by its Bash call while the chat row still predates both, '
    'when you allow the call and the row catches up afterward, '
    'then the answered line stays below that call throughout.',
    (tester) async {
      final stale = FailedState.asking.copyWith(
        latestAt: DateTime(2026, 11, 6, 14, 29),
      );
      final backend = FakeBackend(
        chats: FailedState.atRest(stale),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock.fixed(DateTime(2026, 11, 6, 14, 30, 10)),
      );
      await attention.showChat(tester, ChatState.retryFix.id);
      backend.write(ChatState.retryFix.id, [pushCall]);
      await deliver(tester);
      await tester.pump(motionLimit);

      await tester.tap(attention.threadButton('Allow'));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      final beforeRow = attention.linesShown(tester);
      backend.chats = FailedState.atRest(
        stale.copyWith(approvals: [], latestAt: pushCall.at),
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      final afterRow = attention.linesShown(tester);

      const expected = [
        'Bash | Push the retry fix to its PR branch',
        'Allowed | git push origin fix/sync-retry | 14:30',
      ];
      expect([beforeRow, afterRow], [expected, expected]);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? waiting under the call it asks about, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openWithCallAfterCard(tester, frame: FakeFrame());

      final size = await captureWindow(tester, 'card-under-call.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? waiting under the call it asks about, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openWithCallAfterCard(tester, frame: FakeFrame());

      final size = await captureWindow(tester, 'card-under-call.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? allowed under the call it asked about, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openWithCallAfterCard(tester, frame: FakeFrame());
      await tester.tap(attention.threadButton('Allow'));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'line-under-call.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? allowed under the call it asked about, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openWithCallAfterCard(tester, frame: FakeFrame());
      await tester.tap(attention.threadButton('Allow'));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'line-under-call.dark');

      expect(size, desktopDrawing);
    },
  );
}
