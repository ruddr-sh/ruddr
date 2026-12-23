import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../support/app.dart';
import '../support/changes_fixtures.dart';
import '../support/machine.dart';
import '../support/motion.dart';
import '../support/pause_all_fixtures.dart';
import '../support/phone.dart';
import '../support/picker_fixtures.dart';
import '../support/sheet_pulls.dart';
import '../support/templates.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'compaction_test.dart' show openOnPhone;
import 'machine_sheet_test.dart' show showPhonePauseAll;
import 'new_team_sheet_test.dart' show showBuildTeamsChat;
import 'whats_new_test.dart' as news show sheet, startWith;

// A419, the popover's sheets: a pull down on what scrolls in one brings that
// to its top before the sheet goes down, whatever the pull did before, and a
// pull on its grab takes its lines down with it (the owner, 2026-12-22:
// "scrolling a bottom sheet down should always pull the top of the content
// down instead of pulling the sheet down over the top of the content").

/// The grab of [sheet].
Finder grabOf(Finder sheet) =>
    find.descendant(of: sheet, matching: find.byType(SheetGrab));

/// How much of what [sheet] holds is out of sight over its top, in the
/// screen's pixels, as the phone's zoom draws it.
double pastTop(WidgetTester tester, Finder sheet) =>
    scrollIn(tester, sheet).pixels * PhoneShell.zoom;

/// Shows the card of Design pages' agent on a short phone, its models among
/// its rows, longer than its sheet.
Future<void> showAgentCard(WidgetTester tester) async {
  await openOnPhone(
    tester,
    FakeBackend(
      chats: [PickerPage.designPages, ...PickerPage.others],
      threads: {PickerPage.designPages.id: PickerPage.thread},
    ),
    now: PickerPage.now,
    row: 'Design pages · kestrel',
  );
  setWindowSize(tester, const Size(412, 420));
  await tester.pump();
  await openSheet(tester);
}

/// Shows New team on a team of seven on a small phone, its rows longer than
/// its sheet.
Future<void> showNewTeam(WidgetTester tester) async {
  await showBuildTeamsChat(tester, const Size(360, 640));
  await pickInRole(tester, 'Build team');
}

/// Shows the machine's sheet on a short phone, its figures longer than it.
Future<void> showMachine(WidgetTester tester) async {
  await showPhonePauseAll(tester, PauseAllPage.atRest);
  setWindowSize(tester, const Size(412, 420));
  await tester.pump();
  await openMachineSheet(tester);
}

/// Shows all changes of thirty builds in What's new on the phone.
Future<void> showAllChanges(WidgetTester tester) async {
  await news.startWith(tester, LongChanges.afterReopen(builds: 30, each: 4));
  await tester.tap(find.text('All changes'));
  await settle(tester);
}

void main() {
  group(
    "Given thirty projects in a new chat's project menu on the phone, at rest under its chips and scrolled to its middle,",
    () {
      final row = find.text('Folder 14');

      Future<void> show(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(
            chats: [
              for (var index = 0; index < 30; index++)
                Chat(
                  id: ChatId(100 + index),
                  name: 'Task $index',
                  project: 'Folder $index',
                  projectId: ProjectId(100 + index),
                  folder: '/scratch/Folder $index',
                  latestAt: DateTime(
                    2026,
                    11,
                    7,
                  ).subtract(Duration(minutes: index)),
                ),
            ],
          ),
          seeds: () => 'as56',
        );
        await chooseNewChat(tester);
        await settle(tester);
        await tester.tap(find.widgetWithText(HeaderChip, 'Folder 0'));
        await settle(tester);
        await scrollTo(tester, floatingMenus, .5);
      }

      testWidgets(
        'when the menu is pulled up 12 px and then down 100 px in the same pull, '
        'then its rows go down those 100 px and the sheet stays where the 12 px took it.',
        (tester) async {
          await show(tester);
          final pull = await takeHold(tester, floatingMenus, up: true);
          final rested = tester.getRect(floatingMenus).top;
          await moveOn(tester, pull, -12);
          final before = standsOf(tester, floatingMenus, row);

          await moveOn(tester, pull, 100);
          final after = standsOf(tester, floatingMenus, row);
          await pull.up();

          expect(
            [before.sheet - rested, wentDown(before, after)],
            [moreOrLessEquals(-12), (sheet: 0.0, line: 100.0)],
          );
        },
      );

      testWidgets('when the menu is flung down, '
          'then it comes to its top and the sheet stands.', (tester) async {
        await show(tester);
        final before = tester.getRect(floatingMenus).top;

        await tester.fling(floatingMenus, const Offset(0, 160), 6000);
        await settle(tester);

        expect(
          (
            sheet: tester.getRect(floatingMenus).top,
            pastTop: pastTop(tester, floatingMenus),
          ),
          (sheet: before, pastTop: 0.0),
        );
      });
    },
  );

  group(
    "Given an agent's card on a short phone, its models among its rows, longer than its sheet and scrolled to its foot,",
    () {
      final row = find.text('Model');

      Future<void> show(WidgetTester tester) async {
        await showAgentCard(tester);
        await scrollTo(tester, floatingMenus, 1);
      }

      testWidgets(
        'when the card is pulled down to its top and 60 px on in the same pull, '
        'then the sheet goes down those 60 px, the card at its top.',
        (tester) async {
          await show(tester);
          final before = tester.getRect(floatingMenus).top;
          final pull = await takeHold(tester, floatingMenus);

          await moveOn(tester, pull, pastTop(tester, floatingMenus) + 60);
          final went = tester.getRect(floatingMenus).top - before;
          final left = pastTop(tester, floatingMenus);
          await pull.up();

          expect([went, left], [moreOrLessEquals(60), moreOrLessEquals(0)]);
        },
      );

      testWidgets('when the sheet is pulled down 60 px by its grab, '
          'then its rows go down those 60 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, grabOf(floatingMenus));
        final before = standsOf(tester, floatingMenus, row);

        await moveOn(tester, pull, 60);
        final after = standsOf(tester, floatingMenus, row);
        await pull.up();

        expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
      });
    },
  );

  testWidgets(
    "Given the rows of an agent's card on a short phone, longer than its sheet, scrolled to their foot, "
    'when they are flung down, '
    'then they come to their top and the sheet stands.',
    (tester) async {
      await showAgentCard(tester);
      await scrollTo(tester, floatingMenus, 1);
      final before = tester.getRect(floatingMenus).top;

      await flingDown(tester, floatingMenus, by: 20);
      await settle(tester);

      expect(
        (
          sheet: tester.getRect(floatingMenus).top,
          pastTop: pastTop(tester, floatingMenus),
        ),
        (sheet: before, pastTop: 0.0),
      );
    },
  );

  testWidgets(
    "Given the rows of an agent's card on a short phone, longer than its sheet, scrolled to their middle, "
    'when they are pulled up 8 px and then down 16 px in the same pull, '
    'then they go down those 16 px and the sheet stands.',
    (tester) async {
      await showAgentCard(tester);
      await scrollTo(tester, floatingMenus, .5);
      final pull = await takeHold(tester, floatingMenus, up: true);
      await moveOn(tester, pull, -8);
      final before = standsOf(tester, floatingMenus, find.text('Model'));

      await moveOn(tester, pull, 16);
      final after = standsOf(tester, floatingMenus, find.text('Model'));
      await pull.up();

      expect(wentDown(before, after), (sheet: 0.0, line: 16.0));
    },
  );

  testWidgets(
    "Given the rows of an agent's card on a short phone, longer than its sheet, at their top, "
    'when they are pulled down 60 px, '
    'then the sheet goes down those 60 px with them.',
    (tester) async {
      await showAgentCard(tester);
      final pull = await takeHold(tester, floatingMenus);
      final before = standsOf(tester, floatingMenus, find.text('Model'));

      await moveOn(tester, pull, 60);
      final after = standsOf(tester, floatingMenus, find.text('Model'));
      await pull.up();

      expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
    },
  );

  group(
    "Given New team on a team of seven on a small phone, its rows longer than its sheet and scrolled to their foot,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showNewTeam(tester);
        await scrollTo(tester, teamSheet, 1);
      }

      testWidgets(
        'when its rows are pulled down to their top and 60 px on in the same pull, '
        'then the sheet goes down those 60 px, its rows at their top.',
        (tester) async {
          await show(tester);
          final before = tester.getRect(teamSheet).top;
          final pull = await takeHold(tester, teamRowOf('navigator'));

          await moveOn(tester, pull, pastTop(tester, teamSheet) + 60);
          final went = tester.getRect(teamSheet).top - before;
          final left = pastTop(tester, teamSheet);
          await pull.up();

          expect([went, left], [moreOrLessEquals(60), moreOrLessEquals(0)]);
        },
      );

      testWidgets('when the sheet is pulled down 60 px by its grab, '
          'then its rows go down those 60 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, grabOf(teamSheet));
        final before = standsOf(tester, teamSheet, teamRowOf('navigator'));

        await moveOn(tester, pull, 60);
        final after = standsOf(tester, teamSheet, teamRowOf('navigator'));
        await pull.up();

        expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
      });
    },
  );

  testWidgets(
    "Given New team's rows on a small phone, longer than its sheet, scrolled to their foot, "
    'when they are flung down, '
    'then they come to their top and the sheet stands.',
    (tester) async {
      await showNewTeam(tester);
      await scrollTo(tester, teamSheet, 1);
      final before = tester.getRect(teamSheet).top;

      await flingDown(tester, teamRowOf('navigator'), by: 60);
      await settle(tester);

      expect(
        (
          sheet: tester.getRect(teamSheet).top,
          pastTop: pastTop(tester, teamSheet),
        ),
        (sheet: before, pastTop: 0.0),
      );
    },
  );

  testWidgets(
    "Given New team's rows on a small phone, longer than its sheet, scrolled to their middle, "
    'when they are pulled up 8 px and then down 16 px in the same pull, '
    'then they go down those 16 px and the sheet stands.',
    (tester) async {
      await showNewTeam(tester);
      await scrollTo(tester, teamSheet, .5);
      final pull = await takeHold(tester, teamRowOf('navigator'), up: true);
      await moveOn(tester, pull, -8);
      final before = standsOf(tester, teamSheet, teamRowOf('navigator'));

      await moveOn(tester, pull, 16);
      final after = standsOf(tester, teamSheet, teamRowOf('navigator'));
      await pull.up();

      expect(wentDown(before, after), (sheet: 0.0, line: 16.0));
    },
  );

  testWidgets(
    "Given New team's rows on a small phone, longer than its sheet, at their top, "
    'when they are pulled down 60 px, '
    'then the sheet goes down those 60 px with them.',
    (tester) async {
      await showNewTeam(tester);
      final pull = await takeHold(tester, teamRowOf('navigator'));
      final before = standsOf(tester, teamSheet, teamRowOf('navigator'));

      await moveOn(tester, pull, 60);
      final after = standsOf(tester, teamSheet, teamRowOf('navigator'));
      await pull.up();

      expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
    },
  );

  group(
    "Given the machine's sheet on a short phone, its figures longer than it and scrolled to their foot,",
    () {
      final version = find.text('Ruddr');

      Future<void> show(WidgetTester tester) async {
        await showMachine(tester);
        await scrollTo(tester, machinePanel, 1);
      }

      testWidgets(
        'when its figures are pulled down to their top and 60 px on in the same pull, '
        'then the sheet goes down those 60 px, its figures at their top.',
        (tester) async {
          await show(tester);
          final before = tester.getRect(machinePanel).top;
          final pull = await takeHold(tester, machinePanel);

          await moveOn(tester, pull, pastTop(tester, machinePanel) + 60);
          final went = tester.getRect(machinePanel).top - before;
          final left = pastTop(tester, machinePanel);
          await pull.up();

          expect([went, left], [moreOrLessEquals(60), moreOrLessEquals(0)]);
        },
      );

      testWidgets('when the sheet is pulled down 60 px by its grab, '
          'then its figures go down those 60 px with it.', (tester) async {
        await show(tester);
        final pull = await takeHold(tester, grabOf(machinePanel));
        final before = standsOf(tester, machinePanel, version);

        await moveOn(tester, pull, 60);
        final after = standsOf(tester, machinePanel, version);
        await pull.up();

        expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
      });
    },
  );

  testWidgets(
    "Given the figures of the machine's sheet on a short phone, longer than it, scrolled to their foot, "
    'when they are flung down, '
    'then they come to their top and the sheet stands.',
    (tester) async {
      await showMachine(tester);
      await scrollTo(tester, machinePanel, 1);
      final before = tester.getRect(machinePanel).top;

      await flingDown(tester, machinePanel, by: 10);
      await settle(tester);

      expect(
        (
          sheet: tester.getRect(machinePanel).top,
          pastTop: pastTop(tester, machinePanel),
        ),
        (sheet: before, pastTop: 0.0),
      );
    },
  );

  testWidgets(
    "Given the figures of the machine's sheet on a short phone, longer than it, scrolled to their middle, "
    'when they are pulled up 8 px and then down 16 px in the same pull, '
    'then they go down those 16 px and the sheet stands.',
    (tester) async {
      await showMachine(tester);
      await scrollTo(tester, machinePanel, .5);
      final pull = await takeHold(tester, machinePanel, up: true);
      await moveOn(tester, pull, -8);
      final before = standsOf(tester, machinePanel, find.text('Ruddr'));

      await moveOn(tester, pull, 16);
      final after = standsOf(tester, machinePanel, find.text('Ruddr'));
      await pull.up();

      expect(wentDown(before, after), (sheet: 0.0, line: 16.0));
    },
  );

  testWidgets(
    "Given the figures of the machine's sheet on a short phone, longer than it, at their top, "
    'when they are pulled down 60 px, '
    'then the sheet goes down those 60 px with them.',
    (tester) async {
      await showMachine(tester);
      final pull = await takeHold(tester, machinePanel);
      final before = standsOf(tester, machinePanel, find.text('Ruddr'));

      await moveOn(tester, pull, 60);
      final after = standsOf(tester, machinePanel, find.text('Ruddr'));
      await pull.up();

      expect(wentDown(before, after), (sheet: 60.0, line: 60.0));
    },
  );

  group(
    "Given all changes of thirty builds in What's new on the phone, scrolled 300 px from their top,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showAllChanges(tester);
        scrollIn(tester, news.sheet).jumpTo(300 / PhoneShell.zoom);
        await tester.pump();
      }

      testWidgets(
        'when the list is pulled down to its top and 60 px on in the same pull, '
        'then the sheet goes down those 60 px, the list at its top.',
        (tester) async {
          await show(tester);
          final before = tester.getRect(news.sheet).top;
          final pull = await takeHold(tester, news.sheet);

          await moveOn(tester, pull, 360);
          final went = tester.getRect(news.sheet).top - before;
          final left = pastTop(tester, news.sheet);
          await pull.up();

          expect([went, left], [moreOrLessEquals(60), moreOrLessEquals(0)]);
        },
      );

      testWidgets('when the list is flung down, '
          'then it comes to its top and the sheet stands.', (tester) async {
        await show(tester);
        final before = tester.getRect(news.sheet).top;

        await tester.fling(news.sheet, const Offset(0, 160), 4000);
        await settle(tester);

        expect(
          (
            sheet: tester.getRect(news.sheet).top,
            pastTop: pastTop(tester, news.sheet),
          ),
          (sheet: before, pastTop: 0.0),
        );
      });

      testWidgets(
        'when the list is pulled up 12 px and then down 60 px in the same pull, '
        'then it scrolls those 60 px and the sheet stands.',
        (tester) async {
          await show(tester);
          final pull = await takeHold(tester, news.sheet, up: true);
          await moveOn(tester, pull, -12);
          final before = tester.getRect(news.sheet).top;
          final from = pastTop(tester, news.sheet);

          await moveOn(tester, pull, 60);
          final went = tester.getRect(news.sheet).top - before;
          final scrolled = from - pastTop(tester, news.sheet);
          await pull.up();

          expect([went, scrolled], [0.0, moreOrLessEquals(60)]);
        },
      );

      testWidgets('when the sheet is pulled down 60 px by its grab, '
          'then the list goes down with it, scrolled as it was.', (
        tester,
      ) async {
        await show(tester);
        final pull = await takeHold(tester, grabOf(news.sheet));
        final before = tester.getRect(news.sheet).top;
        final from = pastTop(tester, news.sheet);

        await moveOn(tester, pull, 60);
        final went = tester.getRect(news.sheet).top - before;
        final now = pastTop(tester, news.sheet);
        await pull.up();

        expect([went, now], [moreOrLessEquals(60), moreOrLessEquals(from)]);
      });
    },
  );

  group(
    "Given all changes of thirty builds in What's new on the phone, scrolled to their foot,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showAllChanges(tester);
        // It builds what shows, so that its foot is known once it's there.
        for (var step = 0; step < 4; step++) {
          await scrollTo(tester, news.sheet, 1);
        }
      }

      testWidgets('when the list is pulled down 120 px, '
          'then its lines go down those 120 px and the sheet stands.', (
        tester,
      ) async {
        await show(tester);
        final line = find.textContaining(
          LongChanges.text(0, 1),
          findRichText: true,
        );
        final pull = await takeHold(tester, news.sheet);
        final before = standsOf(tester, news.sheet, line);

        await moveOn(tester, pull, 120);
        final after = standsOf(tester, news.sheet, line);
        await pull.up();

        expect(wentDown(before, after), (sheet: 0.0, line: 120.0));
      });

      testWidgets('when the list is flung down, '
          'then it scrolls on towards its top and the sheet stands.', (
        tester,
      ) async {
        await show(tester);
        final before = tester.getRect(news.sheet).top;
        final from = pastTop(tester, news.sheet);

        await tester.fling(news.sheet, const Offset(0, 160), 2000);
        await settle(tester);

        expect(
          [tester.getRect(news.sheet).top, from - pastTop(tester, news.sheet)],
          [before, greaterThan(160)],
        );
      });
    },
  );

  testWidgets(
    "Given all changes of thirty builds in What's new on the phone, at their top, "
    'when the list is pulled down 60 px, '
    'then the sheet goes down those 60 px, the list at its top.',
    (tester) async {
      await showAllChanges(tester);
      final pull = await takeHold(tester, news.sheet);
      final before = tester.getRect(news.sheet).top;

      await moveOn(tester, pull, 60);
      final went = tester.getRect(news.sheet).top - before;
      final left = pastTop(tester, news.sheet);
      await pull.up();

      expect([went, left], [moreOrLessEquals(60), 0.0]);
    },
  );
}
