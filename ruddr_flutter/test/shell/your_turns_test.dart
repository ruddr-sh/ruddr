import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'from_agents_test.dart' show faceOf, lineOf, openSearch, tapLine;
import 'queue_test.dart' show inThread;

/// A backend that holds every page before the newest until [bringOlder].
class HeldOlderPages extends FakeBackend {
  HeldOlderPages({super.chats, super.threads, super.pageSize});

  final _older = Completer<void>();

  /// Lets the pages before the newest come in.
  void bringOlder() => _older.complete();

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (before != null) await _older.future;
    return super.page(chat, before: before);
  }
}

/// The bubble that holds [text], in or out of the view.
Finder bubbleOf(String text) => find.ancestor(
  of: find.descendant(
    of: find.byType(ThreadView),
    matching: find.text(text, skipOffstage: false),
    skipOffstage: false,
  ),
  matching: find.byType(BubbleView, skipOffstage: false),
);

/// The reviewer's mail after the agent's reply to you, which starts a turn
/// you didn't start.
final reviewerMail = FromAgent(
  id: 'mail',
  at: DateTime(2026, 11, 6, 14, 40),
  text: 'approved: B, with no history too.',
  terminal: 't12',
  name: 'reviewer',
);

void main() {
  group(
    'Given Search open on a turn the reviewer\'s mail started after the agent\'s reply to you, in which the agent writes words and messages the prototyper after them,',
    () {
      final words = AgentMessage(
        id: 'words',
        at: DateTime(2026, 11, 6, 14, 41),
        text:
            '**B** holds with no history: the field stays under the thumb.\n'
            '\n'
            'The prototyper captures it next, at both widths.',
      );
      final thread = [
        ...ChatState.searchThread,
        reviewerMail,
        words,
        TeamCall(
          id: 'send',
          at: DateTime(2026, 11, 6, 14, 41),
          kind: TeamCallKind.sent,
          text: 'Capture B with no search history, both widths.',
          toName: 'prototyper',
        ),
      ];

      testWidgets(
        'when you open its run, '
        'then the agent\'s words are a line of it, their first line read as text.',
        (tester) async {
          await openSearch(tester, thread, chats: ChatState.atRest);

          await tapLine(tester, 'To prototyper');

          expect(
            lineOf('B holds with no history: the field stays under the thumb.'),
            findsOneWidget,
          );
          expect(
            bubbleOf(
              'B holds with no history: the field stays under the thumb.',
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        'when you open its run, '
        'then the words\' line leads with Search\'s face in its project\'s colours, with no arrow.',
        (tester) async {
          await openSearch(tester, thread, chats: ChatState.atRest);

          await tapLine(tester, 'To prototyper');

          const first =
              'B holds with no history: the field stays under the thumb.';
          final face = faceOf(tester, first);
          final arrows = find.descendant(
            of: lineOf(first),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Glyph &&
                  (widget.data == Glyphs.messageIn ||
                      widget.data == Glyphs.messageOut),
            ),
          );
          expect(
            (face.seed, face.colors),
            (ChatState.search.avatarSeed, AvatarPalettes.larch),
          );
          expect(arrows, findsNothing);
        },
      );

      testWidgets('when you open its run and click the words\' line, '
          'then their whole words show under it, as written.', (tester) async {
        await openSearch(tester, thread, chats: ChatState.atRest);
        await tapLine(tester, 'To prototyper');

        await tapLine(
          tester,
          'B holds with no history: the field stays under the thumb.',
        );

        final whole = inThread(
          '**B** holds with no history: the field stays under the thumb.\n'
          '\n'
          'The prototyper captures it next, at both widths.',
        );
        expect(
          tester.getRect(whole).top,
          greaterThan(
            tester
                .getRect(
                  inThread(
                    'B holds with no history: the field stays under the thumb.',
                  ),
                )
                .bottom,
          ),
        );
      });

      testWidgets('when it opens, '
          'then the agent\'s reply to you stays a bubble.', (tester) async {
        await openSearch(tester, thread, chats: ChatState.atRest);

        expect(bubbleOf(ChatState.searchReply), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given Search open on a turn the reviewer\'s mail started after the agent\'s reply to you, which ends on the agent\'s words, '
    'when it opens, '
    'then its run rests on the words\' line, its chevron before Search\'s face.',
    (tester) async {
      final thread = [
        ...ChatState.searchThread,
        reviewerMail,
        AgentMessage(
          id: 'words',
          at: DateTime(2026, 11, 6, 14, 41),
          text: 'B holds with no history.',
        ),
      ];

      await openSearch(tester, thread, chats: ChatState.atRest);

      final line = lineOf('B holds with no history.');
      expect(tester.widget<InfoLineRow>(line).glyph, Glyphs.chevronRight);
      expect(
        faceOf(tester, 'B holds with no history.').seed,
        ChatState.search.avatarSeed,
      );
    },
  );

  testWidgets(
    'Given Search\'s whole thread, which the reviewer\'s mail opens, and the agent\'s words after it, '
    'when it opens, '
    'then the words are a line of the mail\'s run.',
    (tester) async {
      final thread = [
        reviewerMail,
        AgentMessage(
          id: 'words',
          at: DateTime(2026, 11, 6, 14, 41),
          text: 'B holds with no history.',
        ),
      ];

      await openSearch(tester, thread, chats: ChatState.atRest);

      expect(lineOf('B holds with no history.'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search at work on a turn the reviewer\'s mail started after the agent\'s reply to you, '
    'when the agent\'s words arrive, '
    'then they pass by in its run as a line.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.search.id
                ? chat.copyWith(state: AgentState.working)
                : chat,
        ],
        threads: {
          ChatState.search.id: [...ChatState.searchThread, reviewerMail],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'words',
          at: DateTime(2026, 11, 6, 14, 41),
          text: 'B holds with no history.',
        ),
      ]);
      await deliver(tester);
      // Search's avatar moves while it works, so the arrival's motion is
      // waited out rather than settled.
      await tester.pump(motionLimit);
      await tester.pump();

      expect(lineOf('B holds with no history.'), findsOneWidget);
      expect(bubbleOf('B holds with no history.'), findsNothing);
    },
  );

  group(
    'Given Search open on a turn the reviewer\'s mail started, the agent\'s reply to you before it on a page not read yet,',
    () {
      // Pages of two: the newest holds the mail and the words, the one before
      // it your message and the agent's reply.
      final thread = <ThreadItem>[
        YourMessage(
          id: 'ask',
          at: DateTime(2026, 11, 6, 14, 10),
          text: 'Next: the empty state for Search.',
        ),
        AgentMessage(
          id: 'reply',
          at: DateTime(2026, 11, 6, 14, 29),
          text: 'Two layouts are ready.',
        ),
        reviewerMail,
        AgentMessage(
          id: 'words',
          at: DateTime(2026, 11, 6, 14, 41),
          text: 'B holds with no history.',
        ),
      ];

      testWidgets('when it opens, '
          'then the agent\'s words are a bubble.', (tester) async {
        await pumpApp(
          tester,
          backend: HeldOlderPages(
            chats: ChatState.atRest,
            threads: {ChatState.search.id: thread},
            pageSize: 2,
          ),
        );

        await showChat(tester, ChatState.search.id);

        expect(bubbleOf('B holds with no history.'), findsOneWidget);
      });

      testWidgets('when the page before comes in, '
          'then the agent\'s words become a line of the mail\'s run.', (
        tester,
      ) async {
        final backend = HeldOlderPages(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: thread},
          pageSize: 2,
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        backend.bringOlder();
        await settle(tester);

        expect(lineOf('B holds with no history.'), findsOneWidget);
      });
    },
  );
}
