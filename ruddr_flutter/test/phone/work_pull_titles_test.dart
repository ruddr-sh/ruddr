import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;

import '../shell/project_code_test.dart' show openCode, workListed;
import '../support/app.dart' show showChat;
import '../support/github_titles.dart' show lineOf, titleIn;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show doorTo, letPageSettle;
import '../support/pull_rows.dart';
import '../support/work_fixtures.dart';
import 'chat_head_test.dart' show onScreen;

// A PR's row of the work leads with its PR's title on the phone too (L758;
// test/shell/work_pull_titles_test.dart): its title has a line to itself, and
// whose it is and where it stands are under it.

/// Opens [chat]'s own Code from its doors row.
Future<void> openOwnCodeOnPhone(WidgetTester tester, ChatId chat) async {
  await showChat(tester, chat);
  await settle(tester);
  await tester.tap(onScreen(doorTo(PanelKind.code)));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work and Optimizer's, on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TwoPulls.backend(
          first: 'fix: Keep the `tide` tables after a restart',
          second: 'docs: Say which berths are free',
          others: [CodeWork.teamWork, CodeWork.optimizerWork],
        ),
      );

      testWidgets("when kestrel's Code opens, "
          "then each PR's row leads with its title, over Design pages and that its agent answered your note.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        await openCode(tester);

        expect(workListed(tester).where((row) => row.contains('harbor#')), [
          'fix: Keep the tide tables after a restart / Design pages · answered your note / harbor#481 · fix/tide-restart',
          'docs: Say which berths are free / Design pages · answered your note / harbor#493 · docs/free-berths',
        ]);
      });

      testWidgets("when kestrel's Code opens, "
          "then Optimizer's row and the team's lead with their chats' names.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        await openCode(tester);

        expect(
          workListed(
            tester,
          ).where((row) => row.contains(' / ') && !row.contains('harbor#')),
          [
            startsWith('Optimizer / asks you to check / '),
            startsWith('Design pages / a team · 4 units / '),
          ],
        );
      });

      testWidgets("when Design pages' own Code opens, "
          "then each PR's row says its title and that its agent answered your note, and not Design pages.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        await openOwnCodeOnPhone(tester, CodeWork.designPages.id);

        expect(workListed(tester).where((row) => row.contains('harbor#')), [
          'fix: Keep the tide tables after a restart / answered your note / harbor#481 · fix/tide-restart',
          'docs: Say which berths are free / answered your note / harbor#493 · docs/free-berths',
        ]);
      });
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' review of a PR titled longer than its row, whose note its agent answered, on the phone, "
    "when kestrel's Code opens, "
    'then the title is cut short on one line, over Design pages and that its agent answered your note, whole.',
    (tester) async {
      await startOnKestrelPhone(
        tester,
        TwoPulls.backend(
          first:
              'fix: Keep the tide tables after a restart, whichever harbor '
              'they were read for and however long ago',
        ),
      );

      await openCode(tester);

      final (:title, :under) = _linesOf(
        tester,
        'Design pages · answered your note',
      );
      expect(
        (
          cut: lineOf(tester, title).cut,
          whole: !lineOf(tester, under).cut,
          under: tester.getRect(title).bottom <= tester.getRect(under).top,
        ),
        (cut: true, whole: true, under: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, on a phone whose text is half as large again, "
    "when kestrel's Code opens, "
    "then Design pages, and that its agent answered your note, take a line each under each PR's title.",
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await startOnKestrelPhone(
        tester,
        TwoPulls.backend(
          first: 'fix: Keep the `tide` tables after a restart',
          second: 'docs: Say which berths are free',
        ),
      );

      await openCode(tester);

      expect(workListed(tester).skip(1), [
        'fix: Keep the tide tables after a restart / Design pages / answered your note / harbor#481 · fix/tide-restart',
        'docs: Say which berths are free / Design pages / answered your note / harbor#493 · docs/free-berths',
      ]);
    },
  );
}

/// The first row's title, and [words] in the same row.
({Finder title, Finder under}) _linesOf(WidgetTester tester, String words) {
  final row = find.byType(WorkRowTile).first;
  return (
    title: titleIn(row, 'fix: Keep the tide tables'),
    under: find.descendant(of: row, matching: find.text(words)),
  );
}
