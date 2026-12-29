import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';

import 'pages.dart' show letPageSettle;
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';

// A draft for GitHub edited where it stands (L727), as each place's tests
// read it.

/// PR #212's review with the reply its agent drafted in tvaldez's thread,
/// reading [words], as n5 of your note n4 there.
FakeBackend replyDraftedReading(String words) => PullReview.backend(
  thread: [
    PageEntry(
      kind: PageEntryKind.note,
      at: DateTime(2026, 11, 23, 11),
      id: 'n4',
      note: 'n4',
      words: '',
      path: '${ReviewPage.picker}:42-43',
      github: 501,
      asksDraft: true,
    ),
    PageEntry(
      kind: PageEntryKind.draft,
      at: DateTime(2026, 11, 23, 11, 2),
      id: 'n5',
      note: 'n4',
      words: words,
    ),
  ],
);

/// The draft being edited in [place], and what [finder] finds in it.
Finder draftBoxIn(Finder place) =>
    find.descendant(of: place, matching: find.byType(DraftInPlace));
Finder inDraftBox(Finder place, Finder finder) =>
    find.descendant(of: draftBoxIn(place), matching: finder);

/// The field of the draft being edited in [place].
Finder draftFieldIn(Finder place) =>
    inDraftBox(place, find.byType(EditableText));

/// What the draft edited in [place] holds; null while none is.
String? draftHolds(WidgetTester tester, Finder place) => tester
    .widgetList<EditableText>(draftFieldIn(place))
    .map((field) => field.controller.text)
    .firstOrNull;

/// Presses [label], Cancel or Save, of the draft edited in [place].
Future<void> pressInDraft(
  WidgetTester tester,
  Finder place,
  String label,
) async {
  await tester.tap(inDraftBox(place, find.text(label)));
  await letPageSettle(tester);
}

/// Writes [words] in the draft edited in [place], in place of its own.
Future<void> writeInDraft(
  WidgetTester tester,
  Finder place,
  String words,
) async {
  await tester.enterText(draftFieldIn(place), words);
  await letPageSettle(tester);
}

/// Where the words [starting] so begin in [place], drawn or in their field.
Offset wordsAt(WidgetTester tester, Finder place, String starting) {
  final drawn = find.descendant(
    of: place,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is RichText && widget.text.toPlainText().startsWith(starting),
    ),
  );
  return tester.getTopLeft(
    drawn.evaluate().isEmpty ? draftFieldIn(place) : drawn,
  );
}
