import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueGlanceOver, IssueReplyCard, PostReplySheet;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, NewNoteCard;

import '../support/app.dart' show deliver;
import '../support/drafts_in_place.dart' show pressInDraft;
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/motion.dart';
import '../support/not_sent.dart' show boxSays;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart'
    show buttonIn, inGlance, inIssue, issueGlance;

// An issue's box keeps what you write in it, and says where it went (A701;
// github.md, *An issue, opened*): Cancel folds it over your words, as a
// review's does; a note sent at a glance, which has no margin, is told in a
// line under the box, whose Open shows its thread; and Enter does what Post
// reply does. The phone's: `test/phone/issue_screen_test.dart`.

/// The button under the box's words in the issue opened that says [label].
Finder _inFoot(String label) => find
    .descendant(of: inIssue(find.byType(IssueBox)), matching: find.text(label))
    .hitTestable();

/// Clicks [label] under the box's words in the issue opened.
Future<void> _click(WidgetTester tester, String label) async {
  await tester.tap(_inFoot(label));
  await settle(tester);
}

/// The words of the box at a glance.
Finder get _glanceField =>
    find.descendant(of: issueGlance, matching: find.byType(EditableText));

/// The line at a glance that says that your note is with Release notes.
Finder get _noteWith =>
    inGlance(find.text(IssueGlanceOver.noteWith(HarborAsk.releaseNotes.name)));

void main() {
  group(
    "Given harbor's #6150 opened in the Issues' place, Release notes on it, and its box turned to Comment,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendOn(chat: HarborAsk.releaseNotes.id));

      testWidgets(
        'when A fix is on its way. is written in its box and Cancel clicked, '
        'then the box folds over your words, its buttons away (A701).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await writeInBox(tester, 'A fix is on its way.');

          await _click(tester, IssueBox.cancelLabel);

          expect(
            (
              words: boxShows(tester).words,
              buttons: _inFoot(IssueBox.cancelLabel).evaluate().length,
            ),
            (words: 'A fix is on its way.', buttons: 0),
          );
        },
      );

      testWidgets(
        'when A fix is on its way. is written in its box, Cancel clicked, and the box clicked again, '
        'then its buttons stand under your words again (A701).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await writeInBox(tester, 'A fix is on its way.');
          await _click(tester, IssueBox.cancelLabel);

          await tester.tap(boxField);
          await settle(tester);

          expect(
            (
              words: boxShows(tester).words,
              buttons: _inFoot(IssueBox.cancelLabel).evaluate().length,
            ),
            (words: 'A fix is on its way.', buttons: 1),
          );
        },
      );

      testWidgets(
        'when A fix is on its way. is written in its box, Cancel clicked, and Release notes drafts your reply, '
        'then the box still holds your words, on Comment (A701).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await writeInBox(tester, 'A fix is on its way.');
          await _click(tester, IssueBox.cancelLabel);

          backend.draftIssueReply(
            MadeUp.harbor.id,
            number,
            'Fixed in the next release.',
            by: HarborAsk.releaseNotes.id,
          );
          await settle(tester);

          expect(
            (waits: repliesWaiting(tester).join('|'), box: boxShows(tester)),
            (
              waits: 'Fixed in the next release.',
              box: (on: ReviewBox.comment, words: 'A fix is on its way.'),
            ),
          );
        },
      );

      testWidgets(
        'when A fix is on its way. is written in its box and Cancel clicked, '
        'then the server keeps it for your other devices, on Comment (A701).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await writeInBox(tester, 'A fix is on its way.');

          await _click(tester, IssueBox.cancelLabel);
          await tester.pump(draftPause);
          await settle(tester);

          expect(backend.issueDraftsWritten.last, (
            MadeUp.harbor.id,
            number,
            'A fix is on its way.',
            false,
          ));
        },
      );

      testWidgets(
        "when A fix is on its way. is written in its box, Enter pressed, and Post's sheet cancelled, "
        'then it waits on its card, nothing on GitHub (A701).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await writeInBox(tester, 'A fix is on its way.');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          await tester.tap(
            find.descendant(
              of: find.byType(PostReplySheet),
              matching: find.text('Cancel'),
            ),
          );
          await settle(tester);

          expect(
            (
              sheet: find.byType(PostReplySheet).evaluate().length,
              waits: repliesWaiting(tester).join('|'),
              posted: backend.issueRepliesPosted.length,
            ),
            (sheet: 0, waits: 'A fix is on its way.', posted: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place, Release notes on it, and its box on Note, "
    'when Say it needs a test of its own. is written in its box and Cancel clicked, '
    'then the box holds it, on Note, and Release notes has nothing (A701).',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id);
      await openLocalDatabase(tester, backend);
      await writeInBox(tester, 'Say it needs a test of its own.');

      await _click(tester, IssueBox.cancelLabel);

      expect(
        (box: boxShows(tester), sent: threadOf(backend).length),
        (
          box: (on: ReviewBox.note, words: 'Say it needs a test of its own.'),
          sent: 0,
        ),
      );
    },
  );

  group("Given harbor's #6150 at a glance by Shift+click, Release notes on it,", () {
    late FakeBackend backend;

    setUp(() => backend = backendOn(chat: HarborAsk.releaseNotes.id));

    testWidgets(
      'when Say it needs a test of its own. is sent from its box as a note, '
      'then a line under the box says that your note is with Release notes (A701).',
      (tester) async {
        await glanceLocalDatabase(tester, backend);

        await sendNoteInGlance(tester, 'Say it needs a test of its own.');

        expect(
          tester.getRect(_noteWith).top,
          greaterThanOrEqualTo(
            tester.getRect(inGlance(find.byType(NewNoteCard))).bottom,
          ),
        );
      },
    );

    testWidgets(
      "when Say it needs a test of its own. is sent from its box as a note, and the line's Open clicked, "
      'then the issue opens on its thread, open in the margin (A701).',
      (tester) async {
        await glanceLocalDatabase(tester, backend);
        await sendNoteInGlance(tester, 'Say it needs a test of its own.');

        await tester.tap(inGlance(find.text(IssueGlanceOver.openNoteLabel)));
        await settle(tester);

        expect(
          inMargin(
            find.textContaining(
              'Say it needs a test of its own.',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when a note is sent from its box, and another begun there, '
        'then the line of the first goes (A701).', (tester) async {
      await glanceLocalDatabase(tester, backend);
      await sendNoteInGlance(tester, 'Say it needs a test of its own.');

      await tester.enterText(_glanceField, 'And another');
      await settle(tester);

      expect(_noteWith, findsNothing);
    });

    testWidgets(
      'when a note is sent from its box, another begun and erased before the server has the first, and the first then kept, '
      'then no line says where it went (A701).',
      (tester) async {
        final kept = Completer<void>();
        backend.notedAfter = kept.future;
        await glanceLocalDatabase(tester, backend);
        await sendNoteInGlance(tester, 'Say it needs a test of its own.');
        await tester.enterText(_glanceField, 'And another');
        await settle(tester);
        await tester.enterText(_glanceField, '');
        await settle(tester);

        kept.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          (kept: threadOf(backend).length, line: _noteWith.evaluate().length),
          (kept: 1, line: 0),
        );
      },
    );

    testWidgets(
      'when Say it needs a test of its own. is sent from its box as a note and the server refuses it, '
      'then the box holds it again and says why, with no line that it went (A701).',
      (tester) async {
        backend.pageRefusals[FakeBackend.issuePageOf(number)] =
            'The chat is archived.';
        await glanceLocalDatabase(tester, backend);

        await sendNoteInGlance(tester, 'Say it needs a test of its own.');

        expect(
          (
            says: boxSays(tester, _glanceField).join(' / '),
            line: _noteWith.evaluate().length,
          ),
          (
            says:
                'Say it needs a test of its own. / Not sent · The chat is archived.',
            line: 0,
          ),
        );
      },
    );

    testWidgets(
      'when its box is turned to Comment, A fix is on its way. written there and Cancel clicked, '
      'then the box holds it (A701).',
      (tester) async {
        await glanceLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.commentLabel);
        await tester.enterText(_glanceField, 'A fix is on its way.');
        await settle(tester);

        await tester.tap(inGlance(find.text(IssueBox.cancelLabel)));
        await settle(tester);

        expect(
          tester.widget<EditableText>(_glanceField).controller.text,
          'A fix is on its way.',
        );
      },
    );
  });

  group(
    "Given harbor's #6150 at a glance by Shift+click, Release notes on it, its draft of your reply waiting,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = backendOn(chat: HarborAsk.releaseNotes.id)
              ..draftIssueReply(
                MadeUp.harbor.id,
                number,
                'Fixed in the next release.',
                by: HarborAsk.releaseNotes.id,
              ),
      );

      /// Clicks ✎ on your reply at a glance, which takes the box away.
      Future<void> editReply(WidgetTester tester) async {
        await tester.tap(
          buttonIn(inGlance(find.byType(IssueReplyCard)), 'Edit'),
        );
        await settle(tester);
      }

      testWidgets(
        'when a note is sent from its box, ✎ clicked on the reply, and Cancel there, '
        'then the line under the box still says that your note is with Release notes (A701).',
        (tester) async {
          await glanceLocalDatabase(tester, backend);
          await sendNoteInGlance(tester, 'Say it needs a test of its own.');
          await editReply(tester);

          await pressInDraft(
            tester,
            inGlance(find.byType(IssueReplyCard)),
            'Cancel',
          );
          await settle(tester);

          expect(_noteWith, findsOneWidget);
        },
      );

      testWidgets(
        'when a note is sent from its box, the server has it only as you edit the reply, and Cancel is clicked there, '
        'then the line under the box says that your note is with Release notes (A701).',
        (tester) async {
          final kept = Completer<void>();
          backend.notedAfter = kept.future;
          await glanceLocalDatabase(tester, backend);
          await sendNoteInGlance(tester, 'Say it needs a test of its own.');
          await editReply(tester);
          kept.complete();
          await deliver(tester);
          await settle(tester);

          await pressInDraft(
            tester,
            inGlance(find.byType(IssueReplyCard)),
            'Cancel',
          );
          await settle(tester);

          expect(_noteWith, findsOneWidget);
        },
      );
    },
  );
}
