import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/thread_pages.dart';
import 'decision_card_test.dart' show showChatOn, showPhoneChatOn;
import 'from_agents_test.dart' show faceOf, lineOf, openSearch, tapLine;
import 'live_line_test.dart' show clickLiveLine;
import 'queue_test.dart' show inThread;

/// A backend that brings the newest page and the [comes] pages before it,
/// and holds every page before those.
class HeldOlderPages extends FakeBackend {
  HeldOlderPages({super.chats, super.threads, super.pageSize, this.comes = 0});

  /// How many pages before the newest come.
  final int comes;

  var _came = 0;
  final _held = Completer<void>();

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (before != null && _came++ >= comes) await _held.future;
    return super.page(chat, before: before);
  }
}

/// Search's thread after your message and the agent's reply to it: a turn
/// the implementer's mail started, in eight steps of a call and the agent's
/// words on it, the last ending the thread.
final implementersTurn = <ThreadItem>[
  YourMessage(
    id: 'ask',
    at: DateTime(2026, 11, 6, 13),
    text: 'Next: A35, then its review.',
  ),
  AgentMessage(
    id: 'reply',
    at: DateTime(2026, 11, 6, 13, 1),
    text: 'A35 goes to the light implementer now.',
  ),
  FromAgent(
    id: 'mail',
    at: DateTime(2026, 11, 6, 13, 5),
    text: "done: A35 ready, with the reviewer's blocker 1 fixed.",
    terminal: 't14',
    name: 'light-implementer',
  ),
  for (var step = 0; step < 8; step++) ...[
    ToolCall(
      id: 'call-$step',
      at: DateTime(2026, 11, 6, 13, 6 + 2 * step),
      name: 'Bash',
      summary: 'git apply --check .ruddr/scratch/light/a35.patch',
    ),
    AgentMessage(
      id: 'words-$step',
      at: DateTime(2026, 11, 6, 13, 7 + 2 * step),
      text:
          'Step $step: the patch applies on 7e618d0.\n'
          '\n'
          "Next, its captures beside the page's drawings.",
    ),
  ],
];

/// The words drawn lowest in the open chat's thread, in view, if any.
String? footOf(WidgetTester tester) {
  final view = tester.getRect(find.byType(ThreadView));
  RenderParagraph? lowest;
  var bottom = double.negativeInfinity;
  for (final element
      in find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.byType(RichText),
          )
          .evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    if (!paragraph.attached || !paragraph.hasSize) continue;
    final rect = MatrixUtils.transformRect(
      paragraph.getTransformTo(null),
      Offset.zero & paragraph.size,
    );
    if (rect.top < view.top || rect.bottom > view.bottom + .5) continue;
    if (rect.bottom > bottom) {
      bottom = rect.bottom;
      lowest = paragraph;
    }
  }
  return lowest?.text.toPlainText();
}

/// Opens [chat], lets a second of the screen's frames come, and returns the
/// words at the thread's foot each time they changed, once they show.
Future<List<String>> feetAsItOpens(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  final feet = <String>[];
  for (var frame = 0; frame < 60; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (footOf(tester) case final foot? when foot != feet.lastOrNull) {
      feet.add(foot);
    }
  }
  await settle(tester);
  return feet;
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
    "Given a coordinator's chat whose last turn a note of yours began, with a call and words the server says are to you at its end,",
    () {
      final thread = [
        ...ChatState.searchThread,
        reviewerMail,
        AgentMessage(
          id: 'words',
          at: DateTime(2026, 11, 6, 14, 41),
          text: 'B lands next.',
        ),
        ToolCall(
          id: 'reply',
          at: DateTime(2026, 11, 6, 14, 51),
          name: 'Bash',
          summary: 'ruddr note reply harbor-review/n3',
        ),
        AgentMessage(
          id: 'warning',
          at: DateTime(2026, 11, 6, 14, 52),
          text: 'Two drafts still have the old wording.',
          toYou: true,
        ),
      ];

      testWidgets('when it opens, '
          'then those words stand open, a bubble (S941).', (tester) async {
        await openSearch(tester, thread, chats: ChatState.atRest);

        expect(
          bubbleOf('Two drafts still have the old wording.'),
          findsOneWidget,
        );
      });

      testWidgets(
        "when it opens, then the coordinator's words before them stay in its run (S941).",
        (tester) async {
          await openSearch(tester, thread, chats: ChatState.atRest);

          expect(bubbleOf('B lands next.'), findsNothing);
        },
      );
    },
  );

  group(
    "Given a coordinator's chat whose last turn the reviewer's mail started, "
    "and issue #5 started in it with the words its box came with, which the coordinator answers with its plan,",
    () {
      final thread = [
        ...ChatState.searchThread,
        reviewerMail,
        AgentMessage(
          id: 'words',
          at: DateTime(2026, 11, 6, 14, 41),
          text: 'B lands next.',
        ),
        YourAsk(id: 'ask', at: DateTime(2026, 11, 6, 14, 50)),
        ToolCall(
          id: 'read',
          at: DateTime(2026, 11, 6, 14, 51),
          name: 'Bash',
          summary: 'gh issue view 5',
        ),
        AgentMessage(
          id: 'plan',
          at: DateTime(2026, 11, 6, 14, 52),
          text: 'My plan is to keep the bookings on one page.',
        ),
      ];

      testWidgets('when it opens, '
          'then the plan stands open, a bubble (S900).', (tester) async {
        await openSearch(tester, thread, chats: ChatState.atRest);

        expect(
          bubbleOf('My plan is to keep the bookings on one page.'),
          findsOneWidget,
        );
      });

      testWidgets(
        "when it opens, then the coordinator's words on the mail stay in its run (S900).",
        (tester) async {
          await openSearch(tester, thread, chats: ChatState.atRest);

          expect(bubbleOf('B lands next.'), findsNothing);
        },
      );
    },
  );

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

      // The whole words start where the line's quote stood, which no longer
      // shows above them (A344).
      testWidgets(
        'when you open its run and click the words\' line, '
        'then their whole words show in its place, from their first line on.',
        (tester) async {
          await openSearch(tester, thread, chats: ChatState.atRest);
          await tapLine(tester, 'To prototyper');

          await tapLine(
            tester,
            'B holds with no history: the field stays under the thumb.',
          );

          final first = inThread(
            'B holds with no history: the field stays under the thumb.',
          );
          final rest = inThread(
            'The prototyper captures it next, at both widths.',
          );
          expect(
            tester.getRect(rest).top,
            greaterThanOrEqualTo(tester.getRect(first).bottom),
          );
        },
      );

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
    'when the agent\'s words arrive and the line of what it does now is clicked, '
    'then they show in its run as a line.',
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
      await clickLiveLine(tester);

      expect(lineOf('B holds with no history.'), findsOneWidget);
      expect(bubbleOf('B holds with no history.'), findsNothing);
    },
  );

  group(
    'Given Search\'s newest page of ten in the middle of a turn the implementer\'s mail started, the mail on the page before it, each page 80 ms late,',
    () {
      testWidgets(
        'when the chat opens on the desktop, '
        'then the words at the thread\'s foot are the same from the first frame that draws them.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: LatePages(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: implementersTurn},
              pageSize: 10,
              late: const Duration(milliseconds: 80),
            ),
            frame: FakeFrame(),
          );

          final feet = await feetAsItOpens(tester, ChatState.search.id);

          expect(feet, ['Step 7: the patch applies on 7e618d0.']);
        },
      );

      testWidgets(
        'when the chat opens on the phone, '
        'then the words at the thread\'s foot are the same from the first frame that draws them.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: LatePages(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: implementersTurn},
              pageSize: 10,
              late: const Duration(milliseconds: 80),
            ),
          );

          final feet = await feetAsItOpens(tester, ChatState.search.id);

          expect(feet, ['Step 7: the patch applies on 7e618d0.']);
        },
      );
    },
  );

  group(
    'Given Search at work, its newest page of ten in the middle of a turn the implementer\'s mail started, the page before it held, your message queued and an Allow? waiting,',
    () {
      final chats = [
        for (final chat in ChatState.atRest)
          chat.id == ChatState.search.id
              ? chat.copyWith(
                  state: AgentState.working,
                  approvals: [
                    Approval(
                      id: 'push-light',
                      summary: 'git push origin light',
                      requestedAt: DateTime(2026, 11, 6, 13, 30),
                      tool: 'Bash',
                    ),
                  ],
                )
              : chat,
      ];
      final thread = [
        ...implementersTurn,
        YourMessage(
          id: 'queued',
          at: DateTime(2026, 11, 6, 13, 31),
          text: 'Then L22.',
          queued: true,
        ),
      ];

      testWidgets('when the chat opens, '
          'then your queued message shows.', (tester) async {
        await pumpApp(
          tester,
          backend: HeldOlderPages(
            chats: chats,
            threads: {ChatState.search.id: thread},
            pageSize: 10,
          ),
        );

        await showChat(tester, ChatState.search.id);

        expect(bubbleOf('Then L22.'), findsOneWidget);
      });

      testWidgets('when the chat opens, '
          'then the Allow? shows.', (tester) async {
        await pumpApp(
          tester,
          backend: HeldOlderPages(
            chats: chats,
            threads: {ChatState.search.id: thread},
            pageSize: 10,
          ),
        );

        await showChat(tester, ChatState.search.id);

        expect(inThread('git push origin light'), findsOneWidget);
      });

      testWidgets('when the chat opens, '
          'then the line of what the agent does now shows.', (tester) async {
        await pumpApp(
          tester,
          backend: HeldOlderPages(
            chats: chats,
            threads: {ChatState.search.id: thread},
            pageSize: 10,
          ),
        );

        await showChat(tester, ChatState.search.id);

        expect(
          find.descendant(
            of: find.byType(ThreadView),
            matching: find.byType(LiveLine),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Design pages at rest after P8's card, the prototyper's mail and the coordinator's words on it, your note on P8 typed in after those words, and the coordinator's reply in P8's thread with its words on it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id: [
              ...DecisionsPage.designPagesCardThread,
              ...DecisionsPage.presetsTurn,
              DecisionsPage.p8NoteLine,
              ...DecisionsPage.repliedTurn,
            ],
          },
        ),
      );

      testWidgets(
        'when the chat shows on the desktop, '
        "then its run rests on the coordinator's words, a line led by Design pages' face.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          const words = DecisionsPage.repliedWords;
          expect(
            tester.widget<InfoLineRow>(lineOf(words)).glyph,
            Glyphs.chevronRight,
          );
          expect(
            faceOf(tester, words).seed,
            DecisionsPage.designPages.avatarSeed,
          );
        },
      );

      testWidgets(
        'when the chat shows on the phone, '
        "then its run rests on the coordinator's words, a line led by Design pages' face.",
        (tester) async {
          await showPhoneChatOn(tester, backend, DecisionsPage.designPages.id);

          const words = DecisionsPage.repliedWords;
          expect(
            tester.widget<InfoLineRow>(lineOf(words)).glyph,
            Glyphs.chevronRight,
          );
          expect(
            faceOf(tester, words).seed,
            DecisionsPage.designPages.avatarSeed,
          );
        },
      );

      testWidgets('when you open its run, '
          "then your note's line is a line of it.", (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        await tapLine(tester, DecisionsPage.repliedWords);

        final run = find.ancestor(
          of: lineOf(DecisionsPage.repliedWords),
          matching: find.byType(InfoRun),
        );
        expect(
          find.descendant(
            of: run,
            matching: lineOf('Your note on Shell P8 · A'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when the next member's mail and the coordinator's words on it arrive as it works, and the line of what it does now is clicked, "
        "then they show in the run of its words on your note.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          backend.chats = [
            for (final chat in DecisionsPage.chats)
              chat.id == DecisionsPage.designPages.id
                  ? chat.copyWith(state: AgentState.working)
                  : chat,
          ];
          backend.write(DecisionsPage.designPages.id, [
            FromAgent(
              id: 'expand-mail',
              at: DateTime(2026, 11, 6, 14, 40),
              text: 'done: Expand drawn in A, both presets.',
              terminal: 't9',
              name: 'prototyper',
            ),
            AgentMessage(
              id: 'expand-in',
              at: DateTime(2026, 11, 6, 14, 41),
              text: "Expand is in A's captures.",
            ),
          ]);
          await deliver(tester);
          // Design pages' avatar moves while it works, so the arrival's
          // motion is waited out rather than settled.
          await tester.pump(motionLimit);
          await tester.pump();
          await clickLiveLine(tester);

          Finder runOf(String words) =>
              find.ancestor(of: lineOf(words), matching: find.byType(InfoRun));
          expect(
            tester.element(runOf("Expand is in A's captures.")),
            tester.element(runOf(DecisionsPage.repliedWords)),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages at work after P8's card, the prototyper's mail and the coordinator's words on it, and your note on P8 typed in after those words, "
    "when the coordinator's reply in P8's thread and its words on it arrive, and the line of what it does now is clicked, "
    'then its words show in the run as a line.',
    (tester) async {
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: [
            ...DecisionsPage.designPagesCardThread,
            ...DecisionsPage.presetsTurn,
            DecisionsPage.p8NoteLine,
          ],
        },
      );
      backend.chats = [
        for (final chat in DecisionsPage.chats)
          chat.id == DecisionsPage.designPages.id
              ? chat.copyWith(state: AgentState.working)
              : chat,
      ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);

      backend.write(DecisionsPage.designPages.id, DecisionsPage.repliedTurn);
      await deliver(tester);
      // Design pages' avatar moves while it works, so the arrival's motion
      // is waited out rather than settled.
      await tester.pump(motionLimit);
      await tester.pump();
      await clickLiveLine(tester);

      expect(lineOf(DecisionsPage.repliedWords), findsOneWidget);
      expect(bubbleOf(DecisionsPage.repliedWords), findsNothing);
    },
  );
}
