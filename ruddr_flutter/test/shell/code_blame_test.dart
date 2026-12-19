import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/code_blame.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show codeLineStyle;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/code_cursor.dart';
import '../support/motion.dart' show midMotion;
import '../support/files_fixtures.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart' show TeamState;
import '../support/nested_code.dart';
import '../support/pages.dart' show letPageSettle, pagesTime;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show historyHeadShown;
import '../support/reviews.dart';
import '../support/work_fixtures.dart' show CodeWork, withMembers;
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
        'then its line ends with its member, when it landed and its subject, as VS Code writes them (review-r5 v2).',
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
            'app-implementer (2 h ago) • feat: The picker keeps its scopes',
          );
        },
      );

      testWidgets(
        "when a click puts the cursor on line 1, Dana Reyes's of 20 September, "
        'then its line ends with its author, its date and its subject (review-r5 v2).',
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
            'Dana Reyes (Sep 20) • refactor: Pick reads its model once',
          );
        },
      );

      testWidgets(
        'when a click puts the cursor on line 3, '
        "then its blame is in the code's own type and size, in the code's ink, muted (review-r5 v2).",
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );

          await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

          final blame = blameStyleIn(tester, reviewCode);
          final code = codeLineStyle(Palette.of(tester.element(reviewCode)));
          expect(
            (
              family: blame.fontFamily,
              size: blame.fontSize,
              ink: blame.color!.withValues(alpha: 1),
              muted: blame.color!.a < code.color!.a,
            ),
            (
              family: code.fontFamily,
              size: code.fontSize,
              ink: code.color!.withValues(alpha: 1),
              muted: true,
            ),
          );
        },
      );

      testWidgets(
        'when a click puts the cursor on line 3, '
        "then its blame's words start three of the code's columns past the end of the line's text, as VS Code writes them (review-r5 v2).",
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );

          await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

          expect(
            blameGapIn(tester, reviewCode, NestedCode.line(3)),
            moreOrLessEquals(3, epsilon: .01),
          );
        },
      );

      testWidgets(
        'when a click puts the cursor on line 3, '
        "then its line takes two faint edges across it, over and under, on an added line's ground, none of its own (review-r5 v2).",
        (tester) async {
          await showNested(
            tester,
            NestedCode.reviewBackend(
              blame: NestedCode.blameAt(pagesTime, head: ReviewPage.second),
            ),
          );

          await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

          expect(lineGroundsIn(tester, reviewCode, NestedCode.line(3)), (
            edges: 2,
            ground: lineGroundsIn(
              tester,
              reviewCode,
              NestedCode.line(2),
            ).ground,
          ));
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
        "then History opens its commit, the review's second, with its header (round 5: a commit opens with its header).",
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

          expect(historyHeadShown(tester).take(2), [
            'fix',
            'Keep the picked model once',
          ]);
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
        'then its line ends with its member, when it landed and its subject (review-r5 v2).',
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
            'app-implementer (2 h ago) • feat: The picker keeps its scopes',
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
        (around: 'Dana Reyes • feat: Pick a model by its name', removed: null),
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

  group("Given kestrel's Files with the nested picker open, git blaming it,", () {
    testWidgets(
      "when the server's blame of it is held and a click puts the cursor on line 3, "
      'then its lines stand drawn, line 3 ending with no blame while it waits (S517).',
      (tester) async {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        final backend = NestedCode.filesBackend(
          blame: NestedCode.blameAt(CodeWork.now),
        )..filesBlameWait.add(held.future);
        await showNestedFile(tester, backend);

        await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

        expect(
          [
            find
                .descendant(
                  of: filesCode,
                  matching: lineTextReading(NestedCode.line(3)),
                )
                .evaluate()
                .length,
            blameOn(tester, filesCode, NestedCode.line(3)),
          ],
          [1, null],
        );
      },
    );

    testWidgets(
      'when a click puts the cursor on line 3, which A152 landed, '
      'then its line ends with its member, when it landed and its subject (review-r5 v2).',
      (tester) async {
        await showNestedFile(
          tester,
          NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
        );

        await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

        expect(
          blameOn(tester, filesCode, NestedCode.line(3)),
          'app-implementer (2 h ago) • feat: The picker keeps its scopes',
        );
      },
    );

    testWidgets(
      'when a click puts the cursor on line 3 and the mouse moves off the code, '
      'then its line takes two faint edges across it, over and under, and no ground of its own (review-r5 v2).',
      (tester) async {
        await showNestedFile(
          tester,
          NestedCode.filesBackend(blame: NestedCode.blameAt(CodeWork.now)),
        );

        await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
        await moveClickedMouseOff(tester);

        expect(lineGroundsIn(tester, filesCode, NestedCode.line(3)), (
          edges: 2,
          ground: null,
        ));
      },
    );

    testWidgets(
      "when the pointer rests on line 3's blame, "
      'then its card names its member and its unit, with no button: no team names its land.',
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
    "Given kestrel's Files with the nested picker open, git blaming it, Design pages' team and Brief's each with an app-implementer, "
    "when the pointer rests on line 3's blame, which one of them landed, "
    'then neither its line nor its card shows a face, its card naming app-implementer.',
    (tester) async {
      final briefs = TeamState.member(
        id: 34,
        name: 'app-implementer',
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

  testWidgets(
    "Given the nested picker shown in the review at its second commit, git blaming its line 3 to A152, \"The picker keeps its scopes\", which you landed for Design pages' team, the review's own, whose app-implementer is chat 32, "
    "when a click puts the cursor on line 3 and the pointer rests on its blame, "
    "then its card shows app-implementer's face beside its name, over A152's round and title, and says you landed it (L364).",
    (tester) async {
      await showNested(
        tester,
        NestedCode.reviewBackend(
          blame: NestedCode.blameAt(
            pagesTime,
            head: ReviewPage.second,
            by: CodeLanded(
              unit: 'A152',
              member: 'app-implementer',
              round: 3,
              title: 'The picker keeps its scopes',
              byYou: true,
              coordinator: CodeWork.designPages.id,
            ),
          ),
          chats: [
            ...withMembers(DecisionsPage.chats, {
              CodeWork.designPages.id: [
                Member(chat: CodeWork.implementer.id, name: 'app-implementer'),
              ],
            }),
            CodeWork.implementer,
          ],
        ),
      );
      await clickWord(tester, reviewCode, NestedCode.line(3), 'picked');

      await restClickedMouseOn(tester, blameEndIn(reviewCode));

      expect(
        (
          face: blameCardFace(tester),
          words: blameCardWords(tester).join(' | '),
        ),
        (
          face: CodeWork.implementer.id,
          words:
              'app-implementer | A152, round 3 · The picker keeps its scopes | '
              'feat: The picker keeps its scopes | c2c2c2c | '
              'landed 2 h ago, by you',
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files with the nested picker open, git blaming its line 3 to A152 of Design pages' team, whose app-implementer is chat 32, and Brief's team with an app-implementer of its own, chat 34, "
    "when the pointer rests on line 3's blame, "
    "then its card shows the face of Design pages' app-implementer, chat 32 (L364).",
    (tester) async {
      final briefs = TeamState.member(
        id: 34,
        name: 'app-implementer',
        of: CodeWork.brief,
        kind: AgentKind.claude,
        seed: 'b7q1',
      );
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          blame: NestedCode.blameAt(
            CodeWork.now,
            by: a152Of(CodeWork.designPages.id),
          ),
          chats: [
            ...withMembers(CodeWork.chats, {
              CodeWork.designPages.id: [
                Member(chat: CodeWork.implementer.id, name: 'app-implementer'),
              ],
              CodeWork.brief.id: [
                Member(chat: briefs.id, name: 'app-implementer'),
              ],
            }),
            briefs,
          ],
        ),
      );
      await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

      await restClickedMouseOn(tester, blameEndIn(filesCode));

      expect(blameCardFace(tester), CodeWork.implementer.id);
    },
  );

  testWidgets(
    "Given kestrel's Files with the nested picker open, git blaming its line 3 to A152 of Design pages' team, which names no app-implementer now, "
    "when the pointer rests on line 3's blame, "
    'then its card shows no face, naming app-implementer (L364).',
    (tester) async {
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          blame: NestedCode.blameAt(
            CodeWork.now,
            by: a152Of(CodeWork.designPages.id),
          ),
          chats: withMembers(CodeWork.chats, {
            CodeWork.designPages.id: [
              Member(chat: CodeWork.implementer2.id, name: 'app-implementer-2'),
            ],
          }),
        ),
      );
      await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

      await restClickedMouseOn(tester, blameEndIn(filesCode));

      expect(
        (face: blameCardFace(tester), who: blameCardWords(tester).first),
        (face: null, who: 'app-implementer'),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files with the nested picker open, git blaming its line 3 to A152 of a team whose coordinator's chat, 77, is gone, "
    "when the pointer rests on line 3's blame, "
    'then its card shows no face, naming app-implementer (L364).',
    (tester) async {
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          blame: NestedCode.blameAt(CodeWork.now, by: a152Of(const ChatId(77))),
        ),
      );
      await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

      await restClickedMouseOn(tester, blameEndIn(filesCode));

      expect(
        (face: blameCardFace(tester), who: blameCardWords(tester).first),
        (face: null, who: 'app-implementer'),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files with the nested picker open, git blaming its line 3 to A152 of Design pages' team, whose review holds its commit, the review's second, "
    "when the pointer rests on line 3's blame and its card's button is clicked, "
    "then Design pages' review shows that commit in its History (L364).",
    (tester) async {
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          blame: NestedCode.blameAt(
            CodeWork.now,
            by: a152Of(CodeWork.designPages.id),
            held: true,
          ),
          teamReview: NestedCode.review(),
        ),
      );
      await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

      await restClickedMouseOn(tester, blameEndIn(filesCode));
      await tester.tap(blameHistoryButton);
      await letPageSettle(tester);

      expect(historyHeadShown(tester).take(2), [
        'fix',
        'Keep the picked model once',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's Files with the nested picker open, git blaming its line 3 to A152 of Design pages' team, whose review doesn't hold its commit, "
    "when the pointer rests on line 3's blame, "
    'then its card has no button (L364).',
    (tester) async {
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          blame: NestedCode.blameAt(
            CodeWork.now,
            by: a152Of(CodeWork.designPages.id),
            held: false,
          ),
          teamReview: NestedCode.review(),
        ),
      );
      await clickWord(tester, filesCode, NestedCode.line(3), 'picked');

      await restClickedMouseOn(tester, blameEndIn(filesCode));

      expect(blameHistoryButton, findsNothing);
    },
  );
}

/// A152, built by app-implementer, landed in round 3 for the team of the
/// coordinator in chat [team] (L364).
CodeLanded a152Of(ChatId team) => CodeLanded(
  unit: 'A152',
  member: 'app-implementer',
  round: 3,
  coordinator: team,
);

/// The chat whose face the blame's card shows; none for no face.
ChatId? blameCardFace(WidgetTester tester) => tester
    .widgetList<ChatAvatar>(
      find.descendant(
        of: find.byType(CodeBlameCard),
        matching: find.byType(ChatAvatar),
      ),
    )
    .singleOrNull
    ?.chat
    .id;
