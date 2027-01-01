import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueBox;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, DraftCommentChip;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/ask_fields.dart' show askFieldIn;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' hide wordsIn;
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart' show clickInStart, startSheet;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/picks.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show inIssue, startOnHarbor;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/quiet_fixtures.dart' show QuietPage;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import '../support/state_strip.dart' show inState;
import '../support/thread_cards.dart' show askDesignPages, fieldOf;
import 'answer_lost_test.dart' show openS25;
import 'lists_in_every_box_test.dart' show askField, greeting;
import 'note_to_agent_test.dart' show openSendTo, rowOf;
import 'notes_test.dart' show kestrelsNotes, noteCard;
import 'page_answers_test.dart' show actionOf, editBox, openP9;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show restOn;
import 'quick_note_test.dart'
    show keepNote, noteBox, openNoteDialog, startWith, titleField;
import 'review_github_threads_test.dart'
    show askDraftWith, inTalkCard, talkCard;

// What you pick with `$` and `#` in any box goes to its agent as you picked
// it in its chat (A551, over S757; shortcuts.md, *The agent gets each chip
// in its own form*): each box that isn't a chat's own sends its picks with
// its words, and your words then draw them as a chat's do.

/// kestrel's and harbor's lib/greeting.dart, as a pick names it.
const kestrelsGreeting = '/home/you/code/kestrel/$greeting';
const harborsGreeting = '/home/you/code/harbor/$greeting';

/// The picks the open chat's messages draw, in their order.
List<String> pickedInChat(WidgetTester tester) =>
    picksIn(tester, find.byType(BubbleView));

/// Start's sheet's box's field.
Finder get startField => askFieldIn(startSheet);

void main() {
  readsSemantics();

  group(
    "Given P8 of Design pages open in the side panel, whose agent, Claude Code, lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = DecisionsPage.backend()
          ..shortcuts = {DecisionsPage.p8.chat: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        'when simplify and the file are picked in its box, words written round them, and Enter pressed, '
        'then its note goes with both picks where they stand.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
          );

          await pickIn(tester, decisionWords, r'Run $simp');
          await pickIn(tester, decisionWords, 'on #greet');
          await pressIn(tester, LogicalKeyboardKey.enter);

          final note = backend.decided.single.$2;
          expect(
            (kind: note.kind, sent: sentAs(note.text, note.chips)),
            (
              kind: DecisionEntryKind.note,
              sent: 'Run {skill simplify} on {file $kestrelsGreeting} ',
            ),
          );
        },
      );

      testWidgets(
        'when simplify and the file are picked in its box, words written round them, and Enter pressed, '
        'then its thread draws your note with both as their chips.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
          );

          await pickIn(tester, decisionWords, r'Run $simp');
          await pickIn(tester, decisionWords, 'on #greet');
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, inThread(find.byType(BubbleView))), [
            r'$simplify',
            '#$greeting',
          ]);
        },
      );

      testWidgets(
        'when an option is picked, simplify picked in its box under Prefer it after, Enter pressed, and P8 opened again, '
        'then the answer goes with the pick where it stands, and its thread draws it as its chip.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
          );
          await tester.tap(inPanel(find.text('Docked, with Pop out')));
          await settle(tester);

          await pickIn(tester, decisionWords, r'Prefer it after $simp');
          await pressIn(tester, LogicalKeyboardKey.enter);
          openDecision(tester, DecisionsPage.p8.id);
          await deliver(tester);
          await settle(tester);

          final answer = backend.decided.single.$2;
          expect(
            (
              kind: answer.kind,
              sent: sentAs(answer.text, answer.chips),
              drawn: picksIn(
                tester,
                inThread(find.byType(BubbleView)),
              ).join(' '),
            ),
            (
              kind: DecisionEntryKind.answer,
              sent: 'Prefer it after {skill simplify} ',
              drawn: r'$simplify',
            ),
          );
        },
      );

      testWidgets(
        r'when $simplify is typed out in its box, and Escape then Enter pressed, '
        'then its note goes as it was typed, with no pick.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
          );

          await typeIn(tester, decisionWords, r'Run $simplify');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await writeAfter(tester, decisionWords, ' now');
          await pressIn(tester, LogicalKeyboardKey.enter);

          final note = backend.decided.single.$2;
          expect(sentAs(note.text, note.chips), r'Run $simplify now');
        },
      );

      testWidgets(
        'when a note with simplify picked is refused, and Enter pressed again, '
        'then it goes with the pick it came back with.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
          );
          backend.refusals[DecisionsPage.p8.id] = 'Its chat is archived';
          await pickIn(tester, decisionWords, r'Run $simp');
          await pressIn(tester, LogicalKeyboardKey.enter);
          backend.refusals.clear();

          await pressIn(tester, LogicalKeyboardKey.enter);

          final note = backend.decided.single.$2;
          expect(sentAs(note.text, note.chips), 'Run {skill simplify} ');
        },
      );
    },
  );

  testWidgets(
    "Given P8 of Design pages, your note on it from before, simplify and lib/greeting.dart picked in it, "
    'when it opens in the side panel, '
    'then its thread draws the note with both as their chips.',
    (tester) async {
      final backend = DecisionsPage.backend()
        ..shortcuts = {DecisionsPage.p8.chat: ShortcutsPage.claudeLists};
      holdFile(backend, Projects.kestrel, greeting);
      final note = DecisionEntry(
        id: 'n1',
        kind: DecisionEntryKind.note,
        at: DecisionsPage.drawnAt,
        pin: 'q',
        version: 1,
        text: r'$simplify #/home/you/code/kestrel/lib/greeting.dart',
        chips: const [
          MessageChip(
            kind: ChipKind.skill,
            start: 0,
            end: 9,
            value: 'simplify',
          ),
          MessageChip(
            kind: ChipKind.file,
            start: 10,
            end: 51,
            value: kestrelsGreeting,
          ),
        ],
      );
      backend.tellView(
        DecisionsPage.p8.id,
        DecisionsPage.p8View.copyWith(thread: [note]),
      );

      await showDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        frame: FakeFrame(),
      );

      expect(picksIn(tester, inThread(find.byType(BubbleView))), [
        r'$simplify',
        '#$greeting',
      ]);
    },
  );

  group(
    "Given P9 of Design pages' page, whose notes go together, open in the panel, your note on it waiting with simplify picked in it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        )..shortcuts = {PagesPage.p9.chat: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
        backend.tellView(
          PagesPage.p9.id,
          PagesPage.p9View.copyWith(
            thread: [
              ...PagesPage.p9View.thread,
              DecisionEntry(
                id: 'n2',
                kind: DecisionEntryKind.note,
                at: PagesPage.p9Note.at,
                pin: 'A',
                version: 1,
                text: r'Try $simplify first',
                chips: const [
                  MessageChip(
                    kind: ChipKind.skill,
                    start: 4,
                    end: 13,
                    value: 'simplify',
                  ),
                ],
              ),
            ],
          ),
        );
      });

      testWidgets(
        'when its Edit is clicked, the file picked after its words, and Enter pressed, '
        'then the edit goes with both picks, and the note draws both as their chips.',
        (tester) async {
          await startWithPage(tester, backend, webWith(), frame: FakeFrame());
          await openP9(tester);
          final note = inThread(find.byType(BubbleView)).last;
          await tester.ensureVisible(note);
          await settle(tester);
          await restOn(tester, note);
          await tester.tap(actionOf(note, 'Edit'));
          await letPageSettle(tester);

          await pickIn(tester, editBox, ' on #greet');
          await pressIn(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            (
              kept: sentAs(
                backend.decisionNotesEdited.single.$3,
                backend.chipsSent.single.$2,
              ),
              drawn: picksIn(
                tester,
                inThread(find.byType(BubbleView)),
              ).join(' '),
            ),
            (
              kept: 'Try {skill simplify} first on {file $kestrelsGreeting} ',
              drawn: '\$simplify #$greeting',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Round 2's state open, its S25 unfolded, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = QuietPage.backend(
          chats: QuietPage.alone(QuietPage.chatsAtRest),
        )..shortcuts = {QuietPage.round2.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        "when simplify and the file are picked in the block's box and Enter pressed, "
        "then the question goes with both picks, and the block's thread draws both as their chips.",
        (tester) async {
          await openS25(tester, backend, overrides: const []);
          final field = inState(find.byType(EditableText));

          await pickIn(tester, field, r'Would $simp');
          await pickIn(tester, field, 'do for #greet');
          await pressIn(tester, LogicalKeyboardKey.enter);

          final asked = backend.questions.single.$3;
          expect(
            (
              sent: sentAs(asked.text, asked.chips),
              drawn: picksIn(
                tester,
                inState(find.byType(BubbleView)),
              ).join(' '),
            ),
            (
              sent: 'Would {skill simplify} do for {file $kestrelsGreeting} ',
              drawn: '\$simplify #$greeting',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Round 2, your question on its S25 from before, simplify picked in it, "
    'when its state is opened and S25 unfolded, '
    "then the block's thread draws the question with the pick as its chip.",
    (tester) async {
      final backend = QuietPage.backend(
        chats: QuietPage.alone(QuietPage.chatsAtRest),
        state: QuietPage.atRest.copyWith(
          blocks: [
            for (final block in QuietPage.atRest.blocks)
              block.id == QuietPage.s25.id
                  ? block.copyWith(
                      thread: [
                        StateEntry(
                          id: 'q1',
                          kind: StateEntryKind.question,
                          text: r'Is $simplify in it?',
                          chips: const [
                            MessageChip(
                              kind: ChipKind.skill,
                              start: 3,
                              end: 12,
                              value: 'simplify',
                            ),
                          ],
                          at: QuietPage.at(16, 42),
                        ),
                      ],
                    )
                  : block,
          ],
        ),
      )..shortcuts = {QuietPage.round2.id: ShortcutsPage.claudeLists};

      await openS25(tester, backend, overrides: const []);

      expect(picksIn(tester, inState(find.byType(BubbleView))), [r'$simplify']);
    },
  );

  group(
    "Given Ask an agent's sheet open on the row of harbor's PR #5602, lib/greeting.dart in harbor, Docs pass on Claude Code, which lists test, and a reviewer to start on Codex, which lists test and skill-creator,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HarborAsk.backend()
          ..shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists}
          ..shortcutsFor = {AgentKind.codex: ShortcutsPage.codexLists};
        holdFile(backend, MadeUp.harbor, greeting);
      });

      testWidgets(
        'when the file is picked in its box and Docs pass clicked, '
        "then the ask goes with the pick, and Docs pass's thread draws it as its chip.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);

          await typeIn(tester, askField, '');
          await pickIn(tester, askField, 'Start at #greet');
          await clickInSheet(tester, 'Docs pass');
          await showChat(tester, MadeUp.docsPass.id);

          expect(
            (
              sent: sentAs(
                backend.reviewsGiven.single.$3,
                backend.chipsSent.single.$2,
              ),
              drawn: pickedInChat(tester).join(' '),
            ),
            (sent: 'Start at {file $harborsGreeting} ', drawn: '#$greeting'),
          );
        },
      );

      testWidgets(
        "when New chat's card is opened, Reviewer picked in it, skill-creator picked in the box, and Start reviewer clicked, "
        "then the reviewer starts with the pick, and its thread draws it as its chip.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'New chat');
          await pickRoleInAsk(tester, 'Reviewer');

          await typeIn(tester, askField, '');
          await pickIn(tester, askField, r'Review with $skill');
          await clickInSheet(tester, 'Start reviewer');
          final started = backend.reviewersStarted.single.$2;
          backend.shortcuts = {started: ShortcutsPage.codexLists};
          await showChat(tester, started);

          expect(
            (
              sent: sentAs(
                backend.launched.single.$3,
                backend.chipsSent.single.$2,
              ).split('\n').first,
              drawn: pickedInChat(tester).join(' '),
            ),
            (
              sent: 'Review with {skill skill-creator} ',
              drawn: r'$skill-creator',
            ),
          );
        },
      );

      testWidgets(
        "when skill-creator is picked for the new reviewer, its card folded, and Docs pass clicked, whose agent doesn't list it, "
        'then the ask goes with it as its words alone.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'New chat');
          await pickRoleInAsk(tester, 'Reviewer');
          await typeIn(tester, askField, '');
          await pickIn(tester, askField, r'Review with $skill');
          await clickInSheet(tester, 'New reviewer');

          await clickInSheet(tester, 'Docs pass');

          expect(
            (
              asked: backend.reviewsGiven.single.$3,
              picks: backend.chipsSent.length,
            ),
            (asked: r'Review with $skill-creator ', picks: 0),
          );
        },
      );

      testWidgets(
        "when test is picked for the new reviewer, its card folded, and Docs pass clicked before its agent's skills are known, "
        'then the ask goes once they are, with the pick.',
        (tester) async {
          backend.shortcuts = {};
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'New chat');
          await pickRoleInAsk(tester, 'Reviewer');
          await typeIn(tester, askField, '');
          await pickIn(tester, askField, r'Review with $test');
          await clickInSheet(tester, 'New reviewer');

          await clickInSheet(tester, 'Docs pass');
          final before = backend.reviewsGiven.length;
          backend.shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists};
          await deliver(tester);
          await settle(tester);

          expect(
            (
              before: before,
              then: sentAs(
                backend.reviewsGiven.single.$3,
                backend.chipsSent.single.$2,
              ),
            ),
            (before: 0, then: 'Review with {skill test} '),
          );
        },
      );
    },
  );

  group(
    "Given harbor's issue #6150 opened, no chat working on it, lib/greeting.dart in harbor, and Docs pass and a new chat on Claude Code, which lists simplify,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendOn()
          ..shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists}
          ..shortcutsFor = {AgentKind.claude: ShortcutsPage.claudeLists};
        holdFile(backend, MadeUp.harbor, greeting);
      });

      testWidgets(
        "when the file is picked in Start's box and Docs pass clicked, "
        "then the ask goes with the pick, and Docs pass's thread draws it as its chip.",
        (tester) async {
          await openLocalDatabase(tester, backend);
          await clickStartInHead(tester);

          await typeIn(tester, startField, '');
          await pickIn(tester, startField, 'Start at #greet');
          await clickInStart(tester, 'Docs pass');
          await showChat(tester, MadeUp.docsPass.id);

          expect(
            (
              sent: sentAs(
                backend.issuesGiven.single.$4,
                backend.chipsSent.single.$2,
              ),
              drawn: pickedInChat(tester).join(' '),
            ),
            (sent: 'Start at {file $harborsGreeting} ', drawn: '#$greeting'),
          );
        },
      );

      testWidgets(
        "when New chat's card is opened in Start, simplify picked in the box, and Start chat clicked, "
        'then the new chat starts with the pick, and its thread draws it as its chip.',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await clickStartInHead(tester);
          await clickInStart(tester, 'New chat');

          await typeIn(tester, startField, '');
          await pickIn(tester, startField, r'Plan with $simp');
          await clickInStart(tester, 'Start chat');
          final started = backend.issueCoordinatorsStarted.single.$3;
          backend.shortcuts = {started: ShortcutsPage.claudeLists};
          await showChat(tester, started);

          expect(
            (
              sent: sentAs(
                backend.launched.single.$3,
                backend.chipsSent.single.$2,
              ).split('\n').first,
              drawn: pickedInChat(tester).join(' '),
            ),
            (sent: 'Plan with {skill simplify} ', drawn: r'$simplify'),
          );
        },
      );

      testWidgets(
        'when the file is picked in a note in its box, the note sent, Docs pass clicked to answer it, and the note opened in Threads, '
        "then the note goes with the pick, and the issue's thread draws it as its chip.",
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.noteLabel);

          await pickIn(tester, boxField, 'See #greet');
          await pressIn(tester, LogicalKeyboardKey.enter);
          await clickInStart(tester, 'Docs pass');
          await tester.tap(threadsInHead);
          await settle(tester);
          await tester.tap(noteCardOn(IssueBox.onLabel));
          await settle(tester);

          final note = backend.pageNotes.single.$2;
          expect(
            (
              sent: sentAs(note.words, note.chips),
              drawn: picksIn(
                tester,
                inIssue(find.byType(BubbleView)),
              ).join(' '),
            ),
            (sent: 'See {file $harborsGreeting} ', drawn: '#$greeting'),
          );
        },
      );

      testWidgets(
        'when the file is picked in a note in its box, the note sent, a new chat started to answer it, and the note opened in Threads, '
        "then the note goes with the pick, and the issue's thread draws it as its chip.",
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.noteLabel);

          await pickIn(tester, boxField, 'See #greet');
          await pressIn(tester, LogicalKeyboardKey.enter);
          await clickInStart(tester, 'New chat');
          await clickInStart(tester, 'Start chat');
          await tester.tap(threadsInHead);
          await settle(tester);
          await tester.tap(noteCardOn(IssueBox.onLabel));
          await settle(tester);

          final note = backend.issueStartNotes.single.$3;
          expect(
            (
              sent: sentAs(note.words, note.chips),
              drawn: picksIn(
                tester,
                inIssue(find.byType(BubbleView)),
              ).join(' '),
            ),
            (sent: 'See {file $harborsGreeting} ', drawn: '#$greeting'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's issue #6150 opened, its box on Note, Docs pass working on it, whose agent lists simplify, "
    'when simplify is picked in its box and Draft reply clicked, '
    "then the ask goes with the pick, and the issue's thread draws it as its chip.",
    (tester) async {
      final backend = backendOn(chat: MadeUp.docsPass.id)
        ..shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists};
      await openLocalDatabase(tester, backend);
      await turnBoxTo(tester, BoxSwitch.noteLabel);

      await pickIn(tester, boxField, r'Say $simp');
      await tester.tap(inIssue(find.text(DraftCommentChip.replyLabel)));
      await settle(tester);

      final asked = backend.pageNotes.single.$2;
      expect(
        (
          draft: asked.asksDraft,
          sent: sentAs(asked.words, asked.chips),
          drawn: picksIn(tester, inIssue(find.byType(BubbleView))).join(' '),
        ),
        (draft: true, sent: 'Say {skill simplify} ', drawn: r'$simplify'),
      );
    },
  );

  group(
    "Given a PR's review, whose agent lists simplify, your talk in tvaldez's thread on GitHub opened by Ask in its code,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PullReview.backend()
              ..shortcuts = {ReviewPage.chat.id: ShortcutsPage.claudeLists},
      );

      testWidgets(
        'when simplify is picked in its box and Draft comment clicked, '
        'then the ask goes with the pick, and the thread draws it as its chip.',
        (tester) async {
          await startWithReview(tester, backend, frame: FakeFrame());
          await openReviewOnFile(tester, 'picker.dart');
          await askDesignPages(tester, reviewCode);

          await pickIn(tester, fieldOf(talkCard), r'Say $simp');
          await tester.tap(inTalkCard(find.text(DraftCommentChip.label)));
          await letPageSettle(tester);

          final asked = backend.pageNotes.single.$2;
          expect(
            (
              draft: asked.asksDraft,
              sent: sentAs(asked.words, asked.chips),
              drawn: picksIn(
                tester,
                inTalkCard(find.byType(BubbleView)),
              ).join(' '),
            ),
            (draft: true, sent: 'Say {skill simplify} ', drawn: r'$simplify'),
          );
        },
      );

      testWidgets(
        'when Draft comment is clicked with Say it keeps nothing in its box, then again with simplify picked in it, '
        'then the second ask goes with the pick, and the thread draws it as its chip.',
        (tester) async {
          await startWithReview(tester, backend, frame: FakeFrame());
          await openReviewOnFile(tester, 'picker.dart');
          await askDesignPages(tester, reviewCode);
          await askDraftWith(tester, 'Say it keeps nothing');

          await pickIn(tester, fieldOf(talkCard), r'Again $simp');
          await tester.tap(inTalkCard(find.text(DraftCommentChip.label)));
          await letPageSettle(tester);

          final asked = backend.pageNotes.last.$2;
          expect(
            (
              asks: backend.pageNotes.length,
              sent: sentAs(asked.words, asked.chips),
              drawn: picksIn(
                tester,
                inTalkCard(find.byType(BubbleView)),
              ).join(' '),
            ),
            (asks: 2, sent: 'Again {skill simplify} ', drawn: r'$simplify'),
          );
        },
      );

      testWidgets(
        'when Draft comment is clicked with simplify picked in its box, and refused, '
        'then the box holds the pick again.',
        (tester) async {
          await startWithReview(tester, backend, frame: FakeFrame());
          await openReviewOnFile(tester, 'picker.dart');
          await askDesignPages(tester, reviewCode);
          backend.pageRefusals[ReviewPage.id] = 'Its chat is archived';

          await pickIn(tester, fieldOf(talkCard), r'Say $simp');
          await tester.tap(inTalkCard(find.text(DraftCommentChip.label)));
          await letPageSettle(tester);

          expect(picksIn(tester, fieldOf(talkCard)), [r'$simplify']);
        },
      );
    },
  );

  group(
    "Given kestrel's Notes, lib/greeting.dart in kestrel, and Design pages, whose agent is Claude Code,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = kestrelsNotes()
          ..shortcuts = {
            DecisionsPage.designPages.id: ShortcutsPage.claudeLists,
          };
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        'when the file is picked in a quick note titled Greeting, the note kept, and then sent to Design pages, '
        "then your message goes with the pick where it stands after the title, and the chat's thread draws it as its chip.",
        (tester) async {
          await startWith(tester, backend, chat: DecisionsPage.designPages.id);
          await openNoteDialog(tester);

          await tester.enterText(titleField, 'Greeting');
          await pickIn(tester, noteBox, 'Look at #greet');
          await keepNote(tester);
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.notes,
          );
          await openSendTo(tester, noteCard('Greeting'));
          await tester.tap(rowOf('Design pages'));
          await settle(tester);
          await showChat(tester, DecisionsPage.designPages.id);

          expect(
            (
              sent: sentAs(backend.sent.single.$2, backend.chipsSent.single.$2),
              drawn: pickedInChat(tester).join(' '),
            ),
            (
              sent: 'Greeting\n\nLook at {file $kestrelsGreeting}',
              drawn: '#$greeting',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a note of kestrel's from before, titled Greeting, lib/greeting.dart picked in it, and Design pages, whose agent is Claude Code, "
    'when the note is sent to Design pages, '
    'then your message goes with the pick where it stands after the title.',
    (tester) async {
      final backend = FakeBackend(
        chats: [DecisionsPage.designPages],
        projects: const [Projects.kestrel],
        notes: {
          Projects.kestrel.id: [
            Note(
              id: 'b6d0c1de-3f8c-4d7c-9a55-1d2f0c6b7a10',
              project: Projects.kestrel.id,
              title: 'Greeting',
              text: 'Look at #$kestrelsGreeting first',
              chips: const [
                MessageChip(
                  kind: ChipKind.file,
                  start: 8,
                  end: 49,
                  value: kestrelsGreeting,
                ),
              ],
              updatedAt: DateTime(2026, 11, 6, 14),
            ),
          ],
        },
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await openSendTo(tester, noteCard('Greeting'));
      await tester.tap(rowOf('Design pages'));
      await settle(tester);

      expect(
        sentAs(backend.sent.single.$2, backend.chipsSent.single.$2),
        'Greeting\n\nLook at {file $kestrelsGreeting} first',
      );
    },
  );
}
