import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show reviewPageViewOf;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetThread;
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../shell/review_agent_notes_test.dart'
    show coordinatingChats, countIn, facesIn, onLines42To43;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_phone_test.dart' show phoneThreads;
import '../support/keys.dart' show findTip;
import '../support/semantics.dart';

// Its agent's own note on a review on the phone (S333; A231): the same
// thread as on the desktop, in the review's sheet, with the face of the
// chat whose agent wrote it, its dot until you see it, and the box to
// answer it, never yours to edit or delete.

/// The thread the sheet shows.
Finder get sheetThread => inReviewSheet(find.byType(SheetThread));

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, and its agent's own note on the review's lines 42 to 43, which you haven't read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: reviewPageViewOf(
            ReviewPage.id,
            [onLines42To43()],
            unread: ['n2'],
          ),
        ),
      );

      testWidgets(
        'when Open review and Threads are tapped, '
        "then the sheet lists it, the agent's words with a dot as one you haven't read.",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneThreads);
          await letPageSettle(tester);

          expect(
            (
              words: countIn(
                reviewSheet,
                find.text(
                  'A second pick of the same model keeps it again.',
                  findRichText: true,
                ),
              ),
              dots: countIn(reviewSheet, find.byType(UnreadDot)),
            ),
            (words: 1, dots: 1),
          );
        },
      );

      testWidgets(
        "when Open review, its list's Threads and the note's row are tapped, "
        "then the sheet comes up on its thread, the agent's words under Design pages' face and name, and a box to answer them, with no Edit and no Delete.",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          expect(
            (
              words: countIn(
                sheetThread,
                find.text(
                  'A second pick of the same model keeps it again.',
                  findRichText: true,
                ),
              ),
              faces: facesIn(tester, sheetThread).join(', '),
              named: countIn(
                sheetThread,
                find.textContaining(RegExp('^Design pages · ')),
              ),
              box: countIn(reviewSheet, find.byType(EditableText)),
              edit: countIn(reviewSheet, findTip('Edit')),
              delete: countIn(reviewSheet, findTip('Delete')),
            ),
            (
              words: 1,
              faces: ReviewPage.chat.avatarSeed,
              named: 1,
              box: 1,
              edit: 0,
              delete: 0,
            ),
          );
        },
      );
    },
  );

  // One agent, one name, its chat's, as on the desktop (L454; L520; L539).
  testWidgets(
    'Given Design pages coordinating its member "reviewer", open on the phone, its agent\'s own note on the review\'s lines 42 to 43 and its reply under it, '
    "when Open review, its list's Threads and the note's row are tapped, "
    'then the note and the reply are both headed Design pages, by its chat\'s name (L539).',
    (tester) async {
      final backend = ReviewPage.backend(
        chats: coordinatingChats,
        view: reviewPageViewOf(ReviewPage.id, [
          onLines42To43(),
          wire.PageEntry(
            id: 'n4',
            kind: wire.PageEntryKind.reply,
            at: DateTime.utc(2026, 11, 6, 14, 4),
            note: 'n2',
            text: 'Kept once, in v2.',
          ),
        ]),
      );
      await openReviewOnPhone(tester, backend);

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);

      expect(
        countIn(sheetThread, find.textContaining(RegExp('^Design pages · '))),
        2,
      );
    },
  );
}
