import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/call_toast.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_history.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/marks.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';
import 'call_toast_test.dart' show callIn, readSearchOnDesktop;
import 'decisions_rail_test.dart' as rail show rowOf;
import 'from_agents_test.dart' show lineOf;
import 'need_card_test.dart' show restOn;
import 'page_one_margin_test.dart' as margin show restOn;
import 'page_margin_test.dart' show p9Card, webWith;
import 'team_lines_test.dart' show asked, openThread;
import 'team_test.dart' show openStrip, stripRowOf;

// Every text an agent or you wrote, drawn as its message's bubble reads it
// (A69): on one line its first line's words with their marks, never a mark
// as written; a title's every block on lines of its own; and a note's
// blocks as its bubble draws them.

/// [markedWords] on one line, as [drawnMarks] reads it: its first
/// paragraph, bold, code and the link's words.
const markedLine = '<b>Bold</b> words, <code>code</code> and a link';

/// [markedWords] on lines to spare, a block a line.
const markedLines =
    '$markedLine\n'
    '• a listed item\n'
    '<code>a code line</code>';

/// [markedLines] in a title drawn semibold, whose bold words show no
/// bolder than the rest: no mark as written, its code as code.
const markedTitle =
    'Bold words, <code>code</code> and a link\n'
    '• a listed item\n'
    '<code>a code line</code>';

/// [markedWords] as its bubble draws it on the page, a paragraph each: the
/// link underlined, as it opens, and the list's disc apart from its words.
const markedBlocks = [
  '<b>Bold</b> words, <code>code</code> and a <u>link</u>',
  '•',
  'a listed item',
  '<code>a code line</code>',
];

/// What [finder] finds in the open chat's thread.
Finder inThreadView(Finder finder) =>
    find.descendant(of: find.byType(ThreadView), matching: finder);

/// The row of [chat] in the rail's list of chats.
Finder chatRowOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.id == chat,
);

/// Search's empty state, P3, with [blocks] for its question and options.
DecisionView searchWith(List<DecisionBlock> blocks) =>
    DecisionView(version: 1, blocks: blocks);

/// P3's question written with marks, its options plain.
final markedQuestion = searchWith(const [
  DecisionBlock(id: 'q', text: markedWords),
  DecisionBlock(id: 'A', title: 'A blank page'),
  DecisionBlock(id: 'B', title: 'Recent searches first', recommended: true),
]);

/// P3's option A titled with marks, its question plain.
final markedOption = searchWith(const [
  DecisionBlock(id: 'q', text: 'Search: empty state'),
  DecisionBlock(id: 'A', title: markedWords),
  DecisionBlock(id: 'B', title: 'Recent searches first', recommended: true),
]);

/// v1 seen, P9 open on it, its question and option B written with
/// marks, and your two notes, n4 written with marks; Design pages'
/// thread its card and [lines] after it.
FakeBackend markedPage({List<ThreadItem> lines = const []}) {
  final backend = PagesPage.backend(
    row: PagesPage.page.copyWith(seenVersion: 1),
    view: AgentPageView(
      page: PagesPage.id,
      version: 1,
      file: PagesPage.file,
      thread: [
        PagesPage.note,
        PagesPage.reply,
        PagesPage.addIt,
        PageEntry(
          kind: PageEntryKind.note,
          at: PagesPage.n4.at,
          id: 'n4',
          note: 'n4',
          words: markedWords,
          version: 1,
          path: PagesPage.n4.path,
          text: PagesPage.n4.text,
          address: '#d-card',
        ),
      ],
    ),
    questions: [PagesPage.p9],
    lines: lines,
  );
  return backend..tellView(
    PagesPage.p9.id,
    DecisionView(
      version: 1,
      thread: PagesPage.p9View.thread,
      blocks: [
        const DecisionBlock(id: 'q', text: markedWords),
        for (final block in PagesPage.p9View.blocks)
          if (block.id == 'B')
            DecisionBlock(
              id: 'B',
              title: markedWords,
              text: block.text,
              recommended: block.recommended,
            )
          else if (block.id != 'q')
            block,
      ],
    ),
  );
}

/// P3 at v3, seen: its question patched in v2 and option A's title in v3 to
/// words written with marks, after your note on v1 written so too.
FakeBackend patchedP3() {
  final questionPatched = DecisionView(
    version: 2,
    blocks: const [
      DecisionBlock(id: 'q', text: markedWords),
      DecisionBlock(id: 'A', title: 'A blank page'),
      DecisionBlock(id: 'B', title: 'Recent searches first', recommended: true),
    ],
  );
  return DecisionsPage.backend(
    decisions: DecisionsPage.decisionsWith(
      DecisionsPage.search.copyWith(latestVersion: 3, seenVersion: 3),
    ),
    views: {
      DecisionsPage.search.id: DecisionView(
        version: 3,
        blocks: const [
          DecisionBlock(id: 'q', text: markedWords),
          DecisionBlock(id: 'A', title: markedWords),
          DecisionBlock(
            id: 'B',
            title: 'Recent searches first',
            recommended: true,
          ),
        ],
        thread: [
          DecisionEntry(
            id: 'n1',
            kind: DecisionEntryKind.note,
            at: DateTime(2026, 11, 6, 14, 30),
            pin: 'q',
            version: 1,
            text: markedWords,
          ),
          for (final (version, block) in [(2, 'q'), (3, 'A')])
            DecisionEntry(
              kind: DecisionEntryKind.patch,
              at: DateTime(2026, 11, 6, 14, 30 + 5 * version),
              version: version,
              block: block,
            ),
        ],
      ),
    },
    versions: {
      (DecisionsPage.search.id, 1): DecisionsPage.searchView,
      (DecisionsPage.search.id, 2): questionPatched,
    },
  );
}

/// P1, Observações's sort order, called with its question written with
/// marks.
final markedCall = Call(
  id: 48,
  item: CallItem(
    CallType.decision,
    ChatState.observacoes.id,
    decision: DecisionsPage.sortOrder.id,
  ),
  at: CallsPage.at,
  showAs: CallShow.toast,
  chatName: ChatState.observacoes.name,
  avatarSeed: ChatState.observacoes.seed!,
  project: ChatState.observacoes.project,
  decisionKind: DecisionKind.one,
  title: markedWords,
);

void main() {
  testWidgets(
    "Given Search's latest message written with bold, code, a link, a list and a code block, "
    'when the app shows the rail, '
    "then Search's row draws its first line with its marks, the link as its words.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [ChatState.search.copyWith(latest: markedWords)],
        ),
      );

      expect(
        drawnMarks(tester, chatRowOf(ChatState.search.id)),
        contains(markedLine),
      );
    },
  );

  testWidgets(
    "Given Search's latest message written with bold, code and a link on a first line longer than its row, a list and a code block after it, "
    'when the app shows the rail, '
    "then Search's preview runs out on its one line, ending in an ellipsis.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ChatState.search.copyWith(
              latest:
                  '**Bold** words, `code` and a [link](https://example.com/marks), '
                  'then many more words than a row of the rail has room for\n'
                  '\n'
                  '- a listed item\n'
                  '\n'
                  '```\n'
                  'a code line\n'
                  '```',
            ),
          ],
        ),
      );

      final preview = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.descendant(
            of: chatRowOf(ChatState.search.id),
            matching: find.byType(MessageLine),
          ),
          matching: find.byType(RichText),
        ),
      );
      expect(
        (preview.maxLines, preview.didExceedMaxLines, preview.overflow),
        (1, true, TextOverflow.ellipsis),
      );
    },
  );

  testWidgets(
    "Given Search's thread ending in the reviewer's mail written with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the mail's line quotes its first line with its marks.",
    (tester) async {
      await openThread(tester, ChatState.search.id, [
        asked,
        FromAgent(
          id: 'mail',
          at: DateTime(2026, 11, 6, 14, 13),
          text: markedWords,
          terminal: 't12',
          name: 'reviewer',
        ),
      ], chats: ChatState.atRest);

      expect(drawnMarks(tester, lineOf('From reviewer')), contains(markedLine));
    },
  );

  testWidgets(
    "Given Search's thread ending in its words written with bold, code, a link, a list and a code block, in a turn the reviewer's mail started, "
    'when the chat opens, '
    "then the words' line quotes their first line with its marks.",
    (tester) async {
      await openThread(tester, ChatState.search.id, [
        ...ChatState.searchThread,
        FromAgent(
          id: 'mail',
          at: DateTime(2026, 11, 6, 14, 40),
          text: 'approved: B, with no history too.',
          terminal: 't12',
          name: 'reviewer',
        ),
        AgentMessage(
          id: 'words',
          at: DateTime(2026, 11, 6, 14, 41),
          text: markedWords,
        ),
      ], chats: ChatState.atRest);

      expect(drawnMarks(tester, lineOf('Bold words, code and a link')), [
        markedLine,
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending in its message to the reviewer written with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the message's line quotes its first line with its marks.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        TeamCall(
          id: 'to-reviewer',
          at: DateTime(2026, 11, 6, 14, 13),
          kind: TeamCallKind.sent,
          text: markedWords,
          toName: 'reviewer',
          toChat: TeamState.reviewer.id,
        ),
      ], chats: TeamState.atRest);

      expect(drawnMarks(tester, lineOf('To reviewer')), contains(markedLine));
    },
  );

  testWidgets(
    "Given Search's thread ending in its start of the reviewer, its task written with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the start's line reads Codex and the task's first line with its marks.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        TeamCall(
          id: 'start-reviewer',
          at: DateTime(2026, 11, 6, 14, 13),
          kind: TeamCallKind.started,
          text: markedWords,
          toName: 'reviewer',
          toChat: TeamState.reviewer.id,
        ),
      ], chats: TeamState.atRest);

      expect(
        drawnMarks(tester, lineOf('Started reviewer')),
        contains('Codex · $markedLine'),
      );
    },
  );

  testWidgets(
    "Given Search's thread ending in its update of S24 with a line written with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the update's line reads the line's first line with its marks.",
    (tester) async {
      await openThread(tester, ChatState.search.id, [
        asked,
        StateChange(
          id: 'update',
          at: DateTime(2026, 11, 6, 14, 13),
          block: 's24',
          line: markedWords,
        ),
      ], chats: ChatState.atRest);

      expect(drawnMarks(tester, lineOf('Updated S24')), contains(markedLine));
    },
  );

  testWidgets(
    "Given Search's thread ending in your note on P3 written with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the note's line quotes its first line with its marks.",
    (tester) async {
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(
          threads: {
            ChatState.search.id: [
              asked,
              DecisionLine(
                id: 'note',
                at: DateTime(2026, 11, 6, 14, 30),
                decision: DecisionsPage.search.id,
                entry: DecisionEntry(
                  id: 'n1',
                  kind: DecisionEntryKind.note,
                  at: DateTime(2026, 11, 6, 14, 30),
                  pin: 'q',
                  version: 1,
                  text: markedWords,
                ),
              ),
            ],
          },
        ),
      );
      await readDecisions(tester);

      await showChat(tester, ChatState.search.id);

      expect(
        drawnMarks(tester, lineOf('Your note on P3')),
        contains(markedLine),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in your note on the decisions page written with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the note's line quotes its first line with its marks.",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          lines: [
            PageLine(
              id: 'note',
              at: DateTime(2026, 11, 6, 14, 2),
              page: PagesPage.id,
              entry: PageEntry(
                kind: PageEntryKind.note,
                at: DateTime(2026, 11, 6, 14, 2),
                id: 'n1',
                note: 'n1',
                words: markedWords,
                version: 1,
                path: PagesPage.rulePath,
                text: PagesPage.ruleText,
                address: '#d-card',
              ),
            ),
          ],
        ),
        FakePageWeb(),
      );

      expect(
        drawnMarks(
          tester,
          find.ancestor(
            of: inThreadView(find.textContaining('Your note on')),
            matching: find.byType(InfoLineRow),
          ),
        ),
        contains(markedLine),
      );
    },
  );

  testWidgets(
    'Given Design pages working, its agent saying it does what it wrote with bold, code, a link, a list and a code block, '
    'when its chat opens, '
    'then the line of what it does reads the first line with its marks.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [ChatState.designPages.copyWith(status: markedWords)],
          threads: {
            ChatState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 20),
                text: 'Draw the Projects view.',
              ),
            ],
          },
        ),
      );

      await showChat(tester, ChatState.designPages.id);

      expect(drawnMarks(tester, find.byType(LiveLine)), [markedLine]);
    },
  );

  testWidgets(
    "Given Search's prototyper saying it does what it wrote with bold, code, a link, a list and a code block, "
    "when Search's team strip opens, "
    "then the prototyper's row reads the first line with its marks.",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(
          chats: [
            for (final chat in TeamState.chats)
              chat.id == TeamState.prototyper.id
                  ? chat.copyWith(status: markedWords)
                  : chat,
          ],
        ),
      );

      expect(
        drawnMarks(tester, stripRowOf('prototyper')),
        contains(markedLine),
      );
    },
  );

  testWidgets(
    "Given Contagens's implementer saying it does what it wrote with bold, code, a link, a list and a code block, "
    "when field_notebook's Overview shows, "
    "then the implementer's row reads the first line with its marks.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in ProjectState.chats)
              chat.id == ProjectState.implementer.id
                  ? chat.copyWith(status: markedWords)
                  : chat,
          ],
        ),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(
        drawnMarks(
          tester,
          find.byWidgetPredicate(
            (widget) =>
                widget is TreeRow &&
                widget.chat.id == ProjectState.implementer.id,
          ),
        ),
        contains(markedLine),
      );
    },
  );

  /// Round 2's state with [blocks], seen at 16:50.
  StateView stateWith(List<StateBlock> blocks) =>
      toldOf(StateView(blocks: blocks, seenAt: QuietPage.lookedAt));

  /// Round 2's headline, written with a bold name and code before and
  /// after its colon, at 16:40.
  final headline = StateBlock(
    id: StateBlock.now,
    lines: [
      QuietPage.line(
        1,
        16,
        40,
        'Building **A69**: `MessageLine` and a [link](https://example.com/marks)',
      ),
    ],
    changedAt: QuietPage.at(16, 40),
  );

  testWidgets(
    "Given Round 2's headline written with bold before its colon and code and a link after it, "
    'when it shows, '
    'then its strip reads the headline up to its colon in bold, the rest with its marks.',
    (tester) async {
      await showRound2(tester, QuietPage.backend(state: stateWith([headline])));

      expect(drawnMarks(tester, stripWordsShown), [
        '<b>Building A69:</b> <code>MessageLine</code> and a link',
      ]);
    },
  );

  testWidgets(
    "Given Round 2 with S24's line written with bold, code, a link, a list and a code block since you looked, "
    'when it shows, '
    'then its strip reads Since you looked and the line with its marks.',
    (tester) async {
      await showRound2(
        tester,
        QuietPage.backend(
          state: stateWith([
            headline,
            StateBlock(
              id: 's24',
              title: 'S24 · Chat columns',
              lines: [QuietPage.line(1, 17, 0, markedWords)],
              changedAt: QuietPage.at(17, 0),
            ),
          ]),
        ),
      );

      expect(drawnMarks(tester, stripWordsShown), [
        '<b>Since you looked:</b> $markedLine',
      ]);
    },
  );

  testWidgets(
    "Given Round 2 with S24's title written with bold, code, a link, a list and a code block, "
    'when its state opens, '
    "then S24's title reads its first line with its marks.",
    (tester) async {
      await showRound2(
        tester,
        QuietPage.backend(
          state: stateWith([
            headline,
            StateBlock(
              id: 's24',
              title: markedWords,
              lines: [QuietPage.line(1, 16, 30, 'Through the gate')],
              changedAt: QuietPage.at(16, 30),
            ),
          ]),
        ),
      );

      await openState(tester);

      expect(drawnMarks(tester, find.byType(StatePanel)), contains(markedLine));
    },
  );

  testWidgets(
    "Given Round 2 with S24's line written with bold, code, a link, a list and a code block, "
    'when its state opens and S24 is clicked, '
    "then S24's history draws the line as its bubble does.",
    (tester) async {
      await showRound2(
        tester,
        QuietPage.backend(
          state: stateWith([
            headline,
            StateBlock(
              id: 's24',
              title: 'S24 · Chat columns',
              lines: [QuietPage.line(1, 16, 30, markedWords)],
              changedAt: QuietPage.at(16, 30),
            ),
          ]),
        ),
      );

      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('S24 · Chat columns')));

      expect(
        drawnMarks(tester, find.byType(StateHistory)),
        containsAllInOrder(markedBlocks),
      );
    },
  );

  testWidgets(
    "Given P3, Search's decision, its question written with bold, code, a link, a list and a code block, "
    'when the rail shows, '
    "then Search's row of Needs you reads Decision and the question's first line with its marks.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(
          views: {DecisionsPage.search.id: markedQuestion},
        ),
      );

      await readDecisions(tester);

      expect(
        drawnMarks(tester, rail.rowOf('Search · Larch')),
        contains('Decision · $markedLine'),
      );
    },
  );

  testWidgets(
    "Given P3, Search's decision, its question written with bold, code, a link, a list and a code block, "
    "when the pointer rests on Search's row of Needs you, "
    "then its card reads the question's first line with its marks.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(
          views: {DecisionsPage.search.id: markedQuestion},
        ),
      );
      await readDecisions(tester);

      await restOn(tester, 'Search · Larch');
      await settle(tester);

      expect(drawnMarks(tester, find.byType(NeedCard)), contains(markedLine));
    },
  );

  testWidgets(
    "Given the prototyper's Allow? forwarded with Search's note written with bold, code, a link, a list and a code block, "
    'when the rail shows, '
    "then the Allow?'s row of Needs you reads the note's first line with its marks.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ForwardState.chatsWith(
            ForwardState.asking.copyWith(
              approvals: [ForwardState.capture.forwarded(markedWords)],
            ),
          ),
        ),
      );

      await tester.pump();

      expect(
        drawnMarks(tester, rail.rowOf(ForwardState.capture.summary)),
        contains(markedLine),
      );
    },
  );

  testWidgets(
    "Given the prototyper's Allow? forwarded with Search's note written with bold, code, a link, a list and a code block, "
    "when the prototyper's chat opens, "
    'then its card draws the note as its bubble does.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ForwardState.chatsWith(
            ForwardState.asking.copyWith(
              approvals: [ForwardState.capture.forwarded(markedWords)],
            ),
          ),
          threads: {TeamState.prototyper.id: ForwardState.prototyperThread},
        ),
      );

      await showChat(tester, TeamState.prototyper.id);
      await settle(tester);

      expect(
        drawnMarks(tester, find.byType(AttentionPiece)),
        containsAllInOrder(markedBlocks),
      );
    },
  );

  testWidgets(
    'Given the decisions page with your note n4 written with bold, code, a link, a list and a code block, '
    'when it opens in the side panel and you click Threads, '
    "then n4's row in its list reads its first line with its marks.",
    (tester) async {
      await startWithPage(tester, markedPage(), webWith());

      await openPageIn(tester);
      await openThreads(tester);

      expect(drawnMarks(tester, find.byType(PagePane)), contains(markedLine));
    },
  );

  testWidgets(
    'Given the decisions page with P9 open on it, its question written with bold, code, a link, a list and a code block, '
    'when it opens in the side panel and you click Threads, '
    "then P9's row in its list reads the question's first line with its marks.",
    (tester) async {
      await startWithPage(tester, markedPage(), webWith());

      await openPageIn(tester);
      await openThreads(tester);

      expect(
        drawnMarks(tester, find.byType(PagePane)),
        contains('P9 · $markedLine'),
      );
    },
  );

  testWidgets(
    'Given the decisions page given the window, your note n4 written with bold, code, a link, a list and a code block, '
    'when its threads show beside it, '
    "then n4's folded card reads its first line with its marks.",
    (tester) async {
      await startWithPage(tester, markedPage(), webWith());
      await openPageExpanded(tester);

      await openThreads(tester);

      expect(drawnMarks(tester, find.byType(PagePane)), contains(markedLine));
    },
  );

  testWidgets(
    'Given the decisions page given the window, P9 open on it, its question written with bold, code, a link, a list and a code block, '
    'when its threads show beside it, '
    "then P9's card reads the question's first line with its marks.",
    (tester) async {
      await startWithPage(tester, markedPage(), webWith());
      await openPageExpanded(tester);

      await openThreads(tester);

      expect(drawnMarks(tester, p9Card), contains('P9 · $markedLine'));
    },
  );

  testWidgets(
    'Given the decisions page given the window, P9 open on it, its option B titled with bold, code, a link, a list and a code block, '
    "when the pointer rests on P9's card beside it, "
    "then the card's option B reads its title's blocks, a line each, with their marks.",
    (tester) async {
      await startWithPage(tester, markedPage(), webWith());
      await openPageExpanded(tester);
      await openThreads(tester);

      await margin.restOn(tester, p9Card);
      await settle(tester);

      expect(drawnMarks(tester, p9Card), contains('B · $markedLines'));
    },
  );

  testWidgets(
    "Given P3's card in Search's thread, its question written with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the card reads the question's blocks, a line each, with their marks.",
    (tester) async {
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(
          views: {DecisionsPage.search.id: markedQuestion},
          threads: {
            ChatState.search.id: [
              asked,
              DecisionCard(
                id: 'decision:20',
                at: DateTime(2026, 11, 6, 14, 29),
                decision: DecisionsPage.search.id,
              ),
            ],
          },
        ),
      );
      await readDecisions(tester);

      await showChat(tester, ChatState.search.id);

      expect(
        drawnMarks(tester, find.byType(DecisionCardView)),
        contains(markedTitle),
      );
    },
  );

  testWidgets(
    "Given P3's card in Search's thread, its option A titled with bold, code, a link, a list and a code block, "
    'when the chat opens, '
    "then the card's option A reads its title's blocks, a line each, with their marks.",
    (tester) async {
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(
          views: {DecisionsPage.search.id: markedOption},
          threads: {
            ChatState.search.id: [
              asked,
              DecisionCard(
                id: 'decision:20',
                at: DateTime(2026, 11, 6, 14, 29),
                decision: DecisionsPage.search.id,
              ),
            ],
          },
        ),
      );
      await readDecisions(tester);

      await showChat(tester, ChatState.search.id);

      expect(
        drawnMarks(tester, find.byType(DecisionCardView)),
        contains(markedLines),
      );
    },
  );

  testWidgets(
    'Given P3, its question written with bold, code, a link, a list and a code block, '
    'when it opens in the side panel, '
    "then its question reads the question's blocks, a line each, with their marks.",
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(views: {DecisionsPage.search.id: markedQuestion}),
        DecisionsPage.search.id,
      );

      expect(drawnMarks(tester, inPanel(find.byType(DecisionQuestion))), [
        markedTitle,
      ]);
    },
  );

  testWidgets(
    'Given P3, its option A titled with bold, code, a link, a list and a code block, '
    'when it opens in the side panel, '
    "then option A reads its title's blocks, a line each, with their marks.",
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(views: {DecisionsPage.search.id: markedOption}),
        DecisionsPage.search.id,
      );

      expect(
        drawnMarks(tester, find.byType(DecisionPane)),
        contains(markedTitle),
      );
    },
  );

  testWidgets(
    'Given P3, its context a table whose cells are written with bold, code and a link, '
    'when it opens in the side panel, '
    "then the table's cells read their words with their marks.",
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          views: {
            DecisionsPage.search.id: searchWith(const [
              DecisionBlock(id: 'q', text: 'Search: empty state'),
              DecisionBlock(
                id: 'ctx',
                text:
                    '| Option | Says |\n'
                    '|---|---|\n'
                    '| **A** | `code` and a [link](https://example.com/marks) |',
              ),
              DecisionBlock(id: 'A', title: 'A blank page'),
              DecisionBlock(id: 'B', title: 'Recent searches first'),
            ]),
          },
        ),
        DecisionsPage.search.id,
      );

      expect(drawnMarks(tester, find.byType(DecisionTable)), [
        'Option',
        'Says',
        '<b>A</b>',
        '<code>code</code> and a link',
      ]);
    },
  );

  group(
    'Given P3 at v3, its question patched in v2 and option A in v3 to words written with bold, code, a link, a list and a code block, after your note written so too,',
    () {
      late FakeBackend backend;

      setUp(() => backend = patchedP3());

      testWidgets('when you click History, '
          'then it quotes your note with its marks, its blocks a line each.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.search.id);

        await clickHistory(tester);

        expect(
          drawnMarks(tester, find.byType(DecisionHistory)),
          contains('“$markedLines”'),
        );
      });

      testWidgets(
        'when you click History, '
        "then the patches read the new question and A's new title with their marks, their blocks a line each.",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.search.id);

          await clickHistory(tester);

          expect(
            drawnMarks(
              tester,
              find.byType(DecisionHistory),
            ).where((paragraph) => paragraph == markedLines),
            hasLength(2),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Larch's decisions with P3, its question written with bold, code, a link, a list and a code block, found in its context's line written so too, "
    'when you look for bold, '
    "then P3's row reads the question's first line and the line found with their marks.",
    (tester) async {
      await showDecisionsView(
        tester,
        FakeBackend(
          chats: DecisionsView.chats,
          projects: Projects.all,
          decisions: [DecisionsPage.search.copyWith(question: markedWords)],
          decisionViews: {DecisionsPage.search.id: markedQuestion},
          decisionFinds: {
            ('bold', Projects.larch.id): [
              DecisionMatch(
                decision: DecisionsPage.search.id,
                where: MatchedIn.context,
                line: markedWords.split('\n').first,
              ),
            ],
          },
        ),
        Projects.larch.id,
      );

      await typeInFind(tester, 'bold');

      expect(
        drawnMarks(tester, find.byType(ProjectDecisions)),
        containsAll([markedLine, 'in the context · $markedLine']),
      );
    },
  );

  testWidgets(
    'Given P13, its question written with bold, code, a link, a list and a code block, '
    'when it opens on its own screen, '
    "then its question reads the question's blocks, a line each, with their marks.",
    (tester) async {
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          views: {
            PhoneDecisionPage.p13.id: DecisionView(
              version: 1,
              captures: PhoneDecisionPage.p13Captures,
              blocks: [
                const DecisionBlock(id: 'q', text: markedWords),
                ...PhoneDecisionPage.p13View.blocks.skip(1),
              ],
            ),
          },
        ),
        PhoneDecisionPage.p13.id,
      );

      expect(
        drawnMarks(tester, onDecision(find.byType(PageView))),
        contains(markedTitle),
      );
    },
  );

  group(
    'Given P13, its option A titled with bold, code, a link, a list and a code block,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PhoneDecisionPage.backend(
          views: {
            PhoneDecisionPage.p13.id: DecisionView(
              version: 1,
              captures: PhoneDecisionPage.p13Captures,
              blocks: [
                for (final block in PhoneDecisionPage.p13View.blocks)
                  block.id == 'A'
                      ? DecisionBlock(
                          id: 'A',
                          title: markedWords,
                          text: block.text,
                          recommended: block.recommended,
                        )
                      : block,
              ],
            ),
          },
        );
      });

      testWidgets(
        'when it opens on its own screen, '
        "then the question's list of options reads A's title's blocks, a line each, with their marks.",
        (tester) async {
          await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

          expect(
            drawnMarks(tester, onDecision(find.byType(PageView))),
            contains(markedTitle),
          );
        },
      );

      testWidgets("when you swipe to A's page, "
          "then its title reads its blocks, a line each, with their marks.", (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await swipeLeft(tester);

        expect(
          drawnMarks(tester, onDecision(find.byType(PageView))),
          contains(markedTitle),
        );
      });

      testWidgets(
        'when you choose A, '
        "then the answer sheet reads A's title's blocks, a line each, with their marks.",
        (tester) async {
          await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

          await chooseOn(tester, option: 'A', pages: 1);

          expect(
            drawnMarks(tester, find.byType(AnswerSheet)),
            contains(markedTitle),
          );
        },
      );
    },
  );

  testWidgets(
    "Given P1's call, Observações's sort order, its question written with bold, code, a link, a list and a code block, "
    'when it comes in as a toast, '
    "then the toast reads Decision and the question's first line with its marks.",
    (tester) async {
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);

      await callIn(tester, backend, markedCall);

      expect(
        drawnMarks(tester, find.byType(CallToastLayer)),
        contains('Decision · $markedLine'),
      );
    },
  );

  test(
    "Given P1's call, Observações's sort order, its question written with bold, code, a link, a list and a code block, "
    "when it is written as Windows' notification, "
    "then its text reads the question's first line's words without their marks.",
    () {
      final xml = toastXml(markedCall);

      expect(xml, contains('<text>Bold words, code and a link</text>'));
    },
  );

  test(
    "Given P1's call, Observações's sort order, its question written with bold, code, a link, a list and a code block, "
    "when the phone's notification reads it, "
    "then its body reads the question's first line's words without their marks.",
    () {
      final words = pushedWords(markedCall.item, markedCall);

      expect(words.body, 'Bold words, code and a link');
    },
  );
}
