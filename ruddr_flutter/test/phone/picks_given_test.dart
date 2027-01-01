import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show DraftCommentChip;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/lists_in_every_box_test.dart' show askField, greeting;
import '../shell/note_to_agent_test.dart'
    show designPages, emulator, rowOf, sendIn;
import '../shell/notes_test.dart' show textField;
import '../shell/page_answers_test.dart' show actionOf, editBox;
import '../shell/picks_given_test.dart'
    show harborsGreeting, kestrelsGreeting, pickedInChat, startField;
import '../shell/review_notes_test.dart' show line42;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart' show backendOn;
import '../support/issues.dart' show clickInStart;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart' as phone;
import '../support/phone_issues.dart';
import '../support/picks.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/quiet_fixtures.dart' show QuietPage;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import '../support/state_strip.dart'
    show inState, openState, showRound2OnPhone, tapAndLetEnd;
import '../support/thread_cards.dart' show askDesignPages, fieldOf, talkCardIn;
import 'issue_screen_test.dart' show boxWords, inFoot;
import 'note_to_agent_test.dart' show kestrelsNotes, openNotesOnThePhone;
import 'page_answers_test.dart'
    show editSend, inP9Thread, openP9, startOnPhone, tapOnP9;
import 'review_github_threads_test.dart' show inSheetThread, sheetGitHubThread;

// What you pick with `$` and `#` in any box on the phone goes to its agent
// as you picked it in its chat, and your words then draw it as its chip
// (A551, over S757; shortcuts.md, *The agent gets each chip in its own
// form*), as on the desktop (shell/picks_given_test).

void main() {
  readsSemantics();

  group(
    "Given P8 of Design pages open on the phone, whose agent, Claude Code, lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = DecisionsPage.backend()
          ..shortcuts = {DecisionsPage.p8.chat: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        'when simplify and the file are picked in its box and its ↑ tapped, '
        'then its note goes with both picks, and its thread draws both as their chips.',
        (tester) async {
          await phone.showPhoneDecision(tester, backend, DecisionsPage.p8.id);

          await tapPickIn(
            tester,
            phone.decisionField,
            r'Run $simp',
            'simplify',
          );
          await tapPickIn(tester, phone.decisionField, 'on #greet', greeting);
          await phone.tapAndSettle(
            tester,
            phone.onDecision(find.byType(SendButton)),
          );

          final note = backend.decided.single.$2;
          expect(
            (
              kind: note.kind,
              sent: sentAs(note.text, note.chips),
              drawn: picksIn(
                tester,
                phone.inDecisionThread(find.byType(BubbleView)),
              ).join(' '),
            ),
            (
              kind: DecisionEntryKind.note,
              sent: 'Run {skill simplify} on {file $kestrelsGreeting} ',
              drawn: '\$simplify #$greeting',
            ),
          );
        },
      );

      testWidgets(
        "when simplify is picked in its box on its first option's page, its Answer tapped, and P8 opened again, "
        'then the answer goes with the pick, and its thread draws it as its chip.',
        (tester) async {
          await phone.showPhoneDecision(tester, backend, DecisionsPage.p8.id);
          await phone.swipeToOption(tester, pages: 1);

          await tapPickIn(
            tester,
            phone.decisionField,
            r'Prefer it after $simp',
            'simplify',
          );
          await phone.tapAndSettle(tester, phone.answerButton);
          await phone.openPhoneDecision(tester, DecisionsPage.p8.id);

          final answer = backend.decided.single.$2;
          expect(
            (
              kind: answer.kind,
              sent: sentAs(answer.text, answer.chips),
              drawn: picksIn(
                tester,
                phone.inDecisionThread(find.byType(BubbleView)),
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
    },
  );

  testWidgets(
    "Given P9 of Design pages' page on the phone, whose notes go together, your note on it waiting with simplify picked in it, and lib/greeting.dart in its project, "
    'when its Edit is tapped, the file picked after its words, and ↑ tapped, '
    'then the edit goes with both picks, and the note draws both as their chips.',
    (tester) async {
      final backend = PagesPage.backend(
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
      await startOnPhone(tester, backend);
      await openP9(tester);
      final note = inP9Thread(find.byType(BubbleView)).last;
      await tapOnP9(tester, note);
      await phone.tapAndSettle(tester, actionOf(note, 'Edit'));

      await tapPickIn(tester, editBox, ' on #greet', greeting);
      await phone.tapAndSettle(tester, editSend);

      expect(
        (
          kept: sentAs(
            backend.decisionNotesEdited.single.$3,
            backend.chipsSent.single.$2,
          ),
          drawn: picksIn(tester, inP9Thread(find.byType(BubbleView))).join(' '),
        ),
        (
          kept: 'Try {skill simplify} first on {file $kestrelsGreeting} ',
          drawn: '\$simplify #$greeting',
        ),
      );
    },
  );

  testWidgets(
    "Given Round 2's state open on the phone, its S25 unfolded, whose agent lists simplify, and lib/greeting.dart in its project, "
    "when simplify and the file are picked in the block's box and its ↑ tapped, "
    "then the question goes with both picks, and the block's thread draws both as their chips.",
    (tester) async {
      final backend = QuietPage.backend(
        chats: QuietPage.alone(QuietPage.phoneChats),
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      )..shortcuts = {QuietPage.round2.id: ShortcutsPage.claudeLists};
      holdFile(backend, Projects.kestrel, greeting);
      await showRound2OnPhone(tester, backend);
      await openState(tester);
      await tapAndLetEnd(
        tester,
        inState(find.text('S25 · Projects and notes')),
      );
      final field = inState(find.byType(EditableText));

      await tapPickIn(tester, field, r'Would $simp', 'simplify');
      await tapPickIn(tester, field, 'do for #greet', greeting);
      await tapAndLetEnd(tester, inState(find.byType(SendButton)));

      final asked = backend.questions.single.$3;
      expect(
        (
          sent: sentAs(asked.text, asked.chips),
          drawn: picksIn(tester, inState(find.byType(BubbleView))).join(' '),
        ),
        (
          sent: 'Would {skill simplify} do for {file $kestrelsGreeting} ',
          drawn: '\$simplify #$greeting',
        ),
      );
    },
  );

  group(
    "Given Ask an agent's sheet open on harbor's PR #5602 on the phone, lib/greeting.dart in harbor, and a reviewer to start on Codex, which lists skill-creator,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HarborAsk.backend()
          ..shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists}
          ..shortcutsFor = {AgentKind.codex: ShortcutsPage.codexLists};
        holdFile(backend, MadeUp.harbor, greeting);
      });

      testWidgets(
        'when the file is picked in its box and Docs pass tapped, '
        "then the ask goes with the pick, and Docs pass's thread draws it as its chip.",
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await pressRowLong(tester, 5602);
          await tapInRowMenu(tester, 'Ask an agent');

          await typeIn(tester, askField, '');
          await tapPickIn(tester, askField, 'Start at #greet', greeting);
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
        "when New chat's card is opened, Reviewer picked in it, skill-creator picked in the box, and Start reviewer tapped, "
        'then the reviewer starts with the pick, and its thread draws it as its chip.',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await pressRowLong(tester, 5602);
          await tapInRowMenu(tester, 'Ask an agent');
          await clickInSheet(tester, 'New chat');
          await pickRoleInAsk(tester, 'Reviewer');

          await typeIn(tester, askField, '');
          await tapPickIn(
            tester,
            askField,
            r'Review with $skill',
            'skill-creator',
          );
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
    },
  );

  group(
    "Given harbor's issue #6150 on the phone, no chat on it, lib/greeting.dart in harbor, and Docs pass and a new chat on Claude Code, which lists simplify,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendOn()
          ..shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists}
          ..shortcutsFor = {AgentKind.claude: ShortcutsPage.claudeLists};
        holdFile(backend, MadeUp.harbor, greeting);
      });

      testWidgets(
        "when the file is picked in Start's box and Docs pass tapped, "
        "then the ask goes with the pick, and Docs pass's thread draws it as its chip.",
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await tester.tap(inFoot(StartIssueSheet.head));
          await waitOutMotion(tester);

          await typeIn(tester, startField, '');
          await tapPickIn(tester, startField, 'Start at #greet', greeting);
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
        "when New chat's card is opened in Start, simplify picked in the box, and Start chat tapped, "
        'then the new chat starts with the pick, and its thread draws it as its chip.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await tester.tap(inFoot(StartIssueSheet.head));
          await waitOutMotion(tester);
          await clickInStart(tester, 'New chat');

          await typeIn(tester, startField, '');
          await tapPickIn(tester, startField, r'Plan with $simp', 'simplify');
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
    },
  );

  testWidgets(
    "Given harbor's issue #6150 on the phone, Docs pass working on it, whose agent lists simplify, "
    'when simplify is picked in its box and Draft reply tapped, '
    "then the ask goes with the pick, and the issue's thread draws it as its chip.",
    (tester) async {
      final backend = backendOn(chat: MadeUp.docsPass.id)
        ..shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists};
      await openLocalDatabaseOnPhone(tester, backend);
      await openBox(tester);

      await tapPickIn(tester, boxWords, r'Say $simp', 'simplify');
      await tapInBox(tester, DraftCommentChip.replyLabel);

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

  testWidgets(
    "Given a PR's review open on the phone, whose agent lists simplify, your talk in tvaldez's thread on GitHub opened by Ask in its sheet, "
    'when Draft comment is tapped twice, simplify picked in its box each time, '
    'then both asks go with the pick, and the thread draws both as their chips.',
    (tester) async {
      final backend = PullReview.backend()
        ..shortcuts = {ReviewPage.chat.id: ShortcutsPage.claudeLists};
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'picker.dart');
      await tester.tap(phoneLine(line42.trimLeft()));
      await letPageSettle(tester);
      await askDesignPages(tester, sheetGitHubThread);
      final box = fieldOf(talkCardIn(sheetGitHubThread));

      await pickIn(tester, box, r'Say $simp');
      await tester.tap(inReviewSheet(find.text(DraftCommentChip.label)));
      await letPageSettle(tester);
      await pickIn(tester, box, r'Again $simp');
      await tester.tap(inReviewSheet(find.text(DraftCommentChip.label)));
      await letPageSettle(tester);

      expect(
        (
          sent: [
            for (final (_, asked) in backend.pageNotes)
              sentAs(asked.words, asked.chips),
          ].join('· '),
          drawn: picksIn(
            tester,
            inSheetThread(find.byType(BubbleView)),
          ).join(' '),
        ),
        (
          sent: 'Say {skill simplify} · Again {skill simplify} ',
          drawn: r'$simplify $simplify',
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's Notes open from Projects on the phone, lib/greeting.dart in kestrel, and Design pages, whose agent is Claude Code, "
    'when the file is picked in the first note, and the note sent to Design pages, '
    "then the chat's thread draws your message with the pick as its chip.",
    (tester) async {
      final backend = kestrelsNotes()
        ..shortcuts = {designPages.id: ShortcutsPage.claudeLists};
      holdFile(backend, Projects.kestrel, greeting);
      await openNotesOnThePhone(tester, backend);

      await phone.tapAndSettle(tester, textField(emulator));
      await tapPickIn(tester, textField(emulator), '\nSee #greet', greeting);
      await phone.tapAndSettle(tester, sendIn(emulator));
      await phone.tapAndSettle(tester, rowOf('Design pages'));
      await showChat(tester, designPages.id);

      expect(
        (
          sent: sentAs(
            backend.sent.single.$2,
            backend.chipsSent.single.$2,
          ).split('\n').last,
          drawn: pickedInChat(tester).join(' '),
        ),
        (sent: 'See {file $kestrelsGreeting} ', drawn: '#$greeting'),
      );
    },
  );
}
