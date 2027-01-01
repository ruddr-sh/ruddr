import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart' show Brightness;

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_send_notes.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/to_send.dart';
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show sendNotes;

// Captures of what Send notes lists as you rest on it (A710), for the
// coordinator: under a page's bar and a review's, and in the phone's sheet,
// light and dark.

void main() {
  testWidgets(
    'Given a note, a reply and an answer waiting on the decisions page, in the light theme, '
    'when the pointer rests on Send notes and the window is captured, '
    'then the capture is the size of a desktop drawing (A710).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, threeWait(), webWith());
      await openPageIn(tester);
      await restOnSends(tester, sendNotes);

      final size = await captureWindow(tester, 'page-to-send.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a note, a reply and an answer waiting on the decisions page, in the dark theme, '
    'when the pointer rests on Send notes and the window is captured, '
    'then the capture is the size of a desktop drawing (A710).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(tester, threeWait(), webWith());
      await openPageIn(tester);
      await restOnSends(tester, sendNotes);

      final size = await captureWindow(tester, 'page-to-send.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given three notes waiting on a review given the window, in the light theme, '
    'when the pointer rests on Send notes and the window is captured, '
    'then the capture is the size of a desktop drawing (A710).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.foldedNote,
            ReviewPage.itselfNote,
          ]),
        ),
      );
      await openReviewExpanded(tester);
      await restOnSends(tester, reviewSendNotes);

      final size = await captureWindow(tester, 'review-to-send.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given three notes waiting on a review given the window, in the dark theme, '
    'when the pointer rests on Send notes and the window is captured, '
    'then the capture is the size of a desktop drawing (A710).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.foldedNote,
            ReviewPage.itselfNote,
          ]),
        ),
      );
      await openReviewExpanded(tester);
      await restOnSends(tester, reviewSendNotes);

      final size = await captureWindow(tester, 'review-to-send.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a note, a reply and an answer waiting on the decisions page on the phone, in the light theme, '
    'when Send notes is pressed long and the window is captured, '
    'then the capture is the size of a phone drawing (A710).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPageOnPhone(tester, threeWait());
      await tester.longPress(phoneSendNotes);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'phone-to-send.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a note, a reply and an answer waiting on the decisions page on the phone, in the dark theme, '
    'when Send notes is pressed long and the window is captured, '
    'then the capture is the size of a phone drawing (A710).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openPageOnPhone(tester, threeWait());
      await tester.longPress(phoneSendNotes);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'phone-to-send.dark');

      expect(size, phoneDrawing);
    },
  );
}
