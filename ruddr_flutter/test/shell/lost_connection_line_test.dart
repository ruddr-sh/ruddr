import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// Ruddr's one line of a lost connection or capacity where a chat's turn
// stopped (S244, L265; agents.md, *Auto resume*, *In the chat, once*;
// design page 43): its cause and start, its tries counted in place, its
// tip the agent's own last words, and once a try got through, how long it
// lasted and on which try.

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// The agent's words on a lost connection, made up for these tests.
const unreachable = "Can't reach the API server (EAI_AGAIN)";

/// The lines of the thread that lead with the lost-connection icon, each
/// as what it says and what follows.
List<(String, String?)> lostLines(WidgetTester tester) => [
  for (final row in tester.widgetList<InfoLineRow>(
    find.byWidgetPredicate(
      (widget) =>
          widget is InfoLineRow && widget.glyph == Glyphs.lostConnection,
    ),
  ))
    (row.what, row.detail?.text),
];

/// The tip of the lost connection's line.
String? lostTip(WidgetTester tester) => tester
    .widget<Tip>(
      find.ancestor(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is InfoLineRow && widget.glyph == Glyphs.lostConnection,
        ),
        matching: find.byType(Tip),
      ),
    )
    .tip;

/// Design pages, its prompt at 03:27, with no line of a lost connection.
FakeBackend designPagesAsked() => FakeBackend(
  chats: ChatState.atRest,
  projects: Projects.all,
  threads: {
    ChatState.designPages.id: [
      YourMessage(id: 'ask', at: at(3, 27), text: 'Draw the Projects view.'),
    ],
  },
);

/// Starts the app at [now] and opens Design pages.
Future<void> openDesignPages(
  WidgetTester tester,
  FakeBackend backend,
  DateTime now,
) async {
  await pumpApp(tester, backend: backend, clock: drawingClock(now));
  await showChat(tester, ChatState.designPages.id);
}

/// Lets what the backend wrote come into the open thread.
Future<void> letItCome(WidgetTester tester) async {
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// [backend]'s Design pages failing for [cause] at each of [times], the
/// first stopping its turn and each after it one of Ruddr's tries.
void failsAt(
  FakeBackend backend,
  InterruptionCause cause,
  List<DateTime> times,
) {
  for (final time in times) {
    backend.connectionFails(
      ChatState.designPages.id,
      cause: cause,
      words: unreachable,
      at: time,
    );
  }
}

void main() {
  group(
    'Given Design pages open at 04:05, its connection lost at 03:31, and Ruddr\'s 3 tries failed, the last at 04:04 in its agent\'s words,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = designPagesAsked();
      });

      testWidgets(
        'when its line comes on the desktop, '
        'then one line with the lost-connection icon says Lost connection at 03:31, then · 3 tries.',
        (tester) async {
          await openDesignPages(tester, backend, at(4, 5));
          failsAt(backend, InterruptionCause.connection, [
            at(3, 31),
            at(3, 39),
            at(3, 49),
            at(4, 4),
          ]);
          await letItCome(tester);

          expect(lostLines(tester), [
            ('Lost connection at 03:31', '· 3 tries'),
          ]);
        },
      );

      testWidgets('when its line comes on the desktop, '
          "then its tip is its agent's words, after Claude, at 04:04.", (
        tester,
      ) async {
        await openDesignPages(tester, backend, at(4, 5));
        failsAt(backend, InterruptionCause.connection, [
          at(3, 31),
          at(3, 39),
          at(3, 49),
          at(4, 4),
        ]);
        await letItCome(tester);

        expect(lostTip(tester), 'Claude, at 04:04: $unreachable');
      });

      testWidgets('when a fourth try fails at 04:19, '
          'then the one line counts · 4 tries in place.', (tester) async {
        await openDesignPages(tester, backend, at(4, 5));
        failsAt(backend, InterruptionCause.connection, [
          at(3, 31),
          at(3, 39),
          at(3, 49),
          at(4, 4),
        ]);
        await letItCome(tester);

        failsAt(backend, InterruptionCause.connection, [at(4, 19)]);
        await letItCome(tester);

        expect(lostLines(tester), [('Lost connection at 03:31', '· 4 tries')]);
      });

      testWidgets(
        'when the next try gets through at 05:49, '
        'then the one line says Lost connection from 03:31 to 05:49, then · back on the 4th try.',
        (tester) async {
          await openDesignPages(tester, backend, at(4, 5));
          failsAt(backend, InterruptionCause.connection, [
            at(3, 31),
            at(3, 39),
            at(3, 49),
            at(4, 4),
          ]);
          await letItCome(tester);

          backend.connectionRunEnds(
            ChatState.designPages.id,
            why: LostConnectionEnd.back,
            at: at(5, 49),
          );
          await letItCome(tester);

          expect(lostLines(tester), [
            ('Lost connection from 03:31 to 05:49', '· back on the 4th try'),
          ]);
        },
      );

      testWidgets(
        'when a message of yours gets through at 04:10, '
        'then the one line says Lost connection from 03:31 to 04:10, then · back.',
        (tester) async {
          await openDesignPages(tester, backend, at(4, 5));
          failsAt(backend, InterruptionCause.connection, [
            at(3, 31),
            at(3, 39),
            at(3, 49),
            at(4, 4),
          ]);
          await letItCome(tester);

          backend.connectionRunEnds(
            ChatState.designPages.id,
            why: LostConnectionEnd.back,
            at: at(4, 10),
            onTry: false,
          );
          await letItCome(tester);

          expect(lostLines(tester), [
            ('Lost connection from 03:31 to 04:10', '· back'),
          ]);
        },
      );

      testWidgets(
        'when you pause it at 04:10, '
        'then the one line says Lost connection from 03:31 to 04:10, then · 3 tries.',
        (tester) async {
          await openDesignPages(tester, backend, at(4, 5));
          failsAt(backend, InterruptionCause.connection, [
            at(3, 31),
            at(3, 39),
            at(3, 49),
            at(4, 4),
          ]);
          await letItCome(tester);

          backend.connectionRunEnds(
            ChatState.designPages.id,
            why: LostConnectionEnd.paused,
            at: at(4, 10),
          );
          await letItCome(tester);

          expect(lostLines(tester), [
            ('Lost connection from 03:31 to 04:10', '· 3 tries'),
          ]);
        },
      );

      testWidgets('when you pause it at 04:10, '
          "then its tip says Paused. first, then its agent's words.", (
        tester,
      ) async {
        await openDesignPages(tester, backend, at(4, 5));
        failsAt(backend, InterruptionCause.connection, [
          at(3, 31),
          at(3, 39),
          at(3, 49),
          at(4, 4),
        ]);
        await letItCome(tester);

        backend.connectionRunEnds(
          ChatState.designPages.id,
          why: LostConnectionEnd.paused,
          at: at(4, 10),
        );
        await letItCome(tester);

        expect(lostTip(tester), 'Paused.\nClaude, at 04:04: $unreachable');
      });

      testWidgets('when its line comes on the phone and is pressed long, '
          "then its tip shows its agent's words, after Claude, at 04:04.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await openDesignPages(tester, backend, at(4, 5));
        failsAt(backend, InterruptionCause.connection, [
          at(3, 31),
          at(3, 39),
          at(3, 49),
          at(4, 4),
        ]);
        await letItCome(tester);

        await tester.longPress(find.text('Lost connection at 03:31'));
        await tester.pump(motionLimit);

        expect(find.text('Claude, at 04:04: $unreachable'), findsOneWidget);
      });
    },
  );

  group(
    'Given Design pages open at 04:05, Claude at capacity since 03:31, and Ruddr\'s 3 tries failed,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = designPagesAsked();
      });

      testWidgets(
        'when its line comes on the desktop, '
        'then one line says Claude is at capacity at 03:31, then · 3 tries.',
        (tester) async {
          await openDesignPages(tester, backend, at(4, 5));
          failsAt(backend, InterruptionCause.capacity, [
            at(3, 31),
            at(3, 39),
            at(3, 49),
            at(4, 4),
          ]);
          await letItCome(tester);

          expect(lostLines(tester), [
            ('Claude is at capacity at 03:31', '· 3 tries'),
          ]);
        },
      );

      testWidgets(
        'when the next try gets through at 05:49, '
        'then one line says Claude was at capacity from 03:31 to 05:49, then · back on the 4th try.',
        (tester) async {
          await openDesignPages(tester, backend, at(4, 5));
          failsAt(backend, InterruptionCause.capacity, [
            at(3, 31),
            at(3, 39),
            at(3, 49),
            at(4, 4),
          ]);
          await letItCome(tester);

          backend.connectionRunEnds(
            ChatState.designPages.id,
            why: LostConnectionEnd.back,
            at: at(5, 49),
          );
          await letItCome(tester);

          expect(lostLines(tester), [
            (
              'Claude was at capacity from 03:31 to 05:49',
              '· back on the 4th try',
            ),
          ]);
        },
      );
    },
  );
}
