import 'package:flutter/widgets.dart' show Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/seti.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;

import '../shell/file_marks_test.dart'
    show kestrelHolding, markIn, reviewAdding, treeRow;
import '../support/pages.dart' show letPageSettle;
import '../support/review_lists.dart' show treeRowOf;
import '../support/reviews.dart';
import 'files_test.dart' show showFilesOnPhone;

// Seti marks a file on the phone as on the desktop (A276; review.md, *File
// icons*; review-r5/p1 A): in Files' tree, the review's tree and a
// thread's row, and in the head that names a file shown, where the
// desktop's path bar stands.

void main() {
  group(
    "Given kestrel's Files on the phone, its worktree holding picker.dart, pubspec.yaml and picker.orig at its root,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = kestrelHolding([
          'picker.dart',
          'pubspec.yaml',
          'picker.orig',
        ]),
      );

      testWidgets(
        'when it shows, '
        "then its tree leads picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await showFilesOnPhone(tester, backend);

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(tester, treeRow(name))?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when picker.orig is tapped in its tree, '
        "then its screen's head leads its name with Seti's plain mark (review-r5/p1 A).",
        (tester) async {
          await showFilesOnPhone(tester, backend);

          await tester.tap(treeRow('picker.orig'));
          await letPageSettle(tester);

          expect(
            markIn(tester, find.byType(PagePhoneBar))?.icon,
            setiIcons['_default'],
          );
        },
      );
    },
  );

  group(
    'Given the review on the phone of ruddr_flutter/lib/src/shell/picker.dart, ruddr_flutter/pubspec.yaml and ruddr_flutter/lib/src/shell/picker.orig, one commit adding all three, your note on each one’s line 1,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = reviewAdding([
          'ruddr_flutter/lib/src/shell/picker.dart',
          'ruddr_flutter/pubspec.yaml',
          'ruddr_flutter/lib/src/shell/picker.orig',
        ]),
      );

      testWidgets(
        'when it opens, '
        "then its tree leads picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(tester, treeRowOf(name))?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when it opens and its Threads are tapped, '
        "then their rows lead picker.dart with Seti's Dart mark, pubspec.yaml with its YAML mark, and picker.orig with its plain mark (review-r5/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(threadsKey);
          await letPageSettle(tester);

          expect(
            [
              for (final name in ['picker.dart', 'pubspec.yaml', 'picker.orig'])
                markIn(tester, inReviewList(findWords('Line 1  $name')))?.icon,
            ],
            [setiIcons['_dart'], setiIcons['_yml'], setiIcons['_default']],
          );
        },
      );

      testWidgets(
        'when it opens and pubspec.yaml is tapped in its list, '
        "then the code's head leads its name with Seti's YAML mark (review-r5/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openOnPhone(tester, 'pubspec.yaml');

          expect(
            markIn(
              tester,
              find
                  .ancestor(
                    of: inReview(
                      find.textContaining(RegExp(r'^pubspec\.yaml  ')),
                    ),
                    matching: find.byType(Row),
                  )
                  .first,
            )?.icon,
            setiIcons['_yml'],
          );
        },
      );
    },
  );
}
