import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/phone.dart' show setWindowSize;
import 'chat_fill_test.dart' show fillEnding, holdRead, lineTop, tallWindow;
import 'decision_card_test.dart' show showChatOn;
import 'history_face_test.dart' show historyFaceAvatar, historyFaceSays;
import 'opens_from_memory_test.dart' show startOnSearch;

// A219: a chat whose history the server has always draws it. The window's
// store holds each model as it comes, though the listing that brought it is
// still under way, as after a restart, whose server holds a chat's model
// back until its tail follows (S301), so a chat opens from it, its cards
// with it; and a chat open across its Start fresh draws the new session's
// lines under the earlier ones.

/// Starts the app on [backend], in a window 1600 px tall, and lets the
/// first listing of the chats' models come, as far as the server tells it.
Future<void> _startAfterRestart(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setWindowSize(tester, tallWindow);
  await pumpApp(tester, backend: backend);
  await deliver(tester);
}

/// Moves app-implementer's turn on in [thread], on [backend], to its
/// [reply], which keys its fill anew, the one whose last reply is
/// [fillEnds], as while the server was down.
void _movesOn(
  FilledChats backend,
  List<ThreadItem> thread, {
  required String reply,
  required String fillEnds,
}) {
  thread.add(
    AgentMessage(
      id: 'moved on',
      at: thread.last.at.add(const Duration(seconds: 5)),
      text: reply,
    ),
  );
  backend.fills[teamMember.id] = fillEnding(thread, fillEnds);
}

/// Design pages' reply before P8's card.
const _beforeP8 = 'Both cards came from this chat.';

/// Your first message in Search's new session, and its agent's reply.
const _newMessage = 'Look at the empty state again, from the start.';
const _newReply = 'Looking at it now, from the design page.';

void main() {
  group(
    'Given the app started as the server restarted, '
    "and the server holding back Search's model as Search's tail opens, "
    'and Coordinator\'s model holding its turn, your "$runTheTests" and one call, and the twenty turns above it,',
    () {
      late FilledChats backend;

      setUp(() {
        final thread = quietThread('Coordinator', 30);
        backend =
            FilledChats(
                chats: [ChatState.search, quietCoordinator],
                threads: {quietCoordinator.id: thread},
                turnSize: 2,
                pageSize: 40,
              )
              ..fills[quietCoordinator.id] = fillOf(thread, from: 20, to: 60)
              ..modelsHeldBack.add(ChatState.search.id);
      });

      testWidgets(
        'when Coordinator opens, '
        'then its thread draws "Reply 30 of Coordinator" above "$runTheTests".',
        (tester) async {
          await _startAfterRestart(tester, backend);

          await showChat(tester, quietCoordinator.id);
          await settle(tester);

          expect(
            lineTop(quietCoordinator.id, tester, 'Reply 30 of Coordinator') <
                lineTop(quietCoordinator.id, tester, runTheTests),
            isTrue,
          );
        },
      );

      testWidgets(
        "when Coordinator opens and Search's tail then follows, "
        'then its thread draws "Reply 30 of Coordinator" above "$runTheTests".',
        (tester) async {
          await _startAfterRestart(tester, backend);

          await showChat(tester, quietCoordinator.id);
          await settle(tester);
          backend.tailFollows(ChatState.search.id);
          await settle(tester);

          expect(
            lineTop(quietCoordinator.id, tester, 'Reply 30 of Coordinator') <
                lineTop(quietCoordinator.id, tester, runTheTests),
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given the coordinator\'s member app-implementer open on its turn, your "$runTheTests" and one call, under its fill of the twenty turns before it,',
    () {
      late List<ThreadItem> thread;
      late FilledChats backend;

      setUp(() {
        thread = quietThread('Member', 30);
        backend = FilledChats(
          chats: [ChatState.search, quietCoordinator, teamMember],
          threads: {teamMember.id: thread},
          turnSize: 2,
          pageSize: 40,
        )..fills[teamMember.id] = fillOf(thread, from: 20, to: 60);
      });

      testWidgets(
        "when the server restarts, holding back Search's model as Search's tail opens, its turn moved on meanwhile to its reply \"Ready.\" under a new key whose fill ends \"Read for the new turn.\", "
        'then its thread draws "Read for the new turn." above "Ready.".',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await showChat(tester, teamMember.id);
          await settle(tester);

          _movesOn(
            backend,
            thread,
            reply: 'Ready.',
            fillEnds: 'Read for the new turn.',
          );
          backend.modelsHeldBack.add(ChatState.search.id);
          await backend.dropModels();
          await settle(tester);

          expect(
            lineTop(teamMember.id, tester, 'Read for the new turn.') <
                lineTop(teamMember.id, tester, 'Ready.'),
            isTrue,
          );
        },
      );

      testWidgets(
        "when the server restarts, holding back Search's model as Search's tail opens, its turn moved on meanwhile to its reply \"Ready.\" under a new key whose fill ends \"Read for the new turn.\", "
        "and Search's tail follows while that fill is on its way, which then comes, "
        'then its thread draws "Read for the new turn." above "Ready.".',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await showChat(tester, teamMember.id);
          await settle(tester);

          _movesOn(
            backend,
            thread,
            reply: 'Ready.',
            fillEnds: 'Read for the new turn.',
          );
          final fillComes = holdRead(backend, teamMember.id);
          backend.modelsHeldBack.add(ChatState.search.id);
          await backend.dropModels();
          await settle(tester);
          backend.tailFollows(ChatState.search.id);
          await settle(tester);
          fillComes.complete();
          await settle(tester);

          expect(
            lineTop(teamMember.id, tester, 'Read for the new turn.') <
                lineTop(teamMember.id, tester, 'Ready.'),
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given the app started as the server restarted, '
    "and the server holding back Search's model as Search's tail opens, "
    "and the coordinator's member app-implementer, its turn empty and its two turns before it in its fill, the server holding the fill's read,",
    () {
      late FilledChats backend;

      setUp(() {
        final earlier = keptTurnsOf('Member', 2);
        backend =
            FilledChats(
                chats: [ChatState.search, quietCoordinator, teamMember],
                threads: {teamMember.id: earlier},
                turnSize: 0,
              )
              ..fills[teamMember.id] = fillOf(earlier, from: 0)
              ..modelsHeldBack.add(ChatState.search.id);
      });

      testWidgets(
        "when app-implementer opens and its fill's read fails for no answer in 20 s, "
        'then its agent\'s face stands still over "Couldn\'t read the history" and why.',
        (tester) async {
          final fill = holdRead(backend, teamMember.id);
          await _startAfterRestart(tester, backend);

          await showChat(tester, teamMember.id);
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
        "when app-implementer opens, its fill's read fails for no answer in 20 s, "
        'and "Couldn\'t read the history" is clicked, the server answering, '
        'then its thread draws the reply of its second turn.',
        (tester) async {
          final fill = holdRead(backend, teamMember.id);
          await _startAfterRestart(tester, backend);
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

  group(
    'Given the app started as the server restarted, '
    "and the server holding back Search's model as Search's tail opens, "
    "and Design pages' model holding its decisions page's card, then its reply \"$_beforeP8\", then P8's card,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          lines: [
            AgentMessage(
              id: 'before P8',
              at: DecisionsPage.p8Card.at.subtract(const Duration(minutes: 1)),
              text: _beforeP8,
            ),
            DecisionsPage.p8Card,
          ],
        )..modelsHeldBack.add(ChatState.search.id),
      );

      testWidgets('when Design pages opens, '
          "then its thread draws the decisions page's card and P8's card.", (
        tester,
      ) async {
        await showChatOn(tester, backend, PagesPage.chat.id);

        expect(
          (
            page: find
                .descendant(
                  of: find.byType(PageCardView),
                  matching: find.text(PagesPage.file),
                )
                .evaluate()
                .length,
            decision: find
                .descendant(
                  of: find.byType(DecisionCardView),
                  matching: find.text(DecisionsPage.p8Question),
                )
                .evaluate()
                .length,
          ),
          (page: 1, decision: 1),
        );
      });
    },
  );

  group('Given Search open on its thread, its last reply at 14:29,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: [ChatState.search],
        threads: {ChatState.search.id: ChatState.searchThread},
        clock: Clock.fixed(DateTime(2026, 11, 6, 14, 40)),
      ),
    );

    testWidgets(
      'when it starts fresh at 14:40, and its new session\'s "$_newMessage" and its reply "$_newReply" come and its turn moves on to them, '
      'then its thread draws its last reply, the fresh line, your message and its reply, in that order.',
      (tester) async {
        await startOnSearch(tester, backend);

        await backend.startFresh(ChatState.search.id);
        await deliver(tester);
        backend.write(ChatState.search.id, [
          YourMessage(
            id: 'fresh-message',
            at: DateTime(2026, 11, 6, 14, 41),
            text: _newMessage,
          ),
          AgentMessage(
            id: 'fresh-reply',
            at: DateTime(2026, 11, 6, 14, 42),
            text: _newReply,
          ),
        ]);
        backend.turnMoves(ChatState.search.id);
        await settle(tester);

        final search = ChatState.search.id;
        final tops = [
          lineTop(search, tester, 'Two layouts are ready'),
          lineTop(search, tester, 'Started fresh'),
          lineTop(search, tester, _newMessage),
          lineTop(search, tester, _newReply),
        ];
        expect(tops, [...tops]..sort());
      },
    );
  });
}
