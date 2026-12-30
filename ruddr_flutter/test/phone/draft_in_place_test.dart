import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/drafts_in_place.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show raiseKeyboard;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show sheetGitHubThread;

// A draft for GitHub edited where it stands on the phone (L727): the line you
// write on, at its end, and Cancel and Save under it, in sight.

/// Whether the caret of the draft edited in the sheet, and Save under it, show
/// in the scroll it's in and over [over], where the keyboard begins.
({bool caret, bool save}) _shows(WidgetTester tester, double over) {
  final field = draftFieldIn(sheetGitHubThread);
  final render = tester.state<EditableTextState>(field).renderEditable;
  final caret = render
      .getLocalRectForCaret(render.selection!.extent)
      .shift(render.localToGlobal(Offset.zero));
  final view = tester.getRect(
    find.ancestor(of: field, matching: find.byType(Scrollable)).first,
  );
  final save = tester.getRect(inDraftBox(sheetGitHubThread, find.text('Save')));
  bool shows(Rect rect) =>
      rect.top >= view.top && rect.bottom <= view.bottom && rect.bottom <= over;
  return (caret: shows(caret), save: shows(save));
}

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review on the phone, tvaldez's thread in its sheet, taller than it, with the reply its agent drafted there, "
    'when its Edit is tapped and the keyboard comes up, '
    'then the line of the cursor and Save show over it (L727).',
    (tester) async {
      await openReviewOnPhone(
        tester,
        replyDraftedReading(
          [
            for (var line = 1; line <= 30; line++) 'Line $line of the reply.',
          ].join('\n'),
        ),
      );
      await openSheetOn(tester, 'Lines 42–43  picker.dart');

      await tester.tap(
        find.descendant(
          of: sheetGitHubThread,
          matching: find.bySemanticsLabel('Edit'),
        ),
      );
      await letPageSettle(tester);
      await raiseKeyboard(tester, 300);
      await letPageSettle(tester);

      expect(
        _shows(
          tester,
          (tester.view.physicalSize.height - tester.view.viewInsets.bottom) /
              tester.view.devicePixelRatio,
        ),
        (caret: true, save: true),
      );
    },
  );
}
