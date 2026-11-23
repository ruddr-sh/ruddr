import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/long_turn.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';

// A chat's history (L100, L104): a chat opens on its model's turn alone,
// reading nothing back (A131, chat/p10 A); while the history you scroll up
// to is on its way, a line where the history will stand says so.

/// Drops the chats' models' stream opened last, as a closed WebSocket
/// does.
void drop(FakeApi api) {
  final stream = api.modelStreams.last;
  stream.addError(const wire.WebSocketClosedException());
  unawaited(stream.close());
}

/// [text] in the window's status bar.
Finder inStatusBar(String text) =>
    find.descendant(of: find.byType(StatusBar), matching: find.text(text));

/// How many pages of its history above its turn [api] was asked for.
int olderAsked(FakeApi api) =>
    api.calls.where((call) => call.first == 'history').length;

void main() {
  testWidgets('Given Retry fix, its newest page coming at once, '
      'when the chat opens, '
      'then no line opens in where its history will stand.', (tester) async {
    final api = longTurn(pages: 1, lead: inYourTurn);

    await openRetryFix(tester, api);

    expect(inThread('Reading the history'), findsNothing);
  });

  // A drop of the chat's stream no longer says so in its thread: once it
  // fails to open again too, the window's foot says the server can't be
  // reached (A132, loading/p3 A).
  group(
    'Given Retry fix open on the desktop, its server refusing the models\' stream once it drops,',
    () {
      late FakeApi api;

      setUp(() {
        api = longTurn(pages: 1, lead: inYourTurn);
      });

      Future<void> openAndRefuse(WidgetTester tester) async {
        await openRetryFix(tester, api);
        await readOn(tester);
        api.modelsRefused = true;
      }

      testWidgets(
        'when its stream drops and a second passes, '
        "then the status bar says it can't reach the server, and the thread says nothing of it.",
        (tester) async {
          await openAndRefuse(tester);

          drop(api);
          await deliver(tester);
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(motionLimit);

          expect(
            (
              bar: inStatusBar("Can't reach the server").evaluate().length,
              thread: [
                inThread('Reconnecting'),
                inThread('Waiting for the server'),
              ].expand((each) => each.evaluate()).length,
            ),
            (bar: 1, thread: 0),
          );
        },
      );

      testWidgets(
        'when its stream drops, a second passes, and the server answers its next try, '
        "then the status bar no longer says it can't reach the server.",
        (tester) async {
          await openAndRefuse(tester);
          drop(api);
          await deliver(tester);
          await tester.pump(const Duration(seconds: 1));

          api.modelsRefused = false;
          await tester.pump(const Duration(seconds: 1));
          await readOn(tester);

          expect(inStatusBar("Can't reach the server"), findsNothing);
        },
      );
    },
  );

  // The thread scrolls up while there's more (L104; the owner, 2026-11-13:
  // "my message and your first answer fit on the chat; then I can't scroll
  // back because there is not scrollbar"): what's drawn fitting the window,
  // a scroll up at its top reads on.
  group(
    'Given Retry fix in a turn of yours whose calls fill 25 pages before your message that began it, open on its newest page, what it draws fitting the window,',
    () {
      late FakeApi api;

      setUp(() {
        api = longTurn(pages: 25, lead: inYourTurn);
      });

      testWidgets('when you turn the wheel up over the thread, '
          'then it reads on to your message.', (tester) async {
        await openRetryFix(tester, api);
        await readOn(tester);

        await turnWheel(
          tester,
          tester.getCenter(find.byType(ThreadView)),
          -120,
        );
        await readOn(tester);

        expect(inThread(longCheck), findsOneWidget);
      });

      testWidgets('when you drag the thread down, '
          'then it reads on to your message.', (tester) async {
        await openRetryFix(tester, api);
        await readOn(tester);

        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await readOn(tester);

        expect(inThread(longCheck), findsOneWidget);
      });

      testWidgets('when you drag the thread down on the phone, '
          'then it reads on to your message.', (tester) async {
        setWindowSize(tester, phoneScreen);
        await openRetryFix(tester, api);
        await readOn(tester);

        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await readOn(tester);

        expect(inThread(longCheck), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given Retry fix in a turn of yours whose calls fill 25 pages before your message that began it, open on its newest page, what it draws fitting the window, the 21st page before the newest on its way, '
    'when you turn the wheel up over the thread, '
    'then where its history will stand says it reads the history.',
    (tester) async {
      final api = longTurn(pages: 25, lead: inYourTurn)
        ..heldPages.add((1, 'p21'));
      await openRetryFix(tester, api);
      await readOn(tester);

      await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -120);
      await readOn(tester);

      expect(inThread('Reading the history'), findsOneWidget);
    },
  );
}
