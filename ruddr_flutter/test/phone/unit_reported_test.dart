import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesPageView;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../shell/state_today_test.dart' show markOf;
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/reported_unit.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart';
import 'files_test.dart' show inFileScreen;
import 'state_today_test.dart' show openTodayOnPhone;

// A unit whose result is a report, on the phone (S794; state.md, *An item's
// history*): the same words as on the desktop, and its report on its own
// screen from its item's line.

/// Opens the state of Sync v2 on [backend], a file read as a page drawn by
/// the stand-in (mechanics only).
Future<void> openSyncState(WidgetTester tester, FakeBackend backend) =>
    openTodayOnPhone(
      tester,
      backend,
      overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
    );

void main() {
  readsSemantics();

  group(
    'Given Sync v2 with How long a sync takes reported at 16:50, its item linking to its report, upright on the phone, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReportedUnit.backend(ReportedUnit.reported));

      testWidgets('when you tap its mark, '
          'then its sheet reads "Reported at 16:50 · a feature".', (
        tester,
      ) async {
        await openSyncState(tester, backend);

        await tapAndLetEnd(tester, markOf('How long a sync takes reported'));

        expect(
          onCard(find.text('Reported at 16:50 · a feature')),
          findsOneWidget,
        );
      });

      testWidgets('when you tap its mark, then its report in the sheet, '
          'then the report comes on its own screen, as its page.', (
        tester,
      ) async {
        await openSyncState(tester, backend);

        await tapAndLetEnd(tester, markOf('How long a sync takes reported'));
        await clickFileChip(tester, ReportedUnit.file);
        await letPageSettle(tester);

        expect(inFileScreen(find.byType(FilesPageView)), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given Sync v2 with How long a sync takes in review with a report, upright on the phone, its state open, '
    'when you tap its bar, '
    'then its sheet has no Review, as it has no patch to open.',
    (tester) async {
      await openSyncState(tester, ReportedUnit.backend(ReportedUnit.inReview));

      await tapAndLetEnd(
        tester,
        barOf('How long a sync takes', TodayWork.review).last,
      );

      expect(onCard(find.text('In review · a feature')), findsOneWidget);
      expect(onCard(find.text('Review')), findsNothing);
    },
  );
}
