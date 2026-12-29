import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'compaction_test.dart' show openAt;
import 'new_chat_test.dart' show inThread, pumpUntilFound;
import 'pause_test.dart' show lineSaying, teamPausedAt, withChats;
import 'queue_bound_test.dart' show drawnWith;
import 'queue_test.dart' show dimmed, groundColour;
import 'thread_leave_test.dart' show pieceShown;
import 'thread_view_test.dart' as thread;

/// What reads [text] in a line under a message the server keeps, before
/// its Cancel.
Finder heldLineSaying(String text) => find.descendant(
  of: find.byType(HeldLine),
  matching: find.textContaining(text, findRichText: true),
);

/// [words] as your bubble draws them: their mention of the reviewer its chip
/// (A85), which takes one place among them.
String withChip(String words) => words.replaceFirst('@reviewer', '\uFFFC');

/// A backend whose server refuses to take back what it keeps.
class RefusesCancel extends FakeBackend {
  RefusesCancel({super.chats, super.threads, super.clock});

  @override
  Future<void> cancel(ChatId chat, String message) async =>
      throw StateError('refused');
}

/// A backend whose server answers a Cancel before its chat's stream says
/// the message went, which it says once the test lets it.
class SaysGoneLater extends FakeBackend {
  SaysGoneLater({super.chats, super.threads, super.clock});

  final _going = <(ChatId, String)>[];

  @override
  Future<void> cancel(ChatId chat, String message) async {
    cancelled.add((chat, message));
    _going.add((chat, message));
  }

  /// Says on each chat's stream that what it took back went.
  void sayGone() {
    for (final (chat, message) in _going) {
      write(chat, const [], gone: [message]);
    }
  }
}

void main() {
  group(
    "Given Search's thread with your message for the reviewer, paused at 15:10, and the clock at 15:12,",
    () {
      final now = DateTime(2026, 11, 6, 15, 12);
      // Your message as its bubble draws it, the reviewer a chip.
      final text = withChip(PauseOneState.forReviewer.text);

      FakeBackend pauseOne() => FakeBackend(
        chats: PauseOneState.atRest,
        threads: {PauseOneState.search.id: PauseOneState.searchThread},
        clock: drawingClock(now),
      );

      testWidgets('when it is open, '
          'then your message waits dimmed.', (tester) async {
        await openAt(
          tester,
          pauseOne(),
          now: now,
          chat: PauseOneState.search.id,
        );

        expect(groundColour(tester, text), dimmed(Palette.light.me));
      });

      testWidgets(
        'when it is open, '
        "then under your message, it says the reviewer resumes and it's sent once that one is ready.",
        (tester) async {
          await openAt(
            tester,
            pauseOne(),
            now: now,
            chat: PauseOneState.search.id,
          );

          expect(
            heldLineSaying(
              "Resuming reviewer. This is sent once it's ready. · ",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when it is open, '
          'then Cancel is under your message, after what it says.', (
        tester,
      ) async {
        await openAt(
          tester,
          pauseOne(),
          now: now,
          chat: PauseOneState.search.id,
        );

        expect(
          find.descendant(
            of: find.byType(HeldLine),
            matching: find.text('Cancel'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Cancel is clicked, '
          'then the server is asked to take your message back.', (
        tester,
      ) async {
        final backend = pauseOne();
        await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

        await tester.tap(find.text('Cancel'));
        await tester.pump();

        expect(backend.cancelled, [(PauseOneState.search.id, 'held:1')]);
      });

      testWidgets('when Cancel is clicked, '
          'then your message starts folding away.', (tester) async {
        await openAt(
          tester,
          pauseOne(),
          now: now,
          chat: PauseOneState.search.id,
        );
        final full = pieceShown(tester, text);

        await tester.tap(find.text('Cancel'));
        await deliver(tester);
        await tester.pump(midMotion);

        expect(pieceShown(tester, text), inExclusiveRange(0, full));
      });

      testWidgets('when Cancel is clicked, '
          "then within motion.md's limit your message is gone.", (
        tester,
      ) async {
        await openAt(
          tester,
          pauseOne(),
          now: now,
          chat: PauseOneState.search.id,
        );

        await tester.tap(find.text('Cancel'));
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(drawnWith(text), findsNothing);
      });
    },
  );

  testWidgets(
    "Given Search's thread with your message for its paused reviewer, a server that answers a Cancel before its stream says the message went, and the clock at 15:12, "
    'when Cancel is clicked, '
    "then within motion.md's limit your message is gone, before the stream says so.",
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        SaysGoneLater(
          chats: PauseOneState.atRest,
          threads: {PauseOneState.search.id: PauseOneState.searchThread},
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      await tester.tap(find.text('Cancel'));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(drawnWith(PauseOneState.forReviewer.text), findsNothing);
    },
  );

  testWidgets(
    "Given Search's thread with your message for its paused reviewer, a server that refuses to take it back, and the clock at 15:12, "
    'when Cancel is clicked, '
    'then your message stays, and the refusal is reported.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        RefusesCancel(
          chats: PauseOneState.atRest,
          threads: {PauseOneState.search.id: PauseOneState.searchThread},
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      await tester.tap(find.text('Cancel'));
      await settle(tester);
      final refusal = tester.takeException();

      expect(
        refusal,
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'refused',
        ),
      );
      expect(
        drawnWith(withChip(PauseOneState.forReviewer.text)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Search paused at 15:10, your message for it waiting in its thread, and the clock at 15:12, '
    'when it is open, '
    "then under your message, it says Search resumes and it's sent once that one is ready.",
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        FakeBackend(
          chats: teamPausedAt(DateTime(2026, 11, 6, 15, 10)),
          threads: {
            PauseOneState.search.id: [
              YourMessage(
                id: 'held:1',
                at: DateTime(2026, 11, 6, 15, 11),
                text: 'Back to the empty state.',
                queued: true,
                held: true,
              ),
            ],
          },
          clock: drawingClock(now),
        ),
        now: now,
        chat: PauseOneState.search.id,
      );

      expect(
        heldLineSaying("Resuming Search. This is sent once it's ready. · "),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given a new chat that Pause all stopped as it started, its first message waiting in its thread, and the clock at 15:12, '
    'when it is open, '
    'then under your message, it says it is sent once New chat resumes.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final chat = PauseOneState.search.copyWith(
        name: 'New chat',
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 15, 11),
        inPauseAll: true,
      );
      await openAt(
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
        chat: chat.id,
      );

      expect(heldLineSaying('Sent once New chat resumes · '), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's reviewer up again, your message for it still waiting in Search's thread, and the clock at 15:12, "
    'when Search is open, '
    'then under your message, it says it waits to go in.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        FakeBackend(
          chats: TeamState.atRest,
          threads: {PauseOneState.search.id: PauseOneState.searchThread},
          clock: drawingClock(now),
        ),
        now: now,
        chat: TeamState.search.id,
      );

      expect(heldLineSaying('Waiting to be sent · '), findsOneWidget);
    },
  );

  testWidgets(
    'Given a new chat whose agent is at its terminal with no word from hc yet, its first message waiting in its thread, and the clock at 15:12, '
    'when it is open, '
    'then under the message, it says Queued.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final starting = Chat(
        id: const ChatId(9),
        name: 'New chat',
        titled: false,
        project: ChatState.search.project,
        folder: ChatState.search.folder,
        seed: 'as56',
        agentId: 't9',
      );
      await openAt(
        tester,
        FakeBackend(
          chats: [...PauseOneState.atRest, starting],
          threads: {
            starting.id: [
              YourMessage(
                id: 'held:1',
                at: DateTime(2026, 11, 6, 15, 11),
                text: 'Next: the empty state for Search.',
                queued: true,
                held: true,
              ),
            ],
          },
          clock: drawingClock(now),
        ),
        now: now,
        chat: starting.id,
      );

      expect(heldLineSaying('Queued · '), findsOneWidget);
    },
  );

  group(
    "Given Search's thread with your message the server keeps until its agent is ready, which hc then types mid-turn, and the clock at 15:12,",
    () {
      final now = DateTime(2026, 11, 6, 15, 12);
      const words = 'And the empty state.';
      final kept = YourMessage(
        id: 'held:1',
        at: DateTime(2026, 11, 6, 15, 11),
        text: words,
        queued: true,
        held: true,
      );
      final queued = YourMessage(
        id: 'live:q:1',
        at: DateTime(2026, 11, 6, 15, 12),
        text: words,
        queued: true,
      );

      testWidgets(
        'when Claude queues it, and then the server says its kept one went, '
        "then the queued one takes the kept one's place, drawn once and whole as it does.",
        (tester) async {
          final backend = FakeBackend(
            chats: PauseOneState.atRest,
            threads: {
              PauseOneState.search.id: [kept],
            },
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );
          final full = pieceShown(tester, words);

          backend.write(PauseOneState.search.id, [queued]);
          await deliver(tester);
          backend.write(PauseOneState.search.id, const [], gone: [kept.id]);
          await deliver(tester);
          await tester.pump(midMotion);
          final drawn = drawnWith(words).evaluate().length;
          final shown = pieceShown(tester, words);

          expect((drawn, shown), (1, full));
        },
      );

      testWidgets(
        'when Claude queues it, and then the server says its kept one went, '
        "then within motion.md's limit the thread draws it once.",
        (tester) async {
          final backend = FakeBackend(
            chats: PauseOneState.atRest,
            threads: {
              PauseOneState.search.id: [kept],
            },
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          backend.write(PauseOneState.search.id, [queued]);
          backend.write(PauseOneState.search.id, const [], gone: [kept.id]);
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(drawnWith(words), findsOneWidget);
        },
      );

      testWidgets(
        'when the server says its kept one went, and then Claude queues it, '
        "then the queued one takes the kept one's place, drawn once and whole as it does.",
        (tester) async {
          final backend = FakeBackend(
            chats: PauseOneState.atRest,
            threads: {
              PauseOneState.search.id: [kept],
            },
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );
          final full = pieceShown(tester, words);

          backend.write(PauseOneState.search.id, const [], gone: [kept.id]);
          await deliver(tester);
          backend.write(PauseOneState.search.id, [queued]);
          await deliver(tester);
          await tester.pump(midMotion);
          final drawn = drawnWith(words).evaluate().length;
          final shown = pieceShown(tester, words);

          expect((drawn, shown), (1, full));
        },
      );

      testWidgets(
        'when Claude queues it and then takes it, before the window draws again, '
        'then it is drawn once, while Queued folds and after.',
        (tester) async {
          final backend = FakeBackend(
            chats: PauseOneState.atRest,
            threads: {
              PauseOneState.search.id: [kept],
            },
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          backend.write(PauseOneState.search.id, [queued], gone: [kept.id]);
          backend.write(
            PauseOneState.search.id,
            [
              YourMessage(
                id: 'm:1',
                at: DateTime(2026, 11, 6, 15, 12, 1),
                text: words,
              ),
            ],
            gone: [queued.id],
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final folding = drawnWith(words).evaluate().length;
          await settle(tester);

          expect((folding, drawnWith(words).evaluate().length), (1, 1));
        },
      );

      testWidgets(
        'when the server says its kept one went, and then one event brings Claude queueing it and taking it, '
        'then it is drawn once, while Queued folds and after.',
        (tester) async {
          final backend = FakeBackend(
            chats: PauseOneState.atRest,
            threads: {
              PauseOneState.search.id: [kept],
            },
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          backend.write(PauseOneState.search.id, const [], gone: [kept.id]);
          backend.write(
            PauseOneState.search.id,
            [
              queued,
              YourMessage(
                id: 'm:1',
                at: DateTime(2026, 11, 6, 15, 12, 1),
                text: words,
              ),
            ],
            gone: [queued.id],
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final folding = drawnWith(words).evaluate().length;
          await settle(tester);

          expect((folding, drawnWith(words).evaluate().length), (1, 1));
        },
      );

      testWidgets(
        'when one event brings Claude queueing it and taking it, before the server says its kept one went, '
        'then it is drawn once, while Queued folds and after.',
        (tester) async {
          final backend = FakeBackend(
            chats: PauseOneState.atRest,
            threads: {
              PauseOneState.search.id: [kept],
            },
            clock: drawingClock(now),
          );
          await openAt(
            tester,
            backend,
            now: now,
            chat: PauseOneState.search.id,
          );

          backend.write(
            PauseOneState.search.id,
            [
              queued,
              YourMessage(
                id: 'm:1',
                at: DateTime(2026, 11, 6, 15, 12, 1),
                text: words,
              ),
            ],
            gone: [queued.id],
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final folding = drawnWith(words).evaluate().length;
          await settle(tester);

          expect((folding, drawnWith(words).evaluate().length), (1, 1));
        },
      );
    },
  );

  testWidgets(
    "Given Search's thread with your message kept for its paused reviewer at 15:12, and the clock at 15:13, "
    'when Claude queues an earlier message with its words, sent at 15:11, '
    'then both stay, Cancel under the kept one.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 13);
      const words = 'Ask @reviewer for a second pass.';
      final backend = FakeBackend(
        chats: PauseOneState.atRest,
        threads: {
          PauseOneState.search.id: [
            YourMessage(
              id: 'held:2',
              at: DateTime(2026, 11, 6, 15, 12),
              text: words,
              queued: true,
              held: true,
              heldFor: PauseOneState.reviewer.id,
            ),
          ],
        },
        clock: drawingClock(now),
      );
      await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

      backend.write(PauseOneState.search.id, [
        YourMessage(
          id: 'live:q:1',
          at: DateTime(2026, 11, 6, 15, 11),
          text: words,
          queued: true,
        ),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(
        (
          drawnWith(withChip(words)).evaluate().length,
          heldLineSaying('Cancel').evaluate().length,
        ),
        (2, 1),
      );
    },
  );

  testWidgets(
    "Given Search's thread with a message of yours in Claude's queue, sent at 15:11, and the clock at 15:13, "
    'when a later message with its words is kept for the paused reviewer, '
    'then both stay, Cancel under the kept one.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 13);
      const words = 'Ask @reviewer for a second pass.';
      final backend = FakeBackend(
        chats: PauseOneState.atRest,
        threads: {
          PauseOneState.search.id: [
            YourMessage(
              id: 'live:q:1',
              at: DateTime(2026, 11, 6, 15, 11),
              text: words,
              queued: true,
            ),
          ],
        },
        clock: drawingClock(now),
      );
      await openAt(tester, backend, now: now, chat: PauseOneState.search.id);

      backend.write(PauseOneState.search.id, [
        YourMessage(
          id: 'held:2',
          at: DateTime(2026, 11, 6, 15, 12),
          text: words,
          queued: true,
          held: true,
          heldFor: PauseOneState.reviewer.id,
        ),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(
        (
          drawnWith(withChip(words)).evaluate().length,
          heldLineSaying('Cancel').evaluate().length,
        ),
        (2, 1),
      );
    },
  );

  testWidgets(
    'Given Search open on a long thread, scrolled up, your message kept for its agent arriving out of sight, and the clock at 15:13, '
    'when Claude queues it, and then takes it, '
    'then what is in view stays where it was.',
    (tester) async {
      const words = 'And the empty state.';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: thread.messages(40)},
        clock: drawingClock(DateTime(2026, 11, 6, 15, 13)),
      );
      await openAt(
        tester,
        backend,
        now: DateTime(2026, 11, 6, 15, 13),
        chat: ChatState.search.id,
      );
      await tester.drag(find.byType(ThreadView), const Offset(0, 1300));
      await settle(tester);
      backend.write(ChatState.search.id, [
        YourMessage(
          id: 'held:1',
          at: DateTime(2026, 11, 6, 15, 11),
          text: words,
          queued: true,
          held: true,
        ),
      ]);
      await deliver(tester);
      await settle(tester);
      final before = thread.bubbleRect(tester, 'Message 20');

      backend.write(
        ChatState.search.id,
        [
          YourMessage(
            id: 'live:q:1',
            at: DateTime(2026, 11, 6, 15, 12),
            text: words,
            queued: true,
          ),
        ],
        gone: ['held:1'],
      );
      await deliver(tester);
      backend.write(
        ChatState.search.id,
        [
          YourMessage(
            id: 'm:1',
            at: DateTime(2026, 11, 6, 15, 12, 1),
            text: words,
          ),
        ],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await settle(tester);

      expect(thread.bubbleRect(tester, 'Message 20'), before);
    },
  );

  testWidgets('Given a new chat opened from Search, '
      'when its first message starts its agent, '
      'then under the message, which waits for the agent, it says Queued.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      seeds: () => 'as56',
    );
    await showChat(tester, ChatState.search.id);
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    await sendFromComposer(tester, 'Next: the empty state for Search.');
    await pumpUntilFound(tester, inThread('Next: the empty state for Search.'));
    await settle(tester);

    expect(heldLineSaying('Queued · '), findsOneWidget);
  });

  testWidgets(
    'Given Search open, its reviewer paused, and the clock at 15:12, '
    'when a message naming @reviewer is sent from the composer, '
    "then under it, it says the reviewer resumes and it's sent once that one is ready.",
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      await openAt(
        tester,
        FakeBackend(chats: PauseOneState.atRest, clock: drawingClock(now)),
        now: now,
        chat: PauseOneState.search.id,
      );

      await sendFromComposer(
        tester,
        'Ask @reviewer for a second pass on B with no history.',
      );
      await deliver(tester);
      await settle(tester);

      expect(
        heldLineSaying("Resuming reviewer. This is sent once it's ready. · "),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the reviewer's own chat, its pause at 15:10 and its resume at 15:40 in its thread, and the clock at 15:42, "
    'when it is open, '
    'then its lines say Paused at 15:10 and Resumed at 15:40, each after its glyph.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 42);
      await openAt(
        tester,
        FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.reviewer.id: [
              Pause(id: 'paused-1', at: DateTime(2026, 11, 6, 15, 10)),
              Pause(
                id: 'resumed-1',
                at: DateTime(2026, 11, 6, 15, 40),
                resumed: true,
              ),
            ],
          },
          clock: drawingClock(now),
        ),
        now: now,
        chat: TeamState.reviewer.id,
      );

      expect(
        (
          lineSaying(tester, 'Paused at 15:10').glyph,
          lineSaying(tester, 'Resumed at 15:40').glyph,
        ),
        (Glyphs.pause, Glyphs.resume),
      );
    },
  );
}
