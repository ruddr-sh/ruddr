import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show OutOfReach, Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart' show Project;
import 'package:ruddr_flutter/src/shell/collaborators_list.dart'
    show CollaboratorsButton;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/giving_head.dart';

import '../support/app.dart' show deliver;
import '../support/fixtures.dart';
import '../support/motion.dart' show motionLimit, opacityOf;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/repository_door.dart';

// The repository a project's PRs read, named in its head after the
// project's name (A471; github.md, *Which repository a project reads*;
// design page 115): plain words for a project with one repository on
// GitHub, and a door to your fork and its source once its folder holds
// both, whose menu lists the two, each with what it is, gh's default on
// the one gh reads, and how many pull requests it has open, and reads the
// other one at a click.

/// What the PRs head says after its name and before its lanes' switch, as
/// one line: "harbor · harbor-dev/harbor".
String headRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(GivingHead), matching: find.byType(Text)),
  ))
    if (text.data case final words?
        when words != 'PRs' && words != CollaboratorsButton.label)
      words,
].join();

void main() {
  const source = 'harbor-dev/harbor';
  const fork = 'harbor-owner/harbor';

  group(
    "Given harbor on GitHub as harbor-dev/harbor alone, with page 98's PRs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborPulls.backend(HarborPulls.all));

      testWidgets(
        'when its PRs show, '
        'then its head says "harbor · harbor-dev/harbor" in plain words, with no door.',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(
            (head: headRead(tester), doors: repositoryDoor.evaluate().length),
            (head: 'harbor · harbor-dev/harbor', doors: 0),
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

    testWidgets('when its PRs show, '
        'then its head names harbor-dev/harbor as a door after "harbor · ".', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      expect(
        (
          head: headRead(tester),
          door: find
              .descendant(of: repositoryDoor, matching: find.text(source))
              .evaluate()
              .length,
        ),
        (head: 'harbor · harbor-dev/harbor', door: 1),
      );
    });

    testWidgets(
      'when the door is clicked and the counts come, '
      "then its menu lists the source, checked, 75 open, then your fork, The GitHub CLI's default in this folder, 0 open.",
      (tester) async {
        await startOnHarbor(tester, backend);

        await openRepositories(tester);
        await waitOutMotion(tester);

        expect(repositoriesRead(tester), [
          (
            repository: source,
            what: 'The source of your fork',
            checked: true,
            open: '75 open',
          ),
          (
            repository: fork,
            what: "Your fork · The GitHub CLI's default in this folder",
            checked: false,
            open: '0 open',
          ),
        ]);
      },
    );

    testWidgets(
      'when the door is clicked and harbor-owner/harbor is clicked in its menu, '
      'then the server is asked to read harbor-owner/harbor for harbor, once.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openRepositories(tester);

        await tester.tap(repositoryRow(fork));
        await waitOutMotion(tester);

        expect(backend.gitHubPicks, [(MadeUp.harbor.id, fork)]);
      },
    );

    testWidgets(
      'when the door is clicked and harbor-owner/harbor is clicked in its menu, '
      'then its menu closes, its head names harbor-owner/harbor, and its lane says No open PRs with harbor-owner/harbor under it.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openRepositories(tester);

        await tester.tap(repositoryRow(fork));
        await waitOutMotion(tester);

        expect(
          (
            menus: repositoryMenu.evaluate().length,
            head: headRead(tester),
            lane: columnsRead(tester).join(' / '),
          ),
          (
            menus: 0,
            head: 'harbor · harbor-owner/harbor',
            lane: 'No open PRs / harbor-owner/harbor',
          ),
        );
      },
    );

    testWidgets(
      "when the door is clicked, harbor-owner/harbor is clicked in its menu and GitHub's reading of it goes on, "
      "then its lane shows the view's wait, Reading harbor's PRs.",
      (tester) async {
        backend.pickReadsWait.add(Completer<void>().future);
        await startOnHarbor(tester, backend);
        await openRepositories(tester);

        await tester.tap(repositoryRow(fork));
        await tester.pump();
        await tester.pump(onItsWayAfter);
        await waitOutMotion(tester);

        expect(columnsRead(tester), ["Reading harbor's PRs…"]);
      },
    );

    testWidgets(
      'when the door is clicked and harbor-dev/harbor, the one it reads, is clicked in its menu, '
      'then its menu closes and the server is asked to read nothing.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openRepositories(tester);

        await tester.tap(repositoryRow(source));
        await waitOutMotion(tester);

        expect(
          (
            menus: repositoryMenu.evaluate().length,
            picks: backend.gitHubPicks.length,
          ),
          (menus: 0, picks: 0),
        );
      },
    );

    testWidgets('when the door is clicked and Escape is pressed, '
        'then its menu closes, and its head still names harbor-dev/harbor.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);
      await openRepositories(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await waitOutMotion(tester);

      expect(
        (menus: repositoryMenu.evaluate().length, head: headRead(tester)),
        (menus: 0, head: 'harbor · harbor-dev/harbor'),
      );
    });

    testWidgets(
      'when the door is clicked and your fork is then picked on another device, '
      "then its menu's check moves to harbor-owner/harbor while it stays open.",
      (tester) async {
        await startOnHarbor(tester, backend);
        await openRepositories(tester);

        backend.pickedGitHub(MadeUp.harbor.id, fork);
        await waitOutMotion(tester);

        expect(
          [
            for (final row in repositoriesRead(tester))
              (row.repository, row.checked),
          ],
          [(source, false), (fork, true)],
        );
      },
    );

    testWidgets('when the door is clicked and its counts come a moment later, '
        "then each fades in, partly midway and whole by motion.md's limit.", (
      tester,
    ) async {
      final counts = Completer<void>();
      backend.openPullsWait.add(counts.future);
      await startOnHarbor(tester, backend);
      await openRepositories(tester);

      counts.complete();
      await deliver(tester);
      await tester.pump(Motion.full.short ~/ 2);
      final midway = opacityOf(
        tester,
        find.descendant(
          of: repositoryRow(source),
          matching: find.text('75 open'),
        ),
      );
      await tester.pump(motionLimit);
      final rested = opacityOf(
        tester,
        find.descendant(
          of: repositoryRow(source),
          matching: find.text('75 open'),
        ),
      );

      expect(midway, inExclusiveRange(0, 1));
      expect(rested, 1);
    });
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
        'when the door is clicked, '
        'then its menu lists the two, the source checked, with no count yet.',
        (tester) async {
          await startOnHarbor(tester, backend);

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
        'when the door is clicked, '
        'then its menu still lists the two, the source checked, with no count.',
        (tester) async {
          await startOnHarbor(tester, backend);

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
        'when the door is clicked and the counts come, '
        'then its menu says 75 open on the source and no count on your fork.',
        (tester) async {
          await startOnHarbor(tester, backend);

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
    "Given harbor reading harbor-dev/harbor, the source of your fork, its door's menu opened on 75 open PRs and closed,",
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
        ),
      );

      testWidgets('when one of its PRs closes and the door is clicked again, '
          'then its menu says 74 open on the source.', (tester) async {
        await startOnHarbor(tester, backend);
        await openRepositories(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await waitOutMotion(tester);

        backend.tellPullRequests(
          MadeUp.harbor.id,
          HarborPulls.all.skip(1).toList(),
        );
        await openRepositories(tester);
        await waitOutMotion(tester);

        expect(repositoriesRead(tester).first.open, '74 open');
      });
    },
  );

  group(
    'Given harbor reading your fork harbor-owner/harbor, which has none, its lane saying No open PRs, '
    "and its source harbor-dev/harbor with page 98's 75 PRs, GitHub's reading of it held,",
    () {
      late FakeBackend backend;
      // GitHub's reading is held from the test's own zone, where its frames
      // run.
      late Completer<void> reading;

      setUp(() {
        backend = forkedBackend(
          harborForked(
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: fork,
          ),
          rows: const [],
          others: {source: HarborPulls.all},
        );
      });

      void holdReading() {
        reading = Completer<void>();
        backend.pickReadsWait.add(reading.future);
      }

      testWidgets(
        'when the door is clicked and harbor-dev/harbor is clicked in its menu, '
        "then its lane shows the view's wait, never your fork's No open PRs (A471).",
        (tester) async {
          holdReading();
          await startOnHarbor(tester, backend);
          await openRepositories(tester);

          await tester.tap(repositoryRow(source));
          await tester.pump();
          await tester.pump(onItsWayAfter);
          await waitOutMotion(tester);

          expect(columnsRead(tester), ["Reading harbor's PRs…"]);
        },
      );

      testWidgets(
        'when the door is clicked, harbor-dev/harbor is clicked in its menu and its reading ends, '
        "then its lane lists page 98's Collaborators again, from #5007 and #5602.",
        (tester) async {
          holdReading();
          await startOnHarbor(tester, backend);
          await openRepositories(tester);
          await tester.tap(repositoryRow(source));
          await waitOutMotion(tester);

          reading.complete();
          await waitOutMotion(tester);

          expect(laneRead(tester).take(2), ['#5007', '#5602']);
        },
      );
    },
  );

  group('Given harbor reading your fork harbor-owner/harbor, which has none, its lane saying No open PRs, '
      'and its folder holding its source harbor-dev/harbor too,', () {
    final readsSource = harborForked(
      source: source,
      fork: fork,
      ghDefault: fork,
      reads: source,
    );
    late FakeBackend backend;

    setUp(
      () => backend = forkedBackend(
        harborForked(source: source, fork: fork, ghDefault: fork, reads: fork),
        rows: const [],
        others: {source: HarborPulls.all},
      ),
    );

    testWidgets(
      "when harbor is told to read harbor-dev/harbor, its PRs' snapshot not come yet, "
      "then its lane shows the view's wait, never your fork's No open PRs (A471).",
      (tester) async {
        await startOnHarbor(tester, backend);

        tellHarbor(backend, readsSource);
        await deliver(tester);
        await tester.pump(onItsWayAfter);
        await waitOutMotion(tester);

        expect(columnsRead(tester), ["Reading harbor's PRs…"]);
      },
    );

    testWidgets(
      "when harbor is told to read harbor-dev/harbor, and a frame later its PRs' snapshot comes, their reading going on, "
      "then its lane shows the view's wait, never your fork's No open PRs (A471).",
      (tester) async {
        await startOnHarbor(tester, backend);

        tellHarbor(backend, readsSource);
        await deliver(tester);
        backend.tellPullRequests(MadeUp.harbor.id, const [], read: false);
        await deliver(tester);
        await tester.pump(onItsWayAfter);
        await waitOutMotion(tester);

        expect(columnsRead(tester), ["Reading harbor's PRs…"]);
      },
    );

    testWidgets(
      "when harbor-dev/harbor's snapshot comes, its reading going on, and a frame later harbor is told to read it, "
      "then its lane shows the view's wait, never your fork's No open PRs (A471).",
      (tester) async {
        await startOnHarbor(tester, backend);

        backend.tellPullRequests(
          MadeUp.harbor.id,
          const [],
          read: false,
          from: source,
        );
        await deliver(tester);
        tellHarbor(backend, readsSource);
        await deliver(tester);
        await tester.pump(onItsWayAfter);
        await waitOutMotion(tester);

        expect(columnsRead(tester), ["Reading harbor's PRs…"]);
      },
    );

    testWidgets(
      "when harbor-dev/harbor's PRs come, read whole, and a frame later harbor is told to read it, "
      "then its lane lists page 98's Collaborators, from #5007 and #5602.",
      (tester) async {
        await startOnHarbor(tester, backend);

        backend.tellPullRequests(
          MadeUp.harbor.id,
          HarborPulls.all,
          from: source,
        );
        await deliver(tester);
        tellHarbor(backend, readsSource);
        await waitOutMotion(tester);

        expect(laneRead(tester).take(2), ['#5007', '#5602']);
      },
    );
  });

  group(
    "Given harbor reading harbor-dev/harbor, the source of your fork harbor-owner/harbor, its lane listing page 98's PRs,",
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
        ),
      );

      testWidgets(
        "when harbor is told to read harbor-owner/harbor, its PRs' snapshot not come yet, "
        "then its lane shows the view's wait, with none of harbor-dev/harbor's PRs.",
        (tester) async {
          await startOnHarbor(tester, backend);

          tellHarbor(
            backend,
            harborForked(
              source: source,
              fork: fork,
              ghDefault: fork,
              reads: fork,
            ),
          );
          await deliver(tester);
          await tester.pump(onItsWayAfter);
          await waitOutMotion(tester);

          expect(laneRead(tester), isEmpty);
          expect(columnsRead(tester), ["Reading harbor's PRs…"]);
        },
      );

      testWidgets(
        "when harbor is told to read harbor-owner/harbor, its PRs' snapshot comes with none, and GitHub refuses that repository, "
        "then its lane says Couldn't read harbor's PRs with GitHub's words, never Reading for good (A471).",
        (tester) async {
          await startOnHarbor(tester, backend);

          tellHarbor(
            backend,
            harborForked(
              source: source,
              fork: fork,
              ghDefault: fork,
              reads: fork,
            ),
          );
          await deliver(tester);
          backend.tellPullRequests(MadeUp.harbor.id, const [], read: false);
          await deliver(tester);
          backend.failPullRequests(
            MadeUp.harbor.id,
            Refused("GitHub can't read harbor's PRs: Not Found"),
          );
          await deliver(tester);
          await tester.pump(onItsWayAfter);
          await waitOutMotion(tester);

          expect(columnsRead(tester), [
            "Couldn't read harbor's PRs",
            "GitHub can't read harbor's PRs: Not Found",
          ]);
        },
      );

      testWidgets(
        "when harbor is told to read harbor-owner/harbor, the server then doesn't answer in 20 s, and Couldn't read harbor's PRs is clicked once it reads that repository, with none open, "
        'then its lane says No open PRs with harbor-owner/harbor under it.',
        (tester) async {
          await startOnHarbor(tester, backend);
          tellHarbor(
            backend,
            harborForked(
              source: source,
              fork: fork,
              ghDefault: fork,
              reads: fork,
            ),
          );
          backend.tellPullRequests(MadeUp.harbor.id, const [], read: false);
          await deliver(tester);
          backend.failPullRequests(
            MadeUp.harbor.id,
            TimeoutException('', const Duration(seconds: 20)),
          );
          await waitOutMotion(tester);
          backend.tellPullRequests(MadeUp.harbor.id, const []);

          await tester.tap(find.text("Couldn't read harbor's PRs"));
          await waitOutMotion(tester);

          expect(columnsRead(tester), ['No open PRs', fork]);
        },
      );

      testWidgets(
        'when harbor is told to read harbor-owner/harbor, GitHub refuses that repository, and harbor is told to read harbor-dev/harbor again, '
        "then its lane lists page 98's Collaborators again, from #5007 and #5602.",
        (tester) async {
          Project harborOn(String reads) => harborForked(
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: reads,
          );
          await startOnHarbor(tester, backend);
          tellHarbor(backend, harborOn(fork));
          backend.tellPullRequests(MadeUp.harbor.id, const [], read: false);
          await deliver(tester);
          backend.failPullRequests(
            MadeUp.harbor.id,
            Refused("GitHub can't read harbor's PRs: Not Found"),
          );
          await waitOutMotion(tester);

          tellHarbor(backend, harborOn(source));
          backend.tellPullRequests(MadeUp.harbor.id, HarborPulls.all);
          await deliver(tester);
          await waitOutMotion(tester);

          expect(laneRead(tester).take(2), ['#5007', '#5602']);
        },
      );
    },
  );

  group(
    'Given harbor_tide_berth_planner reading harbor-dev/harbor, the source of your fork, in a window 1000 px wide, too narrow for its head whole,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = forkedBackend(
          harborForked(
            name: 'harbor_tide_berth_planner',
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
        'when its PRs show, '
        "then nothing overflows, its head names harbor-dev/harbor alone, and the door's ⌄ stands whole inside the head, where a click reaches it.",
        (tester) async {
          await startOnHarbor(tester, backend, window: const Size(1000, 800));

          expect(tester.takeException(), isNull);
          expect(headRead(tester), source);
          expect(doorEndIn(tester, find.byType(GivingHead)), (
            inside: true,
            reached: 1,
          ));
        },
      );

      testWidgets('when its door is clicked, '
          'then its menu lists the two, the source checked.', (tester) async {
        await startOnHarbor(tester, backend, window: const Size(1000, 800));

        await openRepositories(tester);

        expect(
          [
            for (final row in repositoriesRead(tester))
              (row.repository, row.checked),
          ],
          [(source, true), (fork, false)],
        );
      });
    },
  );

  testWidgets(
    'Given harbor reading harbor-dev/harbor, the source of your fork, '
    'when its PRs show in a window 700 px wide, where its head has no room after its name, '
    'then nothing overflows, and its head still says PRs.',
    (tester) async {
      final backend = forkedBackend(
        harborForked(
          source: source,
          fork: fork,
          ghDefault: fork,
          reads: source,
        ),
        rows: HarborPulls.all,
        others: {fork: const []},
      );

      await startOnHarbor(tester, backend, window: const Size(700, 800));

      expect(tester.takeException(), isNull);
      expect(
        find
            .descendant(of: find.byType(GivingHead), matching: find.text('PRs'))
            .evaluate()
            .length,
        1,
      );
    },
  );
}
