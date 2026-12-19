import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show CodeShows, codeShowsProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart'
    show ProjectPage, openPageProvider;
import 'package:ruddr_flutter/src/shell/review_state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;

import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/tabs.dart' show tabRectOf;
import 'state_today_test.dart' show openToday;

// A team's work is one review, on its coordinator (A117; review.md, *Round
// 3*, a team's work; round 3 of design page 4, A team's, by unit): its list
// keyed Units first, a row per unit not landed, its id and title, its
// member, where it stands and its files, with its member's face, in the
// three groups; a unit's row showing its patch's files in the code, each by
// its path in its repository and its round's patch; Landed since main a
// lens on the bar; its Files and Commits by folder, what landed first; the
// reviewer's findings in the margin, the reviewer's threads, read-only, a
// resolved one saying what closed it; and Review on a unit's card in the
// state strip, opening its row.

/// The team's review given the window, opened on Sync v2's chat, and what
/// it moves waited out; the window's frame [frame] when given, and the
/// app's providers as [overrides] give them.
Future<void> openTeamReview(
  WidgetTester tester,
  FakeBackend backend, {
  WindowFrame? frame,
  List<Override> overrides = const [],
}) async {
  await showStatePage(
    tester,
    backend,
    TeamReview.chat.id,
    frame: frame,
    overrides: overrides,
  );
  await openPageExpanded(tester, id: TeamReview.id);
}

/// What the code's head says, the one whose words start with [shown].
String codeHeadOf(WidgetTester tester, String shown) => tester
    .widget<Text>(inReview(find.textContaining(shown)).last)
    .textSpan!
    .toPlainText();

/// The reviewer's finding's card in the margin, on [lines], and every text
/// it shows, in order.
Finder findingOn(String lines) => inReview(
  find.bySemanticsLabel(
    RegExp("^reviewer's finding on ${RegExp.escape(lines)}"),
  ),
);
List<String> textsOf(WidgetTester tester, Finder card) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: card, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// A change [id] of [lines] added at the top of a file, which [commit]
/// wrote.
ReviewChange added(String id, List<String> lines, String commit) =>
    FoldersReview.added(id, lines, commit);

void main() {
  readsSemantics();

  group(
    "Given Sync v2's team's work: sync-v2's commit that landed beyond main, and five units, A110 in review in round 2 with your note on it answered, S125 passed in round 4, L167 a light unit done in round 1, S128 fixing round 1's findings, and S124 reviewed,",
    () {
      late List<ReviewFolder> folders;
      late List<ReviewUnit> units;
      late List<ReviewFile> files;
      late List<ReviewCommit> commits;

      setUp(() {
        ReviewFolder unitFolder(String unit, String head) => ReviewFolder(
          key: unit,
          name: unit,
          branch: 'sync-v2',
          base: TeamReview.landed,
          head: head,
        );
        folders = [
          const ReviewFolder(
            key: '',
            name: 'pebble_sync',
            branch: 'sync-v2',
            base: TeamReview.base,
            head: TeamReview.landed,
            started: true,
          ),
          unitFolder('A110', TeamReview.a110),
          unitFolder('S125', TeamReview.s125),
          unitFolder('L167', TeamReview.l167),
          unitFolder('S128', TeamReview.s128),
          unitFolder('S124', TeamReview.s124),
        ];
        units = const [
          ReviewUnit(
            key: 'A110',
            name: 'A110',
            title: 'A card opens around your pointer',
            member: 'implementer',
            reviewer: 'reviewer',
            status: UnitStatus.review,
            round: 2,
          ),
          ReviewUnit(
            key: 'S125',
            name: 'S125',
            title: 'A role says when its agents start fresh',
            member: 'implementer',
            reviewer: 'reviewer',
            status: UnitStatus.passed,
            round: 4,
          ),
          ReviewUnit(
            key: 'L167',
            name: 'L167',
            title: 'Back first collapses an expanded panel',
            member: 'implementer',
            status: UnitStatus.review,
            round: 1,
          ),
          ReviewUnit(
            key: 'S128',
            name: 'S128',
            title: "The server's timing tests hold",
            member: 'implementer',
            reviewer: 'reviewer',
            status: UnitStatus.fixing,
            round: 1,
          ),
          ReviewUnit(
            key: 'S124',
            name: 'S124',
            title: "The server's clock",
            member: 'implementer',
            reviewer: 'reviewer',
            status: UnitStatus.passed,
            round: 2,
          ),
        ];
        files = [
          ReviewFile(
            path: 'lib/sync/retry.dart',
            folderPath: 'lib/sync/retry.dart',
            changes: [
              added('r1', ['retryOnce(upload);'], TeamReview.landed),
            ],
          ),
          ReviewFile(
            path: 'A110/lib/src/shell/card.dart',
            folderKey: 'A110',
            folderPath: 'lib/src/shell/card.dart',
            changes: [
              added('a1', [
                'final card = Card.around(pointer);',
                'card.show();',
              ], TeamReview.a110),
            ],
          ),
          ReviewFile(
            path: 'S125/ruddr_server/lib/src/roles/starts_fresh.spy.yaml',
            folderKey: 'S125',
            folderPath: 'ruddr_server/lib/src/roles/starts_fresh.spy.yaml',
            status: ReviewFileStatus.added,
            changes: [
              added('s1', ['enum: StartsFresh'], TeamReview.s125),
            ],
          ),
          ReviewFile(
            path: 'L167/lib/src/shell/back.dart',
            folderKey: 'L167',
            folderPath: 'lib/src/shell/back.dart',
            changes: [
              added('l1', ['panel.collapse();'], TeamReview.l167),
            ],
          ),
          ReviewFile(
            path: 'S128/test/timing_test.dart',
            folderKey: 'S128',
            folderPath: 'test/timing_test.dart',
            changes: [
              added('t1', ['clock.elapse(minute);'], TeamReview.s128),
            ],
          ),
          ReviewFile(
            path: 'S128/test/clock_test.dart',
            folderKey: 'S128',
            folderPath: 'test/clock_test.dart',
            changes: [
              added('t2', ['clock.stop();'], TeamReview.s128),
            ],
          ),
          ReviewFile(
            path: 'S124/lib/clock.dart',
            folderKey: 'S124',
            folderPath: 'lib/clock.dart',
            changes: [
              added('c1', ['final clock = Clock();'], TeamReview.s124),
            ],
          ),
        ];
        ReviewCommit patch(String unit, String sha, List<String> paths) =>
            ReviewCommit(
              sha: sha,
              key: '$unit@$sha',
              folderKey: unit,
              subject: '$unit, its patch',
              author: 'implementer',
              at: StatePage.at(17, 0),
              files: paths,
            );
        commits = [
          ReviewCommit(
            sha: TeamReview.landed,
            subject: 'feat: Retry each upload once',
            author: 'coordinator',
            at: StatePage.at(15, 0),
            files: const ['lib/sync/retry.dart'],
            changes: const ['r1'],
          ),
          patch('A110', TeamReview.a110, ['A110/lib/src/shell/card.dart']),
          patch('S125', TeamReview.s125, [
            'S125/ruddr_server/lib/src/roles/starts_fresh.spy.yaml',
          ]),
          patch('L167', TeamReview.l167, ['L167/lib/src/shell/back.dart']),
          patch('S128', TeamReview.s128, [
            'S128/test/timing_test.dart',
            'S128/test/clock_test.dart',
          ]),
          patch('S124', TeamReview.s124, ['S124/lib/clock.dart']),
        ];
      });

      group('with nothing of it opened yet,', () {
        late FakeBackend backend;

        setUp(
          () => backend = TeamReview.backend(
            review: TeamReview.reviewOf(
              folders: folders,
              units: units,
              files: files,
              commits: commits,
              marked: const {'c1'},
              waiting: const {'A110/lib/src/shell/card.dart'},
            ),
          ),
        );

        testWidgets(
          'when its review opens given the window, '
          'then its list stands on Units, A110 waiting on you, S125, L167 and S128 to review, and S124 reviewed, folded.',
          (tester) async {
            await openTeamReview(tester, backend);

            expect(reviewListed(tester), [
              '6 changes to review',
              'Units',
              'Files',
              'Threads',
              'Commits',
              'WAITING ON YOU',
              '1',
              'A110 A card opens around your pointer',
              'implementer · in review, round 2 · your note answered',
              'TO REVIEW',
              '3',
              'S125 A role says when its agents start fresh',
              'implementer · passed, round 4 · 1 file',
              'L167 Back first collapses an expanded panel',
              'implementer · done, round 1 · 1 file',
              "S128 The server's timing tests hold",
              "implementer · fixing round 1's findings · 2 files",
              'REVIEWED',
              '1',
            ]);
          },
        );

        testWidgets(
          'when its review opens given the window, '
          "then its four keys, Units, Files, Threads and Commits, share the list's width, each as wide (review-r5 v2).",
          (tester) async {
            await openTeamReview(tester, backend);

            final keys = [
              for (final key in ['Units', 'Files', 'Threads', 'Commits'])
                tabRectOf(tester, inReviewList(find.text(key))),
            ];
            final list = tester.getRect(reviewList);
            expect(
              [for (final key in keys) key.width, keys.first.left - list.left],
              [
                for (final _ in keys) moreOrLessEquals(keys.first.width),
                moreOrLessEquals(list.right - keys.last.right),
              ],
            );
          },
        );

        testWidgets(
          'when its review opens given the window, '
          "then each unit's row shows its member's face, the implementer's.",
          (tester) async {
            await openTeamReview(tester, backend);

            expect(
              [
                for (final face in tester.widgetList<ChatAvatar>(
                  inReviewList(find.byType(ChatAvatar)),
                ))
                  face.chat.memberName,
              ].join(', '),
              'implementer, implementer, implementer, implementer',
            );
          },
        );

        testWidgets(
          'when its review opens given the window, '
          "then its bar says The team's work, its 5 units in flight and 7 files, and Landed since main, 1.",
          (tester) async {
            await openTeamReview(tester, backend);

            expect(
              (
                title: inReview(find.text("The team's work")).evaluate().length,
                detail: inReview(
                  find.text('5 units in flight · 7 files'),
                ).evaluate().length,
                landed: inReview(
                  find.bySemanticsLabel('Landed since main, 1'),
                ).evaluate().length,
              ),
              (title: 1, detail: 1, landed: 1),
            );
          },
        );

        testWidgets(
          "when its review opens given the window and S125's row is clicked, "
          "then the code shows its file by its path in its repository and round 4's patch, under S125's head.",
          (tester) async {
            await openTeamReview(tester, backend);

            await tester.tap(
              inReviewList(
                find.text('S125 A role says when its agents start fresh'),
              ),
            );
            await letPageSettle(tester);

            expect(
              (
                head: codeHeadOf(tester, 'S125  '),
                shown: codeShown(tester).join(' / '),
              ),
              (
                head: 'S125  starts_fresh.spy.yaml, new · 1 change, 1 left',
                shown:
                    "ruddr_server/lib/src/roles/starts_fresh.spy.yaml 1 change · round 4's patch / "
                    '1 + enum: StartsFresh',
              ),
            );
          },
        );

        testWidgets(
          'when its review opens given the window and Landed since main is clicked, '
          'then the code shows what landed on sync-v2 alone.',
          (tester) async {
            await openTeamReview(tester, backend);

            await tester.tap(
              inReview(find.bySemanticsLabel('Landed since main, 1')),
            );
            await letPageSettle(tester);

            expect(codeShown(tester), [
              'lib/sync/retry.dart 1 change',
              '1 + retryOnce(upload);',
            ]);
          },
        );

        testWidgets(
          'when its review opens given the window and Files is clicked, '
          "then its files stand by folder: what landed on sync-v2 first, before each unit's under its name and title.",
          (tester) async {
            await openTeamReview(tester, backend);

            await tester.tap(inReviewList(find.text('Files')));
            await letPageSettle(tester);

            expect(reviewListed(tester).skip(5).take(28), [
              'WAITING ON YOU',
              '1',
              'A110',
              '· A card opens around your pointer',
              'card.dart',
              '1',
              'In the review',
              '7 files · +8 −0',
              'pebble_sync · sync-v2',
              '· landed since main · 1 commit',
              'lib/sync',
              '1',
              'retry.dart',
              '1',
              'A110',
              '· A card opens around your pointer',
              'lib/src/shell',
              '1',
              'card.dart',
              '1',
              'S125',
              '· A role says when its agents start fresh',
              'ruddr_server/lib/src/roles',
              '1',
              'starts_fresh.spy.yaml',
              '1',
              'L167',
              '· Back first collapses an expanded panel',
            ]);
          },
        );
      });

      group(
        "with the reviewer's finding on A110's card.dart line 1 open in round 2, and its finding of round 1 on line 2 resolved,",
        () {
          late FakeBackend backend;

          setUp(
            () => backend = TeamReview.backend(
              review: TeamReview.reviewOf(
                folders: folders,
                units: units,
                files: files,
                commits: commits,
              ),
              view: AgentPageView(
                page: TeamReview.id,
                version: 0,
                file: '',
                thread: [
                  PageEntry(
                    kind: PageEntryKind.finding,
                    at: StatePage.at(16, 10),
                    id: 'n1',
                    words: 'The card opens under the pointer, not around it.',
                    path: 'A110/lib/src/shell/card.dart:2',
                    text: 'card.show();',
                    address: 'b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1',
                    by: 'reviewer',
                    round: 1,
                  ),
                  PageEntry(
                    kind: PageEntryKind.resolve,
                    at: StatePage.at(17, 5),
                    note: 'n1',
                    upTo: 1,
                  ),
                  PageEntry(
                    kind: PageEntryKind.finding,
                    at: StatePage.at(17, 40),
                    id: 'n2',
                    words: 'Around the pointer, but past the window’s edge.',
                    path: 'A110/lib/src/shell/card.dart:1',
                    text: 'final card = Card.around(pointer);',
                    address: TeamReview.a110,
                    by: 'reviewer',
                    round: 2,
                  ),
                ],
              ),
            ),
          );

          testWidgets(
            "when its review opens given the window on A110 and the open finding's card is clicked, "
            "then its thread is the reviewer's, its name and round over its words, with no field and no Resolve.",
            (tester) async {
              await openTeamReview(tester, backend);

              await tester.tap(findingOn('card.dart 1'));
              await letPageSettle(tester);

              final card = findingOn('card.dart 1');
              expect(
                (
                  says: textsOf(tester, card).skip(1).join(' / '),
                  field: find
                      .descendant(of: card, matching: find.byType(EditableText))
                      .evaluate()
                      .length,
                  resolve: find
                      .descendant(
                        of: card,
                        matching: find.bySemanticsLabel('Resolve'),
                      )
                      .evaluate()
                      .length,
                ),
                (
                  says:
                      'reviewer · round 2 · 17:40 / '
                      'Around the pointer, but past the window’s edge.',
                  field: 0,
                  resolve: 0,
                ),
              );
            },
          );

          testWidgets(
            'when its review opens given the window on the resolved finding, '
            'then its thread says it was fixed in round 2, after its words.',
            (tester) async {
              await showStatePage(tester, backend, TeamReview.chat.id);

              await openPageExpanded(
                tester,
                id: TeamReview.id,
                shows: const PageNoteShows('n1'),
              );

              expect(textsOf(tester, findingOn('card.dart 2')).skip(1), [
                'reviewer · round 1 · 16:10',
                'The card opens under the pointer, not around it.',
                'Fixed in round 2',
              ]);
            },
          );
        },
      );
    },
  );

  group(
    "Given Sync v2's state with Conflict resolution, A1, in review in its third round, and its team's review holding A1's patch,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          state: StatePage.today.copyWith(units: [StatePage.conflictsUnit]),
          review: TeamReview.reviewOf(
            folders: const [
              ReviewFolder(
                key: '',
                name: 'pebble_sync',
                branch: 'sync-v2',
                base: TeamReview.base,
                head: TeamReview.landed,
                started: true,
              ),
              ReviewFolder(
                key: 'A1',
                name: 'A1',
                branch: 'sync-v2',
                base: TeamReview.landed,
                head: TeamReview.a110,
              ),
            ],
            units: const [
              ReviewUnit(
                key: 'A1',
                name: 'A1',
                title: 'Conflict resolution',
                member: 'implementer',
                reviewer: 'reviewer',
                status: UnitStatus.review,
                round: 3,
              ),
            ],
            files: [
              ReviewFile(
                path: 'A1/lib/sync/merge.dart',
                folderKey: 'A1',
                folderPath: 'lib/sync/merge.dart',
                changes: [
                  added('m1', ['mergeFields(local, remote);'], TeamReview.a110),
                ],
              ),
            ],
            commits: [
              ReviewCommit(
                sha: TeamReview.a110,
                key: 'A1@${TeamReview.a110}',
                folderKey: 'A1',
                subject: 'A1, its patch',
                author: 'implementer',
                at: StatePage.at(18, 38),
                files: const ['A1/lib/sync/merge.dart'],
                changes: const ['m1'],
              ),
            ],
          ),
        ),
      );

      testWidgets(
        "when the mouse rests on its re-review's bar and its card's Review is clicked, "
        "then the team's review opens given the window in its project's Code, on A1's row, its file in the code.",
        (tester) async {
          await openToday(tester, backend);
          await restMouseOn(
            tester,
            barOf('Conflict resolution', TodayWork.review).last,
          );

          await tester.tap(onCard(find.text('Review')));
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (
              view: containerOf(tester).read(openPageProvider)?.$2,
              review: panel.code.review,
              expanded: panel.expanded,
              shows: containerOf(
                tester,
              ).read(reviewPlaceProvider(TeamReview.id)).shows,
              code: codeShown(tester).join(' / '),
            ),
            (
              view: ProjectPage.code,
              review: TeamReview.id,
              expanded: true,
              shows: const ReviewUnitShows('A1'),
              code:
                  "lib/sync/merge.dart 1 change · round 3's patch / "
                  '1 + mergeFields(local, remote);',
            ),
          );
        },
      );

      testWidgets(
        "when its project's Code is left on its Files, its re-review's card's Review is clicked, and the review's ‹ twice, "
        "then its project's Code shows its Work, as the ‹ says, the review gone.",
        (tester) async {
          await openToday(tester, backend);
          final project = TeamReview.chat.projectId!;

          containerOf(
            tester,
          ).read(codeShowsProvider(project).notifier).show(CodeShows.files);
          await restMouseOn(
            tester,
            barOf('Conflict resolution', TodayWork.review).last,
          );
          await tester.tap(onCard(find.text('Review')));
          await letPageSettle(tester);
          await tester.tap(find.bySemanticsLabel("Back to Code's Work"));
          await letPageSettle(tester);
          await tester.tap(find.bySemanticsLabel("Back to Code's Work"));
          await letPageSettle(tester);

          final container = containerOf(tester);
          expect(
            (
              view: container.read(openPageProvider)?.$2,
              shows: container.read(codeShowsProvider(project)),
              review: container.read(sidePanelProvider).code.review,
            ),
            (view: ProjectPage.code, shows: CodeShows.work, review: null),
          );
        },
      );
    },
  );
}
