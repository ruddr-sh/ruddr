import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart' show MessageChip;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadBox;
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart' show ctrlEnter, deliver;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show pillOf, startThreaded;
import 'composer_test.dart' show notSentUnderBox, written;
import 'on_its_way_test.dart' show Unwritten, land, notSent, open, send;
import 'queue_bound_test.dart' show drawnWith;
import 'queue_test.dart' as queue;

// A message of yours the server keeps for a paused agent is your send
// still (A228; S335's round 4 review): one the server lets go refused, as
// Claude's box still holds one of yours that wasn't sent, comes back to the
// composer with why under its box, as a refused send does; one canceled on
// any device leaves; and one that goes in is drawn once (chat.md, *Your
// message shows once*).

/// Design pages, paused at 15:46, and its threads, whose server keeps each
/// reply you write in one for its agent, as it keeps a message for a paused
/// agent, writing nothing of it until the test does; with the id each
/// reply's send carried, in order.
class KeepsReplies extends FakeBackend {
  KeepsReplies()
    : super(
        chats: [Threaded.chat.copyWith(pausedAt: Threaded.at(15, 46))],
        projects: Projects.all,
        threads: {Threaded.chat.id: Threaded.items},
        chatThreads: {Threaded.chat.id: Threaded.threads},
        threadItems: Threaded.threadItems,
      );

  final sendIds = <String?>[];

  @override
  Future<ChatThread> writeInThread(
    ChatThreadId thread,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async {
    sendIds.add(sendId);
    return Threaded.threads.singleWhere((each) => each.id == thread);
  }
}

/// The chats at rest, Search paused at 14:30.
List<Chat> searchPaused() => [
  for (final each in ChatState.atRest)
    each.id == ChatState.search.id
        ? each.copyWith(pausedAt: DateTime(2026, 11, 6, 14, 30))
        : each,
];

/// Sends [words] from the open chat [chat]'s composer, and lets the copy
/// the server keeps for its agent, [held], take its place, a millisecond
/// after it, as the server writes it, with no send's id; returns the id
/// the send carried, and when the server kept it.
Future<({String sendId, DateTime keptAt})> sendKept(
  WidgetTester tester,
  Unwritten backend,
  ChatId chat,
  String words, {
  required String held,
}) async {
  await send(tester, words);
  final sendId = backend.sendIds.last!;
  final container = ProviderScope.containerOf(
    tester.element(find.byType(ThreadView).first),
  );
  final copy = container
      .read(threadProvider(chat))
      .items
      .whereType<YourMessage>()
      .singleWhere((item) => item.text == words);
  final keptAt = copy.at.add(const Duration(milliseconds: 1));
  await land(
    tester,
    backend,
    chat,
    YourMessage(id: held, at: keptAt, text: words, held: true, queued: true),
  );
  return (sendId: sendId, keptAt: keptAt);
}

void main() {
  group(
    'Given Search paused, and your message "Check the tests." sent from its composer and kept by the server for its agent,',
    () {
      const words = 'Check the tests.';
      const why =
          "Claude's box still holds your message that wasn't sent: send it again, or clear it in its terminal";
      final search = ChatState.search.id;
      late Unwritten backend;

      setUp(() => backend = Unwritten(chats: searchPaused()));

      testWidgets(
        "when the server lets it go, refusing it as Claude's box still holds one of yours, "
        "then it leaves the thread, its words back in the composer, with why under the box in the server's words.",
        (tester) async {
          await open(tester, backend, search);
          final (:sendId, keptAt: _) = await sendKept(
            tester,
            backend,
            search,
            words,
            held: 'held:2',
          );

          backend.fates[sendId] = const SendRefused(why);
          backend.write(search, const [], gone: ['held:2']);
          await deliver(tester);
          await tester.pump(const Duration(seconds: 3));
          await tester.pump(motionLimit);

          expect(
            (
              shown: queue.inThread(words).evaluate().length,
              box: written(tester),
              why: notSentUnderBox(why).evaluate().length,
            ),
            (shown: 0, box: words, why: 1),
          );
        },
      );

      testWidgets(
        "when you open each other chat in turn, and the server lets it go meanwhile, refusing it as Claude's box still holds one of yours, "
        "then back in Search its words are in the composer, with why under the box in the server's words.",
        (tester) async {
          await open(tester, backend, search);
          final (:sendId, keptAt: _) = await sendKept(
            tester,
            backend,
            search,
            words,
            held: 'held:2',
          );

          for (final other in ChatState.atRest) {
            if (other.id != search) await queue.showChat(tester, other.id);
          }
          backend.fates[sendId] = const SendRefused(why);
          backend.write(search, const [], gone: ['held:2']);
          await deliver(tester);
          await tester.pump(const Duration(seconds: 3));
          await tester.pump(motionLimit);
          await queue.showChat(tester, search);

          expect(
            (box: written(tester), why: notSentUnderBox(why).evaluate().length),
            (box: words, why: 1),
          );
        },
      );

      testWidgets(
        "when Search's stream drops, the server lets it go meanwhile, refusing it as Claude's box still holds one of yours, and the stream comes back without it, "
        "then its words are back in the composer, with why under the box in the server's words.",
        (tester) async {
          await open(tester, backend, search);
          final (:sendId, keptAt: _) = await sendKept(
            tester,
            backend,
            search,
            words,
            held: 'held:2',
          );

          backend.modelsHeldBack.add(search);
          await backend.dropModels();
          await deliver(tester);
          backend.fates[sendId] = const SendRefused(why);
          backend.write(search, const [], gone: ['held:2']);
          backend.tailFollows(search);
          await deliver(tester);
          await tester.pump(const Duration(seconds: 3));
          await tester.pump(motionLimit);

          expect(
            (box: written(tester), why: notSentUnderBox(why).evaluate().length),
            (box: words, why: 1),
          );
        },
      );

      testWidgets(
        'when the server lets it go canceled, as you took it back on another device, '
        'then it leaves the thread, the composer empty, with nothing under the box.',
        (tester) async {
          await open(tester, backend, search);
          final (:sendId, keptAt: _) = await sendKept(
            tester,
            backend,
            search,
            words,
            held: 'held:2',
          );

          backend.fates[sendId] = const SendCanceled();
          backend.write(search, const [], gone: ['held:2']);
          await deliver(tester);
          await tester.pump(const Duration(seconds: 3));
          await tester.pump(motionLimit);

          expect(
            (
              shown: queue.inThread(words).evaluate().length,
              box: written(tester),
              said: find.textContaining('Not sent').evaluate().length,
            ),
            (shown: 0, box: '', said: 0),
          );
        },
      );

      testWidgets("when the server lets it go, left in Claude's box, "
          'then its line says Not sent, with Send again.', (tester) async {
        await open(tester, backend, search);
        await sendKept(tester, backend, search, words, held: 'held:2');

        backend.write(search, const [], gone: ['held:2']);
        await deliver(tester);
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(motionLimit);

        expect(
          (
            notSent: notSent.evaluate().length,
            again: find.text('Send again').evaluate().length,
          ),
          (notSent: 1, again: 1),
        );
      });

      testWidgets(
        'when the server lets it go and its line comes a second after it was kept, in its words, '
        'then your message is drawn once, with nothing under it.',
        (tester) async {
          await open(tester, backend, search);
          final (sendId: _, :keptAt) = await sendKept(
            tester,
            backend,
            search,
            words,
            held: 'held:2',
          );

          backend.write(search, const [], gone: ['held:2']);
          await land(
            tester,
            backend,
            search,
            YourMessage(
              id: 'm:3',
              at: keptAt.add(const Duration(seconds: 1)),
              text: words,
            ),
          );
          await tester.pump(motionLimit);

          expect(
            (
              drawn: drawnWith(words).evaluate().length,
              notSent: notSent.evaluate().length,
            ),
            (drawn: 1, notSent: 0),
          );
        },
      );

      testWidgets(
        'when the server lets it go and its line comes a second after it was kept, as the send, '
        'then your message is drawn once, with nothing under it.',
        (tester) async {
          await open(tester, backend, search);
          final (:sendId, :keptAt) = await sendKept(
            tester,
            backend,
            search,
            words,
            held: 'held:2',
          );

          backend.write(search, const [], gone: ['held:2']);
          await land(
            tester,
            backend,
            search,
            YourMessage(
              id: 'm:3',
              at: keptAt.add(const Duration(seconds: 1)),
              text: words,
              sendId: sendId,
            ),
          );
          await tester.pump(motionLimit);

          expect(
            (
              drawn: drawnWith(words).evaluate().length,
              notSent: notSent.evaluate().length,
            ),
            (drawn: 1, notSent: 0),
          );
        },
      );

      testWidgets(
        'when the server lets it go, says it typed it, and its line comes 3 s later, as the send, '
        'then your message is drawn once, with nothing under it.',
        (tester) async {
          await open(tester, backend, search);
          final (:sendId, :keptAt) = await sendKept(
            tester,
            backend,
            search,
            words,
            held: 'held:2',
          );

          backend.fates[sendId] = const SendTyped('m:3');
          backend.write(search, const [], gone: ['held:2']);
          await deliver(tester);
          await tester.pump(const Duration(seconds: 3));
          await land(
            tester,
            backend,
            search,
            YourMessage(
              id: 'm:3',
              at: keptAt.add(const Duration(seconds: 3)),
              text: words,
              sendId: sendId,
            ),
          );
          await tester.pump(motionLimit);

          expect(
            (
              drawn: drawnWith(words).evaluate().length,
              notSent: notSent.evaluate().length,
            ),
            (drawn: 1, notSent: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages paused, and your reply "Check the tests." sent from the box of its thread A context with no window and kept by the server for its agent, '
    "when the server lets it go, refusing it as Claude's box still holds one of yours, "
    "then its words are back in the thread's box, with why under it in the server's words.",
    (tester) async {
      const words = 'Check the tests.';
      const why =
          "Claude's box still holds your message that wasn't sent: send it again, or clear it in its terminal";
      final backend = KeepsReplies();
      final thread = Threaded.context.id;
      await startThreaded(tester, backend);
      await tester.tap(pillOf(Threaded.context));
      await settle(tester);
      final box = find.byType(ThreadBox).first;
      final field = find.descendant(
        of: box,
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, words);
      await ctrlEnter(tester);
      await deliver(tester);
      final sendId = backend.sendIds.single!;
      backend.writeToThread(thread, [
        YourMessage(
          id: 'held:281',
          at: Threaded.at(15, 47),
          text: words,
          held: true,
          queued: true,
        ),
      ]);
      await deliver(tester);

      backend.fates[sendId] = const SendRefused(why);
      backend.writeToThread(thread, const [], gone: ['held:281']);
      await deliver(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(motionLimit);

      expect(
        (
          box: tester.widget<EditableText>(field).controller.text,
          why: find
              .descendant(of: box, matching: find.text('Not sent: $why'))
              .evaluate()
              .length,
        ),
        (box: words, why: 1),
      );
    },
  );
}
