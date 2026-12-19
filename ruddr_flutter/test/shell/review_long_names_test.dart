import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/path_tree.dart' show PathTreeRow;

import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_generated_test.dart' show generatedHead;

// A file's name in the review's list stands on one line, however long,
// cut in its middle as its folder is (the owner, 2026-12-16: "Long file
// names get wrapped and mess up on the generated section of the review";
// L431).

/// A generated file's name, longer than the review's list is wide.
const _longName =
    'account_link_request_not_found_exception_raised_by_the_server.dart';

/// Where it stands.
const _longPath = 'lib/src/generated/protocol/$_longName';

/// The review of the branch "stages", whose one commit adds the generated
/// file at [path], a line long.
FakeBackend _generatedAt(String path) {
  final added = addedFile(path, 'g1', [
    'class Generated {}',
  ], by: ReviewPage.second);
  return ReviewPage.backend(
    review: reviewInFolders(
      page: ReviewPage.id,
      folders: const [
        ReviewFolder(
          key: '',
          name: 'stages',
          branch: 'stages',
          base: ReviewPage.base,
          head: ReviewPage.second,
        ),
      ],
      files: [
        ReviewFile(
          path: added.path,
          status: added.status,
          changes: added.changes,
          generated: true,
        ),
      ],
      commits: [
        stagesCommit(ReviewPage.second, 'chore: Generates the protocol', [
          'g1',
        ]),
      ],
    ),
  );
}

/// The paragraph of [path]'s name on its row in the review's list.
RenderParagraph _nameOf(WidgetTester tester, String path) =>
    tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: inReviewList(
              find.byWidgetPredicate(
                (widget) => widget is PathTreeRow && widget.label == path,
              ),
            ),
            matching: find.byType(RichText),
          )
          .first,
    );

/// How many lines [paragraph] lays its text on.
int _linesOf(RenderParagraph paragraph) => {
  for (final box in paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    ),
  ))
    box.top,
}.length;

void main() {
  readsSemantics();

  testWidgets(
    'Given the review of a generated file whose name is longer than its list is wide, given the window, '
    'when its Generated is opened, '
    'then the file\'s name reads on one line, cut in its middle, its start and its end kept.',
    (tester) async {
      await startWithReview(tester, _generatedAt(_longPath));
      await openReviewExpanded(tester);

      await tester.tap(generatedHead);
      await letPageSettle(tester);

      final name = _nameOf(tester, _longPath);
      final text = name.text.toPlainText();
      expect(
        (
          lines: _linesOf(name),
          start: text.startsWith('account_'),
          cut: text.contains('…'),
          end: text.endsWith('.dart'),
        ),
        (lines: 1, start: true, cut: true, end: true),
      );
    },
  );
}
