import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'compaction_test.dart' show openAt;
import 'pause_held_test.dart' show RefusesCancel, heldLineSaying;
import 'pause_test.dart' show teamPausedAt, withChats;
import 'queue_bound_test.dart' show drawnWith;
import 'queue_test.dart' show dimmed, groundColour;
import 'thread_resync_test.dart'
    show RestartingBackend, idsIn, message, openThread, search, startedOver;

// A message that wakes a paused agent shows once (A73; the owner,
// 2026-11-12: after "Resumed at 11:28", their message as a bubble and the
// same message again under it, greyed, with "Waiting to be sent · Cancel"):
// from sending to taken, a message the server keeps for a paused agent is
// one entry, held while the agent comes up, then the bubble, however the
// resume, the server saying it went and the transcript's line arrive in
// order (SPEC §21).

/// When Search paused.
final pausedAt = DateTime(2026, 11, 6, 15, 10);

/// When the window draws.
final now = DateTime(2026, 11, 6, 15, 12);

/// Search back at its terminal, its turn begun.
final resumed = PauseOneState.search.copyWith(
  state: AgentState.working,
  word: 'working',
);

/// Your message [id] of [words], which the server keeps for Search, kept at
/// [at].
YourMessage kept(String id, String words, DateTime at) =>
    YourMessage(id: id, at: at, text: words, queued: true, held: true);

/// Your message [id] of [words], as Search's transcript records it at [at].
YourMessage line(String id, String words, DateTime at) =>
    YourMessage(id: id, at: at, text: words);

/// Search and its team paused, with [held] kept in Search's thread.
FakeBackend pausedWith(List<YourMessage> held) => FakeBackend(
  chats: teamPausedAt(pausedAt),
  threads: {PauseOneState.search.id: held},
  clock: drawingClock(now),
);

/// How many times the thread draws [words] once what the backend wrote is
/// in and has moved.
Future<int> drawnAfter(WidgetTester tester, String words) async {
  await deliver(tester);
  await tester.pump(motionLimit);
  return drawnWith(words).evaluate().length;
}

void main() {
  group(
    'Given Search paused at 15:10, your message to it kept at 15:11, and the clock at 15:12,',
    () {
      const words = 'Back to the empty state.';
      final held = kept('held:1', words, DateTime(2026, 11, 6, 15, 11));
      final taken = line('m:1', words, DateTime(2026, 11, 6, 15, 12));

      testWidgets(
        'when Search resumes, its transcript records your message and the server says its kept one went, in that order, '
        'then your message is drawn once after each, with no line under it.',
        (tester) async {
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);

          backend.chats = withChats(backend.chats, [resumed]);
          final afterResume = await drawnAfter(tester, words);
          backend.write(resumed.id, [taken]);
          final afterLine = await drawnAfter(tester, words);
          backend.write(resumed.id, const [], gone: [held.id]);
          final afterGone = await drawnAfter(tester, words);

          expect([afterResume, afterLine, afterGone], [1, 1, 1]);
          expect(find.byType(HeldLine), findsNothing);
        },
      );

      testWidgets(
        'when Search resumes, the server says its kept one went and its transcript records your message, in that order, '
        'then your message is drawn once after each, with no line under it.',
        (tester) async {
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);

          backend.chats = withChats(backend.chats, [resumed]);
          final afterResume = await drawnAfter(tester, words);
          backend.write(resumed.id, const [], gone: [held.id]);
          final afterGone = await drawnAfter(tester, words);
          backend.write(resumed.id, [taken]);
          final afterLine = await drawnAfter(tester, words);

          expect([afterResume, afterGone, afterLine], [1, 1, 1]);
          expect(find.byType(HeldLine), findsNothing);
        },
      );

      testWidgets(
        'when its transcript records your message, Search resumes and the server says its kept one went, in that order, '
        'then your message is drawn once after each, with no line under it.',
        (tester) async {
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);

          backend.write(resumed.id, [taken]);
          final afterLine = await drawnAfter(tester, words);
          backend.chats = withChats(backend.chats, [resumed]);
          final afterResume = await drawnAfter(tester, words);
          backend.write(resumed.id, const [], gone: [held.id]);
          final afterGone = await drawnAfter(tester, words);

          expect([afterLine, afterResume, afterGone], [1, 1, 1]);
          expect(find.byType(HeldLine), findsNothing);
        },
      );

      testWidgets(
        'when its transcript records your message, the server says its kept one went and Search resumes, in that order, '
        'then your message is drawn once after each, with no line under it.',
        (tester) async {
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);

          backend.write(resumed.id, [taken]);
          final afterLine = await drawnAfter(tester, words);
          backend.write(resumed.id, const [], gone: [held.id]);
          final afterGone = await drawnAfter(tester, words);
          backend.chats = withChats(backend.chats, [resumed]);
          final afterResume = await drawnAfter(tester, words);

          expect([afterLine, afterGone, afterResume], [1, 1, 1]);
          expect(find.byType(HeldLine), findsNothing);
        },
      );

      testWidgets(
        'when the server says its kept one went, Search resumes and its transcript records your message, in that order, '
        'then your message is drawn once after each, with no line under it.',
        (tester) async {
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);

          backend.write(resumed.id, const [], gone: [held.id]);
          final afterGone = await drawnAfter(tester, words);
          backend.chats = withChats(backend.chats, [resumed]);
          final afterResume = await drawnAfter(tester, words);
          backend.write(resumed.id, [taken]);
          final afterLine = await drawnAfter(tester, words);

          expect([afterGone, afterResume, afterLine], [1, 1, 1]);
          expect(find.byType(HeldLine), findsNothing);
        },
      );

      testWidgets(
        'when the server says its kept one went, its transcript records your message and Search resumes, in that order, '
        'then your message is drawn once after each, with no line under it.',
        (tester) async {
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);

          backend.write(resumed.id, const [], gone: [held.id]);
          final afterGone = await drawnAfter(tester, words);
          backend.write(resumed.id, [taken]);
          final afterLine = await drawnAfter(tester, words);
          backend.chats = withChats(backend.chats, [resumed]);
          final afterResume = await drawnAfter(tester, words);

          expect([afterGone, afterLine, afterResume], [1, 1, 1]);
          expect(find.byType(HeldLine), findsNothing);
        },
      );

      testWidgets(
        'when Search resumes and its transcript records your message before the server says its kept one went, '
        'then its line folds away while the same bubble comes up to full, both done at the motion limit.',
        (tester) async {
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);
          backend.chats = withChats(backend.chats, [resumed]);
          await deliver(tester);
          await tester.pump(motionLimit);
          final under = find
              .ancestor(
                of: find.byType(HeldLine),
                matching: find.bySubtype<SizeTransition>(),
              )
              .first;
          final before = tester.getSize(under).height;

          backend.write(resumed.id, [taken]);
          await deliver(tester);
          await tester.pump(midMotion);
          final folding = tester.getSize(under).height;
          final filling = groundColour(tester, words).a;
          // Its end read at the motion limit from the line's coming, frame by
          // frame, the frames deliver drew included.
          await tester.pump(motionLimit - midMotion);

          expect(folding, inExclusiveRange(0, before));
          expect(
            filling,
            inExclusiveRange(dimmed(Palette.light.me).a, Palette.light.me.a),
          );
          expect(groundColour(tester, words), Palette.light.me);
          expect(find.byType(HeldLine), findsNothing);
          expect(drawnWith(words), findsOneWidget);
        },
      );

      testWidgets(
        'when, under reduced motion, Search resumes and its transcript records your message before the server says its kept one went, '
        'then the next frame has one full bubble with no line under it.',
        (tester) async {
          setReducedMotion(tester);
          final backend = pausedWith([held]);
          await openAt(tester, backend, now: now, chat: resumed.id);
          backend.chats = withChats(backend.chats, [resumed]);
          await deliver(tester);

          backend.write(resumed.id, [taken]);
          await deliver(tester);
          await tester.pump();

          expect(drawnWith(words), findsOneWidget);
          expect(find.byType(HeldLine), findsNothing);
          expect(groundColour(tester, words), Palette.light.me);
          expect(tester.hasRunningAnimations, isFalse);
        },
      );

      testWidgets(
        'when Cancel is clicked as it goes in, the server refuses it, and its transcript records it before the server says its kept one went, '
        'then the refusal is reported and your message is drawn once.',
        (tester) async {
          final backend = RefusesCancel(
            chats: teamPausedAt(pausedAt),
            threads: {
              resumed.id: [held],
            },
            clock: drawingClock(now),
          );
          await openAt(tester, backend, now: now, chat: resumed.id);
          backend.chats = withChats(backend.chats, [resumed]);
          await deliver(tester);

          await tester.tap(find.text('Cancel'));
          await deliver(tester);
          final refusal = tester.takeException();
          backend.write(resumed.id, [taken]);
          final afterLine = await drawnAfter(tester, words);
          backend.write(resumed.id, const [], gone: [held.id]);
          final afterGone = await drawnAfter(tester, words);

          expect(refusal, isA<StateError>());
          expect([afterLine, afterGone], [1, 1]);
        },
      );
    },
  );

  group(
    'Given Search paused at 15:10, your message to it kept at 15:11 and a second kept at 15:11:30, and the clock at 15:12,',
    () {
      const first = 'Back to the empty state.';
      const second = 'Then the dark theme.';
      final heldFirst = kept('held:1', first, DateTime(2026, 11, 6, 15, 11));
      final heldSecond = kept(
        'held:2',
        second,
        DateTime(2026, 11, 6, 15, 11, 30),
      );

      testWidgets(
        'when Search resumes and its transcript records the first before the server says its kept one went, '
        'then the first is drawn once with no line under it, and the second still waits with its Cancel.',
        (tester) async {
          final backend = pausedWith([heldFirst, heldSecond]);
          await openAt(tester, backend, now: now, chat: resumed.id);
          backend.chats = withChats(backend.chats, [resumed]);
          await deliver(tester);

          backend.write(resumed.id, [
            line('m:1', first, DateTime(2026, 11, 6, 15, 12)),
          ]);
          final drawn = await drawnAfter(tester, first);

          expect(drawn, 1);
          expect(
            (
              drawnWith(second).evaluate().length,
              heldLineSaying('Waiting to be sent · ').evaluate().length,
            ),
            (1, 1),
          );
        },
      );

      testWidgets(
        'when the second is cancelled, and Search resumes and its transcript records the first before the server says its kept one went, '
        'then the first is drawn once and the second is gone.',
        (tester) async {
          final backend = pausedWith([heldFirst, heldSecond]);
          await openAt(tester, backend, now: now, chat: resumed.id);

          await tester.tap(
            find.descendant(
              of: find.byWidgetPredicate(
                (widget) =>
                    widget is HeldLine && widget.message.id == heldSecond.id,
              ),
              matching: find.text('Cancel'),
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          backend.chats = withChats(backend.chats, [resumed]);
          await deliver(tester);
          backend.write(resumed.id, [
            line('m:1', first, DateTime(2026, 11, 6, 15, 12)),
          ]);
          final drawn = await drawnAfter(tester, first);

          expect(backend.cancelled, [(resumed.id, heldSecond.id)]);
          expect((drawn, drawnWith(second).evaluate().length), (1, 0));
          expect(find.byType(HeldLine), findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given Search paused at 15:10, two messages of yours with the same words kept for it at 15:11 and 15:11:30, and the clock at 15:12, '
    'when Search resumes and its transcript records one before the server says the first kept one went, '
    'then the words are drawn twice, once with a line under it.',
    (tester) async {
      const words = 'Again, please.';
      final backend = pausedWith([
        kept('held:1', words, DateTime(2026, 11, 6, 15, 11)),
        kept('held:2', words, DateTime(2026, 11, 6, 15, 11, 30)),
      ]);
      await openAt(tester, backend, now: now, chat: resumed.id);
      backend.chats = withChats(backend.chats, [resumed]);
      await deliver(tester);

      backend.write(resumed.id, [
        line('m:1', words, DateTime(2026, 11, 6, 15, 12)),
      ]);
      final drawn = await drawnAfter(tester, words);

      expect((drawn, find.byType(HeldLine).evaluate().length), (2, 1));
    },
  );

  testWidgets(
    'Given Search paused at 15:10, your message to it kept at 15:11, and the clock at 15:12, '
    'when its transcript records a message with its words from 15:09, before it was kept, '
    'then both are drawn, Cancel under the kept one.',
    (tester) async {
      const words = 'Back to the empty state.';
      final backend = pausedWith([
        kept('held:1', words, DateTime(2026, 11, 6, 15, 11)),
      ]);
      await openAt(tester, backend, now: now, chat: resumed.id);

      backend.write(resumed.id, [
        line('m:0', words, DateTime(2026, 11, 6, 15, 9)),
      ]);
      final drawn = await drawnAfter(tester, words);

      expect((drawn, heldLineSaying('Cancel').evaluate().length), (2, 1));
    },
  );

  group('Given Search open with your message kept for its paused agent,', () {
    const words = 'Back to the empty state.';
    final held = kept('held:1', words, DateTime(2026, 11, 6, 15, 11));
    final taken = line('m:1', words, DateTime(2026, 11, 6, 15, 12));

    test(
      'when its stream starts over still listing it, and the newest page holds its line, '
      'then the thread holds the line alone.',
      () async {
        final backend = RestartingBackend(threads: {search: []});
        final container = await openThread(backend, search);
        await backend.tell(search, ThreadChange(items: [held], start: true));

        backend.write(search, [taken]);
        await backend.tell(search, startedOver([held]));

        expect(idsIn(container, search), [taken.id]);
      },
    );

    test(
      'when its line comes, and then its stream starts over still listing it, '
      'then the thread holds the line alone.',
      () async {
        final backend = RestartingBackend(threads: {search: []});
        final container = await openThread(backend, search);
        await backend.tell(search, ThreadChange(items: [held], start: true));

        backend.write(search, [taken]);
        await backend.tell(search, ThreadChange(items: [taken]));
        await backend.tell(search, startedOver([held]));

        expect(idsIn(container, search), [taken.id]);
      },
    );
  });

  // The app-reviewer's repros of A73's first build (.ruddr/scratch/review-a73,
  // a73_orders_test.dart and a73_wire_order_test.dart): a copy of your
  // message pairs with every other copy of it, there already or coming in
  // the same snapshot, whichever side brought it.
  group(
    'Given Search, your message "Go on." kept for its agent at 14:31, and the newest page holding message 1 and its line at 14:32,',
    () {
      final held = kept('held:1', 'Go on.', DateTime(2026, 11, 6, 14, 31));
      final taken = line('line', 'Go on.', DateTime(2026, 11, 6, 14, 32));

      test('when the opening stream still lists the kept one, '
          'then the thread holds message 1 and the line.', () async {
        final backend = RestartingBackend(
          threads: {
            search: [message(1), taken],
          },
        );
        final container = await openThread(backend, search);

        await backend.tell(search, ThreadChange(items: [held], start: true));

        expect(idsIn(container, search), ['m1', taken.id]);
      });

      test(
        'when the opening stream lists the kept one after it, and the stream starts over still listing it and the same page is read again, '
        'then the thread holds message 1 and the line.',
        () async {
          final backend = RestartingBackend(
            threads: {
              search: [message(1), taken],
            },
          );
          final container = await openThread(backend, search);

          await backend.tell(search, ThreadChange(items: [held], start: true));
          await backend.tell(search, startedOver([held]));

          expect(idsIn(container, search), ['m1', taken.id]);
        },
      );
    },
  );

  test(
    'Given Search with message 1 and your message "Go on." kept for its agent at 14:31, unseen by the thread, '
    "when its stream starts over listing Claude's queued copy from 14:32 and then the kept one, "
    "then the thread holds message 1 and Claude's copy.",
    () async {
      final held = kept('held:1', 'Go on.', DateTime(2026, 11, 6, 14, 31));
      final queued = YourMessage(
        id: 'live:q:1',
        at: DateTime(2026, 11, 6, 14, 32),
        text: 'Go on.',
        queued: true,
      );
      final backend = RestartingBackend(
        threads: {
          search: [message(1)],
        },
      );
      final container = await openThread(backend, search);

      await backend.tell(search, startedOver([queued, held]));

      expect(idsIn(container, search), ['m1', queued.id]);
    },
  );

  test(
    'Given Search with message 1 and your message "Go on." kept for its agent at 14:31, seen by the thread, '
    "when its stream starts over listing Claude's queued copy from 14:32 and then the kept one, "
    "then the thread holds message 1 and Claude's copy.",
    () async {
      final held = kept('held:1', 'Go on.', DateTime(2026, 11, 6, 14, 31));
      final queued = YourMessage(
        id: 'live:q:1',
        at: DateTime(2026, 11, 6, 14, 32),
        text: 'Go on.',
        queued: true,
      );
      final backend = RestartingBackend(
        threads: {
          search: [message(1)],
        },
      );
      final container = await openThread(backend, search);
      await backend.tell(search, ThreadChange(items: [held]));

      await backend.tell(search, startedOver([queued, held]));

      expect(idsIn(container, search), ['m1', queued.id]);
    },
  );

  test(
    'Given Search through the server backend and the newest page holding your line "Go on." from 14:32, '
    'when the opening stream lists your message "Go on." kept for its agent at 14:31, and then the server says it went, '
    'then the thread holds the line alone after each.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(items: [wireCopy('line', 32)]);
      final container = await openThread(
        ServerBackend(api, wait: (_) => Duration.zero),
        search,
      );
      final held = wireCopy('held:1', 31, held: true, queued: true);

      await api.tell(
        2,
        wire.ChatEvent(kind: wire.ChatEventKind.resync, items: [held]),
      );
      final afterSnapshot = idsIn(container, search);
      await api.tell(
        2,
        wire.ChatEvent(kind: wire.ChatEventKind.items, removedIds: [held.id]),
      );
      final afterGone = idsIn(container, search);

      expect(
        [afterSnapshot, afterGone],
        [
          ['line'],
          ['line'],
        ],
      );
    },
  );

  test(
    'Given Search through the server backend, its stream started and then dropped, '
    'when the stream comes back listing your message "Go on." in Claude\'s queue from 14:32 and then kept for its agent at 14:31, as the server\'s resync orders them, '
    "then the thread holds Claude's copy alone.",
    () async {
      final api = FakeApi();
      final container = await openThread(
        ServerBackend(api, wait: (_) => Duration.zero),
        search,
      );
      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));
      await api.drop();

      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [
            wireCopy('live:q:1', 32, queued: true),
            wireCopy('held:1', 31, held: true, queued: true),
          ],
        ),
      );

      expect(idsIn(container, search), ['live:q:1']);
    },
  );

  test(
    'Given Search through the server backend, its stream listing your message "Go on." kept for its agent at 14:31 and then dropped, '
    'when the stream comes back listing it in Claude\'s queue from 14:32 and then kept, as the server\'s resync orders them, '
    "then the thread holds Claude's copy alone.",
    () async {
      final api = FakeApi();
      final container = await openThread(
        ServerBackend(api, wait: (_) => Duration.zero),
        search,
      );
      final held = wireCopy('held:1', 31, held: true, queued: true);
      await api.tell(
        2,
        wire.ChatEvent(kind: wire.ChatEventKind.resync, items: [held]),
      );
      await api.drop();

      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [wireCopy('live:q:1', 32, queued: true), held],
        ),
      );

      expect(idsIn(container, search), ['live:q:1']);
    },
  );

  test(
    'Given Search through the server backend, its stream listing your message "Go on." kept for its agent at 14:31, and the newest page held back, '
    'when the page comes with its line from 14:32, '
    'then the thread holds the line alone.',
    () async {
      final api = FakeApi()
        ..heldPages.add((2, null))
        ..pages[(2, null)] = wire.ChatPage(items: [wireCopy('line', 32)]);
      final container = await openThread(
        ServerBackend(api, wait: (_) => Duration.zero),
        search,
      );
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [wireCopy('held:1', 31, held: true, queued: true)],
        ),
      );

      api.letPageCome(2);
      await pumpEventQueue();

      expect(idsIn(container, search), ['line']);
    },
  );

  // The app-reviewer's repros of A73's second build (.ruddr/scratch/review-a73,
  // a73_rebuilt_test.dart): a copy that took the place of your send from
  // this window still takes the server's kept copy.
  group(
    'Given Search through the server backend, its stream started, and your message "Go on." sent from this window at 14:31,',
    () {
      late FakeApi api;
      late ProviderContainer container;

      setUp(() async {
        api = FakeApi();
        container = await openThread(
          ServerBackend(api, wait: (_) => Duration.zero),
          search,
        );
        await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));
        await withClock(
          Clock.fixed(DateTime.utc(2026, 11, 6, 14, 31)),
          () => container.read(threadProvider(search).notifier).send('Go on.'),
        );
      });

      test(
        'when its line from 14:32 comes in its place and is on the newest page, and the stream drops and comes back still listing its kept copy from 14:31, '
        'then the thread holds the line alone.',
        () async {
          await api.tell(
            2,
            wire.ChatEvent(
              kind: wire.ChatEventKind.items,
              items: [wireCopy('line', 32)],
            ),
          );
          api.pages[(2, null)] = wire.ChatPage(items: [wireCopy('line', 32)]);
          await api.drop();
          await api.tell(
            2,
            wire.ChatEvent(
              kind: wire.ChatEventKind.resync,
              items: [wireCopy('held:1', 31, held: true, queued: true)],
            ),
          );

          expect(idsIn(container, search), ['line']);
        },
      );

      test(
        "when the stream drops and comes back listing Claude's queued copy from 14:32 and then its kept copy from 14:31, "
        "then the thread holds Claude's copy alone.",
        () async {
          await api.drop();
          await api.tell(
            2,
            wire.ChatEvent(
              kind: wire.ChatEventKind.resync,
              items: [
                wireCopy('live:q:1', 32, queued: true),
                wireCopy('held:1', 31, held: true, queued: true),
              ],
            ),
          );

          expect(idsIn(container, search), ['live:q:1']);
        },
      );
    },
  );

  group(
    'Given Search through the server backend, two messages "Go on." kept for its agent at 14:30 and 14:31, Claude\'s queued copy from 14:32 that took the first\'s place, and the server saying the first went,',
    () {
      late FakeApi api;
      late ProviderContainer container;
      final second = wireCopy('held:2', 31, held: true, queued: true);

      setUp(() async {
        api = FakeApi();
        container = await openThread(
          ServerBackend(api, wait: (_) => Duration.zero),
          search,
        );
        final first = wireCopy('held:1', 30, held: true, queued: true);
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.resync,
            items: [first, second],
          ),
        );
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.items,
            items: [wireCopy('live:q:1', 32, queued: true)],
          ),
        );
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.items,
            removedIds: [first.id],
          ),
        );
      });

      test(
        "when Claude's copy leaves the queue unheard, the stream comes back listing the second, and the newest page brings the first's line from 14:33, "
        'then the thread holds the line and the second.',
        () async {
          api.pages[(2, null)] = wire.ChatPage(items: [wireCopy('line:1', 33)]);
          await api.drop();
          await api.tell(
            2,
            wire.ChatEvent(kind: wire.ChatEventKind.resync, items: [second]),
          );

          expect(
            idsIn(container, search),
            unorderedEquals(['line:1', 'held:2']),
          );
        },
      );

      test(
        "when the first's line from 14:33 comes as Claude's copy leaves the queue, "
        'then the thread holds the line, and the second under it, which waits (A514).',
        () async {
          await api.tell(
            2,
            wire.ChatEvent(
              kind: wire.ChatEventKind.items,
              items: [wireCopy('line:1', 33)],
              removedIds: ['live:q:1'],
            ),
          );

          expect(idsIn(container, search), ['line:1', 'held:2']);
        },
      );
    },
  );

  group(
    'Given Search through the server backend, your message "Go on." kept twice for its agent, at 14:31 and 14:32, and their lines at 14:33 and 14:34 on the newest page, '
    'when the stream starts over still listing both kept ones,',
    () {
      late ProviderContainer container;

      setUp(() async {
        final api = FakeApi();
        container = await openThread(
          ServerBackend(api, wait: (_) => Duration.zero),
          search,
        );
        final first = wireCopy('held:1', 31, held: true, queued: true);
        final second = wireCopy('held:2', 32, held: true, queued: true);
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.resync,
            items: [first, second],
          ),
        );
        api.pages[(2, null)] = wire.ChatPage(
          items: [wireCopy('line:1', 33), wireCopy('line:2', 34)],
        );
        await api.drop();
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.resync,
            items: [first, second],
          ),
        );
      });

      test(
        "then the thread holds both lines, each in its own kept one's place, and no kept one.",
        () {
          final thread = container.read(threadProvider(search));

          expect(idsIn(container, search), ['line:1', 'line:2']);
          expect(thread.fromQueue, {'line:1': 'held:1', 'line:2': 'held:2'});
          expect(
            thread.items.whereType<YourMessage>().any((item) => item.held),
            isFalse,
          );
        },
      );
    },
  );

  // Your messages pair by order (A73's round 4; the owner's answer to
  // chat/p5, C): a copy takes the oldest waiting one with its words sent
  // before it, and one taken means every one above it went in.
  test(
    'Given Search through the server backend and the newest page holding your line "Go on." from 14:30, '
    'when the opening stream lists your message "Go on." kept for its agent at 14:31, '
    'then the thread holds the line and the kept one.',
    () async {
      final api = FakeApi()
        ..pages[(2, null)] = wire.ChatPage(items: [wireCopy('line', 30)]);
      final container = await openThread(
        ServerBackend(api, wait: (_) => Duration.zero),
        search,
      );

      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [wireCopy('held:1', 31, held: true, queued: true)],
        ),
      );

      expect(idsIn(container, search), ['line', 'held:1']);
    },
  );

  test(
    'Given Search through the server backend, its stream listing your messages "Look at the logs." and "Go on." kept for its agent at 14:30 and 14:31, '
    'when the line of "Go on." from 14:32 comes, '
    'then the thread holds "Look at the logs." as sent, and then the line.',
    () async {
      final api = FakeApi();
      final container = await openThread(
        ServerBackend(api, wait: (_) => Duration.zero),
        search,
      );
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [
            wireCopy(
              'held:1',
              30,
              held: true,
              queued: true,
              text: 'Look at the logs.',
            ),
            wireCopy('held:2', 31, held: true, queued: true),
          ],
        ),
      );

      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          items: [wireCopy('line:2', 32)],
        ),
      );

      expect(
        [
          for (final item
              in container
                  .read(threadProvider(search))
                  .items
                  .whereType<YourMessage>())
            (item.id, item.text, held: item.held, queued: item.queued),
        ],
        [
          ('held:1', 'Look at the logs.', held: false, queued: false),
          ('line:2', 'Go on.', held: false, queued: false),
        ],
      );
    },
  );

  test(
    'Given Search through the server backend, its stream listing your messages "Look at the logs." and "Go on." kept for its agent at 14:30 and 14:31 and then dropped, and the newest page, held back, holding the first\'s line from 14:32, '
    'when the stream comes back listing the second, the second\'s line from 14:33 streams, and then the page comes, '
    'then the thread holds the two lines alone.',
    () async {
      final api = FakeApi()
        ..heldPages.add((2, null))
        ..pages[(2, null)] = wire.ChatPage(
          items: [wireCopy('line:1', 32, text: 'Look at the logs.')],
        );
      final container = await openThread(
        ServerBackend(api, wait: (_) => Duration.zero),
        search,
      );
      final second = wireCopy('held:2', 31, held: true, queued: true);
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [
            wireCopy(
              'held:1',
              30,
              held: true,
              queued: true,
              text: 'Look at the logs.',
            ),
            second,
          ],
        ),
      );
      await api.drop();

      await api.tell(
        2,
        wire.ChatEvent(kind: wire.ChatEventKind.resync, items: [second]),
      );
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          items: [wireCopy('line:2', 33)],
        ),
      );
      api.letPageCome(2);
      await pumpEventQueue();

      expect(idsIn(container, search), ['line:1', 'line:2']);
    },
  );
}

/// Your message as the server streams it, [id], at 14:[minute], of [text]:
/// kept for the agent when [held], in Claude's queue when [queued] alone,
/// else the transcript's line.
wire.ChatItem wireCopy(
  String id,
  int minute, {
  bool held = false,
  bool queued = false,
  String text = 'Go on.',
}) => wire.ChatItem(
  id: id,
  kind: wire.ChatItemKind.userText,
  at: DateTime.utc(2026, 11, 6, 14, minute),
  text: text,
  held: held,
  queued: queued,
  running: false,
  truncated: false,
);
