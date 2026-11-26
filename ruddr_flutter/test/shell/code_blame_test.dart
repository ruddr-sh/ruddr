import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/code_blame.dart';

import '../support/code_cursor.dart';
import '../support/motion.dart' show midMotion;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show TeamState;
import '../support/nested_code.dart';
import '../support/pages.dart' show letPageSettle, pagesTime;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'files_cursor_test.dart' show showNestedFile;
import 'review_cursor_test.dart' show showChanged, showNested;

// Blame on the cursor's line (A153; review.md, *Round 4*): who wrote it,
// when, and its commit's subject, a line Ruddr's team landed naming its
// member and its unit; a rest on it opens the commit's card, whose one
// button opens it in History where the review lists it. The review's code
// and Files' alike.

void main() {
  group(
    'Given the nested picker shown in the review at its second commit, git blaming it there,',
    () {
      testWidgets(
        'when a click puts the cursor on line 3, which A152 landed, '
        'then its line ends with its member, its unit, when it landed and its subject.',
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );

          await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

          expect(
            blameOn(tester, reviewCode, NestedCode.line(3)),
            'app-implementer · A152 · 2 h ago · '
            'feat: The picker keeps its scopes',
          );
        },
      );

      testWidgets(
        "when a click puts the cursor on line 1, Dana Reyes's of 20 September, "
        'then its line ends with its author, its date and its subject.',
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );

          await clickWord(tester, reviewCode, NestedCode.line(1), 'Picker');

          expect(
            blameOn(tester, reviewCode, NestedCode.line(1)),
            'Dana Reyes · Sep 20 · refactor: Pick reads its model once',
          );
        },
      );

      testWidgets('when a click puts the cursor on line 4, not committed yet, '
          'then its line ends with Not committed yet.', (tester) async {
        await showNested(
          tester,
          NestedCode.reviewBackend(
            blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
          ),
        );

        await clickWord(tester, reviewCode, NestedCode.line(4), 'keep');

        expect(
          blameOn(tester, reviewCode, NestedCode.line(4)),
          'Not committed yet',
        );
      });

      testWidgets(
        "when the pointer rests on line 3's blame, "
        'then its card names its member, its unit and round, its subject, its sha and when it landed.',
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );
          await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

          await restClickedMouseOn(tester, blameEndIn(reviewCode));

          expect(blameCardWords(tester), [
            'app-implementer',
            'A152, round 3',
            'feat: The picker keeps its scopes',
            'c2c2c2c',
            'landed 2 h ago',
          ]);
        },
      );

      testWidgets(
        "when the pointer rests on line 3's blame and its card's button is clicked, "
        'then the review shows its commit, the review\'s second.',
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );
          await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

          await restClickedMouseOn(tester, blameEndIn(reviewCode));
          await tester.tap(blameHistoryButton);
          await letPageSettle(tester);

          expect(
            inReview(
              find.byWidgetPredicate(
                (widget) =>
                    widget is RichText &&
                    widget.text.toPlainText().startsWith(
                      ReviewPage.secondCommit.subject,
                    ),
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the pointer rests on line 1's blame, a commit the review doesn't list, "
        'then its card names its author and when it was committed, with no button.',
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );
          await clickWord(tester, reviewCode, NestedCode.line(1), 'Picker');

          await restClickedMouseOn(tester, blameEndIn(reviewCode));

          expect(
            (
              words: blameCardWords(tester).join(' | '),
              buttons: blameHistoryButton.evaluate().length,
            ),
            (
              words:
                  'Dana Reyes | refactor: Pick reads its model once | '
                  'd4d4d4d | committed Sep 20',
              buttons: 0,
            ),
          );
        },
      );
    },
  );

  // Fixed in A153's second round: a blame read of a head the review hadn't
  // come to was shown on its lines (SPEC §12.5).
  group(
    'Given the nested picker shown in the review at its second commit, git blaming it already at a third the review has not come to,',
    () {
      testWidgets('when a click puts the cursor on line 3, '
          'then its line ends with no blame.', (tester) async {
        await showNested(
          tester,
          NestedCode.reviewBackend(
            blame: NestedCode.blameAt(pagesTime, head: ReviewPage.third),
          ),
        );

        await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

        expect(blameOn(tester, reviewCode, NestedCode.line(3)), isNull);
      });

      testWidgets(
        'when a click puts the cursor on line 3 and the review then comes at the third commit, '
        'then its line ends with its member, its unit, when it landed and its subject.',
        (tester) async {
          final backend = NestedCode.reviewBackend(
            blame: NestedCode.blameAt(pagesTime, head: ReviewPage.third),
          );
          await showNested(tester, backend);

          await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');
          backend.tellReview(NestedCode.reviewAtThird());
          await letPageSettle(tester);

          expect(
            blameOn(tester, reviewCode, NestedCode.line(3)),
            'app-implementer · A152 · 2 h ago · '
            'feat: The picker keeps its scopes',
          );
        },
      );
    },
  );

  // Fixed in A153's second round: the blame starts with the cursor on a
  // line around the change, so that one never shown can't pass.
  testWidgets(
    "Given the picker's first change shown in the review, git blaming each line at its head, "
    'when a click puts the cursor on a line around it and then on its removed line, '
    'then the line around it ended with its blame, and the removed line ends with none.',
    (tester) async {
      const around = '    final models = ref.watch(modelsProvider);';
      const removed = '    return ModelList(models);';
      final backend = ReviewPage.backend(
        blames: {
          ReviewPage.picker: CodeBlame(
            path: ReviewPage.picker,
            head: ReviewPage.second,
            commits: const [
              CodeBlameCommit(
                sha: ReviewPage.first,
                author: 'Dana Reyes',
                subject: 'feat: Pick a model by its name',
              ),
            ],
            lines: List.filled(ReviewPage.pickerAtHead.length, 0),
          ),
        },
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('picker.dart')));
      await letPageSettle(tester);

      await clickWord(tester, reviewCode, around, 'models');
      final aroundEnded = blameOn(tester, reviewCode, around);
      await clickWord(tester, reviewCode, removed, 'ModelList');

      expect(
        (around: aroundEnded, removed: blameOn(tester, reviewCode, removed)),
        (around: 'Dana Reyes · feat: Pick a model by its name', removed: null),
      );
    },
  );

  // Fixed in A153's second round: unwrapped, the lines scrolled sideways
  // only as far as the widest line's text, not its blame.
  testWidgets(
    'Given a line added in the review too long for the code, unwrapped, git blaming it at the review\'s head, '
    'when End takes the cursor to its end and the code is scrolled across as far as it goes, '
    'then its blame ends inside the code.',
    (tester) async {
      final line = 'start ${List.filled(300, 'word').join(' ')}';
      await showChanged(
        tester,
        oneChangeBackend(
          path: 'lib/long.dart',
          lines: [line],
          first: 1,
          last: 1,
          blame: CodeBlame(
            path: 'lib/long.dart',
            head: ReviewPage.second,
            commits: [
              CodeBlameCommit(
                sha: ReviewPage.second,
                author: 'Dana Reyes',
                at: DateTime(2026, 9, 20, 10, 15),
                subject: 'feat: Words, one after another, as far as they go',
              ),
            ],
            lines: const [0],
          ),
        ),
        'long.dart',
      );
      await clickWord(tester, reviewCode, line, 'start');
      await pressKeys(tester, [
        LogicalKeyboardKey.keyZ,
      ], held: LogicalKeyboardKey.altLeft);

      await pressKeys(tester, [LogicalKeyboardKey.end]);
      final across = codeAcrossIn(tester, reviewCode)!;
      across.jumpTo(across.position.maxScrollExtent);
      await letPageSettle(tester);

      expect(
        tester.getRect(blameEndIn(reviewCode)).right,
        lessThanOrEqualTo(tester.getRect(reviewCode).right),
      );
    },
  );

  group("Given herdr's Files with the nested picker open, git blaming it,", () {
    testWidgets(
      'when a click puts the cursor on line 3, which A152 landed, '
      'then its line ends with its member, its unit, when it landed and its subject.',
      (tester) async {
        await showNestedFile(
          tester,
          NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
        );

        await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

        expect(
          blameOn(tester, filesCode, NestedCode.line(3)),
          'app-implementer · A152 · 2 h ago · '
          'feat: The picker keeps its scopes',
        );
      },
    );

    testWidgets(
      "when the pointer rests on line 3's blame, "
      'then its card names its member and its unit, with no button: Files has no History.',
      (tester) async {
        await showNestedFile(
          tester,
          NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
        );
        await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

        await restClickedMouseOn(tester, blameEndIn(filesCode));

        expect(
          (
            words: blameCardWords(tester).take(2).join(' | '),
            buttons: blameHistoryButton.evaluate().length,
          ),
          (words: 'app-implementer | A152, round 3', buttons: 0),
        );
      },
    );
  });

  // Fixed in A153's second round: a land names its member by its name
  // alone, and its face was found by that name in any team of the project.
  testWidgets(
    "Given herdr's Files with the nested picker open, git blaming it, Design pages' team and Brief's each with an app-implementer, "
    "when the pointer rests on line 3's blame, which one of them landed, "
    'then neither its line nor its card shows a face, its card naming app-implementer.',
    (tester) async {
      final briefs = TeamState.member(
        id: 34,
        name: 'app-implementer',
        title: 'app-implementer',
        of: CodeWork.brief,
        kind: AgentKind.claude,
        seed: 'b7q1',
      );
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          blame: NestedCode.blameAt(CodeWork.now),
          chats: [
            for (final chat in CodeWork.chats)
              if (chat.id == CodeWork.designPages.id)
                chat.copyWith(
                  members: [
                    Member(
                      chat: CodeWork.implementer.id,
                      name: 'app-implementer',
                    ),
                  ],
                )
              else if (chat.id == CodeWork.brief.id)
                chat.copyWith(
                  members: [Member(chat: briefs.id, name: 'app-implementer')],
                )
              else
                chat,
            briefs,
          ],
        ),
      );
      await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

      await restClickedMouseOn(tester, blameEndIn(filesCode));

      expect(
        (
          line: find
              .descendant(
                of: find.byType(CodeBlameEnd),
                matching: find.byType(ChatAvatar),
              )
              .evaluate()
              .length,
          card: find
              .descendant(
                of: find.byType(CodeBlameCard),
                matching: find.byType(ChatAvatar),
              )
              .evaluate()
              .length,
          who: blameCardWords(tester).first,
        ),
        (line: 0, card: 0, who: 'app-implementer'),
      );
    },
  );

  // Fixed in A153's third round: wrapped, the cursor's end was put past a
  // last row its text filled, out of the code's reach; and in its fourth,
  // the row more it took then stood at once, the code below jumping.
  testWidgets(
    'Given two lines added in the review, wrapped, git blaming the first to an author whose name is wider than the code and the second to Dana Reyes, the cursor on the second, '
    'when a click puts the cursor on the first, its motion midway, and then one puts it on the second again, '
    'then the second line glides down part of a row, stands a whole row down, and stands back where it stood.',
    (tester) async {
      const first = '    keep(early);';
      const second = '    keep(late);';
      await showChanged(
        tester,
        oneChangeBackend(
          path: 'lib/keeper.dart',
          lines: const [first, second],
          first: 1,
          last: 2,
          blame: CodeBlame(
            path: 'lib/keeper.dart',
            head: ReviewPage.second,
            commits: [
              CodeBlameCommit(
                sha: ReviewPage.second,
                author: 'Robin ${List.filled(80, 'Vale').join('-')}',
                at: DateTime(2026, 9, 20, 10, 15),
                subject: 'feat: Keep what came early',
              ),
              CodeBlameCommit(
                sha: ReviewPage.first,
                author: 'Dana Reyes',
                at: DateTime(2026, 9, 20, 10, 15),
                subject: 'feat: Keep what came late',
              ),
            ],
            lines: const [0, 1],
          ),
        ),
        'keeper.dart',
      );
      await clickWord(tester, reviewCode, second, 'late');
      Finder line(String text) =>
          find.descendant(of: reviewCode, matching: lineTextReading(text));
      double secondTop() => tester.getTopLeft(line(second)).dy;
      final stood = secondTop();
      final row = stood - tester.getTopLeft(line(first)).dy;

      await tester.tapAt(
        wordIn(tester, line(first), 'early'),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = secondTop();
      await letPageSettle(tester);
      final grown = secondTop();
      await clickWord(tester, reviewCode, second, 'late');
      final back = secondTop();

      expect(
        (
          partway: midway > stood && midway < stood + row,
          grown: (grown - stood).toStringAsFixed(2),
          back: (back - stood).toStringAsFixed(2),
        ),
        (partway: true, grown: row.toStringAsFixed(2), back: '0.00'),
      );
    },
  );
}
