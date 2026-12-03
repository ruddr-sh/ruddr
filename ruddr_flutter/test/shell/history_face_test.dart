import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/history_wait.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/long_turn.dart';
import '../support/motion.dart';
import 'chat_fill_test.dart' show holdRead;
import 'opens_as_it_stands_test.dart' show holdModelRead;
import 'opens_from_memory_test.dart' show startOnSearch;

// A chat with nothing yet shows its agent's face in its middle while its
// history comes (A182; loading.md, loading/p1 B): nothing for half a
// second, then the face, working, over "Reading the history…", and the
// history fades in as the face goes; still over "Waiting for the server"
// while the server can't be reached, and over why a read failed, whose
// words read it again. A chat that shows something keeps its line.

/// The face where the open chat's history will stand.
Finder get historyFace => find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(OnItsWayFace),
);

/// The agent's face where the open chat's history will stand.
Finder get historyFaceAvatar =>
    find.descendant(of: historyFace, matching: find.byType(ChatAvatar));

/// [words] under the face where the open chat's history will stand.
Finder historyFaceSays(String words) =>
    find.descendant(of: historyFace, matching: find.text(words));

/// The line at the top of the open chat's thread while its history comes.
Finder get historyLine => find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(HistoryOnItsWay),
);

/// Retry backoff's last reply, as its thread draws it.
Finder get backoffReply => find.descendant(
  of: find.byType(ThreadView),
  matching: find.text('Nothing else is open here.', findRichText: true),
);

/// Opens Retry backoff from Search, and lets [time] pass.
Future<void> openBackoff(WidgetTester tester, Duration time) async {
  openChat(tester, AgentsPage.retryBackoff.id);
  await tester.pump();
  await tester.pump(time);
}

void main() {
  group(
    "Given design page 17's chats, Retry backoff archived 10 minutes ago, the server holding its model's read, and the window on Search,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      testWidgets('when Retry backoff opens and 400 ms pass, '
          'then its thread shows neither a face nor a line.', (tester) async {
        holdModelRead(backend, AgentsPage.retryBackoff.id);
        await showAgentsPage(tester, backend, chat: ChatState.search.id);

        await openBackoff(tester, const Duration(milliseconds: 400));

        expect(
          (
            face: historyFace.evaluate().length,
            line: historyLine.evaluate().length,
          ),
          (face: 0, line: 0),
        );
      });

      testWidgets(
        'when Retry backoff opens and 600 ms pass, '
        'then its agent\'s face stands working in its thread\'s middle over "Reading the history…".',
        (tester) async {
          holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);

          await openBackoff(tester, const Duration(milliseconds: 600));

          final thread = tester.getRect(find.byType(ThreadView));
          final face = tester.getCenter(historyFaceAvatar);
          expect(
            (
              says: historyFaceSays('Reading the history…').evaluate().length,
              working: tester.widget<ChatAvatar>(historyFaceAvatar).moving,
              across: (face.dx - thread.center.dx).abs() < 1,
              middleHalf:
                  face.dy > thread.top + thread.height / 4 &&
                  face.dy < thread.bottom - thread.height / 4,
              line: historyLine.evaluate().length,
            ),
            (says: 1, working: true, across: true, middleHalf: true, line: 0),
          );
        },
      );

      testWidgets(
        'when Retry backoff opens, its face comes in and its model comes, '
        'then its last reply fades in as the face fades out.',
        (tester) async {
          final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);
          await openBackoff(tester, const Duration(milliseconds: 600));
          await tester.pump(motionLimit);

          read.complete();
          await deliver(tester);
          await tester.pump(const Duration(milliseconds: 50));

          final replyShows = opacityOf(tester, backoffReply);
          final faceShows = opacityOf(tester, historyFaceAvatar);
          expect(
            (
              replyFading: replyShows > 0 && replyShows < 1,
              faceFading: faceShows > 0 && faceShows < 1,
            ),
            (replyFading: true, faceFading: true),
          );
        },
      );

      testWidgets(
        'when Retry backoff opens, its face comes in, its model comes and the fade ends, '
        'then its last reply shows whole and no face stands in its thread.',
        (tester) async {
          final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);
          await openBackoff(tester, const Duration(milliseconds: 600));
          await tester.pump(motionLimit);

          read.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              reply: opacityOf(tester, backoffReply),
              face: historyFace.evaluate().length,
            ),
            (reply: 1.0, face: 0),
          );
        },
      );

      testWidgets(
        'when the server is lost, and Retry backoff opens and 600 ms pass, '
        'then its agent\'s face stands still in its thread over "Waiting for the server".',
        (tester) async {
          holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);

          backend.loseServer(after: const Duration(seconds: 3));
          await deliver(tester);
          await openBackoff(tester, const Duration(milliseconds: 600));

          expect(
            (
              says: historyFaceSays('Waiting for the server').evaluate().length,
              working: tester.widget<ChatAvatar>(historyFaceAvatar).moving,
            ),
            (says: 1, working: false),
          );
        },
      );

      testWidgets(
        'when Retry backoff opens and its model\'s read fails for no answer in 20 s, '
        'then its agent\'s face stands still over "Couldn\'t read the history" and why, the read\'s failure reported.',
        (tester) async {
          final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);

          await openBackoff(tester, Duration.zero);
          read.completeError(
            TimeoutException(null, const Duration(seconds: 20)),
          );
          await deliver(tester);
          final reported = tester.takeException();
          await tester.pump(motionLimit);

          expect(
            (
              says: historyFaceSays(
                "Couldn't read the history",
              ).evaluate().length,
              why: historyFaceSays(
                "The server didn't answer in 20 s",
              ).evaluate().length,
              working: tester.widget<ChatAvatar>(historyFaceAvatar).moving,
              reported: reported is TimeoutException,
            ),
            (says: 1, why: 1, working: false, reported: true),
          );
        },
      );

      testWidgets(
        'when Retry backoff\'s model\'s read fails for no answer in 20 s, and "Couldn\'t read the history" is clicked, the server answering, '
        'then its thread draws its last reply.',
        (tester) async {
          final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);
          await openBackoff(tester, Duration.zero);
          read.completeError(
            TimeoutException(null, const Duration(seconds: 20)),
          );
          await deliver(tester);
          final reported = tester.takeException();
          await tester.pump(motionLimit);

          await tester.tap(historyFaceSays("Couldn't read the history"));
          await deliver(tester);
          await settle(tester);

          expect(
            (
              reported: reported is TimeoutException,
              reply: backoffReply.evaluate().length,
            ),
            (reported: true, reply: 1),
          );
        },
      );

      testWidgets(
        'when Retry backoff\'s model\'s read fails at once for no answer in 20 s, and "Couldn\'t read the history" is clicked, the server holding the next read, '
        'then its agent\'s face stays, working, over "Reading the history…".',
        (tester) async {
          final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);
          await openBackoff(tester, Duration.zero);
          read.completeError(
            TimeoutException(null, const Duration(seconds: 20)),
          );
          await deliver(tester);
          final reported = tester.takeException();
          holdModelRead(backend, AgentsPage.retryBackoff.id);

          await tester.tap(historyFaceSays("Couldn't read the history"));
          await deliver(tester);

          expect(
            (
              reported: reported is TimeoutException,
              says: historyFaceSays('Reading the history…').evaluate().length,
              working: tester.widget<ChatAvatar>(historyFaceAvatar).moving,
            ),
            (reported: true, says: 1, working: true),
          );
        },
      );

      testWidgets(
        'when Retry backoff\'s model\'s read fails for no answer in 20 s, Search opens, and Retry backoff opens again with the next read held and 600 ms pass, '
        'then its agent\'s face stands over "Reading the history…", saying no read failed.',
        (tester) async {
          final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);
          await openBackoff(tester, Duration.zero);
          read.completeError(
            TimeoutException(null, const Duration(seconds: 20)),
          );
          await deliver(tester);
          final reported = tester.takeException();
          await tester.pump(motionLimit);
          await showChat(tester, ChatState.search.id);
          holdModelRead(backend, AgentsPage.retryBackoff.id);

          await openBackoff(tester, const Duration(milliseconds: 600));
          await tester.pump(motionLimit);

          expect(
            (
              reported: reported is TimeoutException,
              reading: historyFaceSays(
                'Reading the history…',
              ).evaluate().length,
              failed: historyFaceSays(
                "Couldn't read the history",
              ).evaluate().length,
            ),
            (reported: true, reading: 1, failed: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given design page 17's chats, Retry backoff archived 10 minutes ago with nothing in its history, opened once, and the window on Search, "
    'when Retry backoff opens again, its model\'s read fails for no answer in 20 s, and "Couldn\'t read the history" is clicked, the server holding the next read, '
    'then its model is read a third time, its agent\'s face over "Reading the history…".',
    (tester) async {
      final backend = FakeBackend(
        chats: AgentsPage.chats,
        clock: drawingClock(AgentsPage.drawnAt),
      );
      await showAgentsPage(tester, backend, chat: ChatState.search.id);
      await openBackoff(tester, Duration.zero);
      await settle(tester);
      await showChat(tester, ChatState.search.id);

      final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
      await openBackoff(tester, Duration.zero);
      read.completeError(TimeoutException(null, const Duration(seconds: 20)));
      await deliver(tester);
      final reported = tester.takeException();
      holdModelRead(backend, AgentsPage.retryBackoff.id);
      await tester.tap(historyFaceSays("Couldn't read the history"));
      await deliver(tester);
      await tester.pump(onItsWayAfter);

      expect(
        (
          reported: reported is TimeoutException,
          reads: backend.modelsRead
              .where((chat) => chat == AgentsPage.retryBackoff.id)
              .length,
          reading: historyFaceSays('Reading the history…').evaluate().length,
        ),
        (reported: true, reads: 3, reading: 1),
      );
    },
  );

  testWidgets(
    "Given design page 17's chats, Retry backoff archived 10 minutes ago, opened once, and the window on Search, "
    "when Retry backoff opens again, the server holding its model's read, and 600 ms pass, "
    'then its thread draws its last reply as it kept it, with neither a line nor a face.',
    (tester) async {
      final backend = AgentsPage.backend();
      await showAgentsPage(tester, backend, chat: ChatState.search.id);
      await openBackoff(tester, Duration.zero);
      await settle(tester);
      await showChat(tester, ChatState.search.id);

      holdModelRead(backend, AgentsPage.retryBackoff.id);
      await openBackoff(tester, const Duration(milliseconds: 600));
      await tester.pump(motionLimit);

      expect(
        (
          reply: backoffReply.evaluate().length,
          line: historyLine.evaluate().length,
          face: historyFace.evaluate().length,
        ),
        (reply: 1, line: 0, face: 0),
      );
    },
  );

  group(
    "Given the coordinator's member app-implementer, its turn empty and its two turns before it in its fill, the server holding the fill's read, and the window on Search,",
    () {
      late FilledChats backend;

      setUp(() {
        final earlier = keptTurnsOf('Member', 2);
        backend = FilledChats(
          chats: [ChatState.search, quietCoordinator, teamMember],
          threads: {teamMember.id: earlier},
          turnSize: 0,
        )..fills[teamMember.id] = fillOf(earlier, from: 0);
      });

      testWidgets(
        "when app-implementer opens and its fill's read fails for no answer in 20 s, "
        'then its agent\'s face stands still over "Couldn\'t read the history" and why.',
        (tester) async {
          final fill = holdRead(backend, teamMember.id);
          await startOnSearch(tester, backend);
          await showChat(tester, teamMember.id);
          await tester.pump(onItsWayAfter);

          fill.completeError(
            TimeoutException(null, const Duration(seconds: 20)),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            (
              says: historyFaceSays(
                "Couldn't read the history",
              ).evaluate().length,
              why: historyFaceSays(
                "The server didn't answer in 20 s",
              ).evaluate().length,
              working: tester.widget<ChatAvatar>(historyFaceAvatar).moving,
            ),
            (says: 1, why: 1, working: false),
          );
        },
      );

      testWidgets(
        "when its fill's read fails for no answer in 20 s, and \"Couldn't read the history\" is clicked, the server answering, "
        'then its thread draws the reply of its second turn.',
        (tester) async {
          final fill = holdRead(backend, teamMember.id);
          await startOnSearch(tester, backend);
          await showChat(tester, teamMember.id);
          fill.completeError(
            TimeoutException(null, const Duration(seconds: 20)),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          await tester.tap(historyFaceSays("Couldn't read the history"));
          await deliver(tester);
          await settle(tester);

          expect(
            find.descendant(
              of: find.byType(ThreadView),
              matching: find.text(
                'Reply 2 of Member: the rail and the review, mostly.',
                findRichText: true,
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Retry fix in a turn of yours whose calls fill 25 pages before your message that began it, open on its newest page, what it draws fitting the window, the 21st page before the newest on its way, '
    'when you turn the wheel up over the thread, '
    'then its line stands where its history will, and no face in its middle.',
    (tester) async {
      final api = longTurn(pages: 25, lead: inYourTurn)
        ..heldPages.add((1, 'p21'));
      await openRetryFix(tester, api);
      await readOn(tester);

      await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -120);
      await readOn(tester);

      expect(
        (
          line: historyLine.evaluate().length,
          face: historyFace.evaluate().length,
        ),
        (line: 1, face: 0),
      );
    },
  );
}
