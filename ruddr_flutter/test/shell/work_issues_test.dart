import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat_on.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart' show takeOffLabel;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/shell/work_mark.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/app.dart' show mouseIn;
import '../support/fixtures.dart' show MadeUp;
import '../support/glances.dart' show glanced, shiftClick;
import '../support/harbor_code.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_requests.dart' show issueView;
import '../support/reviews.dart' show theReview;
import '../support/semantics.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show openCode, openReviewed, workListed;
import 'work_lines_test.dart' show findInWork;

// A chat's own Code lists what the chat is on, on GitHub, that none of its rows is
// (A800; review.md, *Open issues is a group of a chat's own Code* and *What a chat
// is on*; beside-chat/p2 D; design page 161): the issues none of its pull requests
// closes, after Open pull requests, and a pull request no review holds, under it.
// The phone's are in test/phone/work_mark_test.dart.

/// × on the row that says [words], while it's there to click.
Finder takeOffOn(String words) => inRow(
  words,
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == takeOffLabel,
  ),
).hitTestable();

/// Rests [mouse] on the row that says [words], and lets what that shows come.
Future<void> hoverRow(
  WidgetTester tester,
  TestGesture mouse,
  String words,
) async {
  await mouse.moveTo(tester.getCenter(rowSaying(words)));
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Tide tables' work, and it on two open issues that none of its PRs closes: #484, which its agent opened, and #477, which Harbor map is on,",
    () {
      testWidgets('when its own Code opens, '
          'then Open issues comes after Open pull requests, each issue with its state, its number, who is on it or that it was opened here, and when.', (
        tester,
      ) async {
        await startOnHarbor(tester, TidesCode.backend(), size: wholeWork);

        await openCodeDoor(tester, HarborCode.tides.id);

        expect(
          workListed(
            tester,
          ).skipWhile((row) => !row.startsWith('OPEN PULL REQUESTS')),
          [
            'OPEN PULL REQUESTS 1',
            startsWith('feat: Depths beside each chart / Open / harbor#476'),
            'OPEN ISSUES 2',
            'Tide times ignore summer time / Open / harbor#484 · opened here / 13:48',
            'Two berths share one number / Open / harbor#477 · with Harbor map / Yesterday',
            'REVIEWED 1',
          ],
        );
      });

      testWidgets(
        'when its own Code opens, '
        'then the issue Harbor map is on wears its face with an issue at its corner, and the other the issue alone.',
        (tester) async {
          await startOnHarbor(tester, TidesCode.backend(), size: wholeWork);

          await openCodeDoor(tester, HarborCode.tides.id);

          expect(markOf(tester, 'Two berths share'), (
            face: 'Harbor map',
            ring: null,
            isA: const WorkIs.issue(open: true),
          ));
          expect(markOf(tester, 'Tide times ignore'), (
            face: null,
            ring: null,
            isA: const WorkIs.issue(open: true),
          ));
        },
      );

      testWidgets("when harbor's Code opens, "
          'then it lists neither issue.', (tester) async {
        await startOnHarbor(tester, TidesCode.backend());

        await openCode(tester);

        expect(
          workListed(
            tester,
          ).where((row) => row.contains(RegExp('ISSUES|harbor#4(84|77)'))),
          isEmpty,
        );
      });

      testWidgets("when #484's row is clicked in its own Code, "
          'then the issue opens.', (tester) async {
        final backend = TidesCode.backend();
        await startOnHarbor(tester, backend);
        await openCodeDoor(tester, HarborCode.tides.id);

        await tester.tap(rowSaying('Tide times ignore'));
        await letPageSettle(tester);

        expect(backend.issuesOpened, [(MadeUp.harbor.id, 484)]);
        expect(issueView, findsOneWidget);
      });

      testWidgets("when #484's row is clicked with Shift in its own Code, "
          'then the issue stands at a glance over the side panel (A808).', (
        tester,
      ) async {
        await startOnHarbor(tester, TidesCode.backend());
        await openCodeDoor(tester, HarborCode.tides.id);

        await shiftClick(tester, rowSaying('Tide times ignore'));

        expect(glanced(tester), '#484 over the side panel');
      });

      testWidgets('when its own Code opens and is read aloud, '
          "then #477's row is heard once, as an issue, with who is on it.", (
        tester,
      ) async {
        await startOnHarbor(tester, TidesCode.backend(), size: wholeWork);

        await openCodeDoor(tester, HarborCode.tides.id);

        expect(
          screenReaderLabels().where((label) => label.contains('Two berths')),
          [
            'Two berths share one number\n'
                'Its state on GitHub: Open\n'
                'harbor#477 · with Harbor map\n'
                'Yesterday\n'
                'issue',
          ],
        );
      });

      testWidgets('when summer time is typed in the Find of its own Code, '
          'then its Work holds #484 alone.', (tester) async {
        await startOnHarbor(tester, TidesCode.backend());
        await openCodeDoor(tester, HarborCode.tides.id);

        await findInWork(tester, 'summer time');

        expect(workListed(tester), [
          'OPEN ISSUES 1',
          startsWith('Tide times ignore summer time / '),
        ]);
      });
    },
  );

  testWidgets('Given a chat on an issue that closed today, '
      'when its own Code opens and then its Reviewed, '
      'then the issue stands there, closed, and no Open issues is listed.', (
    tester,
  ) async {
    await startOnHarbor(
      tester,
      HarborCode.backend(
        rows: TidesCode.rows,
        on: {
          HarborCode.tides: ChatOn(
            issues: [
              HarborCode.issue(
                484,
                'Tide times ignore summer time',
                open: false,
                openedHere: true,
                at: DateTime(2026, 11, 18, 10),
                endedAt: DateTime(2026, 11, 19, 13, 48),
              ),
            ],
          ),
        },
      ),
    );
    await openCodeDoor(tester, HarborCode.tides.id);

    await openReviewed(tester);

    expect(
      workListed(
        tester,
      ).skipWhile((row) => !row.startsWith('REVIEWED')).take(2),
      [
        'REVIEWED 2',
        'Tide times ignore summer time / Closed / harbor#484 · opened here / 13:48',
      ],
    );
    expect(
      workListed(tester).where((row) => row.startsWith('OPEN ISSUES')),
      isEmpty,
    );
  });

  testWidgets("Given a chat on an issue that nobody has read yet, "
      'when its own Code opens, '
      'then its row leads with its number, and says no state.', (tester) async {
    await startOnHarbor(
      tester,
      HarborCode.backend(
        rows: TidesCode.rows,
        on: {
          HarborCode.tides: ChatOn(
            issues: [
              HarborCode.issue(
                484,
                null,
                open: null,
                openedHere: true,
                at: DateTime(2026, 11, 19, 13, 48),
              ),
            ],
          ),
        },
      ),
    );

    await openCodeDoor(tester, HarborCode.tides.id);

    expect(
      workListed(tester).singleWhere((row) => row.contains('484')),
      'harbor#484 / opened here / 13:48',
    );
  });

  group(
    "Given Tide tables' work, and it on two open issues: #499, which you linked, and #484, which its agent opened,",
    () {
      final on = ChatOn(
        issues: [
          HarborCode.issue(
            499,
            'The legend shows no unit',
            linked: true,
            at: DateTime(2026, 11, 19, 13, 50),
          ),
          HarborCode.issue(
            484,
            'Tide times ignore summer time',
            openedHere: true,
            at: DateTime(2026, 11, 19, 13, 48),
          ),
        ],
      );

      testWidgets('when the mouse rests on each in its own Code, '
          'then × shows on the one you linked alone.', (tester) async {
        await startOnHarbor(
          tester,
          HarborCode.backend(
            rows: TidesCode.rows.take(2).toList(),
            on: {HarborCode.tides: on},
          ),
        );
        await openCodeDoor(tester, HarborCode.tides.id);
        final mouse = await mouseIn(tester);
        final before = takeOffOn('The legend').evaluate().length;

        await hoverRow(tester, mouse, 'The legend');
        final linked = takeOffOn('The legend').evaluate().length;
        await hoverRow(tester, mouse, 'Tide times ignore');
        final opened = takeOffOn('Tide times ignore').evaluate().length;

        expect(
          (before: before, linked: linked, opened: opened),
          (before: 0, linked: 1, opened: 0),
        );
      });

      testWidgets(
        'when the mouse rests on #499 in its own Code and × is clicked, '
        'then the chat is on #484 alone, and nothing opens.',
        (tester) async {
          final backend = HarborCode.backend(
            rows: TidesCode.rows.take(2).toList(),
            on: {HarborCode.tides: on},
          );
          await startOnHarbor(tester, backend);
          await openCodeDoor(tester, HarborCode.tides.id);
          await hoverRow(tester, await mouseIn(tester), 'The legend');

          await tester.tap(takeOffOn('The legend'));
          await letPageSettle(tester);

          expect(backend.unlinked, [
            (HarborCode.tides.id, 'harbor-dev/harbor', 499),
          ]);
          expect(rowSaying('The legend'), findsNothing);
          expect(rowSaying('Tide times ignore'), findsOneWidget);
          expect(backend.issuesOpened, isEmpty);
        },
      );
    },
  );

  testWidgets(
    "Given a chat on PR #490, which you linked and no review holds, which closes #488, "
    'when its own Code opens, '
    'then its row stands under Open pull requests in the same mark, with its number and its checks, no size, and #488 hanging from it.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          on: {
            HarborCode.tides: ChatOn(pulls: [_older()]),
          },
          rows: TidesCode.rows.skip(1).take(1).toList(),
        ),
      );

      await openCodeDoor(tester, HarborCode.tides.id);

      expect(
        workListed(
          tester,
        ).skipWhile((row) => !row.startsWith('OPEN PULL REQUESTS')),
        [
          'OPEN PULL REQUESTS 1',
          'feat: Depths for charts from before March / Draft / harbor#490 · 31 of 48 checks done / 13:20 / No reviewer / Charts from before March show no depth  #488',
        ],
      );
      expect(markOf(tester, 'harbor#490'), (
        face: 'Tide tables',
        ring: (passed: 31, failed: 0, toGo: 17),
        isA: const WorkIs.pull(PullState.draft),
      ));
    },
  );

  testWidgets(
    "Given a chat on PR #490, which no review holds, which closes harbor's #488 and #5 of harbor_docs, "
    'when its own Code opens, '
    "then harbor_docs' says its name before its number, and harbor's its number alone.",
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          rows: TidesCode.rows.skip(1).take(1).toList(),
          on: {
            HarborCode.tides: ChatOn(
              pulls: [
                HarborCode.linkedPull(
                  490,
                  'feat: Depths for charts from before March',
                  pull: pullOf(PullState.draft, passed: 31, toGo: 17),
                  issues: [
                    HarborCode.issue(
                      488,
                      'Charts from before March show no depth',
                      at: DateTime(2026, 11, 19, 13),
                    ),
                    ChatIssue(
                      repository: 'harbor-dev/harbor_docs',
                      number: 5,
                      title: 'A page on the depths',
                      open: true,
                      at: DateTime(2026, 11, 19, 13),
                    ),
                  ],
                  at: DateTime(2026, 11, 19, 13, 20),
                ),
              ],
            ),
          },
        ),
      );

      await openCodeDoor(tester, HarborCode.tides.id);

      expect(hungFrom(tester, 'harbor#490'), [
        'Charts from before March show no depth  #488',
        'A page on the depths  harbor_docs#5',
      ]);
    },
  );

  testWidgets("Given a chat on PR #490, which no review holds, "
      'when its row is clicked in its own Code, '
      "then the PR's review opens, as its row in Pull requests opens it.", (
    tester,
  ) async {
    final backend = HarborCode.backend(
      on: {
        HarborCode.tides: ChatOn(pulls: [_older()]),
      },
      rows: TidesCode.rows.skip(1).take(1).toList(),
    );
    await startOnHarbor(tester, backend);
    await openCodeDoor(tester, HarborCode.tides.id);

    await tester.tap(
      inRow('harbor#490', find.textContaining('Depths for charts')),
    );
    await letPageSettle(tester);

    expect(backend.pullsOpened, [(MadeUp.harbor.id, 490)]);
    expect(tester.widget<ReviewPane>(theReview).page, const PageId(490));
  });

  testWidgets(
    "Given a chat on PR #490, which no review holds, "
    'when its row is clicked with Shift in its own Code, '
    "then GitHub's page of the PR stands at a glance over the side panel, and no review opens (A808).",
    (tester) async {
      final backend = HarborCode.backend(
        on: {
          HarborCode.tides: ChatOn(pulls: [_older()]),
        },
        rows: TidesCode.rows.skip(1).take(1).toList(),
      );
      await startOnHarbor(tester, backend);
      await openCodeDoor(tester, HarborCode.tides.id);

      await shiftClick(
        tester,
        inRow('harbor#490', find.textContaining('Depths for charts')),
      );

      expect(
        (glanced: glanced(tester), opened: backend.pullsOpened.length),
        (
          glanced:
              'https://github.com/harbor-dev/harbor/pull/490 over the side panel',
          opened: 0,
        ),
      );
    },
  );

  testWidgets(
    "Given a chat on PR #490, which no review holds and is your move, "
    'when its own Code opens, '
    'then its row stands under Waiting on you.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          on: {
            HarborCode.tides: ChatOn(pulls: [_older(waitsOnYou: true)]),
          },
          rows: TidesCode.rows.skip(1).take(1).toList(),
        ),
      );

      await openCodeDoor(tester, HarborCode.tides.id);

      expect(workListed(tester).take(2), [
        'WAITING ON YOU 1',
        startsWith('feat: Depths for charts from before March / '),
      ]);
    },
  );

  testWidgets("Given a chat on PR #481, whose review it holds, "
      'when its own Code opens, '
      'then the PR has one row, with its size.', (tester) async {
    await startOnHarbor(
      tester,
      HarborCode.backend(
        rows: TidesCode.rows,
        on: {
          HarborCode.tides: ChatOn(
            pulls: [
              HarborCode.linkedPull(
                481,
                'feat: A week of tides with no network',
                page: const PageId(481),
                linked: false,
                pull: pullOf(PullState.draft, passed: 31, toGo: 17),
                at: DateTime(2026, 11, 19, 13, 30),
              ),
            ],
          ),
        },
      ),
    );

    await openCodeDoor(tester, HarborCode.tides.id);

    expect(
      workListed(tester).where((row) => row.contains('harbor#481')).single,
      contains('14 files +530 −71'),
    );
  });
}

/// harbor's draft #490, which the chat is on since 13:20 and no review holds, 31 of
/// its 48 checks done, which closes #488; your move when it [waitsOnYou].
ChatPull _older({bool waitsOnYou = false}) => HarborCode.linkedPull(
  490,
  'feat: Depths for charts from before March',
  pull: pullOf(PullState.draft, passed: 31, toGo: 17, move: 'No reviewer'),
  waitsOnYou: waitsOnYou,
  issues: [
    HarborCode.issue(
      488,
      'Charts from before March show no depth',
      openedHere: true,
      at: DateTime(2026, 11, 19, 13),
    ),
  ],
  at: DateTime(2026, 11, 19, 13, 20),
);
