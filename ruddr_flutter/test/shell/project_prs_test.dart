import 'dart:async';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show FadeTransition, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/github_reach.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart' show ProjectViewRow;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart' show Avatar;
import 'package:ruddr_flutter/src/widgets/github_face.dart' show GitHubFace;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_panel.dart' show foldShown;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/project_terminals.dart'
    show projectViewNamed, viewReading, viewsRead, waitOutMotion;
import '../support/pull_requests.dart';

// A project's PRs view on the fake (A381; github.md, *PR lanes and a
// project's PRs*; the GitHub page's Collaborators and Community; design
// page 98): a view of a project on GitHub, after Notes, on the desktop;
// its two lanes with how many each holds, their rows in the GitHub page's
// columns and order, and their upgrades and drafts folded at their end.

/// The line over the lane while GitHub is out of reach, as read [ago] ago.
String _asRead(String ago) => GitHubOutOfReach.labelOf(ago);

/// The line that says GitHub is out of reach, whenever it was read.
Finder get _outOfReach =>
    find.descendant(of: prsLane, matching: find.byType(GitHubOutOfReach));

/// How far what [finder] finds has faded in, from 0 to 1.
double shownOf(WidgetTester tester, Finder finder) => tester
    .widget<FadeTransition>(
      find.ancestor(of: finder, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

void main() {
  group("Given harbor on GitHub as harbor-dev/harbor, with page 98's PRs,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborPulls.backend(HarborPulls.all));

    testWidgets(
      "when harbor's Overview shows, "
      'then its views read Overview, Decisions, Pages, Notes, Issues, PRs, Code and Terminals (github-issues/p1 A).',
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.overview);

        expect(viewsRead(tester), [
          'Overview',
          'Decisions',
          'Pages',
          'Notes',
          'Issues',
          'PRs',
          'Code',
          'Terminals',
        ]);
      },
    );

    testWidgets("when harbor's Overview shows, "
        'then PRs counts nothing, its lanes not read until it opens.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.overview);

      expect(
        (
          count: tester.widget<ProjectViewRow>(projectViewNamed('PRs')).count,
          reads: backend.watchedPullRequests.length,
        ),
        (count: 0, reads: 0),
      );
    });

    testWidgets('when you click PRs, '
        'then its head reads PRs, then harbor · harbor-dev/harbor.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.overview);

      await tester.tap(projectViewNamed('PRs'));
      await waitOutMotion(tester);

      expect(
        (
          title: viewReading('PRs').evaluate().length,
          detail: viewReading('harbor · harbor-dev/harbor').evaluate().length,
        ),
        (title: 1, detail: 1),
      );
    });

    testWidgets(
      'when its PRs show, '
      'then its tabs read Collaborators 27, its folds counted, and Community 48.',
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(lanesRead(tester), ['Collaborators 27', 'Community 48']);
      },
    );

    testWidgets(
      'when its PRs show, '
      "then #5690's row reads its title, then #5690 · jbollard · the badge of #3410, which it closes · your review, pending (github-prs/p2 B).",
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(rowRead(tester, 5690).take(2).toList(), [
          'feat: Generate schema-qualified tables and migrations',
          '#5690 · jbollard · [#3410] · your review, pending',
        ]);
      },
    );

    testWidgets(
      'when its PRs show, '
      "then #5007's row opens with tolsen's face, their avatar from GitHub, before its title (github-prs/p1 A).",
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(faceRead(tester, 5007), (
          login: 'tolsen',
          avatar: 'https://avatars.example/u/tolsen',
          first: true,
        ));
      },
    );

    testWidgets(
      'when its PRs show, '
      "then #5007's second line reads #5007 · tolsen and its pin, as it's pinned (github-prs/p1 A).",
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(rowRead(tester, 5007)[1], '#5007 · tolsen [pin]');
      },
    );

    testWidgets(
      "when you rest on #5690's badge of #3410, "
      'then its card reads its title, #3410 · open · 3 comments · 1 y, its labels (github-prs/p2 B), and that a click opens it at a glance (github-prs/p4 A).',
      (tester) async {
        await startOnHarbor(tester, backend);

        await restOnBadge(tester, 3410);

        expect(issueCardRead(tester), [
          'Configure a database schema for each harbor',
          '#3410 · open · 3 comments · 1 y',
          'enhancement',
          'area: models',
          'area: database',
          'A click opens it at a glance',
        ]);
      },
    );

    testWidgets(
      "when you rest on #5690's badge of #3410, "
      'then #5902, the row under it, stays where it stood, as the card floats (github-prs/p2 B).',
      (tester) async {
        await startOnHarbor(tester, backend);
        final before = tester.getRect(prRow(5902));

        await restOnBadge(tester, 3410);

        expect(tester.getRect(prRow(5902)), before);
      },
    );

    testWidgets(
      "when you rest on #5690's badge of #3410, "
      "then its card grows from the badge, partly midway and whole by motion.md's limit.",
      (tester) async {
        await startOnHarbor(tester, backend);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(issueBadge(3410)));
        await tester.pump(Motion.hoverDelay);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = grownOf(tester, issueCard);
        await tester.pump(motionLimit - midMotion);
        final atLimit = grownOf(tester, issueCard);
        await settle(tester);

        expect(midway, inExclusiveRange(0, atLimit));
        expect(grownOf(tester, issueCard), atLimit);
      },
    );

    testWidgets('when its PRs show, '
        "then #5812's second line reads you for its author, as it's yours.", (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      expect(rowRead(tester, 5812)[1], '#5812 · you');
    });

    testWidgets(
      'when its PRs show, '
      "then #5602's tag, Review requested, is amber as your move, and #4882's, No reviewer, isn't.",
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(
          (
            tideTables: (rowRead(tester, 5602)[2], tagIsAmber(tester, 5602)),
            reactiveSchedules: (
              rowRead(tester, 4882)[2],
              tagIsAmber(tester, 4882),
            ),
          ),
          (
            tideTables: ('Review requested', true),
            reactiveSchedules: ('No reviewer', false),
          ),
        );
      },
    );

    testWidgets(
      'when its PRs show, '
      'then the loads read 329 over 7 files · 38 generated, 1,800+ over 26 files · 85k generated where GitHub left lines uncounted, and 225 over 1 file.',
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(
          (
            dockId: rowRead(tester, 5603).sublist(3, 5).join(' / '),
            reactiveSchedules: rowRead(tester, 4882).sublist(3, 5).join(' / '),
            scaleToZero: rowRead(tester, 6128).sublist(3, 5).join(' / '),
          ),
          (
            dockId: '329 / 7 files · 38 generated',
            reactiveSchedules: '1,800+ / 26 files · 85k generated',
            scaleToZero: '225 / 1 file',
          ),
        );
      },
    );

    testWidgets(
      'when its PRs show, '
      "then CI reads ✓ Passed over 480 checks on #5602, ✕ Concurrent integration tests over 3 of 501 failed on #6087, and No checks over none have run on #4863.",
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(
          (
            passed: rowRead(tester, 5602).sublist(5, 7).join(' / '),
            failed: rowRead(tester, 6087).sublist(5, 7).join(' / '),
            none: rowRead(tester, 4863).sublist(5, 7).join(' / '),
          ),
          (
            passed: '✓ Passed / 480 checks',
            failed: '✕ Concurrent integration tests / 3 of 501 failed',
            none: 'No checks / none have run',
          ),
        );
      },
    );

    testWidgets('when its PRs show, '
        'then #5007, opened 237 days ago, reads 237 d for its age.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      expect(rowRead(tester, 5007).last, '237 d');
    });
  });

  group(
    'Given harbor on GitHub, with #1 and #2 in its Collaborators lane, #3 by dependabot there, and #4 and #5 in its Community lane,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9),
          pr(2, days: 8),
          pr(3, days: 7, dependabot: true),
          pr(4, days: 6, lane: PullRequestLane.community),
          pr(5, days: 5, lane: PullRequestLane.community),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then its tabs read Collaborators 3, its upgrade counted, and Community 2.',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(lanesRead(tester), ['Collaborators 3', 'Community 2']);
        },
      );

      testWidgets(
        'when its PRs show, '
        "then Collaborators lists #1 and #2, then dependabot's upgrade folded.",
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(laneRead(tester), [
            '#1',
            '#2',
            '1 upgrade, by dependabot · none failing CI',
          ]);
        },
      );

      testWidgets('when you click Community, '
          'then it lists #4 and #5 alone.', (tester) async {
        await startOnHarbor(tester, backend);

        await showLane(tester, PullRequestLane.community);
        await waitOutMotion(tester);

        expect(laneRead(tester), ['#4', '#5']);
      });

      testWidgets(
        'when you click Community, '
        "then the lanes swap as another view comes, moving midway and at rest by motion.md's limit.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await showLane(tester, PullRequestLane.community);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = moving(tester);
          await tester.pump(motionLimit - midMotion);
          await tester.pump();

          expect(
            (midway: midway, atLimit: moving(tester)),
            (midway: true, atLimit: false),
          );
        },
      );
    },
  );

  group(
    "Given a Collaborators lane of #12 pinned first and #11 pinned next, #13 and #15 Review requested of you 50 and 80 days ago, #14 Review requested again 10 days ago, #16 and #17, not your move, opened 30 and 90 days ago, dependabot's #18 and the draft #19,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(11, days: 5, pin: 1),
          pr(12, days: 3, pin: 0),
          pr(13, days: 50, move: 'Review requested', onYou: true),
          pr(
            14,
            days: 10,
            move: 'Review requested again',
            onYou: true,
            requestedAgain: true,
          ),
          pr(15, days: 80, move: 'Review requested', onYou: true),
          pr(16, days: 30),
          pr(17, days: 90, move: 'Approved'),
          pr(18, days: 2, dependabot: true),
          pr(19, days: 100, draft: true),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then it lists #12 and #11, then #14, then #15 and #13, then #17 and #16, then the upgrades fold, then the drafts fold.',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(laneRead(tester), [
            '#12',
            '#11',
            '#14',
            '#15',
            '#13',
            '#17',
            '#16',
            '1 upgrade, by dependabot · none failing CI',
            '1 draft, never your move until marked ready',
          ]);
        },
      );

      testWidgets(
        'when its PRs show, '
        "then a hairline stands between #11, the last pinned, and #14, the first not, from the rows' faces to as far in on their other side (n11).",
        (tester) async {
          await startOnHarbor(tester, backend);

          final line = tester.getRect(pinnedLineDrawn);
          final row = tester.getRect(prRow(11));
          final face = tester.getRect(
            find.descendant(of: prRow(11), matching: find.byType(GitHubFace)),
          );
          expect(
            (
              under: line.top >= row.bottom,
              over: line.bottom <= tester.getTopLeft(prRow(14)).dy,
              fromFace: (line.left - face.left).abs() < precisionErrorTolerance,
              even:
                  ((line.left - row.left) - (row.right - line.right)).abs() <
                  precisionErrorTolerance,
            ),
            (under: true, over: true, fromFace: true, even: true),
          );
        },
      );

      testWidgets('when you pin #16, '
          'then it stands after #11, the last pinned.', (tester) async {
        await startOnHarbor(tester, backend);

        await clickPin(tester, 16);
        await waitOutMotion(tester);

        expect(laneRead(tester).take(4), ['#12', '#11', '#16', '#14']);
      });

      testWidgets('when you pin #16, '
          'then the server is asked to pin it.', (tester) async {
        await startOnHarbor(tester, backend);

        await clickPin(tester, 16);
        await waitOutMotion(tester);

        expect(backend.pinsAsked, [(MadeUp.harbor.id, 16, true)]);
      });

      testWidgets('when the server is asked again to pin #12, as a retry, '
          'then #12 keeps its place, before #11.', (tester) async {
        await startOnHarbor(tester, backend);

        await backend.pinPullRequest(MadeUp.harbor.id, 12, pinned: true);
        await waitOutMotion(tester);

        expect(laneRead(tester).take(2), ['#12', '#11']);
      });

      testWidgets(
        'when you pin #16, '
        "then its row glides up to its place, partway midway and there by motion.md's limit.",
        (tester) async {
          await startOnHarbor(tester, backend);
          final from = tester.getTopLeft(prRow(16)).dy;

          await clickPin(tester, 16);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(prRow(16)).dy;
          await tester.pump(motionLimit - midMotion);
          await tester.pump();
          final to = tester.getTopLeft(prRow(16)).dy;
          await settle(tester);

          expect(midway, inExclusiveRange(to, from));
          expect(tester.getTopLeft(prRow(16)).dy, to);
        },
      );

      testWidgets(
        "when you rest on #16's row, "
        "then its hover's Pin fades in, partly midway and whole by motion.md's limit (github-prs/p1 A).",
        (tester) async {
          await startOnHarbor(tester, backend);

          await restOnPr(tester, 16);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = shownOf(tester, pinOf(16));
          await tester.pump(motionLimit - midMotion);

          expect(midway, inExclusiveRange(0, 1));
          expect(shownOf(tester, pinOf(16)), 1);
        },
      );

      testWidgets('when you unpin #12, '
          'then it goes back to its place among the rest, the youngest last.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await clickPin(tester, 12);
        await waitOutMotion(tester);

        expect(laneRead(tester).take(7), [
          '#11',
          '#14',
          '#15',
          '#13',
          '#17',
          '#16',
          '#12',
        ]);
      });
    },
  );

  group(
    "Given a Collaborators lane of dependabot's #2, #3 and #4, #3 failing CI and #4's checks cancelled with none failed (S897),",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(2, days: 8, dependabot: true),
          pr(3, days: 7, dependabot: true, failedChecks: 2, cancelledChecks: 1),
          pr(4, days: 6, dependabot: true, cancelledChecks: 2),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then the upgrades fold reads 3 upgrades, by dependabot · 1 failing CI, 1 with CI cancelled.',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(laneRead(tester), [
            '3 upgrades, by dependabot · 1 failing CI, 1 with CI cancelled',
          ]);
        },
      );
    },
  );

  group(
    "Given a Collaborators lane of #1, dependabot's #2, #3 and #4, #3 alone failing CI, and the drafts #5 and #6, #6 Review requested of you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9),
          pr(2, days: 8, dependabot: true),
          pr(3, days: 7, dependabot: true, failedChecks: 2),
          pr(4, days: 6, dependabot: true),
          pr(5, days: 5, draft: true),
          pr(6, days: 4, draft: true, move: 'Review requested', onYou: true),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then the upgrades fold reads 3 upgrades, by dependabot · 1 failing CI, and the drafts fold 2 drafts, never your move until marked ready.',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(laneRead(tester), [
            '#1',
            '3 upgrades, by dependabot · 1 failing CI',
            '2 drafts, never your move until marked ready',
          ]);
        },
      );

      testWidgets('when you click the upgrades fold, '
          'then #2, #3 and #4 open under it, before the drafts fold.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await tester.tap(prFold('3 upgrades'));
        await waitOutMotion(tester);

        expect(laneRead(tester), [
          '#1',
          '3 upgrades, by dependabot · 1 failing CI',
          '#2',
          '#3',
          '#4',
          '2 drafts, never your move until marked ready',
        ]);
      });

      testWidgets(
        'when you click the upgrades fold, '
        "then #2's row opens in under it, partly midway and whole by motion.md's limit.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await tester.tap(prFold('3 upgrades'));
          await tester.pump();
          await tester.pump(midMotion);
          final opening = foldShown(tester, prRow(2));
          await tester.pump(motionLimit - midMotion);
          final atLimit = foldShown(tester, prRow(2));
          await settle(tester);

          expect(opening, inExclusiveRange(0, atLimit));
          expect(foldShown(tester, prRow(2)), atLimit);
        },
      );

      testWidgets('when you click the upgrades fold, opened, again, '
          'then its rows fold away.', (tester) async {
        await startOnHarbor(tester, backend);
        await tester.tap(prFold('3 upgrades'));
        await waitOutMotion(tester);

        await tester.tap(prFold('3 upgrades'));
        await waitOutMotion(tester);

        expect(laneRead(tester), [
          '#1',
          '3 upgrades, by dependabot · 1 failing CI',
          '2 drafts, never your move until marked ready',
        ]);
      });

      testWidgets(
        'when you click the drafts fold, '
        "then #6's tag, Review requested, isn't amber, as a draft is never your move.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await tester.tap(prFold('2 drafts'));
          await waitOutMotion(tester);

          expect(
            (rowRead(tester, 6)[2], tagIsAmber(tester, 6)),
            ('Review requested', false),
          );
        },
      );
    },
  );

  group(
    'Given a Collaborators lane of #1 opened 9 days ago and #2 opened 8 days ago, neither pinned,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([pr(1, days: 9), pr(2, days: 8)]),
      );

      testWidgets('when its PRs show, '
          'then the lane holds no hairline, none of its rows pinned (n11).', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        expect(pinnedLine, findsNothing);
      });

      testWidgets(
        'when you pin #1 and the frames that follow are watched, '
        "then a hairline opens in under it, #2 moving down by the line's room through places between (n11).",
        (tester) async {
          await startOnHarbor(tester, backend);
          final from = tester.getTopLeft(prRow(2)).dy;

          await clickPin(tester, 1);
          final places = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(prRow(2)).dy,
          );

          expect(
            places,
            stepsEachFrameTo(from + tester.getRect(pinnedLine).height),
          );
        },
      );
    },
  );

  group(
    'Given a Collaborators lane of #1, opened 45 minutes ago, and #2, opened 400 days ago and closing #3410, opened 400 days ago too,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 0),
          pr(
            2,
            days: 400,
            closes: [
              PullRequestIssue(
                number: 3410,
                title: 'Configure a database schema for each harbor',
                openedAt: HarborPulls.daysAgo(400),
              ),
            ],
          ),
        ]),
      );

      Future<void> start(WidgetTester tester) => startOnHarbor(
        tester,
        backend,
        at: HarborPulls.daysAgo(0).add(const Duration(minutes: 45)),
      );

      testWidgets('when its PRs show, '
          'then #1 reads 45 min for its age, and #2 reads 1 y (L719).', (
        tester,
      ) async {
        await start(tester);

        expect(
          [rowRead(tester, 1).last, rowRead(tester, 2).last],
          ['45 min', '1 y'],
        );
      });

      testWidgets('when its PRs show, '
          'then the 45 min of #1 stands whole in its column (L719).', (
        tester,
      ) async {
        await start(tester);

        final age = tester.renderObject<RenderParagraph>(
          find.descendant(of: prRow(1), matching: find.text('45 min')),
        );
        expect(
          age.size.width,
          greaterThanOrEqualTo(age.getMaxIntrinsicWidth(double.infinity)),
        );
      });

      testWidgets("when you rest on #2's badge of #3410, "
          'then its card says the issue is 1 y old, as the row does (L719).', (
        tester,
      ) async {
        await start(tester);

        await restOnBadge(tester, 3410);

        expect(issueCardRead(tester)[1], endsWith(' · 1 y'));
      });
    },
  );

  group(
    'Given a Collaborators lane of #1, Review requested again, #2, Review requested, #3, Review requested · @core, and #4 with no reviewer,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9, move: 'Review requested again', onYou: true),
          pr(2, days: 8, move: 'Review requested', onYou: true),
          pr(3, days: 7, move: 'Review requested · @core', onYou: true),
          pr(4, days: 6),
        ]),
      );

      testWidgets(
        'when the window narrows to 760 wide, '
        'then they say Requested again, Requested, Requested · @core and No reviewer, under Whose move (L719).',
        (tester) async {
          await startOnHarbor(tester, backend);

          setWindowSize(tester, const Size(760, 800));
          await waitOutMotion(tester);

          expect(
            [
              for (final number in [1, 2, 3, 4]) rowRead(tester, number)[2],
            ],
            [
              'Requested again',
              'Requested',
              'Requested · @core',
              'No reviewer',
            ],
          );
        },
      );

      testWidgets(
        'when the window narrows to 790 wide, where Review requested alone would fit, '
        'then all three say Requested, none of them Review requested (L719).',
        (tester) async {
          await startOnHarbor(tester, backend);

          setWindowSize(tester, const Size(790, 800));
          await waitOutMotion(tester);

          expect(
            [
              for (final number in [1, 2, 3]) rowRead(tester, number)[2],
            ],
            ['Requested again', 'Requested', 'Requested · @core'],
          );
        },
      );

      testWidgets('when the window narrows to 760 wide and back to 1280, '
          'then they say Review requested whole again (L719).', (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(760, 800));
        await waitOutMotion(tester);
        setWindowSize(tester, const Size(1280, 800));
        await waitOutMotion(tester);

        expect(
          [
            for (final number in [1, 2, 3, 4]) rowRead(tester, number)[2],
          ],
          [
            'Review requested again',
            'Review requested',
            'Review requested · @core',
            'No reviewer',
          ],
        );
      });
    },
  );

  group('Given a Collaborators lane of #1 pinned and #2 not,', () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborPulls.backend([
        pr(1, days: 9, pin: 0),
        pr(2, days: 8),
      ]),
    );

    testWidgets(
      'when you unpin #1 and the frames that follow are watched, '
      "then the hairline folds away, #2 moving up by the line's room through places between (n11).",
      (tester) async {
        await startOnHarbor(tester, backend);
        final from = tester.getTopLeft(prRow(2)).dy;
        final room = tester.getRect(pinnedLine).height;

        await clickPin(tester, 1);
        final places = await eachFrame(
          tester,
          motionLimit,
          () => tester.getTopLeft(prRow(2)).dy,
        );

        expect(places, stepsEachFrameTo(from - room));
      },
    );
  });

  testWidgets('Given a Collaborators lane of #1 and #2, both pinned, '
      'when its PRs show, '
      'then the lane holds no hairline, every row pinned (n11).', (
    tester,
  ) async {
    await startOnHarbor(
      tester,
      HarborPulls.backend([pr(1, days: 9, pin: 0), pr(2, days: 8, pin: 1)]),
    );

    expect(pinnedLine, findsNothing);
  });

  group(
    'Given a Community lane of #22 pinned, #21 Review requested of you, #23 and #24, not your move, opened 40 and 20 days ago, #24 closing #4007, and the draft #25,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(
            21,
            days: 5,
            lane: PullRequestLane.community,
            move: 'Review requested',
            onYou: true,
          ),
          pr(22, days: 3, lane: PullRequestLane.community, pin: 0),
          pr(23, days: 40, lane: PullRequestLane.community),
          pr(
            24,
            days: 20,
            lane: PullRequestLane.community,
            closes: [HarborPulls.issues[4007]!],
          ),
          pr(25, days: 60, lane: PullRequestLane.community, draft: true),
        ]),
      );

      testWidgets(
        'when you click Community, '
        'then it lists #22, then #21, then #23 and #24, the oldest first, then the drafts fold, as Collaborators would.',
        (tester) async {
          await startOnHarbor(tester, backend);

          await showLane(tester, PullRequestLane.community);
          await waitOutMotion(tester);

          expect(laneRead(tester), [
            '#22',
            '#21',
            '#23',
            '#24',
            '1 draft, never your move until marked ready',
          ]);
        },
      );

      testWidgets(
        'when you click Community, '
        'then a hairline stands between #22, pinned, and #21, as in Collaborators (n11).',
        (tester) async {
          await startOnHarbor(tester, backend);

          await showLane(tester, PullRequestLane.community);
          await waitOutMotion(tester);

          final line = tester.getRect(pinnedLineDrawn);
          expect(
            (
              under: line.top >= tester.getBottomLeft(prRow(22)).dy,
              over: line.bottom <= tester.getTopLeft(prRow(21)).dy,
            ),
            (under: true, over: true),
          );
        },
      );

      testWidgets('when you click Community, then its drafts fold, '
          'then #25 opens under the fold.', (tester) async {
        await startOnHarbor(tester, backend);
        await showLane(tester, PullRequestLane.community);
        await waitOutMotion(tester);

        await tester.tap(prFold('1 draft'));
        await waitOutMotion(tester);

        expect(laneRead(tester).skip(4), [
          '1 draft, never your move until marked ready',
          '#25',
        ]);
      });

      testWidgets(
        "when you click Community and rest on #24's badge of #4007, "
        'then its card reads its title, #4007 · open · 1 comment · 140 d (github-prs/p2 B), and that a click opens it at a glance (github-prs/p4 A).',
        (tester) async {
          await startOnHarbor(tester, backend);
          await showLane(tester, PullRequestLane.community);
          await waitOutMotion(tester);

          await restOnBadge(tester, 4007);

          expect(issueCardRead(tester), [
            'Tide tables read differently in the CLI and the server',
            '#4007 · open · 1 comment · 140 d',
            'A click opens it at a glance',
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given harbor on GitHub with #1 by harbor-dev-with-a-long-login, closing #4007 and #3410, '
    "when you rest on #1's badge of #3410, "
    "then its card reads #3410's title, as the login gives way before the badges (github-prs/p2 B).",
    (tester) async {
      await startOnHarbor(
        tester,
        HarborPulls.backend([
          pr(
            1,
            days: 1,
            author: 'harbor-dev-with-a-long-login',
            closes: [HarborPulls.issues[4007]!, HarborPulls.issues[3410]!],
          ),
        ]),
      );

      await restOnBadge(tester, 3410);

      expect(
        issueCardRead(tester).first,
        'Configure a database schema for each harbor',
      );
    },
  );

  group(
    "Given a Collaborators lane of #1, the draft #2 pinned next, dependabot's #3 pinned first, the draft #4 and dependabot's #5,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9),
          pr(2, days: 8, draft: true, pin: 1),
          pr(3, days: 7, dependabot: true, pin: 0),
          pr(4, days: 6, draft: true),
          pr(5, days: 5, dependabot: true),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then it lists #3 and #2 first, out of their folds, then #1, then the upgrades fold and the drafts fold, each counting one (A381, round 2).',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(laneRead(tester), [
            '#3',
            '#2',
            '#1',
            '1 upgrade, by dependabot · none failing CI',
            '1 draft, never your move until marked ready',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given harbor on GitHub with page 98's PRs, #5690's load over 32 files · 492 generated, "
    "when its PRs show at the drawing's size, "
    'then 32 files · 492 generated reads whole, as Review load takes the room its widest line needs (A381, round 2).',
    (tester) async {
      await startOnHarbor(tester, HarborPulls.backend(HarborPulls.all));

      expect(cutShort(tester, '32 files · 492 generated'), isFalse);
    },
  );

  group(
    'Given harbor on GitHub with #1 and #2 in its Collaborators lane, each 10 lines in 1 file,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([pr(1, days: 2), pr(2, days: 1)]),
      );

      testWidgets(
        "when its PRs show at the drawing's size, "
        'then its columns read Pull request, Whose move, Review load, CI and Age.',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(columnsRead(tester), [
            'Pull request',
            'Whose move',
            'Review load',
            'CI',
            'Age',
          ]);
        },
      );

      testWidgets(
        'when the window narrows to 1000 wide, '
        'then its columns read Pull request, Whose move, Review load and Age, CI given way first (A381, round 2).',
        (tester) async {
          await startOnHarbor(tester, backend);

          setWindowSize(tester, const Size(1000, 800));
          await waitOutMotion(tester);

          expect(columnsRead(tester), [
            'Pull request',
            'Whose move',
            'Review load',
            'Age',
          ]);
        },
      );

      testWidgets(
        'when the window narrows to 790 wide, '
        'then its columns read Pull request, Whose move and Age, CI and Review load given way (A381, round 2).',
        (tester) async {
          await startOnHarbor(tester, backend);

          setWindowSize(tester, const Size(790, 800));
          await waitOutMotion(tester);

          expect(columnsRead(tester), ['Pull request', 'Whose move', 'Age']);
        },
      );

      testWidgets('when the window narrows to 790 wide, '
          "then #1's row reads its title, its byline, its tag and its age.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(790, 800));
        await waitOutMotion(tester);

        expect(rowRead(tester, 1), [
          'Pull request 1',
          '#1 · tolsen',
          'No reviewer',
          '2 d',
        ]);
      });

      testWidgets(
        'when the window narrows to 790 wide, '
        'then its head still reads both lanes, Collaborators 2 and Community.',
        (tester) async {
          await startOnHarbor(tester, backend);

          setWindowSize(tester, const Size(790, 800));
          await waitOutMotion(tester);

          expect(lanesRead(tester), ['Collaborators 2', 'Community']);
        },
      );
    },
  );

  group(
    'Given harbor on GitHub with #1, pinned, Review requested of you, closing #4007, #3410 and #2949,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(
            1,
            days: 2,
            pin: 0,
            move: 'Review requested',
            onYou: true,
            closes: [
              HarborPulls.issues[4007]!,
              HarborPulls.issues[3410]!,
              HarborPulls.issues[2949]!,
            ],
          ),
        ]),
      );

      testWidgets('when the window narrows to 640 wide, '
          'then each of its badges takes the pointer (A381, round 3).', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(640, 800));
        await waitOutMotion(tester);

        expect(
          [
            for (final number in [4007, 3410, 2949])
              issueBadge(number).hitTestable().evaluate().length,
          ],
          [1, 1, 1],
        );
      });

      testWidgets(
        'when the window narrows to 640 wide, '
        "then #2949's badge stands on a line under its number and author, which ended in … first (A381, round 3).",
        (tester) async {
          await startOnHarbor(tester, backend);

          setWindowSize(tester, const Size(640, 800));
          await waitOutMotion(tester);

          expect(
            (
              cut: cutShort(tester, '#1 · tolsen'),
              under:
                  tester.getTopLeft(issueBadge(2949)).dy >=
                  tester.getBottomLeft(find.text('#1 · tolsen')).dy,
            ),
            (cut: true, under: true),
          );
        },
      );

      testWidgets(
        'when the window narrows to 640 wide, '
        'then its tag says Requested and ends in …, as Whose move gives the title its room (A381, round 3; L719).',
        (tester) async {
          await startOnHarbor(tester, backend);

          setWindowSize(tester, const Size(640, 800));
          await waitOutMotion(tester);

          expect(cutShort(tester, 'Requested'), isTrue);
        },
      );
    },
  );

  group("Given harbor on GitHub, its PRs' reading going on, none told yet,", () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = HarborPulls.backend(const [])
            ..tellPullRequests(MadeUp.harbor.id, const [], read: false),
    );

    testWidgets('when its PRs show, '
        'then its lane stands blank, with no columns over it.', (tester) async {
      await startOnHarbor(tester, backend);

      expect(
        find.descendant(of: prsLane, matching: find.text('Pull request')),
        findsNothing,
      );
    });

    testWidgets(
      'when its PRs show and the frames that follow are watched for a second, '
      'then none of them says No open PRs, the reading not ended (A470).',
      (tester) async {
        await startOnHarbor(tester, backend);

        final said = await eachFrame(
          tester,
          const Duration(seconds: 1),
          () => noPrs.evaluate().length,
        );

        expect(said, everyElement(0));
      },
    );

    testWidgets(
      'when its PRs show, its face comes in and the reading then ends with none, '
      'then the face that waited says No open PRs and harbor-dev/harbor, at rest (A470).',
      (tester) async {
        await startOnHarbor(tester, backend);
        final waited = tester.widget<Avatar>(prsFace).working;

        backend.tellPullRequests(MadeUp.harbor.id, const []);
        await waitOutMotion(tester);

        expect(columnsRead(tester), ['No open PRs', 'harbor-dev/harbor']);
        expect(
          (waited: waited, now: tester.widget<Avatar>(prsFace).working),
          (waited: true, now: false),
        );
      },
    );

    testWidgets(
      'when its PRs show, its face comes in, the reading then ends with none and the frames that follow are watched, '
      'then the face stands where it waited on each of them (A470).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await waitOutMotion(tester);
        final waited = tester.getRect(prsFace);

        backend.tellPullRequests(MadeUp.harbor.id, const []);
        final stood = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(prsFace),
        );

        expect(noPrs, findsOneWidget);
        expect(stood, everyElement(waited));
      },
    );

    testWidgets(
      'when PRs is clicked and the reading ends with none 100 ms later, before its face shows, '
      "then the face fades in over No open PRs, partly midway and whole by motion.md's limit (A470).",
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.overview);
        await tester.tap(projectViewNamed('PRs'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final before = prsFace.evaluate().length;

        backend.tellPullRequests(MadeUp.harbor.id, const []);
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = shownOf(tester, noPrs);
        await tester.pump(motionLimit - midMotion);

        expect(before, 0);
        expect(midway, inExclusiveRange(0, 1));
        expect(shownOf(tester, noPrs), 1);
      },
    );

    testWidgets('when its PRs show and the reading then ends with #1, '
        'then its lane lists #1.', (tester) async {
      await startOnHarbor(tester, backend);

      backend.tellPullRequests(MadeUp.harbor.id, [pr(1, days: 2)]);
      await waitOutMotion(tester);

      expect(laneRead(tester), ['#1']);
    });
  });

  group(
    "Given harbor on GitHub, its PRs' reading told going on, none told yet,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = HarborPulls.backend(const [])
              ..tellPullRequests(MadeUp.harbor.id, const [], read: false),
      );

      testWidgets(
        "when its PRs show and the server then doesn't answer in 20 s, "
        "then its lane says Couldn't read harbor's PRs.",
        (tester) async {
          await startOnHarbor(tester, backend);

          backend.failPullRequests(
            MadeUp.harbor.id,
            TimeoutException('', const Duration(seconds: 20)),
          );
          await waitOutMotion(tester);

          expect(
            find.descendant(
              of: prsLane,
              matching: find.text("Couldn't read harbor's PRs"),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when its PRs show and the server then doesn't answer in 20 s, "
        "then its lane doesn't say No open PRs (A470).",
        (tester) async {
          await startOnHarbor(tester, backend);

          backend.failPullRequests(
            MadeUp.harbor.id,
            TimeoutException('', const Duration(seconds: 20)),
          );
          await waitOutMotion(tester);

          expect(noPrs, findsNothing);
        },
      );

      testWidgets("when its PRs show, the server then doesn't answer in 20 s, "
          "and Couldn't read harbor's PRs is clicked once #1 is read, "
          'then its lane lists #1.', (tester) async {
        await startOnHarbor(tester, backend);
        backend.failPullRequests(
          MadeUp.harbor.id,
          TimeoutException('', const Duration(seconds: 20)),
        );
        await waitOutMotion(tester);
        backend.tellPullRequests(MadeUp.harbor.id, [pr(1, days: 2)]);

        await tester.tap(
          find.descendant(
            of: prsLane,
            matching: find.text("Couldn't read harbor's PRs"),
          ),
        );
        await waitOutMotion(tester);

        expect(laneRead(tester), ['#1']);
      });
    },
  );

  group('Given harbor on GitHub as harbor-dev/harbor, with no open PR,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborPulls.backend(const []));

    testWidgets(
      'when its PRs show, '
      "then Collaborators says No open PRs and harbor-dev/harbor, with no columns' names (A470).",
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(columnsRead(tester), ['No open PRs', 'harbor-dev/harbor']);
      },
    );

    testWidgets('when #1 then opens, '
        "then its lane lists #1 under its columns' names alone (A470).", (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      backend.tellPullRequests(MadeUp.harbor.id, [pr(1, days: 0)]);
      await deliver(tester);
      await waitOutMotion(tester);

      expect(laneRead(tester), ['#1']);
      expect(columnsRead(tester), [
        'Pull request',
        'Whose move',
        'Review load',
        'CI',
        'Age',
      ]);
    });

    testWidgets(
      'when #1 then opens and half the rise passes, '
      'then the face has risen from where it stood, fading, as #1 rises in under it, part shown (A470).',
      (tester) async {
        await startOnHarbor(tester, backend);
        final stood = tester.getCenter(prsFace).dy;

        backend.tellPullRequests(MadeUp.harbor.id, [pr(1, days: 0)]);
        await deliver(tester);
        await tester.pump(Motion.full.long ~/ 2);
        final face = (
          at: tester.getCenter(prsFace).dy,
          shows: opacityOf(tester, prsFace),
        );
        final row = (
          at: tester.getTopLeft(prRow(1)).dy,
          shows: opacityOf(tester, prRow(1)),
        );
        await tester.pump(Motion.full.long);

        expect(face.at, lessThan(stood));
        expect(face.shows, inExclusiveRange(0, 1));
        expect(row.at, greaterThan(tester.getTopLeft(prRow(1)).dy));
        expect(row.shows, inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      'when its PRs show again, their reading going on, and the frames that follow are watched for a second, '
      'then each still says No open PRs (A470).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await tester.tap(projectViewNamed('Overview'));
        await waitOutMotion(tester);
        backend.tellPullRequests(MadeUp.harbor.id, const [], read: false);

        await tester.tap(projectViewNamed('PRs'));
        final said = await eachFrame(
          tester,
          const Duration(seconds: 1),
          () => noPrs.evaluate().length,
        );

        expect(said, everyElement(1));
      },
    );

    testWidgets(
      "when its PRs show again and the server doesn't answer their reading in 20 s, "
      "then its lane says Couldn't read harbor's PRs in place of No open PRs (A470).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await tester.tap(projectViewNamed('Overview'));
        await waitOutMotion(tester);
        backend.tellPullRequests(MadeUp.harbor.id, const [], read: false);
        await tester.tap(projectViewNamed('PRs'));
        await waitOutMotion(tester);

        backend.failPullRequests(
          MadeUp.harbor.id,
          TimeoutException('', const Duration(seconds: 20)),
        );
        await waitOutMotion(tester);

        expect(columnsRead(tester), [
          "Couldn't read harbor's PRs",
          "The server didn't answer in 20 s",
        ]);
      },
    );
  });

  group('Given harbor on GitHub with #1 alone, in its Community lane,', () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborPulls.backend([
        pr(1, days: 9, lane: PullRequestLane.community),
      ]),
    );

    testWidgets('when its PRs show, '
        'then Collaborators says No open PRs and harbor-dev/harbor (A470).', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      expect(columnsRead(tester), ['No open PRs', 'harbor-dev/harbor']);
    });

    testWidgets('when you click Community, '
        "then it lists #1 under its columns' names alone (A470).", (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      await showLane(tester, PullRequestLane.community);
      await waitOutMotion(tester);

      expect(laneRead(tester), ['#1']);
      expect(columnsRead(tester), [
        'Pull request',
        'Whose move',
        'Review load',
        'CI',
        'Age',
      ]);
    });
  });

  group('Given harbor on GitHub with #1 alone, in its Collaborators lane,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborPulls.backend([pr(1, days: 9)]));

    testWidgets(
      'when you click Community, '
      "then it says No open PRs and harbor-dev/harbor, with no columns' names (A470).",
      (tester) async {
        await startOnHarbor(tester, backend);

        await showLane(tester, PullRequestLane.community);
        await waitOutMotion(tester);

        expect(columnsRead(tester), ['No open PRs', 'harbor-dev/harbor']);
      },
    );

    testWidgets(
      'when #1 is then merged, '
      'then its lane says No open PRs and harbor-dev/harbor in its place (A470).',
      (tester) async {
        await startOnHarbor(tester, backend);

        backend.tellPullRequests(MadeUp.harbor.id, const []);
        await deliver(tester);
        await waitOutMotion(tester);

        expect(laneRead(tester), isEmpty);
        expect(columnsRead(tester), ['No open PRs', 'harbor-dev/harbor']);
      },
    );

    testWidgets(
      'when #1 is then merged, '
      "then the face fades in as #1 fades out, both partly midway, #1 gone by motion.md's limit (A470).",
      (tester) async {
        await startOnHarbor(tester, backend);

        backend.tellPullRequests(MadeUp.harbor.id, const []);
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = (
          face: opacityOf(tester, prsFace),
          row: opacityOf(tester, prRow(1)),
        );
        await tester.pump(motionLimit - midMotion);
        await tester.pump();

        expect(midway.face, inExclusiveRange(0, 1));
        expect(midway.row, inExclusiveRange(0, 1));
        expect(opacityOf(tester, prsFace), 1);
        expect(prRow(1), findsNothing);
      },
    );
  });

  testWidgets(
    "Given harbor on GitHub with dependabot's #1 alone, "
    'when its PRs show, '
    "then its lane reads its upgrades fold, and no words that it has none (A470).",
    (tester) async {
      await startOnHarbor(
        tester,
        HarborPulls.backend([pr(1, days: 9, dependabot: true)]),
      );

      expect(laneRead(tester), ['1 upgrade, by dependabot · none failing CI']);
      expect(noPrs, findsNothing);
    },
  );

  testWidgets(
    'Given harbor on GitHub with the draft #1 alone, '
    'when its PRs show, '
    "then its lane reads its drafts fold, and no words that it has none (A470).",
    (tester) async {
      await startOnHarbor(
        tester,
        HarborPulls.backend([pr(1, days: 9, draft: true)]),
      );

      expect(laneRead(tester), ['1 draft, never your move until marked ready']);
      expect(noPrs, findsNothing);
    },
  );

  group('Given harbor on GitHub as harbor-dev/harbor and atlas on none,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborPulls.backend(HarborPulls.all));

    testWidgets(
      "when harbor is opened in Projects on a phone whose screen is as wide as the desktop's window, "
      "then its views hold Issues, then PRs, between Notes and Code, as on every device (github-issues/p2 B; A472, A473).",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, onPhone: true);

        await showProject(tester, MadeUp.harbor.id, page: null);
        await waitOutMotion(tester);

        expect(viewsRead(tester), [
          'Overview',
          'Decisions',
          'Pages',
          'Notes',
          'Issues',
          'PRs',
          'Code',
          'Terminals',
        ]);
      },
    );

    testWidgets("when atlas's Overview shows on the desktop, "
        'then its views hold no PRs, as it has no repository on GitHub.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.overview);
      await showProject(tester, MadeUp.atlas.id);
      await waitOutMotion(tester);

      expect(viewsRead(tester), isNot(contains('PRs')));
    });
  });

  group(
    'Given harbor on GitHub with #1, 8 of its 20 checks still running and none failed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 2, checks: 20, runningChecks: 8),
        ]),
      );

      testWidgets('when its PRs show, '
          'then its CI reads Running over 12 of 20 done (A385).', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        expect(
          rowRead(tester, 1).sublist(5, 7).join(' / '),
          'Running / 12 of 20 done',
        );
      });
    },
  );

  group(
    'Given harbor on GitHub with #1, 8 of its 20 checks still running and Unit tests failed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(
            1,
            days: 2,
            checks: 20,
            runningChecks: 8,
            failedChecks: 1,
            failingCheck: 'Unit tests',
          ),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then its CI reads ✕ Unit tests over 1 of 20 failed, as a failure reads while none runs (A385).',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(
            rowRead(tester, 1).sublist(5, 7).join(' / '),
            '✕ Unit tests / 1 of 20 failed',
          );
        },
      );
    },
  );

  group(
    'Given harbor on GitHub with #1, 2 of its 20 checks cancelled, Nightly first, and #2, 3 of its 20 failed, Unit tests first, and 2 cancelled (S897),',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(
            1,
            days: 2,
            checks: 20,
            cancelledChecks: 2,
            failingCheck: 'Nightly',
          ),
          pr(
            2,
            days: 3,
            checks: 20,
            failedChecks: 3,
            cancelledChecks: 2,
            failingCheck: 'Unit tests',
          ),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then #1 reads ✕ Nightly over 2 of 20 cancelled, and #2 ✕ Unit tests over 3 of 20 failed, 2 cancelled.',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(
            [
              for (final number in [1, 2])
                rowRead(tester, number).sublist(5, 7).join(' / '),
            ],
            [
              '✕ Nightly / 2 of 20 cancelled',
              '✕ Unit tests / 3 of 20 failed, 2 cancelled',
            ],
          );
        },
      );
    },
  );

  group(
    "Given harbor's PRs read from GitHub 5 minutes before page 98's evening, and GitHub out of reach since,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend(HarborPulls.all)
          ..pullRequestsOutOfReach(
            MadeUp.harbor.id,
            readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
          ),
      );

      testWidgets(
        'when its PRs show, '
        "then a line says GitHub is out of reach, as read 5 min ago, under its columns' names and over its first row.",
        (tester) async {
          await startOnHarbor(tester, backend);

          final line = tester.getRect(find.text(_asRead('5 min')));
          expect(
            (
              underNames:
                  tester.getRect(find.text('Whose move')).bottom <= line.top,
              overRows: line.bottom <= tester.getRect(prRow(5007)).top,
              first: laneRead(tester).first,
            ),
            (underNames: true, overRows: true, first: '#5007'),
          );
        },
      );

      testWidgets('when Community is chosen, '
          'then the line stands over its rows too.', (tester) async {
        await startOnHarbor(tester, backend);

        await showLane(tester, PullRequestLane.community);

        expect(find.text(_asRead('5 min')), findsOneWidget);
      });

      testWidgets('when 3 hours pass, '
          'then the line says it was read 3 h ago.', (tester) async {
        await startOnHarbor(tester, backend);

        await tester.pump(const Duration(hours: 3));
        await tester.pump();

        expect(find.text(_asRead('3 h')), findsOneWidget);
      });

      testWidgets('when its PRs show and GitHub is reached again, '
          'then its rows stand with no line over them.', (tester) async {
        await startOnHarbor(tester, backend);

        backend.tellPullRequests(MadeUp.harbor.id, HarborPulls.all);
        await deliver(tester);
        await waitOutMotion(tester);

        expect(
          (line: _outOfReach.evaluate().length, first: laneRead(tester).first),
          (line: 0, first: '#5007'),
        );
      });
    },
  );

  testWidgets("Given harbor's PRs open, GitHub reached, "
      'when GitHub goes out of reach, last read 2 minutes before, '
      'then a line over its rows says as read 2 min ago.', (tester) async {
    final backend = HarborPulls.backend(HarborPulls.all);
    await startOnHarbor(tester, backend);
    final before = _outOfReach.evaluate().length;

    backend.pullRequestsOutOfReach(
      MadeUp.harbor.id,
      readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 2)),
    );
    await deliver(tester);
    await waitOutMotion(tester);

    expect(
      (before: before, now: find.text(_asRead('2 min')).evaluate().length),
      (before: 0, now: 1),
    );
  });

  testWidgets(
    'Given harbor with no open PR as GitHub was read 5 minutes before, and GitHub out of reach since, '
    'when its PRs show, '
    'then a line says as read 5 min ago, over the face that says No open PRs and harbor-dev/harbor.',
    (tester) async {
      final backend = HarborPulls.backend(const [])
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );

      await startOnHarbor(tester, backend);

      expect(columnsRead(tester), [
        'No open PRs',
        'harbor-dev/harbor',
        _asRead('5 min'),
      ]);
      expect(
        tester.getRect(find.text(_asRead('5 min'))).bottom,
        lessThan(tester.getRect(prsFace).top),
      );
    },
  );

  group("Given harbor's PRs open with none, GitHub reached,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborPulls.backend(const []));

    testWidgets(
      'when GitHub goes out of reach and the frames that follow are watched, '
      'then the face stands where it stood on each of them, the line over it at their end.',
      (tester) async {
        await startOnHarbor(tester, backend);
        final stood = tester.getRect(prsFace);

        backend.pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt,
        );
        final stands = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(prsFace),
        );

        expect(stands, everyElement(stood));
        expect(_outOfReach, findsOneWidget);
      },
    );

    testWidgets(
      'when GitHub goes out of reach, '
      "then the line fades in, partly midway and whole by motion.md's limit.",
      (tester) async {
        await startOnHarbor(tester, backend);

        backend.pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt,
        );
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = shownOf(tester, _outOfReach);
        await tester.pump(motionLimit - midMotion);

        expect(midway, inExclusiveRange(0, 1));
        expect(shownOf(tester, _outOfReach), 1);
      },
    );

    testWidgets('when GitHub goes out of reach and is reached again, '
        'then its face says No open PRs with no line over it.', (tester) async {
      await startOnHarbor(tester, backend);
      backend.pullRequestsOutOfReach(
        MadeUp.harbor.id,
        readAt: HarborPulls.drawnAt,
      );
      await deliver(tester);
      await waitOutMotion(tester);

      backend.tellPullRequests(MadeUp.harbor.id, const []);
      await deliver(tester);
      await waitOutMotion(tester);

      expect(columnsRead(tester), ['No open PRs', 'harbor-dev/harbor']);
    });
  });

  group("Given harbor's PRs never read, and GitHub out of reach,", () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = HarborPulls.backend(const [])
            ..pullRequestsOutOfReach(MadeUp.harbor.id, readAt: null),
    );

    testWidgets(
      'when its PRs show, '
      "then its lane says Couldn't read harbor's PRs, as GitHub is out of reach, with no line over it.",
      (tester) async {
        await startOnHarbor(tester, backend);

        expect(columnsRead(tester), [
          "Couldn't read harbor's PRs",
          'GitHub is out of reach',
        ]);
      },
    );

    testWidgets(
      "when its PRs show, Couldn't read harbor's PRs is clicked, and GitHub answers with #1, "
      'then its lane lists #1.',
      (tester) async {
        await startOnHarbor(tester, backend);

        await tester.tap(find.text("Couldn't read harbor's PRs"));
        await tester.pump();
        backend.tellPullRequests(MadeUp.harbor.id, [pr(1, days: 2)]);
        await deliver(tester);
        await waitOutMotion(tester);

        expect(laneRead(tester), ['#1']);
      },
    );

    testWidgets(
      'when its PRs show and the server refuses them, as GitHub gives no harbor-dev/harbor, '
      "then its lane says why in the server's words.",
      (tester) async {
        await startOnHarbor(tester, backend);

        backend.failPullRequests(
          MadeUp.harbor.id,
          const Refused('GitHub finds no harbor-dev/harbor'),
        );
        await waitOutMotion(tester);

        expect(columnsRead(tester), [
          "Couldn't read harbor's PRs",
          'GitHub finds no harbor-dev/harbor',
        ]);
      },
    );
  });
}
