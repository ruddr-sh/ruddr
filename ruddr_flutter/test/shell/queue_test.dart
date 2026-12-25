import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/first_click.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'live_line_test.dart' show clickLiveLine, inRun;

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// The ground of the bubble that holds [text]: the outermost of its grounds,
/// a mention's chip's inside it (A85).
Finder groundOf(String text) => find
    .descendant(
      of: find.ancestor(of: inThread(text), matching: find.byType(BubbleView)),
      matching: find.byType(DecoratedBox),
    )
    .first;

/// Where the message that holds [text] is drawn: your bubble, or the
/// agent's words on the page.
Rect bubbleRect(WidgetTester tester, String text) =>
    tester.getRect(messageOf(text));

/// How much of a message waiting in the agent's queue shows, its ground and
/// words alike: the shell page's `.pending .bubble`.
const queuedDim = .45;

/// [colour] as a message waiting in the agent's queue shows it.
Color dimmed(Color colour) => colour.withValues(alpha: colour.a * queuedDim);

/// [colour] as what [finder] finds in a bubble shows it, through each fade
/// between it and its bubble.
Color _asShown(WidgetTester tester, Finder finder, Color colour) {
  var shows = 1.0;
  tester.element(finder).visitAncestorElements((ancestor) {
    switch (ancestor.widget) {
      case Opacity(:final opacity):
        shows *= opacity;
      case FadeTransition(:final opacity):
        shows *= opacity.value;
      case BubbleView():
        return false;
    }
    return true;
  });
  return colour.withValues(alpha: colour.a * shows);
}

/// The colour the bubble that holds [text] is drawn on, as it shows.
Color groundColour(WidgetTester tester, String text) => _asShown(
  tester,
  groundOf(text),
  (tester.widget<DecoratedBox>(groundOf(text)).decoration as BoxDecoration)
      .color!,
);

/// The colour the words of the bubble that holds [text] are drawn in, as
/// they show.
Color wordsColour(WidgetTester tester, String text) {
  final words = find.descendant(
    of: inThread(text),
    matching: find.byType(RichText),
  );
  return _asShown(
    tester,
    words,
    tester.widget<RichText>(words).text.style!.color!,
  );
}

/// How tall the piece of the thread that holds [text] shows as it opens or
/// as what is under its bubble folds.
double shownOf(WidgetTester tester, String text) =>
    tester.getSize(foldAround(inThread(text))).height;

/// Opens [chat] and waits for its thread to come in and the chat to fade in.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Writes [text] in the composer and sends it with Ctrl+Enter.
Future<void> sendFromComposer(WidgetTester tester, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(Composer),
      matching: find.byType(EditableText),
    ),
    text,
  );
  await ctrlEnter(tester);
}

/// Your message to Design pages' agent, waiting in its queue.
YourMessage queued(String id, String text) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 30),
  text: text,
  queued: true,
);

/// Your message as the agent took it.
YourMessage taken(String id, String text) =>
    YourMessage(id: id, at: DateTime(2026, 11, 6, 14, 32), text: text);

/// Your queued message as Claude writes it once it took it mid-turn:
/// stamped when it was queued, 32 ms before its queued copy's time, as in
/// L176's probe.
YourMessage takenBeforeQueued(String id, String text) =>
    YourMessage(id: id, at: DateTime(2026, 11, 6, 14, 29, 59, 968), text: text);

/// What you asked Design pages' agent before it set to work.
YourMessage asked(String text) =>
    YourMessage(id: 'ask', at: DateTime(2026, 11, 6, 14, 10), text: text);

/// A call the agent made with Bash, at 14:12.
ToolCall bash(String id, String command) => ToolCall(
  id: id,
  at: DateTime(2026, 11, 6, 14, 12),
  name: 'Bash',
  summary: command,
);

/// A backend whose agents take a while to stop: the stop key is on record,
/// and what you queued stays queued.
class SlowStops extends FakeBackend {
  SlowStops({super.chats, super.threads});

  @override
  Future<void> interrupt(ChatId chat) async => interrupted.add(chat);
}

/// A backend that fails to press the stop key, as a server that is down
/// does.
class FailingStops extends FakeBackend {
  FailingStops({super.chats, super.threads});

  @override
  Future<void> interrupt(ChatId chat) async {
    interrupted.add(chat);
    throw StateError('The server is down.');
  }
}

void main() {
  group('Given Search open with its agent done,', () {
    testWidgets('when you send a message, '
        'then it goes in at once, not queued.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await sendFromComposer(tester, 'B it is.');
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(find.textContaining('Queued'), findsNothing);
      expect(groundColour(tester, 'B it is.'), Palette.light.me);
    });

    testWidgets('when you send a message, '
        'then it ends the thread, under the agent\'s reply.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await sendFromComposer(tester, 'B it is.');
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(
        bubbleRect(tester, 'B it is.').top,
        greaterThan(bubbleRect(tester, ChatState.searchReply).bottom),
      );
    });
  });

  group('Given Design pages open while its agent works,', () {
    testWidgets('when you send a message, '
        'then it goes straight to the agent.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await sendFromComposer(tester, 'And the same in dark theme.');
      await tester.pump();

      expect(backend.sent, [
        (ChatState.designPages.id, 'And the same in dark theme.'),
      ]);
    });

    testWidgets('when you send a message, '
        'then it waits dimmed, Queued with Interrupt and send under it.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await sendFromComposer(tester, 'And the same in dark theme.');
      await deliver(tester);
      await tester.pump(motionLimit);

      final bubble = bubbleRect(tester, 'And the same in dark theme.');
      expect(
        groundColour(tester, 'And the same in dark theme.'),
        dimmed(Palette.light.me),
      );
      expect(queuedLineWords, findsOneWidget);
      expect(
        tester.getRect(find.text('Interrupt and send')).top,
        greaterThanOrEqualTo(bubble.bottom),
      );
    });

    testWidgets(
      'when you send a message on the desktop, '
      'then the line under it reads Queued (↑ to edit) · Interrupt and send (Ctrl+Enter).',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [asked('Draw the Projects view.')],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        await sendFromComposer(tester, 'And the same in dark theme.');
        await deliver(tester);
        await tester.pump(motionLimit);

        // Interrupt and send, a link, stands in the line as one placeholder.
        expect(
          find.text('Queued (↑ to edit) · \u{FFFC} (Ctrl+Enter)'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you send a message, the agent goes on, and you open its run from the line of what it does now, '
      'then your message waits at the end.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [asked('Draw the Projects view.')],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        await sendFromComposer(tester, 'And the same in dark theme.');
        await deliver(tester);

        backend.write(ChatState.designPages.id, [bash('ls', 'cmdr agent ls')]);
        await deliver(tester);
        await tester.pump(motionLimit);
        await clickLiveLine(tester);

        expect(
          bubbleRect(tester, 'And the same in dark theme.').top,
          greaterThan(tester.getRect(inRun('cmdr agent ls')).bottom),
        );
      },
    );

    testWidgets('when you send a message and tap Interrupt and send, '
        'then the agent\'s stop key is pressed.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await sendFromComposer(tester, 'And the same in dark theme.');
      await deliver(tester);
      await tester.pump(motionLimit);

      await tester.tap(find.text('Interrupt and send'));
      await tester.pump();

      expect(backend.interrupted, [ChatState.designPages.id]);
    });
  });

  testWidgets(
    'Given an agent at work whose run of four calls ends the thread, opened from the line of what it does now, '
    'when you queue a message, '
    'then the run still shows its four lines.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            bash('ls', 'cmdr agent ls'),
            bash('start', 'cmdr agent start prototyper'),
            bash('send', 'cmdr agent send prototyper'),
            bash('status', 'cmdr agent status prototyper'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await clickLiveLine(tester);

      await sendFromComposer(tester, 'And the same in dark theme.');
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(inRun('cmdr agent ls'), findsOneWidget);
      expect(inRun('cmdr agent start prototyper'), findsOneWidget);
      expect(inRun('cmdr agent send prototyper'), findsOneWidget);
      expect(inRun('cmdr agent status prototyper'), findsOneWidget);
    },
  );

  testWidgets('Given your message queued in Design pages before you open it, '
      'when the chat opens, '
      'then the message waits queued at the end.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          asked('Draw the Projects view.'),
          queued('live:q:1', 'And the same in dark theme.'),
        ],
      },
    );
    await pumpApp(tester, backend: backend);

    await showChat(tester, ChatState.designPages.id);

    expect(queuedLineWords, findsOneWidget);
    expect(
      bubbleRect(tester, 'And the same in dark theme.').top,
      greaterThan(bubbleRect(tester, 'Draw the Projects view.').bottom),
    );
  });

  group('Given your message queued in Design pages,', () {
    testWidgets('when the agent takes it, '
        'then it shows in full at once, without opening in again.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      backend.write(ChatState.designPages.id, [
        queued('live:q:1', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);

      backend.write(
        ChatState.designPages.id,
        [taken('m:1', 'And the same in dark theme.')],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      final first = shownOf(tester, 'And the same in dark theme.');
      await tester.pump(motionLimit);
      final full = shownOf(tester, 'And the same in dark theme.');

      expect(first, greaterThanOrEqualTo(full));
    });

    testWidgets('when the agent takes it, '
        'then Queued starts folding away as it comes up to full.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      backend.write(ChatState.designPages.id, [
        queued('live:q:1', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      final line = tester
          .getSize(
            find
                .ancestor(
                  of: find.text('Interrupt and send'),
                  matching: find.bySubtype<SizeTransition>(),
                )
                .first,
          )
          .height;

      backend.write(
        ChatState.designPages.id,
        [taken('m:1', 'And the same in dark theme.')],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(midMotion);

      final folding = tester
          .getSize(
            find
                .ancestor(
                  of: find.text('Interrupt and send'),
                  matching: find.bySubtype<SizeTransition>(),
                )
                .first,
          )
          .height;
      expect(folding, inExclusiveRange(0, line));
      expect(
        groundColour(tester, 'And the same in dark theme.').a,
        inExclusiveRange(0, Palette.light.me.a),
      );
    });

    testWidgets('when the agent takes it, '
        'then within motion.md\'s limit Queued is gone and it shows in full.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      backend.write(ChatState.designPages.id, [
        queued('live:q:1', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);

      backend.write(
        ChatState.designPages.id,
        [taken('m:1', 'And the same in dark theme.')],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(find.textContaining('Queued'), findsNothing);
      expect(
        groundColour(tester, 'And the same in dark theme.'),
        Palette.light.me,
      );
    });

    testWidgets(
      'when the agent takes it in one change and its message comes in the next, '
      'then the message shows in full at once.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [asked('Draw the Projects view.')],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [
          queued('live:q:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);

        backend.write(ChatState.designPages.id, const [], gone: ['live:q:1']);
        await deliver(tester);
        backend.write(ChatState.designPages.id, [
          taken('m:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        final first = shownOf(tester, 'And the same in dark theme.');
        await tester.pump(motionLimit);
        final full = shownOf(tester, 'And the same in dark theme.');

        expect(first, greaterThanOrEqualTo(full));
      },
    );

    testWidgets(
      'when the agent takes it mid-turn in one change and its message, stamped 32 ms before it was queued, comes in the next, '
      'then it shows once, with no Queued.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [asked('Draw the Projects view.')],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [
          queued('live:q:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);

        backend.write(ChatState.designPages.id, const [], gone: ['live:q:1']);
        await deliver(tester);
        backend.write(ChatState.designPages.id, [
          takenBeforeQueued('m:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(inThread('And the same in dark theme.'), findsOneWidget);
        expect(find.textContaining('Queued'), findsNothing);
      },
    );

    testWidgets(
      'when the agent takes it mid-turn and its message, stamped 32 ms before it was queued, comes in the same change, '
      'then it shows once, with no Queued.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [asked('Draw the Projects view.')],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [
          queued('live:q:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);

        backend.write(
          ChatState.designPages.id,
          [takenBeforeQueued('m:1', 'And the same in dark theme.')],
          gone: ['live:q:1'],
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(inThread('And the same in dark theme.'), findsOneWidget);
        expect(find.textContaining('Queued'), findsNothing);
      },
    );

    testWidgets(
      'when its message, stamped 32 ms before it was queued, comes before the agent takes it, '
      'then it shows once, with no Queued.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [asked('Draw the Projects view.')],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [
          queued('live:q:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);

        backend.write(ChatState.designPages.id, [
          takenBeforeQueued('m:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        backend.write(ChatState.designPages.id, const [], gone: ['live:q:1']);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(inThread('And the same in dark theme.'), findsOneWidget);
        expect(find.textContaining('Queued'), findsNothing);
      },
    );

    testWidgets(
      'when a message of yours with its words, stamped 2 s before it was queued, comes, '
      'then it stays queued beside that one.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [asked('Draw the Projects view.')],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [
          queued('live:q:1', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);

        backend.write(ChatState.designPages.id, [
          YourMessage(
            id: 'm:0',
            at: DateTime(2026, 11, 6, 14, 29, 58),
            text: 'And the same in dark theme.',
          ),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(inThread('And the same in dark theme.'), findsNWidgets(2));
        expect(find.textContaining('Queued'), findsOneWidget);
      },
    );

    testWidgets('when the agent takes it and you later send the same words, '
        'then those open in as a message of their own.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      backend.write(ChatState.designPages.id, [
        queued('live:q:1', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      backend.write(
        ChatState.designPages.id,
        [taken('m:1', 'And the same in dark theme.')],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      backend.write(ChatState.designPages.id, [
        taken('m:2', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.pump(midMotion);

      final copies = inThread('And the same in dark theme.');
      // The newer of the two is drawn lower.
      final newer =
          tester.getTopLeft(copies.first).dy > tester.getTopLeft(copies.last).dy
          ? copies.first
          : copies.last;
      final entry = foldAround(newer);
      final shown = tester.getSize(entry).height;
      await tester.pump(motionLimit);
      final full = tester.getSize(entry).height;

      expect(shown, inExclusiveRange(0, full));
    });
  });

  group(
    'Given your message queued in Design pages, whose agent is slow to stop,',
    () {
      testWidgets('when you tap Interrupt and send twice, half a second apart, '
          'then the stop key is pressed each time.', (tester) async {
        final backend = SlowStops(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              queued('live:q:1', 'And the same in dark theme.'),
            ],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        await tester.tap(find.text('Interrupt and send'));
        await tester.pump();
        await tester.pump(Clicks.within);
        await tester.tap(find.text('Interrupt and send'));
        await tester.pump();

        expect(backend.interrupted, [
          ChatState.designPages.id,
          ChatState.designPages.id,
        ]);
      });

      testWidgets(
        'when you tap Interrupt and send and the agent takes it, '
        'then half a second later a message queued after it can press the stop key again.',
        (tester) async {
          final backend = SlowStops(
            chats: ChatState.chats,
            threads: {
              ChatState.designPages.id: [
                asked('Draw the Projects view.'),
                queued('live:q:1', 'And the same in dark theme.'),
              ],
            },
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await tester.tap(find.text('Interrupt and send'));
          await tester.pump();

          backend.write(
            ChatState.designPages.id,
            [
              taken('m:1', 'And the same in dark theme.'),
              queued('live:q:2', 'Then the phone width.'),
            ],
            gone: ['live:q:1'],
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump(Clicks.within);
          await tester.tap(find.text('Interrupt and send'));
          await tester.pump();

          expect(backend.interrupted, [
            ChatState.designPages.id,
            ChatState.designPages.id,
          ]);
        },
      );

      testWidgets(
        'when you tap Interrupt and send and return from a new chat to tap it again, '
        'then the stop key is pressed each time.',
        (tester) async {
          final backend = SlowStops(
            chats: ChatState.chats,
            threads: {
              ChatState.designPages.id: [
                asked('Draw the Projects view.'),
                queued('live:q:1', 'And the same in dark theme.'),
              ],
            },
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await tester.tap(find.text('Interrupt and send'));
          await tester.pump();
          await tapPlus(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          await showChat(tester, ChatState.designPages.id);
          await tester.tap(find.text('Interrupt and send'));
          await tester.pump();

          expect(backend.interrupted, [
            ChatState.designPages.id,
            ChatState.designPages.id,
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given two messages queued in Design pages, whose agent is slow to stop, '
    'when you tap the Interrupt and send of each, '
    'then the stop key is pressed for each.',
    (tester) async {
      final backend = SlowStops(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            queued('live:q:1', 'And the same in dark theme.'),
            queued('live:q:2', 'Then the phone width.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await tester.tap(find.text('Interrupt and send').first);
      await tester.pump();
      await tester.tap(find.text('Interrupt and send').last);
      await tester.pump();

      expect(backend.interrupted, [
        ChatState.designPages.id,
        ChatState.designPages.id,
      ]);
    },
  );

  group(
    'Given your message queued in Design pages, and a server that fails to press the stop key,',
    () {
      testWidgets('when you tap Interrupt and send, '
          'then the failure is reported.', (tester) async {
        final backend = FailingStops(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              queued('live:q:1', 'And the same in dark theme.'),
            ],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        await tester.tap(find.text('Interrupt and send'));
        await tester.pump();

        expect(tester.takeException(), isA<StateError>());
      });

      testWidgets('when you tap Interrupt and send twice, half a second apart, '
          'then the stop key is tried each time.', (tester) async {
        final backend = FailingStops(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              queued('live:q:1', 'And the same in dark theme.'),
            ],
          },
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        await tester.tap(find.text('Interrupt and send'));
        await tester.pump();
        tester.takeException();
        await tester.pump(Clicks.within);
        await tester.tap(find.text('Interrupt and send'));
        await tester.pump();
        tester.takeException();

        expect(backend.interrupted, [
          ChatState.designPages.id,
          ChatState.designPages.id,
        ]);
      });
    },
  );

  testWidgets('Given reduced motion and your message queued in Design pages, '
      'when the agent takes it, '
      'then the next frame shows it in full without Queued.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          asked('Draw the Projects view.'),
          queued('live:q:1', 'And the same in dark theme.'),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.write(
      ChatState.designPages.id,
      [taken('m:1', 'And the same in dark theme.')],
      gone: ['live:q:1'],
    );
    await deliver(tester);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(find.textContaining('Queued'), findsNothing);
    expect(
      groundColour(tester, 'And the same in dark theme.'),
      Palette.light.me,
    );
  });
}
