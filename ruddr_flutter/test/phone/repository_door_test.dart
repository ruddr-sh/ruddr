import 'dart:async';

import 'package:flutter/widgets.dart' show Offset, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show OutOfReach;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneBarTitle;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../support/fixtures.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/repository_door.dart';

// The repository a project's PRs read on the phone (A471; github.md,
// *Which repository a project reads*; design page 116, its rules 2 and 5): under
// PRs in the app bar, after the project's name, in plain words for a
// project with one repository on GitHub, and a door once its folder holds
// your fork and its source, which opens the desktop's two in a sheet.

/// What the app bar says under PRs, as one line: "harbor ·
/// harbor-dev/harbor".
String _underTitle(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(PhoneBarTitle),
      matching: find.byType(Text),
    ),
  ))
    if (text.data case final words? when words != 'PRs') words,
].join();

/// The sheets standing over the screen, each by its grab.
int _sheets() => find.byType(SheetGrab).evaluate().length;

void main() {
  const source = 'harbor-dev/harbor';
  const fork = 'harbor-owner/harbor';

  group(
    "Given harbor on GitHub as harbor-dev/harbor alone, with page 98's PRs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborPulls.backend(HarborPulls.all));

      testWidgets(
        'when its PRs show on the phone, '
        'then its app bar says "harbor · harbor-dev/harbor" under PRs in plain words, with no door.',
        (tester) async {
          await startOnHarborPhone(tester, backend);

          expect(
            (
              under: _underTitle(tester),
              doors: repositoryDoor.evaluate().length,
            ),
            (under: 'harbor · harbor-dev/harbor', doors: 0),
          );
        },
      );
    },
  );

  group("Given harbor reading harbor-dev/harbor, the source of your fork, with page 98's 75 PRs, "
      'and your fork harbor-owner/harbor with none, which gh reads in its folder,', () {
    late FakeBackend backend;

    setUp(
      () => backend = forkedBackend(
        harborForked(
          source: source,
          fork: fork,
          ghDefault: fork,
          reads: source,
        ),
        rows: HarborPulls.all,
        others: {fork: const []},
      ),
    );

    testWidgets(
      'when its PRs show on the phone, '
      'then its app bar names harbor-dev/harbor under PRs as a door after "harbor · ".',
      (tester) async {
        await startOnHarborPhone(tester, backend);

        expect(
          (
            under: _underTitle(tester),
            door: find
                .descendant(
                  of: find.byType(PhoneBarTitle),
                  matching: find.descendant(
                    of: repositoryDoor,
                    matching: find.text(source),
                  ),
                )
                .evaluate()
                .length,
          ),
          (under: 'harbor · harbor-dev/harbor', door: 1),
        );
      },
    );

    testWidgets(
      'when the door is tapped and the counts come, '
      "then a sheet lists the source, checked, 75 open, then your fork, gh's default in this folder, 0 open.",
      (tester) async {
        await startOnHarborPhone(tester, backend);

        await openRepositories(tester);
        await waitOutMotion(tester);

        expect(_sheets(), 1);
        expect(repositoriesRead(tester), [
          (
            repository: source,
            what: 'The source of your fork',
            checked: true,
            open: '75 open',
          ),
          (
            repository: fork,
            what: "Your fork · gh's default in this folder",
            checked: false,
            open: '0 open',
          ),
        ]);
      },
    );

    testWidgets(
      'when the door is tapped and harbor-owner/harbor is tapped in its sheet, '
      'then the sheet goes, the app bar names harbor-owner/harbor, and the lane says No open PRs with harbor-owner/harbor under it.',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await openRepositories(tester);

        await tester.tap(repositoryRow(fork));
        await waitOutMotion(tester);

        expect(
          (
            sheets: _sheets(),
            under: _underTitle(tester),
            lane: columnsRead(tester).join(' / '),
          ),
          (
            sheets: 0,
            under: 'harbor · harbor-owner/harbor',
            lane: 'No open PRs / harbor-owner/harbor',
          ),
        );
      },
    );

    testWidgets('when the door is tapped and Back is pressed, '
        'then the sheet goes and PRs stays, still naming harbor-dev/harbor.', (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);
      await openRepositories(tester);

      await tester.binding.handlePopRoute();
      await waitOutMotion(tester);

      expect(
        (
          sheets: _sheets(),
          under: _underTitle(tester),
          picks: backend.gitHubPicks.length,
        ),
        (sheets: 0, under: 'harbor · harbor-dev/harbor', picks: 0),
      );
    });

    testWidgets(
      'when the door is tapped and your fork is then picked on another device, '
      "then the sheet's check moves to harbor-owner/harbor while it stays open.",
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await openRepositories(tester);

        backend.pickedGitHub(MadeUp.harbor.id, fork);
        await waitOutMotion(tester);

        expect(_sheets(), 1);
        expect(
          [
            for (final row in repositoriesRead(tester))
              (row.repository, row.checked),
          ],
          [(source, false), (fork, true)],
        );
      },
    );

    testWidgets(
      "when a tap falls 16 px under the door's centre, past its words, "
      'then its sheet opens.',
      (tester) async {
        await startOnHarborPhone(tester, backend);

        await tester.tapAt(
          tester.getCenter(repositoryDoor) + const Offset(0, 16),
        );
        await waitOutMotion(tester);

        expect((_sheets(), repositoryMenu.evaluate().length), (1, 1));
      },
    );
  });

  group(
    'Given harbor reading harbor-dev/harbor, the source of your fork, '
    'and your fork harbor-owner/harbor, their counts of open PRs on their way from GitHub,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = forkedBackend(
          harborForked(
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: source,
          ),
          rows: HarborPulls.all,
          others: {fork: const []},
        )..openPullsWait.add(Completer<void>().future),
      );

      testWidgets(
        'when the door is tapped, '
        'then its sheet lists the two, the source checked, with no count yet.',
        (tester) async {
          await startOnHarborPhone(tester, backend);

          await openRepositories(tester);

          expect(
            [
              for (final row in repositoriesRead(tester))
                (row.repository, row.checked, row.open),
            ],
            [(source, true, null), (fork, false, null)],
          );
        },
      );
    },
  );

  group(
    'Given harbor reading harbor-dev/harbor, the source of your fork, '
    'and your fork harbor-owner/harbor, the server out of reach as their counts are asked for,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = forkedBackend(
          harborForked(
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: source,
          ),
          rows: HarborPulls.all,
          others: {fork: const []},
        )..openPullsFails = const OutOfReach(),
      );

      testWidgets(
        'when the door is tapped, '
        'then its sheet still lists the two, the source checked, with no count.',
        (tester) async {
          await startOnHarborPhone(tester, backend);

          await openRepositories(tester);

          expect(
            [
              for (final row in repositoriesRead(tester))
                (row.repository, row.checked, row.open),
            ],
            [(source, true, null), (fork, false, null)],
          );
        },
      );
    },
  );

  group(
    "Given harbor reading harbor-dev/harbor, the source of your fork, with page 98's 75 PRs, "
    "and your fork harbor-owner/harbor, whose count of open PRs GitHub can't give now,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = forkedBackend(
          harborForked(
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: source,
          ),
          rows: HarborPulls.all,
          others: {fork: const []},
        )..openPullsUnknown.add(fork),
      );

      testWidgets(
        'when the door is tapped and the counts come, '
        'then its sheet says 75 open on the source and no count on your fork.',
        (tester) async {
          await startOnHarborPhone(tester, backend);

          await openRepositories(tester);
          await waitOutMotion(tester);

          expect(
            [
              for (final row in repositoriesRead(tester))
                (row.repository, row.open),
            ],
            [(source, '75 open'), (fork, null)],
          );
        },
      );
    },
  );

  group(
    'Given harbor_tide_berth_planner_for_the_whole_team, a name as wide as the app bar, reading harbor-dev/harbor, the source of your fork,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = forkedBackend(
          harborForked(
            name: 'harbor_tide_berth_planner_for_the_whole_team',
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: source,
          ),
          rows: HarborPulls.all,
          others: {fork: const []},
        ),
      );

      testWidgets(
        'when its PRs show on the phone, '
        "then nothing overflows, and the door's ⌄ stands whole inside the app bar's title, where a tap reaches it.",
        (tester) async {
          await startOnHarborPhone(tester, backend);

          expect(tester.takeException(), isNull);
          expect(doorEndIn(tester, find.byType(PhoneBarTitle)), (
            inside: true,
            reached: 1,
          ));
        },
      );
    },
  );
}
