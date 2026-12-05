import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/model/thread.dart' show PageLine;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;

import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures for design page 62 (L339), for the coordinator to draw its As
// built from: a branch's review docked beside its chat, its threads inline
// on the picker as the app opens them now, one at a time; and Design pages'
// chat as the app reopens it once its agent answered your note on its
// review and replied in a page's thread, its row's line and the chat's
// foot as they are today. The words, titles and paths are the fixtures'
// own, made up.

/// Your note on the picker's line 11, written on the second commit, in
/// view beside its first change.
final _line11Note = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 56),
  id: 'n3',
  note: 'n3',
  words: 'Does this watch rebuild the picker?',
  path: '${ReviewPage.picker}:11',
  text: ReviewPage.pickerAtHead[10],
  address: ReviewPage.second,
);

/// Your resolve of your note on line 11, from its card's head.
final _line11Resolved = PageEntry(
  kind: PageEntryKind.resolve,
  at: DateTime(2026, 11, 6, 14, 5),
  note: 'n3',
  upTo: 3,
  byYou: true,
);

/// The review, its notes all sent, with your three notes on the picker:
/// on lines 42 to 43, with its agent's reply you haven't read; on the
/// removed line 12, with none; and on line 11, which you resolved.
FakeBackend _threadsBackend() => ReviewPage.backend(
  row: ReviewPage.row.copyWith(sentUpTo: 9),
  view: AgentPageView(
    page: ReviewPage.id,
    version: 0,
    file: '',
    thread: [
      ReviewPage.note,
      ReviewPage.reply,
      ReviewPage.removedNote,
      _line11Note,
      _line11Resolved,
    ],
    unread: {ReviewPage.note.id!},
  ),
);

/// Your note's thread on the picker's [lines], folded in the code, by
/// what it reads aloud.
Finder _foldedOn(String lines) => inReviewCode(
  find.bySemanticsLabel(RegExp('^Your note on picker.dart $lines')),
);

/// Clicks the thread folded on [lines] open, and waits out what it moves.
Future<void> _openThread(WidgetTester tester, String lines) async {
  await tester.tap(_foldedOn(lines));
  await letPageSettle(tester);
}

/// The ids of the notes whose cards stand open in the review's code.
List<String?> _openCards(WidgetTester tester) => [
  for (final each in tester.widgetList<NoteCard>(
    inReviewCode(find.byType(NoteCard)),
  ))
    each.note.id,
];

/// Design pages' chat, its review's card with your note's line, then the
/// decisions page's card with yours; its review waiting on you for its
/// agent's answer, since 13:55, and the page marked with its agent's reply
/// in your note's thread, neither read.
FakeBackend _answeredBackend() {
  final pageNoteLine = PageLine(
    id: 'page:1:n1',
    at: PagesPage.note.at,
    page: PagesPage.id,
    entry: PagesPage.note,
  );
  return FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      PagesPage.chat.id: [
        ReviewPage.card,
        ReviewPage.noteLine,
        PagesPage.card,
        pageNoteLine,
      ],
    },
    decisions: DecisionsPage.decisions,
    decisionViews: DecisionsPage.views,
    pages: [
      ReviewPage.row.copyWith(
        sentUpTo: 9,
        title: 'feat: Keep the picked model once',
        waitsOnYou: () => WorkWaits.answer,
        waitsOnYouSince: () => ReviewPage.reply.at,
      ),
      PagesPage.page.copyWith(replyUnseen: true),
    ],
    pageViews: {
      ReviewPage.id: AgentPageView(
        page: ReviewPage.id,
        version: 0,
        file: '',
        thread: [ReviewPage.note, ReviewPage.reply],
        unread: {ReviewPage.note.id!},
      ),
      PagesPage.id: AgentPageView(
        page: PagesPage.id,
        version: 1,
        file: PagesPage.file,
        thread: [PagesPage.note, PagesPage.reply],
        unread: {PagesPage.note.id!},
      ),
    },
    pageFiles: PagesPage.files,
    reviews: {ReviewPage.id: ReviewPage.reviewOf()},
    reviewFiles: {
      (ReviewPage.id, ReviewPage.picker, CodeSide.head):
          ReviewPage.pickerAtHead,
    },
  );
}

void main() {
  testWidgets(
    "Given the review docked beside its chat with your notes on the picker's lines 42 to 43, answered by its agent and unread, on its removed line 12, and on its line 11, resolved, in the light theme, "
    "when the thread on lines 42 to 43 is opened and the window is captured, "
    'then the capture holds that thread alone open.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = _threadsBackend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await _openThread(tester, '42–43');
      await captureWindow(tester, 'review-threads.light');

      expect(_openCards(tester), [ReviewPage.note.id]);
    },
  );

  testWidgets(
    "Given the review docked beside its chat with your notes on the picker's lines 42 to 43, answered by its agent and unread, on its removed line 12, and on its line 11, resolved, in the dark theme, "
    "when the thread on lines 42 to 43 is opened and the window is captured, "
    'then the capture holds that thread alone open.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = _threadsBackend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await _openThread(tester, '42–43');
      await captureWindow(tester, 'review-threads.dark');

      expect(_openCards(tester), [ReviewPage.note.id]);
    },
  );

  testWidgets(
    "Given the review docked beside its chat with your notes on the picker's lines 42 to 43, answered by its agent and unread, on its removed line 12, and on its line 11, resolved, its thread on lines 42 to 43 open, in the light theme, "
    "when the thread on line 12 is opened and the window is captured, "
    'then the capture holds that thread alone open, the first folded.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = _threadsBackend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await _openThread(tester, '42–43');

      await _openThread(tester, '12');
      await captureWindow(tester, 'review-threads-second.light');

      expect(_openCards(tester), [ReviewPage.removedNote.id]);
    },
  );

  testWidgets(
    "Given the review docked beside its chat with your notes on the picker's lines 42 to 43, answered by its agent and unread, on its removed line 12, and on its line 11, resolved, its thread on lines 42 to 43 open, in the dark theme, "
    "when the thread on line 12 is opened and the window is captured, "
    'then the capture holds that thread alone open, the first folded.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = _threadsBackend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await _openThread(tester, '42–43');

      await _openThread(tester, '12');
      await captureWindow(tester, 'review-threads-second.dark');

      expect(_openCards(tester), [ReviewPage.removedNote.id]);
    },
  );

  testWidgets(
    "Given Design pages' agent answered your note on its review and replied in your note's thread on the decisions page, neither read, in the light theme, "
    'when the app opens on Design pages and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await startWithReview(tester, _answeredBackend());
      final size = await captureWindow(tester, 'answered-elsewhere.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' agent answered your note on its review and replied in your note's thread on the decisions page, neither read, in the dark theme, "
    'when the app opens on Design pages and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await startWithReview(tester, _answeredBackend());
      final size = await captureWindow(tester, 'answered-elsewhere.dark');

      expect(size, desktopDrawing);
    },
  );
}
