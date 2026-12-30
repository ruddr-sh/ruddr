import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/code_path.dart' show CodePathBar;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/review_list.dart' show unscopeLabel;
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/app.dart';
import '../support/builds.dart';
import '../support/code_cursor.dart' show clickWord;
import '../support/fixtures.dart' show Projects;
import '../support/go_to.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show listRowOf;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'reopen_view_test.dart' show clickReopen;
import 'review_card_test.dart' show boxInCode;
import 'review_chat_link_test.dart' show cardsIn, linkIn;
import 'review_notes_test.dart' show ctrlClick, dragGutter;
import 'state_today_test.dart' show openToday;
import 'team_review_test.dart' show openTeamReview;

// A unit you pick scopes a team's review (A297; review.md, *A unit scopes
// the review*, review-r5/p2 A; page 72's #unit-c): from its row, its card
// in the state strip, or its folder in the path, the code, the counts,
// Files, Threads and Commits hold its own alone, its chip over the keys
// says so, and × or Escape brings the team's back. Units keeps every unit,
// its row selected; the folder in the path, once scoped, opens its menu;
// clearing keeps what the code shows (A297's answer). A note written in
// the scope lands on its path, as on the team's review.

/// Clicks the review list's row or key reading [words], and waits out what
/// it moves.
Future<void> clickInList(WidgetTester tester, String words) async {
  await tester.tap(inReviewList(find.text(words)).last);
  await letPageSettle(tester);
}

/// Clicks the path's segment reading [words], over the code, and waits out
/// what it moves.
Future<void> clickInPath(WidgetTester tester, String words) async {
  await tester.tap(
    inReview(
      find.descendant(of: find.byType(CodePathBar), matching: find.text(words)),
    ),
  );
  await letPageSettle(tester);
}

/// Units' rows, each by its label, and whether it's selected.
List<(String, bool)> unitRowsOf(WidgetTester tester) => [
  for (final row in tester.widgetList<ListButton>(
    inReviewList(find.byType(ListButton)),
  ))
    if (row.label case final label? when RegExp(r'^[A-Z]\d+ ').hasMatch(label))
      (label, row.selected ?? false),
];

/// The list's texts down to its keys: the chip's, while it stands, the
/// progress, then the keys.
List<String> listHeadOf(WidgetTester tester) {
  final listed = reviewListed(tester);
  final last = listed.indexWhere((each) => each.startsWith('Commits'));
  return listed.take(last + 1).toList();
}

/// Your note on A110's card.dart line 1, at 17:20.
final a110Note = PageEntry(
  kind: PageEntryKind.note,
  at: StatePage.at(17, 20),
  id: 'n1',
  note: 'n1',
  words: 'Can this fit on screen?',
  path: 'A110/lib/src/shell/card.dart:1',
  text: 'final card = Card.around(pointer);',
  address: TeamReview.a110,
);

/// [a110Note]'s line in Sync v2's chat, which links to its thread.
final a110NoteLine = PageLine(
  id: 'page:9:n1',
  at: a110Note.at,
  page: TeamReview.id,
  entry: a110Note,
);

/// Sync v2's team's work of A110 and S128 ([TwoUnits]) on the server, its
/// review's row and card in Sync v2's chat, with [note] on the review and
/// [line] after its card in the chat.
FakeBackend linkedBackend(PageEntry note, PageLine line) => FakeBackend(
  chats: [TeamReview.chat, StatePage.reviewer, StatePage.implementer],
  projects: Projects.all,
  threads: {
    TeamReview.chat.id: [TeamReview.card, line],
  },
  pages: [TeamReview.row],
  pageViews: {
    TeamReview.id: AgentPageView(
      page: TeamReview.id,
      version: 0,
      file: '',
      thread: [note],
    ),
  },
  reviews: {TeamReview.id: TwoUnits.review()},
);

/// Opens the team's review docked beside Sync v2's chat, its list shown.
Future<void> openDocked(WidgetTester tester, FakeBackend backend) async {
  await showStatePage(tester, backend, TeamReview.chat.id);
  await openPageIn(tester, id: TeamReview.id);
  await showReviewList(tester);
}

/// A symbol named [name] the server's find gives, on line 1 of [path],
/// reading [text].
CodeFound symbolOn(String name, String path, String text) => (
  name: name,
  kind: 5,
  container: null,
  place: (
    place: (
      path: path,
      side: CodeSide.head,
      line: 1,
      start: 0,
      length: 5,
      text: text,
    ),
    changed: true,
    generated: false,
  ),
);

/// Opens [backend]'s team's review on All changes, puts the cursor on
/// [cursorOn]'s word in its line, drags a new note's box down the gutter
/// from [gutter]'s first line to its second, then has unit [next]'s folder
/// take a new head, its commit waiting while the box holds; and waits out
/// what each moves.
Future<void> boxWhileCommitWaits(
  WidgetTester tester,
  FakeBackend backend, {
  required (String, String) cursorOn,
  required (String, String) gutter,
  required String next,
}) async {
  await openTeamReview(tester, backend);
  await pressReviewKey(tester, 'Commits');
  await clickInList(tester, 'All changes');
  await clickWord(tester, reviewCode, cursorOn.$1, cursorOn.$2);
  await dragGutter(tester, gutter.$1, gutter.$2);
  final review = backend.reviewOf(TeamReview.id)!;
  const head = 'd4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4';
  backend.tellReview(
    TeamReview.reviewOf(
      folders: [
        for (final folder in review.folders)
          if (folder.key == next)
            ReviewFolder(
              key: folder.key,
              name: folder.name,
              branch: folder.branch,
              base: folder.base,
              head: head,
            )
          else
            folder,
      ],
      units: review.units,
      files: review.files,
      commits: [
        ...review.commits,
        ReviewCommit(
          sha: head,
          key: '$next@$head',
          folderKey: next,
          subject: 'chore: Save a checkpoint',
          author: 'implementer',
          at: DateTime(2026, 11, 6, 18),
        ),
      ],
    ),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Sync v2's team's work: what landed on sync-v2, A110 in review in round 2 adding two lines to card.dart, and S128 fixing round 1's findings adding a line to each of timing_test.dart and clock_test.dart, the reviewer's open finding on A110's card.dart line 1 and on S128's clock_test.dart line 1,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          review: TwoUnits.review(),
          view: TwoUnits.findings(),
        ),
      );

      testWidgets(
        "when S128's row is clicked, "
        'then its chip stands over the progress and the keys, S128 and its title over its member, where it stands and its 2 files, and the progress counts its 2 changes alone (review-r5/p2 A).',
        (tester) async {
          await openTeamReview(tester, backend);

          await clickInList(tester, "S128 The server's timing tests hold");

          expect(listHeadOf(tester), [
            "S128 The server's timing tests hold",
            "implementer · fixing round 1's findings · 2 files",
            '2 changes to review',
            '+2 −0',
            'Units 2',
            'Files 2',
            'Threads 1',
            'Commits 1',
          ]);
        },
      );

      testWidgets(
        "when S128's row is clicked, "
        'then the bar says S128 and its 2 files, and Landed since main is gone from it (review-r5/p2 A).',
        (tester) async {
          await openTeamReview(tester, backend);

          await clickInList(tester, "S128 The server's timing tests hold");

          expect(
            (
              detail: inReview(find.text('S128 · 2 files')).evaluate().length,
              landed: inReview(
                find.bySemanticsLabel(RegExp('^Landed since main')),
              ).evaluate().length,
            ),
            (detail: 1, landed: 0),
          );
        },
      );

      testWidgets("when S128's row is clicked and Files is clicked, "
          "then Files holds S128's two files alone (review-r5/p2 A).", (
        tester,
      ) async {
        await openTeamReview(tester, backend);
        await clickInList(tester, "S128 The server's timing tests hold");

        await pressReviewKey(tester, 'Files');

        expect(reviewListed(tester).skip(8), [
          'S128',
          "· The server's timing tests hold",
          'test',
          '2',
          // Its one open thread, then its one change left.
          'clock_test.dart',
          '1',
          '1',
          'timing_test.dart',
          '1',
        ]);
      });

      testWidgets(
        "when Files is clicked and S128's timing_test.dart is marked reviewed, "
        'then the row of its folder, test, counts the 1 change left.',
        (tester) async {
          await openTeamReview(tester, backend);

          await pressReviewKey(tester, 'Files');
          await backend.markReviewFile(
            TeamReview.id,
            'S128/test/timing_test.dart',
            true,
          );
          await letPageSettle(tester);

          expect(listRowOf(tester, 'test'), ['test', '1']);
        },
      );

      testWidgets(
        "when S128's row is clicked and Threads is clicked, "
        "then Threads holds the finding on S128's clock_test.dart alone (review-r5/p2 A).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await pressReviewKey(tester, 'Threads');

          expect(
            reviewListed(tester).skip(7).join(' / '),
            allOf(
              contains('The clock stops before the test ends.'),
              isNot(contains("The card opens past the window's edge.")),
            ),
          );
        },
      );

      testWidgets("when S128's row is clicked and Commits is clicked, "
          "then Commits holds S128's patch alone (review-r5/p2 A).", (
        tester,
      ) async {
        await openTeamReview(tester, backend);
        await clickInList(tester, "S128 The server's timing tests hold");

        await pressReviewKey(tester, 'Commits');

        expect(
          reviewListed(tester).skip(7).join(' / '),
          allOf(
            contains('S128, its patch'),
            isNot(contains('A110, its patch')),
            isNot(contains('Retry each upload once')),
          ),
        );
      });

      testWidgets(
        "when S128's row is clicked, Commits is clicked and All changes is clicked, "
        "then the code shows S128's two files alone (review-r5/p2 A).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");
          await pressReviewKey(tester, 'Commits');

          await clickInList(tester, 'All changes');

          expect(codeShown(tester), [
            "test/timing_test.dart 1 change · round 1's patch",
            '1 + clock.elapse(minute);',
            "test/clock_test.dart 1 change · round 1's patch",
            '1 + clock.stop();',
          ]);
        },
      );

      testWidgets(
        "when S128's row is clicked, "
        "then Units still lists both units, S128's row selected (A297's answer).",
        (tester) async {
          await openTeamReview(tester, backend);

          await clickInList(tester, "S128 The server's timing tests hold");

          expect(unitRowsOf(tester), [
            ('A110 A card opens around your pointer', false),
            ("S128 The server's timing tests hold", true),
          ]);
        },
      );

      testWidgets(
        "when S128's row is clicked and A110's row is clicked, "
        "then the review is narrowed to A110, its chip over the keys (A297's answer).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await clickInList(tester, 'A110 A card opens around your pointer');

          expect(listHeadOf(tester).take(3), [
            'A110 A card opens around your pointer',
            'implementer · in review, round 2 · 1 file',
            '1 change to review',
          ]);
        },
      );

      testWidgets(
        "when card.dart is clicked in Files and A110, its path's first folder, is clicked, "
        "then the review is narrowed to A110, its chip over the keys, card.dart still in the code (A297's answer).",
        (tester) async {
          await openTeamReview(tester, backend);
          await pressReviewKey(tester, 'Files');
          await clickInList(tester, 'card.dart');

          await clickInPath(tester, 'A110');

          expect(
            (
              head: listHeadOf(tester).take(3).join(' / '),
              code: codeShown(tester).join(' / '),
            ),
            (
              head:
                  'A110 A card opens around your pointer / '
                  'implementer · in review, round 2 · 1 file / '
                  '1 change to review',
              code:
                  '1 + final card = Card.around(pointer); / '
                  '2 + card.show();',
            ),
          );
        },
      );

      testWidgets(
        "when S128's row is clicked and S128, its path's first folder, is clicked, "
        "then the folder's menu opens, as any folder's does once the review is narrowed (A297's answer).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await clickInPath(tester, 'S128');

          expect(
            [
              for (final item in tester.widgetList<MenuItem>(
                find.byType(MenuItem),
              ))
                item.label,
            ],
            ['S128'],
          );
        },
      );

      testWidgets(
        "when S128's row is clicked and its chip's × is clicked, "
        "then the list holds the team's again, with no chip, the progress counting every unit's changes (A297's answer).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await tester.tap(inReviewList(find.bySemanticsLabel(unscopeLabel)));
          await letPageSettle(tester);

          expect(listHeadOf(tester), [
            '4 changes to review',
            '+5 −0',
            'Units 2',
            'Files 4',
            'Threads 2',
            'Commits 3',
          ]);
        },
      );

      testWidgets(
        "when S128's row is clicked and Escape is pressed, "
        "then the list holds the team's again, with no chip, the progress counting every unit's changes (A297's answer).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(listHeadOf(tester), [
            '4 changes to review',
            '+5 −0',
            'Units 2',
            'Files 4',
            'Threads 2',
            'Commits 3',
          ]);
        },
      );

      testWidgets("when S128's row is clicked and its chip's × is clicked, "
          "then the code still shows S128's patch (A297's answer).", (
        tester,
      ) async {
        await openTeamReview(tester, backend);
        await clickInList(tester, "S128 The server's timing tests hold");

        await tester.tap(inReviewList(find.bySemanticsLabel(unscopeLabel)));
        await letPageSettle(tester);

        expect(codeShown(tester), [
          "test/timing_test.dart 1 change · round 1's patch",
          '1 + clock.elapse(minute);',
          "test/clock_test.dart 1 change · round 1's patch",
          '1 + clock.stop();',
        ]);
      });

      testWidgets(
        "when S128's row is clicked and a note on timing_test.dart's line 1 is written and sent, "
        "then the server keeps it on S128's timing_test.dart line 1, by its path in the team's review (review-r5/p2 A).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await ctrlClick(tester, 'clock.elapse(minute);');
          await tester.enterText(inReview(find.byType(EditableText)), 'Why?');
          await tester.pump();
          await tester.tap(inReview(find.text('Add note')));
          await letPageSettle(tester);

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                '$page ${entry.path} ${entry.words}',
            ],
            ['${TeamReview.id} S128/test/timing_test.dart:1 Why?'],
          );
        },
      );
    },
  );

  group(
    "Given Sync v2's state with Conflict resolution, A1, in review in its third round, and its team's review holding A1's patch, adding a line to merge.dart, and S128's, adding a line to clock_test.dart,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          state: StatePage.today.copyWith(units: [StatePage.conflictsUnit]),
          review: TwoUnits.conflictsAndS128(),
        ),
      );

      testWidgets(
        "when the mouse rests on its re-review's bar and its card's Review is clicked, "
        'then the review opens narrowed to A1, its chip over the keys and the progress counting its 1 change alone (review-r5/p2 A).',
        (tester) async {
          await openToday(tester, backend);
          await restMouseOn(
            tester,
            barOf('Conflict resolution', TodayWork.review).last,
          );

          await tester.tap(onCard(find.text('Review')));
          await letPageSettle(tester);

          expect(listHeadOf(tester).take(3), [
            'A1 Conflict resolution',
            'implementer · in review, round 3 · 1 file',
            '1 change to review',
          ]);
        },
      );
    },
  );

  group(
    "Given Sync v2's team's work of A110 and S128, in a desktop window with another build installed,",
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = TeamReview.backend(review: TwoUnits.review());
        install = FakeInstall(build: 'b2');
      });

      testWidgets(
        "when S128's row is clicked, Reopen is clicked and the app it starts comes up, "
        "then the review stands narrowed to S128, its chip over the keys (A251; A297).",
        (tester) async {
          await openTeamReview(
            tester,
            backend,
            frame: FakeFrame(),
            overrides: runningBuild('b1', install: install),
          );
          await clickInList(tester, "S128 The server's timing tests hold");

          final args = await clickReopen(tester, install);
          await startReopened(
            tester,
            args,
            backend: backend,
            frame: FakeFrame(),
            web: FakePageWeb(),
          );

          expect(listHeadOf(tester).take(3), [
            "S128 The server's timing tests hold",
            "implementer · fixing round 1's findings · 2 files",
            '2 changes to review',
          ]);
        },
      );
    },
  );

  group(
    "Given S128 picked from its row in Sync v2's team's review, docked beside its chat, where your note on A110's card.dart line 1, Can this fit on screen?, is linked,",
    () {
      testWidgets("when the note's link in the chat is clicked, "
          "then A110's thread opens on its lines (A297's answer 2).", (
        tester,
      ) async {
        await openDocked(tester, linkedBackend(a110Note, a110NoteLine));
        await clickInList(tester, "S128 The server's timing tests hold");

        await tester.tapOnText(linkIn(a110NoteLine, 'card.dart 1'));
        await letPageSettle(tester);

        expect(
          (
            card: cardsIn(tester),
            line: codeShown(
              tester,
            ).contains('1 + final card = Card.around(pointer);'),
          ),
          (card: 'n1', line: true),
        );
      });

      testWidgets(
        "when the note's link in the chat is clicked and the review's list is shown again, "
        "then the list holds the team's again, with no chip, the progress counting every unit's changes (A297's answer 2).",
        (tester) async {
          await openDocked(tester, linkedBackend(a110Note, a110NoteLine));
          await clickInList(tester, "S128 The server's timing tests hold");

          await tester.tapOnText(linkIn(a110NoteLine, 'card.dart 1'));
          await letPageSettle(tester);
          await showReviewList(tester);

          expect(listHeadOf(tester), [
            '4 changes to review',
            '+5 −0',
            'Units 2',
            'Files 4',
            'Threads 1',
            'Commits 3',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's team's review docked beside its chat, your note on A110's card.dart line 1 opened from its link in the chat, and the review's list shown again, "
    "when S128's row is clicked and the review's list is shown again, "
    "then S128's chip stands over the list, and no thread's card is open (A297's answer 2).",
    (tester) async {
      await openDocked(tester, linkedBackend(a110Note, a110NoteLine));
      await tester.tapOnText(linkIn(a110NoteLine, 'card.dart 1'));
      await letPageSettle(tester);
      await showReviewList(tester);

      await clickInList(tester, "S128 The server's timing tests hold");
      await showReviewList(tester);

      expect(
        (chip: listHeadOf(tester).first, card: cardsIn(tester)),
        (chip: "S128 The server's timing tests hold", card: ''),
      );
    },
  );

  group(
    "Given Sync v2's team's review on All changes, your cursor on S128's clock_test.dart, a new note's box begun from the gutter on A110's card.dart, and A110's next commit waiting,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TeamReview.backend(review: TwoUnits.review()));

      testWidgets(
        "when S128's folder in the path is clicked, "
        "then A110's box closes, as leaving its file does, and its commit goes in (review/p5 D; A297's round 2).",
        (tester) async {
          await boxWhileCommitWaits(
            tester,
            backend,
            cursorOn: ('clock.stop();', 'clock'),
            gutter: ('final card = Card.around(pointer);', 'card.show();'),
            next: 'A110',
          );

          await clickInPath(tester, 'S128');

          expect(
            (
              boxes: boxInCode.evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (boxes: 0, waits: 0),
          );
        },
      );

      testWidgets(
        "when S128's folder in the path is clicked and its chip's × is clicked, "
        "then A110's box stays closed, and no commit waits (review/p5 D; A297's round 2).",
        (tester) async {
          await boxWhileCommitWaits(
            tester,
            backend,
            cursorOn: ('clock.stop();', 'clock'),
            gutter: ('final card = Card.around(pointer);', 'card.show();'),
            next: 'A110',
          );

          await clickInPath(tester, 'S128');
          await tester.tap(inReviewList(find.bySemanticsLabel(unscopeLabel)));
          await letPageSettle(tester);

          expect(
            (
              boxes: boxInCode.evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (boxes: 0, waits: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, S128 picked from its row, and a server whose find gives OverlapCard on A110's card.dart line 1 and OverlapClock on S128's clock_test.dart line 1, "
    'when Go to is opened from clock_test.dart and Overlap is typed, '
    "then it offers S128's OverlapClock alone (A297's answer 3).",
    (tester) async {
      final backend = TeamReview.backend(
        review: TwoUnits.review(),
        view: TwoUnits.findings(),
      );
      backend.reviewFoundSymbols[TeamReview.id] = [
        symbolOn(
          'OverlapCard',
          'A110/lib/src/shell/card.dart',
          'final card = Card.around(pointer);',
        ),
        symbolOn('OverlapClock', 'S128/test/clock_test.dart', 'clock.stop();'),
      ];
      await openTeamReview(tester, backend);
      await clickInList(tester, "S128 The server's timing tests hold");

      await clickWord(tester, reviewCode, 'clock.stop();', 'clock');
      await pressCtrlK(tester);
      await typeInGoTo(tester, 'Overlap');

      expect(goToShown(tester), [
        'SYMBOLS',
        '> [Overlap]Clock | class | clock_test.dart · 1',
      ]);
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, S128 picked from its row, and a server whose find gives OverlapCard on A110's card.dart line 1 and OverlapClock on S128's clock_test.dart line 1, "
    'when Go to is opened from clock_test.dart and Overlap is typed, '
    "then it asks the server's find of S128's folder alone, and offers S128's OverlapClock (S459; review-r5/p2 A).",
    (tester) async {
      final backend = TeamReview.backend(
        review: TwoUnits.review(),
        view: TwoUnits.findings(),
      );
      backend.reviewFoundSymbols[TeamReview.id] = [
        symbolOn(
          'OverlapCard',
          'A110/lib/src/shell/card.dart',
          'final card = Card.around(pointer);',
        ),
        symbolOn('OverlapClock', 'S128/test/clock_test.dart', 'clock.stop();'),
      ];
      await openTeamReview(tester, backend);
      await clickInList(tester, "S128 The server's timing tests hold");

      await clickWord(tester, reviewCode, 'clock.stop();', 'clock');
      await pressCtrlK(tester);
      await typeInGoTo(tester, 'Overlap');

      expect(
        (
          asked: backend.reviewSymbolsAskedIn.toSet().join(', '),
          shown: goToShown(tester).join('\n'),
        ),
        (
          asked: 'S128',
          shown: 'SYMBOLS\n> [Overlap]Clock | class | clock_test.dart · 1',
        ),
      );
    },
  );

  group(
    "Given Sync v2's team's review given the window, A110's and S128's patches each since your review, and S128 picked from its row,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          review: TwoUnits.review(
            since: [TwoUnits.a110Patch, TwoUnits.s128Patch],
          ),
        ),
      );

      testWidgets(
        'when Seen is clicked, '
        "then the server sees S128's folder alone, and the bar's Since your review goes (S459; review-r5/p2 A).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await tester.tap(inReview(find.text('Seen')));
          await letPageSettle(tester);

          expect(
            (
              seen: backend.reviewFoldersSeen.join(', '),
              lens: sinceLens.evaluate().length,
            ),
            (seen: 'S128', lens: 0),
          );
        },
      );

      testWidgets(
        "when Seen is clicked and the chip's × is clicked, "
        "then the team's Since your review stands, of A110's patch alone (S459; review-r5/p2 A).",
        (tester) async {
          await openTeamReview(tester, backend);
          await clickInList(tester, "S128 The server's timing tests hold");

          await tester.tap(inReview(find.text('Seen')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.bySemanticsLabel(unscopeLabel)));
          await letPageSettle(tester);

          expect(
            (
              lens: sinceLens.evaluate().length,
              since: backend.reviewOf(TeamReview.id)!.state.since.join(', '),
            ),
            (lens: 1, since: TwoUnits.a110Patch),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, S128 picked from its row, "
    "when clock_test.dart's code in its language comes, "
    "then the path over the code builds no more, as nothing it reads changed (A297's round 1; review.md, *Loading*).",
    (tester) async {
      final backend = TeamReview.backend(
        review: TwoUnits.review(),
        view: TwoUnits.findings(),
      );
      await openTeamReview(tester, backend);
      await clickInList(tester, "S128 The server's timing tests hold");

      final paths = await buildsOf<CodePathBar>(() async {
        backend.tellReview(
          backend
              .reviewOf(TeamReview.id)!
              .withCode(
                'S128/test/clock_test.dart',
                const ReviewFileCode(
                  head: {
                    1: [
                      CodeToken(0, 5, CodeKind.variable),
                      CodeToken(6, 4, CodeKind.method),
                    ],
                  },
                ),
              ),
        );
        await letPageSettle(tester);
      });

      expect(paths, 0);
    },
  );
}
