import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;

import '../support/github_titles.dart' show lineOf, titleIn;
import '../support/pull_rows.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show openCode, workListed;

// A PR's row of the work leads with its PR's title (L758), so that two PRs of
// one chat read apart: in a project's Work its chat's name follows, and in the
// chat's own Code no PR's row says it. The phone's are in
// test/phone/work_pull_titles_test.dart.

void main() {
  readsSemantics();

  group(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work and Optimizer's, on the desktop,",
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
          "then each PR's row leads with its title, before Design pages and that its agent answered your note.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCode(tester);

        expect(workListed(tester).where((row) => row.contains('harbor#')), [
          'fix: Keep the tide tables after a restart / Design pages · answered your note / harbor#481 · fix/tide-restart / 3 files · +41 −6 / 15:38',
          'docs: Say which berths are free / Design pages · answered your note / harbor#493 · docs/free-berths / 3 files · +41 −6 / 15:20',
        ]);
      });

      testWidgets("when kestrel's Code opens, "
          "then Optimizer's row and the team's lead with their chats' names.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCode(tester);

        expect(
          workListed(
            tester,
          ).where((row) => row.contains(' / ') && !row.contains('harbor#')),
          [
            startsWith('Optimizer / Claude · asks you to check its work / '),
            startsWith('Design pages / a team · 4 units / '),
          ],
        );
      });

      testWidgets("when Design pages' Code door opens, "
          "then each PR's row says its title and that its agent answered your note, and not Design pages.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCodeDoor(tester, CodeWork.designPages.id);

        expect(workListed(tester).where((row) => row.contains('harbor#')), [
          startsWith(
            'fix: Keep the tide tables after a restart / answered your note / harbor#481',
          ),
          startsWith(
            'docs: Say which berths are free / answered your note / harbor#493',
          ),
        ]);
      });

      testWidgets("when kestrel's Code opens and its rows are read aloud, "
          "then each PR's is heard by its title first.", (tester) async {
        await startOnKestrel(tester, backend);

        await openCode(tester);

        expect(
          screenReaderLabels().where((label) => label.contains('harbor#')),
          [
            startsWith('fix: Keep the tide tables after a restart\nDesign'),
            startsWith('docs: Say which berths are free\nDesign'),
          ],
        );
      });
    },
  );

  group(
    "Given kestrel's work: Design pages' reviews of a PR titled longer than its row and of one titled in a few words, whose notes its agent answered, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TwoPulls.backend(
          first:
              'fix: Keep the tide tables after a restart, whichever harbor '
              'they were read for and however long ago, and read again only '
              'those whose day has passed since the last of them was drawn',
          second: 'docs: Free berths',
        ),
      );

      testWidgets(
        "when kestrel's Code opens, "
        'then Design pages and that its agent answered your note stand under the long title and beside the short one.',
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCode(tester);

          const words = 'Design pages · answered your note';
          expect(
            (
              long: _placeOf(tester, 'fix: Keep the tide tables', words),
              short: _placeOf(tester, 'docs: Free berths', words),
            ),
            (long: _Place.under, short: _Place.beside),
          );
        },
      );

      testWidgets(
        "when Design pages' Code door opens, "
        'then that its agent answered your note stands under the long title and beside the short one.',
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCodeDoor(tester, CodeWork.designPages.id);

          const words = 'answered your note';
          expect(
            (
              long: _placeOf(tester, 'fix: Keep the tide tables', words),
              short: _placeOf(tester, 'docs: Free berths', words),
            ),
            (long: _Place.under, short: _Place.beside),
          );
        },
      );

      testWidgets(
        "when Design pages' Code door opens, "
        "then the long title is cut short at its row's own width, and that its agent answered your note is whole.",
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCodeDoor(tester, CodeWork.designPages.id);

          final row = _rowOf('fix: Keep the tide tables');
          expect(
            (
              title: lineOf(
                tester,
                titleIn(row, 'fix: Keep the tide tables'),
              ).cut,
              stands: lineOf(tester, titleIn(row, 'answered your note')).cut,
            ),
            (title: true, stands: false),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs whose titles begin alike, whose notes its agent answered, on the desktop, "
    "when Design pages' Code door opens, "
    'then what tells the titles apart shows in each.',
    (tester) async {
      await startOnKestrel(
        tester,
        TwoPulls.backend(
          first: 'fix: Keep the tide tables warm',
          second: 'fix: Keep the tide tables dry',
        ),
      );

      await openCodeDoor(tester, CodeWork.designPages.id);

      expect(
        (
          warm: lineOf(tester, find.text('fix: Keep the tide tables warm')).cut,
          dry: lineOf(tester, find.text('fix: Keep the tide tables dry')).cut,
        ),
        (warm: false, dry: false),
      );
    },
  );
}

/// Where a row says its words, by its title.
enum _Place { beside, under, elsewhere }

Finder _rowOf(String title) => find.ancestor(
  of: find.textContaining(title),
  matching: find.byType(WorkRowTile),
);

/// Where [words] stand in the row whose title starts with [title]: beside the
/// title, on its line, or under it, from where it starts.
_Place _placeOf(WidgetTester tester, String title, String words) {
  final row = _rowOf(title);
  final over = tester.getRect(titleIn(row, title));
  final at = tester.getRect(
    find.descendant(of: row, matching: find.text(words)),
  );
  if (at.top >= over.bottom && at.left == over.left) return _Place.under;
  return at.left >= over.right && at.top < over.bottom
      ? _Place.beside
      : _Place.elsewhere;
}
