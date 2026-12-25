import 'dart:io';

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show LensTabs;
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/chat_filter.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

void main() {
  group(
    "Given the shell page's chats in their five projects, Retry fix's Allow? waiting in Needs you,",
    () {
      late FakeBackend backend;
      late KeptRailChoices kept;

      setUp(() {
        backend = shellChats();
        kept = KeptRailChoices();
      });

      testWidgets(
        'when you click the filter, '
        'then it reads Projects, all shown, each project in the order they were made, then Group by project.',
        (tester) async {
          await showDesktopKept(tester, backend, kept);

          await openFilter(tester);

          expect(filterWords(tester), [
            'Projects',
            'all shown',
            'Larch',
            'field_notebook',
            'kestrel',
            'Basalt upkeep',
            'pebble_sync',
            'Group by project',
          ]);
        },
      );

      testWidgets(
        'when you untick Larch, Basalt upkeep and pebble_sync, '
        "then the list holds field_notebook's and kestrel's chats alone, under Retry fix's, which needs you.",
        (tester) async {
          await showDesktopKept(tester, backend, kept);

          await openFilter(tester);
          await tickInFilter(tester, 'Larch');
          await tickInFilter(tester, 'Basalt upkeep');
          await tickInFilter(tester, 'pebble_sync');

          expect(listLines(tester), [
            'Retry fix · pebble_sync',
            'Design pages · kestrel',
            'Observações · field_notebook',
            'Contagens · field_notebook',
            'Cadernos · field_notebook',
          ]);
        },
      );

      testWidgets('when you untick Larch, Basalt upkeep and pebble_sync, '
          "then Focus's tab counts nothing, though Retry fix's Allow? shows.", (
        tester,
      ) async {
        await showDesktopKept(tester, backend, kept);

        await openFilter(tester);
        await tickInFilter(tester, 'Larch');
        await tickInFilter(tester, 'Basalt upkeep');
        await tickInFilter(tester, 'pebble_sync');

        expect(
          find.descendant(
            of: find.byType(LensTabs),
            matching: find.byType(CountBadge),
          ),
          findsNothing,
        );
      });

      testWidgets('when you untick Larch, Basalt upkeep and pebble_sync, '
          'then the filter says 2 of 5 shown.', (tester) async {
        await showDesktopKept(tester, backend, kept);

        await openFilter(tester);
        await tickInFilter(tester, 'Larch');
        await tickInFilter(tester, 'Basalt upkeep');
        await tickInFilter(tester, 'pebble_sync');

        expect(filterWords(tester).take(2), ['Projects', '2 of 5 shown']);
      });

      testWidgets(
        'when you turn on Group by project, '
        "then the list reads each project's name over its chats, in the order of their first rows, and no row names its project.",
        (tester) async {
          await showDesktopKept(tester, backend, kept);

          await openFilter(tester);
          await turnGrouping(tester);

          expect(listLines(tester), [
            'pebble_sync',
            'Retry fix',
            'Larch',
            'Search',
            'Home',
            'kestrel',
            'Design pages',
            'field_notebook',
            'Observações',
            'Contagens',
            'Cadernos',
            'Basalt upkeep',
            'Triage',
          ]);
        },
      );

      testWidgets(
        "when you turn on Group by project and click Larch's name over its chats, "
        "then Projects opens on Larch's Overview.",
        (tester) async {
          await showDesktopKept(tester, backend, kept);
          await openFilter(tester);
          await turnGrouping(tester);

          await tester.tap(
            find.descendant(
              of: find.byType(ProjectGroupName),
              matching: find.text('Larch'),
            ),
          );
          await settle(tester);

          final rail = ProviderScope.containerOf(
            tester.element(find.byType(ChatList)),
          ).read(railProvider);
          expect(
            (rail.view, rail.project, rail.page),
            (RailView.projects, Projects.larch.id, ProjectPage.overview),
          );
        },
      );

      testWidgets(
        'when you untick Larch and turn on Group by project, and the window starts again, '
        "then the list is still grouped, with no group of Larch's.",
        (tester) async {
          await showDesktopKept(tester, backend, kept);
          await openFilter(tester);
          await tickInFilter(tester, 'Larch');
          await turnGrouping(tester);

          await tester.pumpWidget(const SizedBox.shrink());
          await showDesktopKept(tester, shellChats(), kept);

          expect(listLines(tester), [
            'pebble_sync',
            'Retry fix',
            'kestrel',
            'Design pages',
            'field_notebook',
            'Observações',
            'Contagens',
            'Cadernos',
            'Basalt upkeep',
            'Triage',
          ]);
        },
      );
    },
  );

  group(
    "Given the shell page's chats in their five projects, and the filter open,",
    () {
      late FakeBackend backend;
      late KeptRailChoices kept;

      setUp(() {
        backend = shellChats();
        kept = KeptRailChoices();
      });

      testWidgets('when you untick Larch, '
          'then one frame later the list moves.', (tester) async {
        await showDesktopKept(tester, backend, kept);
        await openFilter(tester);

        await tester.tap(filterTick('Larch'));
        await tester.pump();

        expect(moving(tester), isTrue);
      });

      testWidgets(
        'when you untick Larch, '
        "then halfway Search's row is folding away, part of it still drawn.",
        (tester) async {
          await showDesktopKept(tester, backend, kept);
          await openFilter(tester);
          final whole = tester.getSize(rowNamed('Search · Larch')).height;

          await tester.tap(filterTick('Larch'));
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = drawnHeightOf(tester, rowNamed('Search · Larch'));

          expect(halfway, inExclusiveRange(0, whole));
        },
      );

      testWidgets('when you untick Larch, '
          "then Larch's rows have left the list within motion.md's limit.", (
        tester,
      ) async {
        await showDesktopKept(tester, backend, kept);
        await openFilter(tester);

        await tester.tap(filterTick('Larch'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(listLines(tester), [
          'Retry fix · pebble_sync',
          'Design pages · kestrel',
          'Observações · field_notebook',
          'Contagens · field_notebook',
          'Triage · Basalt upkeep',
          'Cadernos · field_notebook',
        ]);
      });
    },
  );

  testWidgets("Given the shell page's chats in their five projects, "
      'when you click the filter, '
      'then halfway its popover has grown part of the way from the button.', (
    tester,
  ) async {
    await showDesktopKept(tester, shellChats(), KeptRailChoices());

    await tester.tap(filterButton);
    await tester.pump();
    await tester.pump(midMotion);

    expect(grownOf(tester, filterPanel), inExclusiveRange(0, 1));
  });

  testWidgets(
    "Given reduced motion and the shell page's chats in their five projects, the filter open, "
    'when you untick Larch, '
    "then one frame takes Larch's rows out of the list, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      await showDesktopKept(tester, shellChats(), KeptRailChoices());
      await openFilter(tester);

      await tester.tap(filterTick('Larch'));
      await tester.pump();

      expect(moving(tester), isFalse);
      expect(rowNamed('Search · Larch'), findsNothing);
    },
  );

  group("Given a folder this device keeps the rail's choices in,", () {
    late Directory folder;
    late RailChoicesFile file;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('rail.');
      file = RailChoicesFile(File('${folder.path}/rail.json'));
    });

    tearDown(() {
      folder.deleteSync(recursive: true);
    });

    test(
      'when you untick Larch and group by project, '
      'then the next window reads Larch hidden and the list grouped.',
      () async {
        final container = ProviderContainer(
          overrides: [railChoicesFileProvider.overrideWithValue(file)],
        );
        addTearDown(container.dispose);

        container.read(railChoicesProvider.notifier)
          ..tick(Projects.larch.id)
          ..group(true);
        await container.read(railChoicesProvider.notifier).kept();

        expect(
          await file.read(),
          RailChoices(hidden: {Projects.larch.id}, grouped: true),
        );
      },
    );

    test("when you unfold the projects at the rail's foot, "
        'then the next window reads them unfolded.', () async {
      final container = ProviderContainer(
        overrides: [railChoicesFileProvider.overrideWithValue(file)],
      );
      addTearDown(container.dispose);

      container.read(railChoicesProvider.notifier).fold();
      await container.read(railChoicesProvider.notifier).kept();

      expect(await file.read(), const RailChoices(folded: false));
    });

    test('when nothing was kept yet, '
        'then the next window reads every project shown, ungrouped.', () async {
      expect(await file.read(), const RailChoices());
    });
  });
}

/// The list's row whose first line reads [line].
Finder rowNamed(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// How tall what [finder] finds is drawn, through the folds around it.
double drawnHeightOf(WidgetTester tester, Finder finder) =>
    uncutOf(tester, finder).height;
