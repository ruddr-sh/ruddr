import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart'
    show
        ChatCaughtUp,
        ChatModelChange,
        ChatModelsDropped,
        ChatsListed,
        LargestChatView;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'composer_test.dart' show notSentUnderBox, written;
import 'queue_test.dart' as queue;
import 'thread_leave_test.dart' show pieceShown;

/// A backend whose server takes each send, or refuses it with [refusal]
/// once that is set, while the agent's transcript writes nothing of it until
/// the test does, as a message takes a moment to land.
class Unwritten extends FakeBackend {
  Unwritten({super.chats, super.threads, super.images});

  /// What the server refuses each send with from now on, if anything, or
  /// what each send's answer is lost to once it was typed.
  Object? refusal;

  /// What each send's answer is lost to from now on, if anything, before
  /// the server got it: it types nothing (S301).
  Object? unreached;

  /// What the next send waits on before the server gets it, as one held up
  /// by a restart: once it completes, the send goes on as any does; once it
  /// fails, its answer is lost, nothing typed.
  Completer<void>? holdNext;

  /// The id each send carried (S301), in order.
  final sendIds = <String?>[];

  /// What the server typed to the agent, in order: each send it didn't
  /// refuse, a send of an id it typed before typing nothing, as the
  /// server's (S301).
  final typed = <(ChatId, String)>[];

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async {
    sent.add((chat, text));
    final again = sendId != null && sendIds.contains(sendId);
    sendIds.add(sendId);
    if (chips.isNotEmpty) chipsSent.add((chat, chips));
    if (holdNext case final hold?) {
      holdNext = null;
      await hold.future;
    }
    if (unreached case final lost?) throw lost;
    if (refusal case final Refused refused) throw refused;
    if (!again) typed.add((chat, text));
    if (refusal case final lost?) throw lost;
  }
}

/// [Unwritten] whose models' stream lists Search, then drops before its
/// model comes, as a restart cuts it short (S301), the server never
/// saying it caught up with it.
class ModelsCutShort extends Unwritten {
  ModelsCutShort({super.chats, super.threads});

  @override
  Stream<ChatModelChange> watchModels({
    LargestChatView? view,
    Map<ChatId, String> Function()? holds,
    ChatId? Function()? opens,
    ValueListenable<bool>? rests,
  }) => Stream.fromIterable([
    ChatsListed([ChatState.search.id]),
    const ChatModelsDropped(),
  ]);
}

/// An answer lost on its way back, as to a server's restart: no refusal,
/// the server may have typed what it answers.
final lostAnswer = StateError('The connection closed.');

/// A backend whose server answers each send once the test does, through
/// [answerSend], and whose agent's transcript writes nothing of it.
class SlowToAnswer extends FakeBackend {
  SlowToAnswer({super.chats, super.threads});

  final _waiting = <Completer<void>>[];

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) {
    sent.add((chat, text));
    final answer = Completer<void>();
    _waiting.add(answer);
    return answer.future;
  }

  /// Answers the oldest send waiting: it went through, or, given a
  /// [refusal], the server refused it.
  void answerSend([Object? refusal]) {
    final answer = _waiting.removeAt(0);
    if (refusal == null) {
      answer.complete();
    } else {
      answer.completeError(refusal);
    }
  }
}

/// Opens [chat] on [backend].
Future<void> open(WidgetTester tester, FakeBackend backend, ChatId chat) async {
  await pumpApp(tester, backend: backend);
  await queue.showChat(tester, chat);
}

/// Sends [text] from the open chat's composer, and lets it open in.
Future<void> send(WidgetTester tester, String text) async {
  await queue.sendFromComposer(tester, text);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Writes [message], yours, to [chat]'s transcript, as the agent's harness
/// records it, and lets it reach the window.
Future<void> land(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  YourMessage message,
) async {
  backend.write(chat, [message]);
  await deliver(tester);
}

/// Your message [text], as its chat's transcript records it at 14:31: taken,
/// or [queued] while the agent works; as the send [sendId] when the server
/// says which send it is (S307).
YourMessage recorded(
  String id,
  String text, {
  bool queued = false,
  String? sendId,
}) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 31),
  text: text,
  queued: queued,
  sendId: sendId,
);

/// What the line under a message of yours that wasn't sent says, before
/// its Send again.
final notSent = find.textContaining('Not sent · ');

/// How tall the line under a message that ends in [link] shows as it opens
/// or folds.
double lineShown(WidgetTester tester, String link) => tester
    .getSize(
      find
          .ancestor(
            of: find.text(link),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

/// How far the message of yours that holds [text] reaches under its bubble:
/// nothing when nothing is said under it.
double underBubble(WidgetTester tester, String text) =>
    tester
        .getRect(
          find.ancestor(
            of: queue.inThread(text),
            matching: find.byType(BubbleView),
          ),
        )
        .bottom -
    queue.bubbleRect(tester, text).bottom;

/// How much the ground of each bubble of yours that holds [text] shows, from
/// the top down: 1 at full, less under its dim.
List<double> groundsTopDown(WidgetTester tester, String text) {
  final bubbles = find.ancestor(
    of: queue.inThread(text),
    matching: find.byType(BubbleView),
  );
  final shown = <(double, double)>[];
  for (var index = 0; index < bubbles.evaluate().length; index++) {
    final ground = find
        .descendant(of: bubbles.at(index), matching: find.byType(DecoratedBox))
        .first;
    var shows = 1.0;
    tester.element(ground).visitAncestorElements((ancestor) {
      if (ancestor.widget case Opacity(:final opacity)) shows *= opacity;
      return ancestor.widget is! BubbleView;
    });
    shown.add((tester.getRect(bubbles.at(index)).top, shows));
  }
  shown.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, shows) in shown) shows];
}

void main() {
  readsSemantics();

  group('Given Search open with its agent done,', () {
    testWidgets('when you send a command for the agent\'s screen, "/compact", '
        'then no bubble of it shows.', (tester) async {
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await send(tester, '/compact');

      expect(queue.inThread('/compact'), findsNothing);
    });

    testWidgets('when you send a shell command, "!git status", '
        'then no bubble of it shows.', (tester) async {
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await send(tester, '!git status');

      expect(queue.inThread('!git status'), findsNothing);
    });

    testWidgets('when you send a command for the agent\'s screen, "/compact", '
        'then it goes to the server as written.', (tester) async {
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);

      await send(tester, '/compact');

      expect(backend.sent, [(ChatState.search.id, '/compact')]);
    });

    testWidgets('when you send a message its transcript has not recorded, '
        'then it opens in dimmed.', (tester) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await queue.sendFromComposer(tester, words);
      await tester.pump();
      await tester.pump(midMotion);
      final opening = queue.shownOf(tester, words);
      await tester.pump(motionLimit);

      expect(opening, inExclusiveRange(0, queue.shownOf(tester, words)));
      expect(queue.groundColour(tester, words), queue.dimmed(Palette.light.me));
    });

    testWidgets('when you send a message its transcript has not recorded, '
        'then it ends the thread, under the agent\'s reply.', (tester) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await send(tester, words);

      expect(
        queue.bubbleRect(tester, words).top,
        greaterThan(queue.bubbleRect(tester, ChatState.searchReply).bottom),
      );
    });

    testWidgets('when you send a message its transcript has not recorded, '
        'then nothing is said under it.', (tester) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await send(tester, words);

      expect(underBubble(tester, words), 0);
    });

    testWidgets('when you press Send, '
        'then your message shows dimmed before its transcript records it.', (
      tester,
    ) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await writeInComposer(tester, words);
      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(queue.groundColour(tester, words), queue.dimmed(Palette.light.me));
    });

    testWidgets('when you press Ctrl+Enter, '
        'then your message shows dimmed before its transcript records it.', (
      tester,
    ) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await writeInComposer(tester, words);
      await ctrlEnter(tester);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(queue.groundColour(tester, words), queue.dimmed(Palette.light.me));
    });

    testWidgets('when you send the words of a message of yours it holds, '
        'then that one stays at full and yours shows dimmed under it.', (
      tester,
    ) async {
      const words =
          'Next: the empty state for Search. This is how it looks '
          'today.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );

      await send(tester, words);

      expect(groundsTopDown(tester, words), [1, queue.queuedDim]);
    });
  });

  group('Given Search open with its agent done, on a server slow to answer,', () {
    testWidgets('when you send a message and the server refuses it, '
        'then your message starts folding away.', (tester) async {
      const words = 'B it is.';
      const refusal = Refused('The server is down.');
      final backend = SlowToAnswer(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);
      final full = pieceShown(tester, words);

      backend.answerSend(refusal);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(pieceShown(tester, words), inExclusiveRange(0, full));
    });

    testWidgets('when you send a message and the server refuses it, '
        'then no bubble of it stays.', (tester) async {
      const words = 'B it is.';
      const refusal = Refused('The server is down.');
      final backend = SlowToAnswer(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);

      backend.answerSend(refusal);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(queue.inThread(words), findsNothing);
    });

    testWidgets(
      'when you send a message, the server refuses it, and you send it again, '
      'then why folds away from under the box, done at the motion limit.',
      (tester) async {
        const words = 'B it is.';
        const refusal = Refused('The server is down.');
        final backend = SlowToAnswer(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        );
        await open(tester, backend, ChatState.search.id);
        await send(tester, words);
        backend.answerSend(refusal);
        await deliver(tester);
        await tester.pump(motionLimit);

        await ctrlEnter(tester);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(notSentUnderBox('The server is down.').evaluate().length, 0);
      },
    );

    testWidgets(
      'when the server answers your message 10 s after you sent it and 5 s more pass, '
      'then nothing is said under it.',
      (tester) async {
        const words = 'B it is.';
        final backend = SlowToAnswer(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        );
        await open(tester, backend, ChatState.search.id);
        await send(tester, words);

        await tester.pump(const Duration(seconds: 10));
        backend.answerSend();
        await tester.pump();
        await tester.pump(const Duration(seconds: 5));
        await tester.pump(motionLimit);

        expect(underBubble(tester, words), 0);
      },
    );
  });

  group('Given your message on its way to Search, its agent done,', () {
    testWidgets('when the transcript records it, '
        'then it shows once as it comes.', (tester) async {
      const words = 'B it is.';
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);

      await land(tester, backend, ChatState.search.id, recorded('m1', words));
      await tester.pump(midMotion);

      expect(queue.inThread(words), findsOneWidget);
    });

    testWidgets(
      'when you sent it with a line break after it and the transcript records it without one, '
      'then it shows once as it comes.',
      (tester) async {
        final backend = Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        );
        await open(tester, backend, ChatState.search.id);
        await send(tester, 'B it is.\n');

        await land(
          tester,
          backend,
          ChatState.search.id,
          recorded('m1', 'B it is.'),
        );
        await tester.pump(midMotion);

        expect(queue.inThread('B it is.'), findsOneWidget);
      },
    );

    testWidgets('when the transcript records it, '
        'then it comes up to full.', (tester) async {
      const words = 'B it is.';
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);

      await land(tester, backend, ChatState.search.id, recorded('m1', words));
      await tester.pump(midMotion);
      final coming = queue.groundColour(tester, words).a;
      await tester.pump(motionLimit);

      expect(
        coming,
        inExclusiveRange(queue.dimmed(Palette.light.me).a, Palette.light.me.a),
      );
      expect(queue.groundColour(tester, words), Palette.light.me);
    });

    testWidgets('when the transcript records it, '
        'then it stays where it was.', (tester) async {
      const words = 'B it is.';
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);
      final before = queue.bubbleRect(tester, words);

      await land(tester, backend, ChatState.search.id, recorded('m1', words));
      await tester.pump(midMotion);

      expect(queue.bubbleRect(tester, words), before);
    });

    testWidgets(
      'when the transcript records a message of yours in other words, '
      'then yours stays dimmed.',
      (tester) async {
        const words = 'B it is.';
        final backend = Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        );
        await open(tester, backend, ChatState.search.id);
        await send(tester, words);

        await land(
          tester,
          backend,
          ChatState.search.id,
          recorded('m1', 'And the same in dark theme.'),
        );
        await tester.pump(motionLimit);

        expect(
          queue.groundColour(tester, words),
          queue.dimmed(Palette.light.me),
        );
      },
    );

    testWidgets('when its agent sets to work, '
        'then the line of what it does now comes under your message.', (
      tester,
    ) async {
      const words = 'B it is.';
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.search.id
              ? chat.copyWith(state: AgentState.working)
              : chat,
      ];
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(
        tester.getRect(find.byType(LiveLine)).top,
        greaterThanOrEqualTo(queue.bubbleRect(tester, words).bottom),
      );
    });

    testWidgets('when 10 s pass after the send went through, '
        'then its line opens in, saying Not sent and Send again.', (
      tester,
    ) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );
      await send(tester, words);

      await tester.pump(const Duration(seconds: 10));
      await tester.pump(midMotion);
      final opening = lineShown(tester, 'Send again');
      await tester.pump(motionLimit);

      expect(opening, inExclusiveRange(0, lineShown(tester, 'Send again')));
      expect(notSent, findsOneWidget);
    });

    testWidgets('when 9 s pass after the send went through, '
        'then nothing is said under it.', (tester) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );
      await send(tester, words);

      await tester.pump(const Duration(seconds: 9));
      await tester.pump(motionLimit);

      expect(underBubble(tester, words), 0);
    });

    testWidgets('when you open Design pages, wait 10 s there and come back, '
        'then its line says Not sent and Send again.', (tester) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );
      await send(tester, words);

      await queue.showChat(tester, ChatState.designPages.id);
      await tester.pump(const Duration(seconds: 10));
      await queue.showChat(tester, ChatState.search.id);

      expect(notSent, findsOneWidget);
    });
  });

  group(
    'Given two messages of yours on their way to Search in the same words,',
    () {
      testWidgets(
        'when the transcript records one, '
        'then the first you sent comes up to full and the second stays dimmed.',
        (tester) async {
          const words = 'Yes.';
          final backend = Unwritten(
            chats: ChatState.atRest,
            threads: {ChatState.search.id: ChatState.searchThread},
          );
          await open(tester, backend, ChatState.search.id);
          await send(tester, words);
          await send(tester, words);

          await land(
            tester,
            backend,
            ChatState.search.id,
            recorded('m1', words),
          );
          await tester.pump(motionLimit);

          expect(groundsTopDown(tester, words), [1, queue.queuedDim]);
        },
      );
    },
  );

  group(
    'Given your message on its way to Design pages while its agent works,',
    () {
      testWidgets('when you have just sent it, '
          'then it shows under the line of what the agent does now.', (
        tester,
      ) async {
        const words = 'And the same in dark theme.';
        await open(
          tester,
          Unwritten(chats: ChatState.chats),
          ChatState.designPages.id,
        );

        await send(tester, words);

        expect(
          queue.bubbleRect(tester, words).top,
          greaterThanOrEqualTo(tester.getRect(find.byType(LiveLine)).bottom),
        );
      });

      testWidgets('when its queued one comes, '
          'then it shows once, with Queued under it.', (tester) async {
        const words = 'And the same in dark theme.';
        final backend = Unwritten(chats: ChatState.chats);
        await open(tester, backend, ChatState.designPages.id);
        await send(tester, words);

        await land(
          tester,
          backend,
          ChatState.designPages.id,
          recorded('live:q:1', words, queued: true),
        );
        await tester.pump(motionLimit);

        expect(queue.inThread(words), findsOneWidget);
        expect(queuedLineWords, findsOneWidget);
      });

      testWidgets('when you press Ctrl+Enter with nothing written, '
          'then the stop key isn\'t pressed.', (tester) async {
        const words = 'And the same in dark theme.';
        final backend = Unwritten(chats: ChatState.chats);
        await open(tester, backend, ChatState.designPages.id);
        await send(tester, words);

        await ctrlEnter(tester);
        await tester.pump();

        expect(backend.interrupted, isEmpty);
      });
    },
  );

  group(
    "Given Search's agent paused, with your message the server keeps for it,",
    () {
      /// Search paused, with what you sent it kept.
      Unwritten pausedWithOneKept(String kept) => Unwritten(
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.search.id
                ? chat.copyWith(pausedAt: DateTime(2026, 11, 6, 14, 30))
                : chat,
        ],
        threads: {
          ChatState.search.id: [
            ...ChatState.searchThread,
            YourMessage(
              id: 'held:1',
              at: DateTime(2026, 11, 6, 14, 30),
              text: kept,
              queued: true,
              held: true,
            ),
          ],
        },
      );

      testWidgets('when you send another, '
          'then it shows under the one kept.', (tester) async {
        const kept = 'Both widths, please.';
        const words = 'B it is.';
        await open(tester, pausedWithOneKept(kept), ChatState.search.id);

        await send(tester, words);

        expect(
          queue.bubbleRect(tester, words).top,
          greaterThan(queue.bubbleRect(tester, kept).bottom),
        );
      });

      testWidgets('when you send another and the server keeps it too, '
          'then it shows once, with what the server says of it under it.', (
        tester,
      ) async {
        const kept = 'Both widths, please.';
        const words = 'B it is.';
        final backend = pausedWithOneKept(kept);
        await open(tester, backend, ChatState.search.id);
        await send(tester, words);

        await land(
          tester,
          backend,
          ChatState.search.id,
          YourMessage(
            id: 'held:2',
            at: DateTime(2026, 11, 6, 14, 31),
            text: words,
            queued: true,
            held: true,
          ),
        );
        await tester.pump(motionLimit);

        expect(queue.inThread(words), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ThreadView),
            matching: find.textContaining(
              "Resuming Search. This is sent once it's ready. · ",
            ),
          ),
          findsNWidgets(2),
        );
      });
    },
  );

  group('Given your message to Search not sent after 10 s, its agent done,', () {
    testWidgets('when you press Send again, '
        'then the server is sent it again as it was.', (tester) async {
      const words = 'B it is.';
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(motionLimit);

      await tester.tap(find.text('Send again'));
      await tester.pump();

      expect(backend.sent, [
        (ChatState.search.id, words),
        (ChatState.search.id, words),
      ]);
    });

    testWidgets('when you press Send again, '
        'then its line starts folding away.', (tester) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );
      await send(tester, words);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(motionLimit);
      final full = lineShown(tester, 'Send again');

      await tester.tap(find.text('Send again'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(lineShown(tester, 'Send again'), inExclusiveRange(0, full));
    });

    testWidgets('when you press Send again and 10 s pass, '
        'then its line says Not sent again.', (tester) async {
      const words = 'B it is.';
      await open(
        tester,
        Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        ChatState.search.id,
      );
      await send(tester, words);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(motionLimit);

      await tester.tap(find.text('Send again'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(motionLimit);

      expect(notSent, findsOneWidget);
    });

    testWidgets(
      'when you press Send again and the server refuses it, '
      "then its words come back to the composer, with why under the box in the server's words.",
      (tester) async {
        const words = 'B it is.';
        const refusal = Refused('The server is down.');
        final backend = Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        );
        await open(tester, backend, ChatState.search.id);
        await send(tester, words);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(motionLimit);

        backend.refusal = refusal;
        await tester.tap(find.text('Send again'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            box: written(tester),
            why: notSentUnderBox('The server is down.').evaluate().length,
          ),
          (box: words, why: 1),
        );
      },
    );

    testWidgets('when you press Send again and the server refuses it, '
        'then no bubble of it stays.', (tester) async {
      const words = 'B it is.';
      const refusal = Refused('The server is down.');
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(motionLimit);

      backend.refusal = refusal;
      await tester.tap(find.text('Send again'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(queue.inThread(words), findsNothing);
    });

    testWidgets('when the transcript records it after all, '
        'then it shows once, at full, with nothing said under it.', (
      tester,
    ) async {
      const words = 'B it is.';
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await open(tester, backend, ChatState.search.id);
      await send(tester, words);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(motionLimit);

      await land(tester, backend, ChatState.search.id, recorded('m1', words));
      await tester.pump(motionLimit);
      await tester.pump();

      expect(queue.inThread(words), findsOneWidget);
      expect(queue.groundColour(tester, words), Palette.light.me);
      expect(underBubble(tester, words), 0);
    });
  });

  group(
    "Given your message on its way to Design pages while its agent works, three paragraphs with a screenshot's marker after the second's first word, as Claude gives back a message with an image: its placeholder first, which the server takes out, the screenshot by the id the server keeps it by, and no blank line,",
    () {
      testWidgets('when its queued copy comes, '
          'then it shows once, with Queued under it.', (tester) async {
        final backend = await _sendWithImage(tester);

        await land(
          tester,
          backend,
          ChatState.designPages.id,
          _returned('live:q:1', queued: true),
        );
        await tester.pump(motionLimit);

        expect(bubblesWith('Third paragraph.'), findsOneWidget);
        expect(queuedLineWords, findsOneWidget);
      });

      testWidgets('when its queued copy comes, '
          'then its bubble still shows the screenshot.', (tester) async {
        final backend = await _sendWithImage(tester);

        await land(
          tester,
          backend,
          ChatState.designPages.id,
          _returned('live:q:1', queued: true),
        );
        await tester.pump(motionLimit);

        expect(
          imageOf(_screen, within: bubblesWith('Third paragraph.')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its queued copy comes, the agent takes it and 10 s pass, '
        'then it shows once.',
        (tester) async {
          final backend = await _sendWithImage(tester);

          await _takeIt(tester, backend);

          expect(bubblesWith('Third paragraph.'), findsOneWidget);
        },
      );

      testWidgets(
        'when its queued copy comes, the agent takes it and 10 s pass, '
        'then nothing says Not sent.',
        (tester) async {
          final backend = await _sendWithImage(tester);

          await _takeIt(tester, backend);

          expect(notSent, findsNothing);
        },
      );

      testWidgets(
        'when its queued copy comes, the agent takes it and 10 s pass, '
        'then its bubble still shows the screenshot.',
        (tester) async {
          final backend = await _sendWithImage(tester);

          await _takeIt(tester, backend);

          expect(
            imageOf(_screen, within: bubblesWith('Third paragraph.')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its queued copy comes, with fewer lines, '
          'then its bubble starts from its height on its way.', (tester) async {
        final backend = await _sendWithImage(tester);
        final onItsWay = groundOf(tester, 'Third paragraph.');

        await land(
          tester,
          backend,
          ChatState.designPages.id,
          _returned('live:q:1', queued: true),
        );
        final started = groundOf(tester, 'Third paragraph.');

        expect(started, moreOrLessEquals(onItsWay));
      });

      testWidgets(
        'when its queued copy comes, with fewer lines, '
        'then halfway through, its bubble stands between its height on its way and its height after.',
        (tester) async {
          final backend = await _sendWithImage(tester);
          final onItsWay = groundOf(tester, 'Third paragraph.');

          await land(
            tester,
            backend,
            ChatState.designPages.id,
            _returned('live:q:1', queued: true),
          );
          await tester.pump(midMotion);
          final halfway = groundOf(tester, 'Third paragraph.');
          await tester.pump(motionLimit);
          final after = groundOf(tester, 'Third paragraph.');

          expect(halfway, inExclusiveRange(after, onItsWay));
        },
      );

      testWidgets(
        'when its queued copy comes, with fewer lines, '
        'then its bubble stands at its height after within the motion limit.',
        (tester) async {
          final backend = await _sendWithImage(tester);

          await land(
            tester,
            backend,
            ChatState.designPages.id,
            _returned('live:q:1', queued: true),
          );
          await tester.pump(motionLimit);
          final atLimit = groundOf(tester, 'Third paragraph.');
          await tester.pump(motionLimit);
          final after = groundOf(tester, 'Third paragraph.');

          expect(atLimit, after);
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and your message on its way to Design pages while its agent works, three paragraphs with a screenshot's marker after the second's first word, "
    'when its queued copy comes with no blank line, '
    'then its bubble stands at its height after at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = await _sendWithImage(tester);

      await land(
        tester,
        backend,
        ChatState.designPages.id,
        _returned('live:q:1', queued: true),
      );
      final atOnce = groundOf(tester, 'Third paragraph.');
      await tester.pump(motionLimit);
      final after = groundOf(tester, 'Third paragraph.');

      expect(atOnce, after);
    },
  );

  testWidgets(
    "Given a Markdown code message of yours Not sent in Search, 'Use this:\\n\\n    run()', and a later one on its way with its words but not its indent or blank line, 'Use this:\\nrun()', "
    'when the later one reaches the transcript as you wrote it, '
    'then it takes its own place, and the code message stays Not sent.',
    (tester) async {
      const code = 'Use this:\n\n    run()';
      const plain = 'Use this:\nrun()';
      final backend = Unwritten(chats: ChatState.atRest);
      await open(tester, backend, ChatState.search.id);
      await send(tester, code);
      await tester.pump(const Duration(seconds: 10));
      await send(tester, plain);

      await land(tester, backend, ChatState.search.id, recorded('m:1', plain));
      await tester.pump(const Duration(seconds: 10));

      expect(yoursIn(tester, ChatState.search.id), [
        (code, true),
        (plain, null),
      ]);
    },
  );

  testWidgets(
    "Given two messages of yours in Search with the same words but their blank lines, 'First.\\n\\nSecond.' Not sent and 'First.\\n\\n\\nSecond.' on its way after it, "
    "when Claude's copy with no blank line, 'First.\\nSecond.', reaches the transcript, "
    "then it takes the later one's place, and the first stays Not sent.",
    (tester) async {
      final backend = Unwritten(chats: ChatState.atRest);
      await open(tester, backend, ChatState.search.id);
      await send(tester, 'First.\n\nSecond.');
      await tester.pump(const Duration(seconds: 10));
      await send(tester, 'First.\n\n\nSecond.');

      await land(
        tester,
        backend,
        ChatState.search.id,
        recorded('m:1', 'First.\nSecond.'),
      );
      await tester.pump(const Duration(seconds: 10));

      expect(yoursIn(tester, ChatState.search.id), [
        ('First.\n\nSecond.', true),
        ('First.\nSecond.', null),
      ]);
    },
  );

  group(
    "Given Search open with its agent done, and the server not caught up with it, as while it restarts,",
    () {
      late Unwritten backend;

      setUp(
        () => backend = Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      /// Opens Search on [backend], then tells the window the server isn't
      /// caught up with it.
      Future<void> openBehind(WidgetTester tester) async {
        await open(tester, backend, ChatState.search.id);
        backend.tellModels(ChatCaughtUp(ChatState.search.id, caughtUp: false));
        await deliver(tester);
      }

      testWidgets('when you send a message and 10 s pass, '
          'then nothing is said under it.', (tester) async {
        const words = 'B it is.';
        await openBehind(tester);

        await send(tester, words);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(motionLimit);

        expect(underBubble(tester, words), 0);
      });

      testWidgets(
        'when you send a message, 10 s pass, the server then catches up with Search, and 10 s more pass, '
        'then its line says Not sent and Send again.',
        (tester) async {
          const words = 'B it is.';
          await openBehind(tester);

          await send(tester, words);
          await tester.pump(const Duration(seconds: 10));
          backend.tellModels(ChatCaughtUp(ChatState.search.id, caughtUp: true));
          await deliver(tester);
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(notSent, findsOneWidget);
        },
      );

      testWidgets(
        'when you send a message, its answer lost on the way after the server typed it, and 10 s pass, '
        'then it stays on its way in the thread, with nothing said under it, and the composer stays empty.',
        (tester) async {
          const words = 'B it is.';
          await openBehind(tester);
          backend.refusal = lostAnswer;

          await send(tester, words);
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(
            (
              shown: queue.inThread(words).evaluate().length,
              under: underBubble(tester, words),
              box: written(tester),
            ),
            (shown: 1, under: 0.0, box: ''),
          );
        },
      );

      testWidgets(
        'when you send a message, its answer lost on the way after the server typed it, the server then catches up with Search, 10 s pass with no copy of it come, the server saying it typed it, and the transcript then records it as that send, '
        'then it shows once, with nothing said under it, the server typing it once.',
        (tester) async {
          const words = 'B it is.';
          await openBehind(tester);
          backend.refusal = lostAnswer;
          await send(tester, words);
          final sendId = backend.sendIds.single!;
          backend.fates[sendId] = const SendTyped('m1');
          backend.tellModels(ChatCaughtUp(ChatState.search.id, caughtUp: true));
          await deliver(tester);

          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);
          await land(
            tester,
            backend,
            ChatState.search.id,
            recorded('m1', words, sendId: sendId),
          );
          await tester.pump(motionLimit);

          expect(
            (
              shown: queue.inThread(words).evaluate().length,
              under: underBubble(tester, words),
              typed: backend.typed.map((each) => each.$2).join(' | '),
            ),
            (shown: 1, under: 0.0, typed: words),
          );
        },
      );

      testWidgets(
        'when you send a message the server never gets, its answer lost, the server then catches up with Search, you send another that the transcript records, and 10 s pass, '
        'then the first says Not sent, with Send again, under the second, which shows sent (A514).',
        (tester) async {
          const first = 'First request misses the server.';
          const second = 'Second request reaches the agent.';
          await openBehind(tester);
          backend.unreached = lostAnswer;
          await send(tester, first);
          backend.unreached = null;
          backend.tellModels(ChatCaughtUp(ChatState.search.id, caughtUp: true));
          await deliver(tester);

          await send(tester, second);
          await land(
            tester,
            backend,
            ChatState.search.id,
            recorded('m1', second),
          );
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(
            [
              for (final (text, notSent) in yoursIn(
                tester,
                ChatState.search.id,
              ))
                if (text == first || text == second)
                  '$text Not sent · $notSent',
              'Send again: ${find.text('Send again').evaluate().length}',
              'Typed: ${backend.typed.map((each) => each.$2).join(' | ')}',
            ],
            [
              '$second Not sent · null',
              '$first Not sent · true',
              'Send again: 1',
              'Typed: $second',
            ],
          );
        },
      );

      testWidgets(
        'when you send a message the server is slow to get, as a restart holds it up, the server then catches up with Search, you send another that the transcript records, the first\'s answer is then lost, nothing typed, and 10 s pass, '
        'then the first says Not sent, with Send again, under the second, which shows sent (A514).',
        (tester) async {
          const first = 'First request is held up.';
          const second = 'Second request reaches the agent.';
          final held = Completer<void>();
          await openBehind(tester);
          backend.holdNext = held;
          await send(tester, first);
          backend.tellModels(ChatCaughtUp(ChatState.search.id, caughtUp: true));
          await deliver(tester);

          await send(tester, second);
          await land(
            tester,
            backend,
            ChatState.search.id,
            recorded('m1', second),
          );
          held.completeError(lostAnswer);
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(
            [
              for (final (text, notSent) in yoursIn(
                tester,
                ChatState.search.id,
              ))
                if (text == first || text == second)
                  '$text Not sent · $notSent',
              'Send again: ${find.text('Send again').evaluate().length}',
              'Typed: ${backend.typed.map((each) => each.$2).join(' | ')}',
            ],
            [
              '$second Not sent · null',
              '$first Not sent · true',
              'Send again: 1',
              'Typed: $second',
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search open with its agent done, the models' stream listing it and dropping before its model came, as a restart cuts it short, "
    'when you send a message, its answer lost on the way, and 10 s pass, '
    'then nothing is said under it, with no Send again.',
    (tester) async {
      const words = 'B it is.';
      final backend = ModelsCutShort(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      )..refusal = lostAnswer;
      await open(tester, backend, ChatState.search.id);

      await send(tester, words);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(motionLimit);

      expect(
        (
          under: underBubble(tester, words),
          again: find.text('Send again').evaluate().length,
        ),
        (under: 0.0, again: 0),
      );
    },
  );

  group(
    'Given Search open with its agent done, and its answers lost on their way back, as to a restart,',
    () {
      late Unwritten backend;

      setUp(
        () => backend = Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        )..refusal = lostAnswer,
      );

      testWidgets(
        'when you send a message, '
        'then it stays on its way in the thread, and the composer stays empty.',
        (tester) async {
          const words = 'B it is.';
          await open(tester, backend, ChatState.search.id);

          await send(tester, words);
          await tester.pump(motionLimit);

          expect(
            (
              shown: queue.inThread(words).evaluate().length,
              box: written(tester),
            ),
            (shown: 1, box: ''),
          );
        },
      );

      testWidgets('when you send a message and 9 s pass, '
          'then nothing is said under it, with no Send again.', (tester) async {
        const words = 'B it is.';
        await open(tester, backend, ChatState.search.id);

        await send(tester, words);
        await tester.pump(const Duration(seconds: 9));
        await tester.pump(motionLimit);

        expect(
          (
            under: underBubble(tester, words),
            again: find.text('Send again').evaluate().length,
          ),
          (under: 0.0, again: 0),
        );
      });

      testWidgets(
        'when you send a message, 10 s pass, and Send again is pressed, '
        'then the server is sent it again with the id it first went with.',
        (tester) async {
          const words = 'B it is.';
          await open(tester, backend, ChatState.search.id);
          await send(tester, words);
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          await tester.tap(find.text('Send again'));
          await tester.pump();

          expect(
            (
              ids: backend.sendIds.length,
              same: backend.sendIds.toSet().length,
              given: backend.sendIds.first != null,
            ),
            (ids: 2, same: 1, given: true),
          );
        },
      );

      testWidgets(
        'when you send a message and 10 s pass, the server saying it typed it, '
        'then nothing is said under it, with no Send again.',
        (tester) async {
          const words = 'B it is.';
          await open(tester, backend, ChatState.search.id);
          await send(tester, words);
          backend.fates[backend.sendIds.single!] = const SendTyped('m1');

          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(
            (
              under: underBubble(tester, words),
              again: find.text('Send again').evaluate().length,
            ),
            (under: 0.0, again: 0),
          );
        },
      );

      testWidgets(
        'when you send a message and 10 s pass, the server saying it saved it, not typed yet, '
        'then nothing is said under it, with no Send again.',
        (tester) async {
          const words = 'B it is.';
          await open(tester, backend, ChatState.search.id);
          await send(tester, words);
          backend.fates[backend.sendIds.single!] = const SendSaved();

          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(
            (
              under: underBubble(tester, words),
              again: find.text('Send again').evaluate().length,
            ),
            (under: 0.0, again: 0),
          );
        },
      );

      testWidgets(
        'when you send a message, 10 s pass, the server saying it saved it, and the server then falls behind Search and catches up again, holding no record of it then, '
        'then its line says Not sent and Send again.',
        (tester) async {
          const words = 'B it is.';
          await open(tester, backend, ChatState.search.id);
          await send(tester, words);
          final sendId = backend.sendIds.single!;
          backend.fates[sendId] = const SendSaved();
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          backend.fates.remove(sendId);
          backend.tellModels(
            ChatCaughtUp(ChatState.search.id, caughtUp: false),
          );
          await deliver(tester);
          backend.tellModels(ChatCaughtUp(ChatState.search.id, caughtUp: true));
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(notSent, findsOneWidget);
        },
      );

      testWidgets(
        "when you send a message and 10 s pass, the server saying it refused it, 'Answer the card first.', "
        "then it leaves the thread, its words back in the composer, with why under the box in the server's words.",
        (tester) async {
          const words = 'B it is.';
          await open(tester, backend, ChatState.search.id);
          await send(tester, words);
          backend.fates[backend.sendIds.single!] = const SendRefused(
            'Answer the card first.',
          );

          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(
            (
              shown: queue.inThread(words).evaluate().length,
              box: written(tester),
              why: notSentUnderBox('Answer the card first.').evaluate().length,
            ),
            (shown: 0, box: words, why: 1),
          );
        },
      );

      testWidgets(
        'when you send a message and 10 s pass, the server holding no record of it, '
        'then its line says Not sent and Send again.',
        (tester) async {
          const words = 'B it is.';
          await open(tester, backend, ChatState.search.id);
          await send(tester, words);

          await tester.pump(const Duration(seconds: 10));
          await tester.pump(motionLimit);

          expect(notSent, findsOneWidget);
        },
      );
    },
  );

  group(
    'Given Search open with its agent done, and your message B it is. on its way, its send answered,',
    () {
      late Unwritten backend;

      setUp(
        () => backend = Unwritten(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      testWidgets(
        "when its copy comes as its send, in other words, 'B, it is!', "
        'then that copy takes its place.',
        (tester) async {
          await open(tester, backend, ChatState.search.id);
          await send(tester, 'B it is.');

          await land(
            tester,
            backend,
            ChatState.search.id,
            recorded('m1', 'B, it is!', sendId: backend.sendIds.single),
          );
          await tester.pump(motionLimit);

          expect(
            [
              for (final (text, notSent) in yoursIn(
                tester,
                ChatState.search.id,
              ))
                if (text == 'B it is.' || text == 'B, it is!')
                  '$text Not sent · $notSent',
            ],
            ['B, it is! Not sent · null'],
          );
        },
      );

      testWidgets(
        "when a copy with its very words comes as another send, as another window's, "
        'then yours stays on its way beside it.',
        (tester) async {
          await open(tester, backend, ChatState.search.id);
          await send(tester, 'B it is.');

          await land(
            tester,
            backend,
            ChatState.search.id,
            recorded('m1', 'B it is.', sendId: 'another-window-0'),
          );
          await tester.pump(motionLimit);

          expect(
            [
              for (final (text, notSent) in yoursIn(
                tester,
                ChatState.search.id,
              ))
                if (text == 'B it is.') 'Not sent · $notSent',
            ]..sort(),
            ['Not sent · false', 'Not sent · null'],
          );
        },
      );
    },
  );
}

/// The message A66's group sends as Claude gives it back, queued or taken.
const _back = 'First paragraph.\nSecond [image 1] paragraph.\nThird paragraph.';

/// The id the server keeps the group's screenshot by.
const _kept = '20261106T143100.000Z-search-dark.png';

/// The screenshot the group's message carries.
final _screen = searchScreen(dark: true);

/// The group's message as the transcript gives it back, by [id]: queued, or
/// taken, with the screenshot by the id the server keeps it by.
YourMessage _returned(String id, {bool queued = false}) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 31),
  text: _back,
  images: const [_kept],
  queued: queued,
);

/// Opens Design pages, writes its three paragraphs in the composer with the
/// screenshot's marker after the second's first word, and sends it.
Future<Unwritten> _sendWithImage(WidgetTester tester) async {
  final backend = Unwritten(
    chats: ChatState.chats,
    images: {(ChatState.designPages.id, _kept): _screen},
  );
  await open(tester, backend, ChatState.designPages.id);
  await writeInComposer(
    tester,
    'First paragraph.\n\nSecond paragraph.\n\nThird paragraph.',
  );
  waitInComposer(
    tester,
    ChatState.designPages.id,
    YourImage(name: 'search-dark.png', bytes: _screen),
    at: 'First paragraph.\n\nSecond'.length,
  );
  await tester.pump();
  await ctrlEnter(tester);
  await tester.pump();
  await tester.pump(motionLimit);
  return backend;
}

/// Lets the group's queued copy come, the agent take it, and 10 s pass.
Future<void> _takeIt(WidgetTester tester, Unwritten backend) async {
  await land(
    tester,
    backend,
    ChatState.designPages.id,
    _returned('live:q:1', queued: true),
  );
  backend.write(
    ChatState.designPages.id,
    [_returned('m:2')],
    gone: const ['live:q:1'],
  );
  await deliver(tester);
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(motionLimit);
}

/// How tall the ground of your bubble whose words hold [text] stands.
double groundOf(WidgetTester tester, String text) => tester
    .getSize(
      find.descendant(
        of: bubblesWith(text),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == Palette.light.me,
        ),
      ),
    )
    .height;

/// Your messages in [chat]'s thread, in its order: each one's words, and
/// whether it says Not sent, null for one not on its way.
List<(String, bool?)> yoursIn(WidgetTester tester, ChatId chat) => [
  for (final item in ProviderScope.containerOf(
    tester.element(find.byType(ThreadView)),
  ).read(threadProvider(chat)).items.whereType<YourMessage>())
    (item.text, item.sending?.notSent),
];

/// The bubbles of the open thread whose words hold [text].
Finder bubblesWith(String text) => find.ancestor(
  of: find.descendant(
    of: find.byType(ThreadView),
    matching: find.textContaining(text),
  ),
  matching: find.byType(BubbleView),
);
