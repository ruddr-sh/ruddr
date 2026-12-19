import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/code_cursor.dart' show pathBarIn;
import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show historyListShown;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_notes_test.dart' show ctrlClick;

// A chat's review holds every folder its agent wrote in (A116; review.md,
// *Round 3*; round 3 of design page 4, A chat's, in two folders): its line
// in the chat in its card's place, opening it beside the chat; its bar
// saying its folders and files; its list, by Files and by Commits, a group
// for each folder under its head, where it came from, its commits and what
// isn't committed; a file not committed saying so; and each file read at
// its own folder's commits: your notes on its lines, its folds, its
// definitions and the commits since your review.

/// The review's line in the chat, and what [finder] finds in it.
Finder get workLine => find.byType(PageCardView);
Finder inWorkLine(Finder finder) =>
    find.descendant(of: workLine, matching: finder);

/// Every text of the review's line in the chat, in its order.
List<String> workLineSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inWorkLine(find.byType(Text))))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Clicks the review's line in the chat, and waits out what it moves.
Future<void> clickWorkLine(WidgetTester tester) async {
  await tester.tap(inWorkLine(find.text('Its work')));
  await letPageSettle(tester);
}

/// What the code's head says of what it shows, the one whose words start
/// with [shown].
String codeHeadOf(WidgetTester tester, String shown) => tester
    .widget<Text>(inReview(find.textContaining(shown)).first)
    .textSpan!
    .toPlainText();

/// Writes [words] in the note open on the review's lines, and sends it.
Future<void> writeNote(WidgetTester tester, String words) async {
  await tester.enterText(inReview(find.byType(EditableText)), words);
  await tester.pump();
  await tester.tap(inReview(find.bySemanticsLabel('Send')));
  await letPageSettle(tester);
}

/// Each note written on the review: its lines and the commit they name.
List<String> notesWritten(FakeBackend backend) => [
  for (final (_, note) in backend.pageNotes) '${note.path} at ${note.address}',
];

void main() {
  readsSemantics();

  group(
    "Given Design pages' work in two folders: kestrel, where it started, its line in SAVINGS.md not committed, and kestrel-optimizer, a worktree it made, its measure, the measure's test and the measure's use in two commits,",
    () {
      late List<ReviewFolder> folders;
      late List<ReviewFile> files;
      late List<ReviewCommit> commits;

      setUp(() {
        folders = const [
          ReviewFolder(
            key: '',
            name: 'kestrel',
            branch: 'projects',
            base: FoldersReview.base,
            head: FoldersReview.kestrelHead,
            uncommitted: FoldersReview.kestrelNow,
            started: true,
          ),
          ReviewFolder(
            key: FoldersReview.worktree,
            name: 'kestrel-optimizer',
            branch: 'measure-tokens',
            base: FoldersReview.base,
            head: FoldersReview.tested,
          ),
        ];
        files = [
          ReviewFile(
            path: FoldersReview.savings,
            folderPath: FoldersReview.savings,
            uncommitted: true,
            changes: [
              FoldersReview.added('s1', [
                '- Each turn of a member, in tokens.',
              ], FoldersReview.kestrelNow),
            ],
          ),
          ReviewFile(
            path: FoldersReview.measure,
            folderKey: FoldersReview.worktree,
            folderPath: 'ruddr_server/tool/measure_tokens.dart',
            status: ReviewFileStatus.added,
            changes: [
              FoldersReview.added('m1', [
                'int measureTokens() => 0;',
              ], FoldersReview.measured),
            ],
          ),
          ReviewFile(
            path: FoldersReview.measureTest,
            folderKey: FoldersReview.worktree,
            folderPath: 'ruddr_server/test/tool/measure_tokens_test.dart',
            status: ReviewFileStatus.added,
            changes: [
              FoldersReview.added('t1', [
                "void main() => test('measures', () {});",
              ], FoldersReview.tested),
            ],
          ),
          ReviewFile(
            path: FoldersReview.usage,
            folderKey: FoldersReview.worktree,
            folderPath: 'ruddr_server/lib/src/team/usage.dart',
            changes: [
              FoldersReview.added('u1', [
                'final tokens = measureTokens();',
              ], FoldersReview.measured),
            ],
          ),
        ];
        commits = [
          ReviewCommit(
            sha: FoldersReview.kestrelNow,
            subject: 'Not committed',
            author: '',
            at: DateTime.utc(2026, 11, 6, 17, 10),
            uncommitted: true,
            files: const [FoldersReview.savings],
            changes: const ['s1'],
          ),
          ReviewCommit(
            sha: FoldersReview.measured,
            key: '${FoldersReview.worktree}@${FoldersReview.measured}',
            folderKey: FoldersReview.worktree,
            subject: 'feat: Measure each turn in tokens',
            author: 'app-implementer',
            at: DateTime.utc(2026, 11, 6, 16, 40),
            files: const [FoldersReview.measure, FoldersReview.usage],
            changes: const ['m1', 'u1'],
          ),
          ReviewCommit(
            sha: FoldersReview.tested,
            key: '${FoldersReview.worktree}@${FoldersReview.tested}',
            folderKey: FoldersReview.worktree,
            subject: 'test: The measure',
            author: 'app-implementer',
            at: DateTime.utc(2026, 11, 6, 16, 50),
            files: const [FoldersReview.measureTest],
            changes: const ['t1'],
          ),
        ];
      });

      group('with nothing of it reviewed,', () {
        late FakeBackend backend;

        setUp(
          () => backend = FoldersReview.backend(
            review: FoldersReview.reviewOf(
              folders: folders,
              files: files,
              commits: commits,
            ),
          ),
        );

        testWidgets(
          'when Design pages shows, '
          'then its chat has the review as a line, Its work in 2 folders opened beside the chat, and no card.',
          (tester) async {
            await startWithReview(tester, backend);

            expect(
              (
                says: workLineSays(tester).join(' / '),
                card: find
                    .widgetWithText(Button, 'Open review')
                    .evaluate()
                    .length,
              ),
              (says: 'Its work / 2 folders · opened beside the chat', card: 0),
            );
          },
        );

        testWidgets(
          'when its line in the chat is clicked, '
          'then the review stands beside the chat, docked under Code, its code showing, its list folded.',
          (tester) async {
            await startWithReview(tester, backend);

            await clickWorkLine(tester);

            expect(
              (
                review: containerOf(tester).read(sidePanelProvider).code.review,
                expanded: containerOf(tester).read(sidePanelProvider).expanded,
                code: panelNamed('Code').evaluate().length,
                list: reviewList.evaluate().length,
                shown: reviewCode.evaluate().length,
              ),
              (
                review: FoldersReview.id,
                expanded: false,
                code: 1,
                list: 0,
                shown: 1,
              ),
            );
          },
        );

        testWidgets('when the review opens given the window, '
            'then its bar says Its work, in 2 folders and 4 files.', (
          tester,
        ) async {
          await startWithReview(tester, backend);

          await openPageExpanded(tester, id: FoldersReview.id);

          expect(
            (
              title: inReview(find.text('Its work')).evaluate().length,
              detail: inReview(
                find.text('2 folders · 4 files'),
              ).evaluate().length,
            ),
            (title: 1, detail: 1),
          );
        });

        testWidgets(
          "when its line in the chat and then the list's button are clicked, "
          "then its tree stands by folder: kestrel's, where it started and not committed, before kestrel-optimizer's, a worktree it made with 2 commits.",
          (tester) async {
            await startWithReview(tester, backend);

            await clickWorkLine(tester);
            await showReviewList(tester);

            expect(reviewListed(tester), [
              '4 changes to review',
              'Files',
              'Threads',
              'Commits',
              'In the review',
              '4 files · +4 −0',
              'kestrel · projects',
              '· where it started · not committed',
              'docs',
              '1',
              'SAVINGS.md',
              '1',
              'kestrel-optimizer · measure-tokens',
              '· a worktree it made · 2 commits',
              'ruddr_server',
              '3',
              'lib/src/team',
              '1',
              'usage.dart',
              '1',
              'test/tool',
              '1',
              'measure_tokens_test.dart',
              '1',
              'tool',
              '1',
              'measure_tokens.dart',
              '1',
            ]);
          },
        );

        testWidgets(
          "when its line in the chat, the list's button and then Commits are clicked, "
          "then its commits stand by folder, kestrel's not committed before kestrel-optimizer's two.",
          (tester) async {
            await startWithReview(tester, backend);
            await clickWorkLine(tester);
            await showReviewList(tester);

            await tester.tap(inReviewList(find.text('Commits')));
            await letPageSettle(tester);

            expect(reviewListed(tester).skip(9), [
              'kestrel · projects',
              '· where it started · not committed',
              'Not committed',
              '1',
              'Branched from b8b8b8b',
              'kestrel-optimizer · measure-tokens',
              '· a worktree it made · 2 commits',
              'test',
              'The measure',
              'e2e2e2e',
              'Nov 6',
              '1',
              'feat',
              'Measure each turn in tokens',
              'e1e1e1e',
              'Nov 6',
              '2',
              'Branched from b8b8b8b',
            ]);
          },
        );

        testWidgets(
          "when a note on the measure's line is written and sent, "
          "then it names kestrel-optimizer's head, where its lines were drawn.",
          (tester) async {
            await startWithReview(tester, backend);
            await openPageExpanded(tester, id: FoldersReview.id);
            await tester.tap(inReviewList(find.text('measure_tokens.dart')));
            await letPageSettle(tester);

            await ctrlClick(tester, 'int measureTokens() => 0;');
            await writeNote(tester, 'Per member, or per turn?');

            expect(notesWritten(backend), [
              '${FoldersReview.measure}:1 at ${FoldersReview.tested}',
            ]);
          },
        );
      });

      group('with the use of the measure not committed yet in kestrel-optimizer,', () {
        late FakeBackend backend;

        setUp(
          () => backend = FoldersReview.backend(
            review: FoldersReview.reviewOf(
              folders: [
                folders.first,
                const ReviewFolder(
                  key: FoldersReview.worktree,
                  name: 'kestrel-optimizer',
                  branch: 'measure-tokens',
                  base: FoldersReview.base,
                  head: FoldersReview.tested,
                  uncommitted: FoldersReview.worktreeNow,
                ),
              ],
              files: [
                ...files.take(3),
                ReviewFile(
                  path: FoldersReview.usage,
                  folderKey: FoldersReview.worktree,
                  folderPath: 'ruddr_server/lib/src/team/usage.dart',
                  uncommitted: true,
                  changes: [
                    FoldersReview.added('u1', [
                      'final tokens = measureTokens();',
                    ], FoldersReview.worktreeNow),
                  ],
                ),
              ],
              commits: [
                commits[0],
                ReviewCommit(
                  sha: FoldersReview.measured,
                  key: '${FoldersReview.worktree}@${FoldersReview.measured}',
                  folderKey: FoldersReview.worktree,
                  subject: 'feat: Measure each turn in tokens',
                  author: 'app-implementer',
                  at: DateTime.utc(2026, 11, 6, 16, 40),
                  files: const [FoldersReview.measure],
                  changes: const ['m1'],
                ),
                commits[2],
                ReviewCommit(
                  sha: FoldersReview.worktreeNow,
                  key: '${FoldersReview.worktree}@${FoldersReview.worktreeNow}',
                  folderKey: FoldersReview.worktree,
                  subject: 'Not committed',
                  author: '',
                  at: DateTime.utc(2026, 11, 6, 17, 10),
                  uncommitted: true,
                  files: const [FoldersReview.usage],
                  changes: const ['u1'],
                ),
              ],
            ),
          ),
        );

        testWidgets(
          "when its line in the chat and then the list's button are clicked, "
          "then usage.dart's row says it isn't committed, and kestrel-optimizer's head that it holds what isn't.",
          (tester) async {
            await startWithReview(tester, backend);

            await clickWorkLine(tester);
            await showReviewList(tester);

            expect(reviewListed(tester).skip(12), [
              'kestrel-optimizer · measure-tokens',
              '· a worktree it made · 2 commits · not committed',
              'ruddr_server',
              '3',
              'lib/src/team',
              '1',
              'usage.dart',
              'not committed',
              '1',
              'test/tool',
              '1',
              'measure_tokens_test.dart',
              '1',
              'tool',
              '1',
              'measure_tokens.dart',
              '1',
            ]);
          },
        );

        testWidgets(
          "when its line in the chat, the list's button and then usage.dart's row are clicked, "
          "then the code's head says usage.dart isn't committed.",
          (tester) async {
            await startWithReview(tester, backend);
            await clickWorkLine(tester);
            await showReviewList(tester);

            await tester.tap(inReviewList(find.text('usage.dart')));
            await letPageSettle(tester);

            expect(
              (
                path: pathBarIn(tester).join('/'),
                head: codeHeadOf(tester, 'not committed'),
              ),
              (
                path: FoldersReview.usage,
                head: 'not committed · 1 change, 1 left',
              ),
            );
          },
        );

        testWidgets(
          "when a note on usage.dart's line is written and sent, "
          "then it names what kestrel-optimizer hasn't committed, where its lines were drawn.",
          (tester) async {
            await startWithReview(tester, backend);
            await openPageExpanded(tester, id: FoldersReview.id);
            await tester.tap(inReviewList(find.text('usage.dart')));
            await letPageSettle(tester);

            await ctrlClick(tester, 'final tokens = measureTokens();');
            await writeNote(tester, 'Measured where?');

            expect(notesWritten(backend), [
              '${FoldersReview.usage}:1 at ${FoldersReview.worktreeNow}',
            ]);
          },
        );
      });

      group("with the measure's test reviewed,", () {
        late FakeBackend backend;

        setUp(
          () => backend = FoldersReview.backend(
            review: FoldersReview.reviewOf(
              folders: folders,
              files: files,
              commits: commits,
              marked: const {'t1'},
            ),
          ),
        );

        testWidgets(
          "when its line in the chat, the list's button and then Commits are clicked, "
          "then the test's commit stands checked on kestrel-optimizer's line, over the measure with its 2 changes left.",
          (tester) async {
            await startWithReview(tester, backend);
            await clickWorkLine(tester);
            await showReviewList(tester);

            await tester.tap(inReviewList(find.text('Commits')));
            await letPageSettle(tester);

            expect(historyListShown(tester), [
              ['left', 'Not committed', '1'],
              ['done', 'test', 'The measure', 'e2e2e2e', 'Nov 6'],
              [
                'left',
                'feat',
                'Measure each turn in tokens',
                'e1e1e1e',
                'Nov 6',
                '2',
              ],
            ]);
          },
        );
      });

      group(
        "with the measure's test come since your review in kestrel-optimizer,",
        () {
          late FakeBackend backend;

          setUp(
            () => backend = FoldersReview.backend(
              review: FoldersReview.reviewOf(
                folders: folders,
                files: files,
                commits: commits,
                since: const [
                  '${FoldersReview.worktree}@${FoldersReview.tested}',
                ],
              ),
            ),
          );

          testWidgets(
            "when its line in the chat, the list's button, the measure and then Since your review are clicked, "
            "then the code shows the test's change alone.",
            (tester) async {
              await startWithReview(tester, backend);
              await clickWorkLine(tester);
              await showReviewList(tester);
              await tester.tap(inReviewList(find.text('measure_tokens.dart')));
              await letPageSettle(tester);

              await tester.tap(sinceLens);
              await letPageSettle(tester);

              expect(codeShown(tester), [
                '${FoldersReview.measureTest} 1 change',
                "1 + void main() => test('measures', () {});",
              ]);
            },
          );
        },
      );

      group('with one of your notes on SAVINGS.md waiting to be sent,', () {
        late FakeBackend backend;

        setUp(
          () => backend = FoldersReview.backend(
            review: FoldersReview.reviewOf(
              folders: folders,
              files: files,
              commits: commits,
            ),
            view: AgentPageView(
              page: FoldersReview.id,
              version: 0,
              file: '',
              thread: [
                PageEntry(
                  kind: PageEntryKind.note,
                  at: DateTime(2026, 11, 6, 14, 20),
                  id: 'n1',
                  note: 'n1',
                  words: 'Per member, or per turn?',
                  path: '${FoldersReview.savings}:1',
                  text: '- Each turn of a member, in tokens.',
                  address: FoldersReview.kestrelNow,
                ),
              ],
            ),
          ),
        );

        testWidgets(
          'when Design pages shows, '
          'then its line in the chat counts the note to send after its folders.',
          (tester) async {
            await startWithReview(tester, backend);

            expect(
              workLineSays(tester).join(' / '),
              'Its work / 2 folders · 1 note to send · opened beside the chat',
            );
          },
        );
      });

      group(
        "with measureTokens, a name in usage.dart as its language reads it, defined in kestrel-optimizer's measure, and usage.dart shown given the window,",
        () {
          late FakeBackend backend;

          setUp(
            () => backend = FoldersReview.backend(
              review:
                  FoldersReview.reviewOf(
                    folders: folders,
                    files: files,
                    commits: commits,
                  ).withCode(
                    FoldersReview.usage,
                    const ReviewFileCode(
                      head: {
                        1: [CodeToken(15, 13, CodeKind.method)],
                      },
                    ),
                  ),
              files: {
                (FoldersReview.id, FoldersReview.measure, CodeSide.head): [
                  'int measureTokens() => 0;',
                ],
              },
              definitions: {
                (
                  page: FoldersReview.id,
                  path: FoldersReview.usage,
                  side: CodeSide.head,
                  line: 1,
                  start: 15,
                ): [
                  (
                    path: FoldersReview.measure,
                    side: CodeSide.head,
                    line: 1,
                    start: 4,
                    length: 13,
                    text: 'int measureTokens() => 0;',
                  ),
                ],
              },
            ),
          );

          testWidgets(
            "when measureTokens is Ctrl+clicked there and what kestrel hasn't committed then changes, "
            "then its definition's peek stays open, as usage.dart's folder didn't move.",
            (tester) async {
              await startWithReview(tester, backend);
              await openPageExpanded(tester, id: FoldersReview.id);
              await tester.tap(inReviewList(find.text('usage.dart')));
              await letPageSettle(tester);

              await ctrlClickWord(
                tester,
                'final tokens = measureTokens();',
                'measureTokens',
              );
              final opened = theDefinition.evaluate().length;
              const moved = 'f9f9f9f9f9f9f9f9f9f9f9f9f9f9f9f9f9f9f9f9';
              backend.tellReview(
                FoldersReview.reviewOf(
                  folders: [
                    const ReviewFolder(
                      key: '',
                      name: 'kestrel',
                      branch: 'projects',
                      base: FoldersReview.base,
                      head: FoldersReview.kestrelHead,
                      uncommitted: moved,
                      started: true,
                    ),
                    folders.last,
                  ],
                  files: [
                    ReviewFile(
                      path: FoldersReview.savings,
                      folderPath: FoldersReview.savings,
                      uncommitted: true,
                      changes: [
                        FoldersReview.added('s1', [
                          '- Each turn of a member, in tokens, by role.',
                        ], moved),
                      ],
                    ),
                    ...files.skip(1),
                  ],
                  commits: [
                    ReviewCommit(
                      sha: moved,
                      subject: 'Not committed',
                      author: '',
                      at: DateTime.utc(2026, 11, 6, 17, 20),
                      uncommitted: true,
                      files: const [FoldersReview.savings],
                      changes: const ['s1'],
                    ),
                    ...commits.skip(1),
                  ],
                ).withCode(
                  FoldersReview.usage,
                  const ReviewFileCode(
                    head: {
                      1: [CodeToken(15, 13, CodeKind.method)],
                    },
                  ),
                ),
              );
              await letPageSettle(tester);

              expect(
                (opened: opened, open: theDefinition.evaluate().length),
                (opened: 1, open: 1),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given two folders holding the same commit, seen in kestrel, where the chat started, and come since your review only in kestrel-optimizer,',
    () {
      late FakeBackend backend;

      setUp(() {
        const shared = FoldersReview.measured;
        backend = FoldersReview.backend(
          review: FoldersReview.reviewOf(
            folders: const [
              ReviewFolder(
                key: '',
                name: 'kestrel',
                branch: 'projects',
                base: FoldersReview.base,
                head: shared,
                started: true,
              ),
              ReviewFolder(
                key: FoldersReview.worktree,
                name: 'kestrel-optimizer',
                branch: 'measure-tokens',
                base: FoldersReview.base,
                head: shared,
              ),
            ],
            files: [
              ReviewFile(
                path: 'ruddr_server/lib/seen.dart',
                folderPath: 'ruddr_server/lib/seen.dart',
                changes: [
                  FoldersReview.added('h1', ['// seen in kestrel'], shared),
                ],
              ),
              ReviewFile(
                path: FoldersReview.measure,
                folderKey: FoldersReview.worktree,
                folderPath: 'ruddr_server/tool/measure_tokens.dart',
                changes: [
                  FoldersReview.added('m1', [
                    'int measureTokens() => 0;',
                  ], shared),
                ],
              ),
            ],
            commits: [
              ReviewCommit(
                sha: shared,
                subject: 'feat: Measure each turn in tokens',
                author: 'app-implementer',
                at: DateTime.utc(2026, 11, 6, 16, 40),
                files: const ['ruddr_server/lib/seen.dart'],
                changes: const ['h1'],
              ),
              ReviewCommit(
                sha: shared,
                key: '${FoldersReview.worktree}@$shared',
                folderKey: FoldersReview.worktree,
                subject: 'feat: Measure each turn in tokens',
                author: 'app-implementer',
                at: DateTime.utc(2026, 11, 6, 16, 40),
                files: const [FoldersReview.measure],
                changes: const ['m1'],
              ),
            ],
            since: const ['${FoldersReview.worktree}@$shared'],
          ),
        );
      });

      testWidgets(
        'when the review opens given the window and Since your review is clicked, '
        "then the code shows kestrel-optimizer's change alone.",
        (tester) async {
          await startWithReview(tester, backend);
          await openPageExpanded(tester, id: FoldersReview.id);

          await tester.tap(sinceLens);
          await letPageSettle(tester);

          expect(codeShown(tester), [
            '${FoldersReview.measure} 1 change',
            '1 + int measureTokens() => 0;',
          ]);
        },
      );
    },
  );

  group(
    "Given the picker in kestrel-optimizer, whose 26 lines between its changes are folded, beside kestrel's SAVINGS.md, given a full-HD window,",
    () {
      const picker = '${FoldersReview.worktree}/lib/src/shell/picker.dart';
      late FakeBackend backend;

      setUp(
        () => backend = FoldersReview.backend(
          review: FoldersReview.reviewOf(
            folders: const [
              ReviewFolder(
                key: '',
                name: 'kestrel',
                branch: 'projects',
                base: FoldersReview.base,
                head: FoldersReview.kestrelHead,
                uncommitted: FoldersReview.kestrelNow,
                started: true,
              ),
              ReviewFolder(
                key: FoldersReview.worktree,
                name: 'kestrel-optimizer',
                branch: 'measure-tokens',
                base: ReviewPage.base,
                head: ReviewPage.second,
              ),
            ],
            files: [
              ReviewFile(
                path: FoldersReview.savings,
                folderPath: FoldersReview.savings,
                uncommitted: true,
                changes: [
                  FoldersReview.added('s1', [
                    '- Each turn of a member, in tokens.',
                  ], FoldersReview.kestrelNow),
                ],
              ),
              const ReviewFile(
                path: picker,
                folderKey: FoldersReview.worktree,
                folderPath: 'lib/src/shell/picker.dart',
                changes: [ReviewPage.pickChange, ReviewPage.keepChange],
              ),
            ],
            commits: [
              ReviewCommit(
                sha: FoldersReview.kestrelNow,
                subject: 'Not committed',
                author: '',
                at: DateTime.utc(2026, 11, 6, 17, 10),
                uncommitted: true,
                files: const [FoldersReview.savings],
                changes: const ['s1'],
              ),
              ReviewCommit(
                sha: ReviewPage.first,
                key: '${FoldersReview.worktree}@${ReviewPage.first}',
                folderKey: FoldersReview.worktree,
                subject: 'feat: Pick a model by its name',
                author: 'app-implementer',
                at: DateTime.utc(2026, 11, 6, 16, 10),
                files: const [picker],
                changes: const ['c1'],
              ),
              ReviewCommit(
                sha: ReviewPage.second,
                key: '${FoldersReview.worktree}@${ReviewPage.second}',
                folderKey: FoldersReview.worktree,
                subject: 'fix: Keep the picked model once',
                author: 'app-implementer',
                at: DateTime.utc(2026, 11, 6, 16, 30),
                files: const [picker],
                changes: const ['c1', 'c2'],
              ),
            ],
          ),
          files: {
            (FoldersReview.id, picker, CodeSide.head): ReviewPage.pickerAtHead,
          },
        ),
      );

      testWidgets(
        "when the review opens given the window and the picker's row and then its fold's All 26 lines are clicked, "
        "then the fold's lines, read at kestrel-optimizer's head, stand in its place.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openPageExpanded(tester, id: FoldersReview.id);
          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);

          await tester.tap(inReviewCode(find.text('All 26 lines')));
          await letPageSettle(tester);

          expect(
            (
              read: backend.reviewLinesRead.join(', '),
              shown: inReviewCode(
                find.text(ReviewPage.pickerAtHead[14]),
              ).evaluate().length,
            ),
            (read: '$picker head 15–40', shown: 1),
          );
        },
      );
    },
  );

  group(
    "Given a PR's review on Design pages' chat, in its clone's folder,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FoldersReview.backend(
          review: Review(
            page: FoldersReview.id,
            source: ReviewSource.pr,
            url: 'https://github.com/example/picker/pull/12',
            title: 'Pick a model by its name',
            branch: 'pick-by-name',
            baseBranch: 'main',
            base: ReviewPage.base,
            head: ReviewPage.second,
            folders: const [
              ReviewFolder(
                key: '',
                name: 'picker',
                branch: 'pick-by-name',
                base: ReviewPage.base,
                head: ReviewPage.second,
                started: true,
              ),
            ],
            files: const [
              ReviewFile(
                path: ReviewPage.picker,
                changes: [ReviewPage.pickChange, ReviewPage.keepChange],
              ),
            ],
            commits: [ReviewPage.firstCommit, ReviewPage.secondCommit],
            state: ReviewPage.stateOf(),
          ),
        ),
      );

      testWidgets('when Design pages shows, '
          'then the review keeps its card, its Open review.', (tester) async {
        await startWithReview(tester, backend);

        expect(find.widgetWithText(Button, 'Open review').evaluate().length, 1);
      });
    },
  );
}
