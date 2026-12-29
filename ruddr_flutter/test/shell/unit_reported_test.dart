import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesPageView;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/calls.dart' show containerOf;
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/reported_unit.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'state_today_test.dart' show markOf, openToday;

// A unit whose result is a report (S794; state.md, *An item's history*): it
// reads as reported where one whose patch landed reads as landed, and its
// report opens from its item's line, in Files, as any file a chat names.

/// Opens the state of Sync v2 on [backend], a file read as a page drawn by
/// the stand-in (mechanics only).
Future<void> openSyncState(WidgetTester tester, FakeBackend backend) =>
    openToday(
      tester,
      backend,
      overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
    );

void main() {
  readsSemantics();

  group(
    'Given Sync v2 with How long a sync takes reported at 16:50, its item linking to its report, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReportedUnit.backend(ReportedUnit.reported));

      testWidgets('when it shows, '
          "then the coordinator's lane marks it reported.", (tester) async {
        await openSyncState(tester, backend);

        expect(markOf('How long a sync takes reported'), findsOneWidget);
      });

      testWidgets('when the mouse rests on its mark, '
          'then its card reads "Reported at 16:50 · a feature".', (
        tester,
      ) async {
        await openSyncState(tester, backend);

        await restMouseOn(tester, markOf('How long a sync takes reported'));

        expect(
          onCard(find.text('Reported at 16:50 · a feature')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its mark is clicked, then its report in the history that opens, '
        'then the report opens in Files beside the chat, as its page.',
        (tester) async {
          await openSyncState(tester, backend);

          await tapAndLetEnd(tester, markOf('How long a sync takes reported'));
          await clickFileChip(tester, ReportedUnit.file);
          await letPageSettle(tester);

          expect(find.byType(FilesPageView), findsOneWidget);
          expect(backend.filesAsked.last, (
            ReportedUnit.folder,
            ReportedUnit.file,
          ));
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2 with How long a sync takes in review with a report, its state open, "
    'when the mouse rests on its bar, '
    'then its card has no Review, as it has no patch to open.',
    (tester) async {
      await openSyncState(tester, ReportedUnit.backend(ReportedUnit.inReview));

      await restMouseOn(
        tester,
        barOf('How long a sync takes', TodayWork.review).last,
      );

      expect(onCard(find.text('In review · a feature')), findsOneWidget);
      expect(onCard(find.text('Review')), findsNothing);
    },
  );

  testWidgets(
    "Given Sync v2 with its worktrees read before its team's first report, which has come since, "
    'when the report is clicked in its history, '
    'then Files opens it from the folder of its reports.',
    (tester) async {
      final project = StatePage.syncV2.projectId!;
      final backend = ReportedUnit.backend(
        ReportedUnit.reported,
        worktrees: [ReportedUnit.own],
      );
      await openSyncState(tester, backend);
      final reading = containerOf(
        tester,
      ).listen(filesWorktreesProvider(project), (_, _) {});
      addTearDown(reading.close);
      await tester.pump();
      backend.tellWorktrees(project, [ReportedUnit.own, ReportedUnit.reports]);

      await tapAndLetEnd(tester, markOf('How long a sync takes reported'));
      await clickFileChip(tester, ReportedUnit.file);
      await letPageSettle(tester);

      expect(find.byType(FilesPageView), findsOneWidget);
      expect(backend.filesAsked.last, (ReportedUnit.folder, ReportedUnit.file));
    },
  );
}
