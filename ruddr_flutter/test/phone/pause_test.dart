import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'package:ruddr_flutter/src/shell/pause.dart';

import '../shell/pause_held_test.dart' show heldLineSaying;
import '../shell/pause_test.dart' show teamPausedAt, withChats;
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import 'compaction_test.dart' show openOnPhone;

void main() {
  readsSemantics();

  group(
    'Given Search on the phone, at rest with its team, its agent at its terminal, and the clock at 15:12,',
    () {
      final now = DateTime(2026, 11, 6, 15, 12);

      testWidgets('when it is open, '
          'then its app bar has no Pause, its ⋮ at its end.', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          row: 'Search · Larch',
        );

        expect(
          (
            pauses: find.byType(PauseButton).evaluate().length,
            more: headerMenu.evaluate().length,
          ),
          (pauses: 0, more: 1),
        );
      });

      testWidgets('when its ⋮ is opened, '
          'then its menu offers Pause….', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          row: 'Search · Larch',
        );

        await tester.tap(headerMenu);
        await settle(tester);

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
        );
      });

      testWidgets(
        'when Pause… is chosen in its ⋮, '
        'then the server is asked to pause Search at once, as its team is at rest.',
        (tester) async {
          final backend = FakeBackend(
            chats: PauseOneState.atRest,
            clock: drawingClock(now),
          );
          await openOnPhone(tester, backend, now: now, row: 'Search · Larch');

          await chooseInChatMenu(tester, 'Pause…');

          expect(backend.pauses, [PauseOneState.search.id]);
        },
      );

      testWidgets('when Pause… is chosen in its ⋮ and Search has paused, '
          'then its ⋮ offers Resume in its place.', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
          now: now,
          row: 'Search · Larch',
        );

        await chooseInChatMenu(tester, 'Pause…');
        await deliver(tester);
        await settle(tester);
        await tester.tap(headerMenu);
        await settle(tester);

        expect(
          menuOf(tester),
          'New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Resume, —, Archive, Delete…',
        );
      });
    },
  );

  testWidgets(
    'Given a paused chat on the phone named Review the empty state across desktop and phone, your message for it waiting in its thread, and the clock at 15:12, '
    'when Cancel under the message, on the second line of what it says, is tapped, '
    'then the server is asked to take the message back.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final chat = PauseOneState.search.copyWith(
        name: 'Review the empty state across desktop and phone',
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 15, 10),
      );
      final backend = FakeBackend(
        chats: withChats(PauseOneState.atRest, [chat]),
        threads: {
          chat.id: [
            YourMessage(
              id: 'held:1',
              at: DateTime(2026, 11, 6, 15, 11),
              text: 'Please continue.',
              queued: true,
              held: true,
            ),
          ],
        },
        clock: drawingClock(now),
      );
      await openOnPhone(
        tester,
        backend,
        now: now,
        row: 'Review the empty state across desktop and phone · Larch',
      );

      await tester.tap(find.text('Cancel'));
      await deliver(tester);

      expect(backend.cancelled, [(chat.id, 'held:1')]);
    },
  );

  testWidgets(
    'Given a new chat on the phone that Pause all stopped as it started, its first message waiting in its thread, and the clock at 15:12, '
    'when it is open, '
    'then under your message, it says it goes in once New chat resumes.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final chat = PauseOneState.search.copyWith(
        name: 'New chat',
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 15, 11),
        inPauseAll: true,
      );
      await openOnPhone(
        tester,
        FakeBackend(
          chats: withChats(PauseOneState.atRest, [chat]),
          threads: {
            chat.id: [
              YourMessage(
                id: 'held:1',
                at: DateTime(2026, 11, 6, 15, 11),
                text: 'Paint the pier.',
                queued: true,
                held: true,
              ),
            ],
          },
          clock: drawingClock(now),
        ),
        now: now,
        row: 'New chat · Larch',
      );

      expect(
        heldLineSaying('Goes in once New chat resumes · '),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Search on the phone, it and its team paused at 15:10, and the clock at 15:12, '
    'when Resume is chosen in its ⋮, '
    'then the server is asked to resume Search.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final backend = FakeBackend(
        chats: teamPausedAt(DateTime(2026, 11, 6, 15, 10)),
        clock: drawingClock(now),
      );
      await openOnPhone(tester, backend, now: now, row: 'Search · Larch');

      await chooseInChatMenu(tester, 'Resume');

      expect(backend.resumes, [PauseOneState.search.id]);
    },
  );
}
