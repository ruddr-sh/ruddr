import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/waits_for_post.dart' show wordsAloneOnGitHub;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageNotes;
import 'package:ruddr_flutter/src/model/project.dart' show Project;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/ask_agent.dart'
    show StartIssueButton, issueAskOf;
import 'package:ruddr_flutter/src/shell/composer_images.dart'
    show AttachButton, ImageChip;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/image_marks.dart'
    show withoutImageMarks;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueGlanceOver, IssueReplyCard, IssueTalk, PostReplyButton;
import 'package:ruddr_flutter/src/shell/issue_view.dart'
    show IssueBar, IssueChatButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, DraftCommentChip, IssuePageTools, NewNoteCard, PageMargin;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsLabel;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show WebPagePane;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyphs;
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/app.dart' show deliver, findGlyph;
import '../support/builds.dart' show buildsUnder;
import '../support/cut_off.dart' show SendsOnDevice, cutOffStart;
import '../support/drafts_in_place.dart';
import '../support/fixtures.dart';
import '../support/images.dart'
    show GivenImages, imagesIn, pasteWithCtrlV, searchScreen;
import '../support/issues.dart';
import '../support/moment.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/pages.dart' show siteWeb;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show buttonIn, issueGlance, inIssue;
import '../support/issue_threads.dart';
import '../support/repository_door.dart' show harborForked, tellHarbor;
import '../support/selection.dart';
import '../support/side_lines.dart' show dragMouse;
import 'answer_lost_test.dart' show builds;
import 'review_comment_images_test.dart' show stayedOut;

// Your threads on an issue opened (A429; github.md, *An issue, opened*;
// design page 106's `#issue`): select words in its post or a comment, or
// Ctrl+click a paragraph, and Note opens a new note's card on them in its
// margin, a page's; with no agent on the issue, the note asks who answers
// in Start's sheet; the box at its foot turns to Note, whose Draft reply
// asks your agent for your reply on GitHub; and what the box holds is kept
// on the server for every device.

/// What [finder] finds in the issue opened's box.
Finder inBox(Finder finder) =>
    find.descendant(of: inIssue(find.byType(IssueBox)), matching: finder);

void main() {
  group("Given harbor's #6150 opened in the Issues' place, no chat on it,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendOn();
    });

    testWidgets(
      'when it opens, '
      "then its head holds Start, GitHub's door, then its page's tools, in that order.",
      (tester) async {
        await openLocalDatabase(tester, backend);

        final start = acrossBar(tester, find.byType(StartIssueButton));
        final door = acrossBar(
          tester,
          buttonIn(find.byType(IssueBar), IssueGlanceOver.gitHubLabel),
        );
        final tools = acrossBar(tester, find.byType(IssuePageTools));
        expect((start < door, door < tools), (true, true));
      },
    );

    testWidgets('when it opens, '
        'then its box is on Comment (A473).', (tester) async {
      await openLocalDatabase(tester, backend);

      expect(
        tester.widget<BoxSwitch>(inIssue(find.byType(BoxSwitch))).chosen,
        ReviewBox.comment,
      );
    });

    testWidgets('when it opens, '
        'then its box, at rest on Comment, offers no clip (L735).', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      expect(
        (
          box: inBox(find.byType(EditableText)).evaluate().length,
          clips: inBox(find.byType(AttachButton)).evaluate().length,
        ),
        (box: 1, clips: 0),
      );
    });

    testWidgets(
      "when socket path is too long is selected in quayside's comment, "
      'then the bar where you let go offers Copy, then Note on these words (A429).',
      (tester) async {
        await openLocalDatabase(tester, backend);

        await dragOver(tester, commentText, 'socket path is too long');
        await settle(tester);

        expect(barLabels(tester), ['Copy', noteWordsLabel]);
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent, '
      "then Start's sheet asks who answers it, its box holding the note's words.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');

        await sendInMargin(tester, 'Which berth hits it?');

        expect(askInStart(tester), 'Which berth hits it?');
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent and Release notes is picked in its Start, '
      "then the server takes it for Release notes, on quayside's comment's words.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');
        await sendInMargin(tester, 'Which berth hits it?');

        await clickInStart(tester, HarborAsk.releaseNotes.name);

        final note = threadOf(backend).single;
        expect(
          (
            to: backend.issueNotesTo.single.$3,
            path: note.path,
            quoted: note.quoted?.text,
            words: note.words,
          ),
          (
            to: HarborAsk.releaseNotes.id,
            path: commentPath,
            quoted: 'socket path is too long',
            words: 'Which berth hits it?',
          ),
        );
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent and its Start closed with no one picked, '
      'then its card still holds its words, and no one has it.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');
        await sendInMargin(tester, 'Which berth hits it?');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          (
            sheets: startSheet.evaluate().length,
            card: tester.widget<EditableText>(marginField).controller.text,
            given: backend.issueNotesTo.length,
          ),
          (sheets: 0, card: 'Which berth hits it?', given: 0),
        );
      },
    );

    testWidgets(
      'when Say it needs a test of its own is sent from its box as a note and Release notes picked in its Start, '
      'then Release notes has it on the whole issue, and the box is empty.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await writeInBox(tester, 'Say it needs a test of its own.');
        await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
        await settle(tester);

        await clickInStart(tester, HarborAsk.releaseNotes.name);

        final note = threadOf(backend).single;
        expect(
          (
            to: backend.issueNotesTo.single.$3,
            path: note.path,
            words: note.words,
            asks: note.asksDraft,
            box: tester.widget<EditableText>(boxField).controller.text,
          ),
          (
            to: HarborAsk.releaseNotes.id,
            path: issueNotePath,
            words: 'Say it needs a test of its own.',
            asks: false,
            box: '',
          ),
        );
      },
    );

    testWidgets(
      'when Say it needs a test of its own is written in its box as a note, Draft reply clicked and Release notes picked in its Start, '
      'then Release notes has it as a note asking for your reply.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await writeInBox(tester, 'Say it needs a test of its own.');
        await tester.tap(inIssue(find.text(DraftCommentChip.replyLabel)));
        await settle(tester);

        await clickInStart(tester, HarborAsk.releaseNotes.name);

        final note = threadOf(backend).single;
        expect(
          (
            to: backend.issueNotesTo.single.$3,
            words: note.words,
            asks: note.asksDraft,
          ),
          (
            to: HarborAsk.releaseNotes.id,
            words: 'Say it needs a test of its own.',
            asks: true,
          ),
        );
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent, its Start closed with no one picked and Release notes picked in the issue\'s own Start, '
      'then its card still holds its words, no one having the note.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');
        await sendInMargin(tester, 'Which berth hits it?');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        await clickStartInHead(tester);
        await clickInStart(tester, HarborAsk.releaseNotes.name);

        expect(
          (
            card: tester.widget<EditableText>(marginField).controller.text,
            given: backend.issuesGiven.length,
            noted: threadOf(backend).length,
          ),
          (card: 'Which berth hits it?', given: 1, noted: 0),
        );
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent, Release notes picked in its Start and Undo clicked, '
      'then its card holds its words again, on socket path is too long.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');
        await sendInMargin(tester, 'Which berth hits it?');
        await clickInStart(tester, HarborAsk.releaseNotes.name);

        await undoStart(tester);

        expect(
          (
            card: tester.widget<EditableText>(marginField).controller.text,
            on: tester.widget<NewNoteCard>(marginCard).element,
          ),
          (card: 'Which berth hits it?', on: 'socket path is too long'),
        );
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent, Release notes picked in its Start, the margin put away and Undo clicked, '
      'then the margin is back with its card, its words in it.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');
        await sendInMargin(tester, 'Which berth hits it?');
        await clickInStart(tester, HarborAsk.releaseNotes.name);
        await tester.tap(threadsInHead);
        await settle(tester);

        await undoStart(tester);

        expect(
          tester.widget<EditableText>(marginField).controller.text,
          'Which berth hits it?',
        );
      },
    );

    testWidgets(
      'when a note is sent from its box and Release notes picked in its Start, '
      'then the toast with its Undo stands clear of its box (A744).',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await sendNoteInBox(tester, 'Say it needs a test of its own.');

        await clickInStart(tester, HarborAsk.releaseNotes.name);

        final toast = tester.getRect(find.byType(ToastFrame));
        final box = tester.getRect(inIssue(find.byType(IssueBox)));
        expect(toast.overlaps(box.inflate(ToastAtFoot.clear - 1)), isFalse);
      },
    );

    testWidgets(
      'when a note is sent from its box, Release notes picked in its Start and Undo clicked, '
      "then its box holds the note's words again, on Note.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await sendNoteInBox(tester, 'Say it needs a test of its own.');
        await clickInStart(tester, HarborAsk.releaseNotes.name);

        await undoStart(tester);

        expect(boxShows(tester), (
          on: ReviewBox.note,
          words: 'Say it needs a test of its own.',
        ));
      },
    );

    testWidgets(
      'when a note is sent from its box, Release notes picked in its Start, Ask for a log typed in its box and Undo clicked, '
      'then its box holds Ask for a log alone.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await sendNoteInBox(tester, 'Say it needs a test of its own.');
        await clickInStart(tester, HarborAsk.releaseNotes.name);
        await writeInBox(tester, 'Ask for a log');

        await undoStart(tester);

        expect(boxShows(tester).words, 'Ask for a log');
      },
    );

    testWidgets(
      'when a note is sent from its box, and New chat and Start chat clicked in its Start, '
      'then a chat with no role starts with the note (A429; A806).',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await sendNoteInBox(tester, 'Say it needs a test of its own.');
        await clickInStart(tester, 'New chat');

        await clickInStart(tester, 'Start chat');

        expect(
          (
            note: backend.issueStartNotes.single.$3.words,
            role: backend.launched.single.$5,
          ),
          (note: 'Say it needs a test of its own.', role: null),
        );
      },
    );

    testWidgets(
      'when a note is sent from its box, Release notes picked in its Start, Undo clicked and Start clicked in its head, '
      "then Start's sheet holds the issue's own ask.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await sendNoteInBox(tester, 'Say it needs a test of its own.');
        await clickInStart(tester, HarborAsk.releaseNotes.name);
        await undoStart(tester);

        await clickStartInHead(tester);

        expect(askInStart(tester), issueAskOf(number));
      },
    );

    testWidgets(
      'when Ask for a log is typed in its box as a comment and another device moves it to Note, '
      'then its box holds it on Note.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await writeInBox(tester, 'Ask for a log');
        await tester.pump(draftPause);
        await settle(tester);

        await backend.setIssueDraft(
          MadeUp.harbor.id,
          number,
          'Ask for a log',
          note: true,
        );
        await settle(tester);

        expect(boxShows(tester), (on: ReviewBox.note, words: 'Ask for a log'));
      },
    );
  });

  group("Given harbor's #6150 opened in the Issues' place, Release notes on it,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendOn(chat: HarborAsk.releaseNotes.id);
    });

    testWidgets('when it opens, '
        "then its head shows Release notes in Start's place.", (tester) async {
      await openLocalDatabase(tester, backend);

      expect(
        (
          chat: tester
              .widget<IssueChatButton>(
                find.descendant(
                  of: find.byType(IssueBar),
                  matching: find.byType(IssueChatButton),
                ),
              )
              .chat,
          start: find.byType(StartIssueButton).evaluate().length,
        ),
        (chat: HarborAsk.releaseNotes.id, start: 0),
      );
    });

    testWidgets(
      "when a note on socket path is too long is sent, "
      "then the server takes it on quayside's comment's words, Release notes' to answer.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');

        await sendInMargin(tester, 'Which berth hits it?');

        final note = threadOf(backend).single;
        expect(
          (
            path: note.path,
            quoted: note.quoted?.text,
            start: note.quoted?.start,
            given: backend.issueNotesTo.length,
          ),
          (
            path: commentPath,
            quoted: 'socket path is too long',
            start: comment.indexOf('socket path is too long'),
            given: 0,
          ),
        );
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent, '
      'then its thread says it is on those words, and that quayside wrote them.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');

        await sendInMargin(tester, 'Which berth hits it?');

        final on = tester.widget<CardOn>(
          find.descendant(
            of: find.byType(PageMargin),
            matching: find.byType(CardOn),
          ),
        );
        expect(
          (element: on.element, by: on.rest?.split(' · ').first),
          (element: 'socket path is too long', by: 'quayside'),
        );
      },
    );

    testWidgets("when a note on socket path is too long is sent, "
        'then its thread stands in the margin level with those words.', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openLocalDatabase(tester, backend);
      await noteOnWords(tester, 'socket path is too long');
      final words = wordsRectIn(tester, commentText, 'socket path is too long');

      await sendInMargin(tester, 'Which berth hits it?');

      expect(
        tester.getTopLeft(noteCardOn('socket path is too long')).dy,
        moreOrLessEquals(words.top, epsilon: .5),
      );
      semantics.dispose();
    });

    testWidgets(
      'when a note on socket path is too long is sent and the window narrows till its line breaks elsewhere, '
      'then its thread is level with those words still.',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');
        await sendInMargin(tester, 'Which berth hits it?');

        setWindowSize(tester, const Size(1010, 800));
        await settle(tester);

        expect(
          tester.getTopLeft(noteCardOn('socket path is too long')).dy,
          moreOrLessEquals(
            wordsRectIn(tester, commentText, 'socket path is too long').top,
            epsilon: .5,
          ),
        );
        semantics.dispose();
      },
    );

    testWidgets("when quayside's comment is clicked with Ctrl held, "
        "then a new note's card opens on its whole paragraph, as quayside's.", (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      await ctrlClickIssueWords(tester, commentText);

      final on = tester.widget<CardOn>(
        find.descendant(of: marginCard, matching: find.byType(CardOn)),
      );
      expect(
        (element: on.element, by: on.rest),
        (element: comment, by: 'quayside'),
      );
    });

    testWidgets(
      "when Note in its head and then quayside's comment are clicked, "
      "then a new note's card opens on its whole paragraph.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await tester.tap(noteInHead);
        await settle(tester);

        await tester.tapAt(
          tester.getTopLeft(commentText) + const Offset(20, 8),
        );
        await settle(tester);

        final on = tester.widget<CardOn>(
          find.descendant(of: marginCard, matching: find.byType(CardOn)),
        );
        expect(on.element, comment);
      },
    );

    testWidgets('when a note on socket path is too long is sent, '
        'then its thread says nothing of a wait, Release notes having it.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);
      await noteOnWords(tester, 'socket path is too long');

      await sendInMargin(tester, 'Which berth hits it?');

      expect(
        (
          notes: inMargin(find.text('Which berth hits it?')).evaluate().length,
          waits: inMargin(find.textContaining('Queued')).evaluate().length,
        ),
        (notes: 1, waits: 0),
      );
    });

    testWidgets(
      'when Say it needs a test of its own is written in its box and Send note clicked, '
      'then the server takes a note on the whole issue, and no reply waits for Post.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await writeInBox(tester, 'Say it needs a test of its own.');

        await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
        await settle(tester);

        expect(
          (
            path: threadOf(backend).single.path,
            words: threadOf(backend).single.words,
            replies: inIssue(find.byType(IssueReplyCard)).evaluate().length,
          ),
          (
            path: issueNotePath,
            words: 'Say it needs a test of its own.',
            replies: 0,
          ),
        );
      },
    );

    testWidgets(
      'when Say it needs a test of its own is written in its box and Draft reply clicked, '
      'then the server takes it as a note on the whole issue asking for your reply.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await writeInBox(tester, 'Say it needs a test of its own.');

        await tester.tap(inIssue(find.text(DraftCommentChip.replyLabel)));
        await settle(tester);

        final note = threadOf(backend).single;
        expect(
          (path: note.path, words: note.words, asks: note.asksDraft),
          (
            path: issueNotePath,
            words: 'Say it needs a test of its own.',
            asks: true,
          ),
        );
      },
    );

    testWidgets('when Threads in its head is clicked, '
        'then the margin stands beside its box, as beside its talk.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      await tester.tap(threadsInHead);
      await settle(tester);

      final margin = tester.getRect(find.byType(PageMargin));
      final box = tester.getRect(inIssue(find.byType(IssueBox)));
      final talk = tester.getRect(inIssue(find.byType(IssueTalk)));
      expect(
        (
          box: box.right <= margin.left,
          talk: talk.right <= margin.left,
          reaches: margin.bottom >= box.bottom,
        ),
        (box: true, talk: true, reaches: true),
      );
    });

    testWidgets(
      'when Threads in its head is clicked, '
      'then halfway in the margin stands between its place and the end of the window.',
      (tester) async {
        await openLocalDatabase(tester, backend);

        await tester.tap(threadsInHead);
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = tester.getRect(find.byType(PageMargin)).left;
        await settle(tester);

        final rest = tester.getRect(find.byType(PageMargin));
        expect(halfway, inExclusiveRange(rest.left, rest.right));
      },
    );

    testWidgets('when Threads in its head is clicked twice, '
        'then halfway out the talk keeps the width it has beside the margin.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);
      await tester.tap(threadsInHead);
      await settle(tester);
      final beside = tester.getSize(find.byType(IssueTalk)).width;

      await tester.tap(threadsInHead);
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        (
          margins: find.byType(PageMargin).evaluate().length,
          talk: tester.getSize(find.byType(IssueTalk)).width,
        ),
        (margins: 1, talk: beside),
      );
    });

    testWidgets(
      'when the line between its talk and its margin is dragged 20 px right, '
      'then the margin is 20 px narrower, and the talk 20 px wider (L95).',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await tester.tap(threadsInHead);
        await settle(tester);
        final margin = tester.getRect(find.byType(PageMargin));
        final talk = tester.getRect(find.byType(IssueTalk)).width;

        await dragMouse(tester, margin.centerLeft, 20);

        expect(
          tester.getRect(find.byType(PageMargin)).width,
          moreOrLessEquals(margin.width - 20, epsilon: 1e-6),
        );
        expect(
          tester.getRect(find.byType(IssueTalk)).width,
          moreOrLessEquals(talk + 20, epsilon: 1e-6),
        );
      },
    );

    testWidgets(
      'when the window narrows to 1010 px with its threads beside it, '
      "then its box's Note and Comment stand whole before the margin.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await tester.tap(threadsInHead);
        await settle(tester);

        setWindowSize(tester, const Size(1010, 800));
        await settle(tester);

        final comment = tester.getRect(
          find.descendant(
            of: inIssue(find.byType(BoxSwitch)),
            matching: find.text(BoxSwitch.commentLabel),
          ),
        );
        expect(
          comment.right < tester.getRect(find.byType(PageMargin)).left,
          isTrue,
        );
      },
    );

    testWidgets('when it opens, '
        'then its box is on Note, for Release notes (A473).', (tester) async {
      await openLocalDatabase(tester, backend);

      expect(
        tester.widget<BoxSwitch>(inIssue(find.byType(BoxSwitch))).chosen,
        ReviewBox.note,
      );
    });

    testWidgets('when Say it needs a test is typed in its box and you pause, '
        "then the server keeps it as #6150's box's draft.", (tester) async {
      await openLocalDatabase(tester, backend);

      await writeInBox(tester, 'Say it needs a test');
      await tester.pump(draftPause);
      await settle(tester);

      expect(backend.issueDraftsWritten.last, (
        MadeUp.harbor.id,
        number,
        'Say it needs a test',
        true,
      ));
    });

    testWidgets('when another device keeps Ask for a test in its box, '
        'then its box holds Ask for a test.', (tester) async {
      await openLocalDatabase(tester, backend);

      await backend.setIssueDraft(MadeUp.harbor.id, number, 'Ask for a test');
      await settle(tester);

      expect(
        tester.widget<EditableText>(boxField).controller.text,
        'Ask for a test',
      );
    });

    testWidgets(
      'when Say it needs a test is typed in its box and ‹ clicked before the pause ends, '
      "then the server keeps it as #6150's box's draft.",
      (tester) async {
        await openLocalDatabase(tester, backend);

        await writeInBox(tester, 'Say it needs a test');
        await tester.tap(find.byType(BackButtonGhost));
        await tester.pump(draftPause);
        await settle(tester);

        expect(backend.issueDraftsWritten.last, (
          MadeUp.harbor.id,
          number,
          'Say it needs a test',
          true,
        ));
      },
    );

    testWidgets(
      'when a note is sent from its box while the server still keeps its draft, '
      'then the box stays empty once it has.',
      (tester) async {
        final keeping = Completer<void>();
        backend.issueDraftsWait.add(keeping.future);
        await openLocalDatabase(tester, backend);
        await writeInBox(tester, 'Say it needs a test of its own.');
        await tester.pump(draftPause);

        await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
        await tester.pump();
        keeping.complete();
        await settle(tester);

        expect(
          (sent: threadOf(backend).length, box: boxShows(tester).words),
          (sent: 1, box: ''),
        );
      },
    );

    testWidgets('when a note is sent from its box and another typed after it, '
        'then the box holds it on Note (A473).', (tester) async {
      await openLocalDatabase(tester, backend);
      await writeInBox(tester, 'Say it needs a test of its own.');
      await tester.pump(draftPause);
      await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
      await settle(tester);

      await writeInBox(tester, 'And a second one');
      await tester.pump(draftPause);
      await settle(tester);

      expect(boxShows(tester), (on: ReviewBox.note, words: 'And a second one'));
    });

    testWidgets(
      'when your reply is written on its box and Enter pressed, '
      "then it waits on its card, and the server keeps none of it as the box's draft.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.commentLabel);
        await writeInBox(tester, 'A fix is on its way.');
        await tester.pump(draftPause);
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump(draftPause);
        await settle(tester);

        expect(
          (
            kept: backend.issueDraftsWritten.last,
            card: inIssue(find.byType(IssueReplyCard)).evaluate().length,
          ),
          (kept: (MadeUp.harbor.id, number, '', false), card: 1),
        );
      },
    );

    testWidgets(
      'when its box is turned to Comment, your reply written and Post reply clicked, '
      'then GitHub has it, the box empty and on Note again (A804).',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.commentLabel);
        await writeInBox(tester, 'A fix is on its way.');

        await tester.tap(
          find.descendant(
            of: inIssue(find.byType(IssueBox)),
            matching: find.text(PostReplyButton.label),
          ),
        );
        await settle(tester);

        expect(
          (
            posted: [
              for (final (_, _, words) in backend.issueRepliesPosted) words,
            ].join(' / '),
            box: boxShows(tester),
          ),
          (
            posted: 'A fix is on its way.',
            box: (on: ReviewBox.note, words: ''),
          ),
        );
      },
    );

    testWidgets('when it opens, '
        'then its box is one line, with no Send note till you are in it.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      expect(inIssue(find.text(IssueBox.sendNoteLabel)), findsNothing);
    });

    testWidgets('when its box is clicked, '
        'then Cancel, Draft reply and Send note stand under its words.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      await tester.tap(boxField);
      await settle(tester);

      expect(
        [
          for (final label in [
            IssueBox.cancelLabel,
            DraftCommentChip.replyLabel,
            IssueBox.sendNoteLabel,
          ])
            inIssue(find.text(label)).hitTestable().evaluate().length,
        ],
        [1, 1, 1],
      );
    });

    testWidgets('when Say it needs a test of its own is sent from its box, '
        'then its thread stands open in the margin.', (tester) async {
      await openLocalDatabase(tester, backend);

      await sendNoteInBox(tester, 'Say it needs a test of its own.');

      expect(
        inMargin(
          find.textContaining(
            'Say it needs a test of its own.',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      "when a note is sent from its box and the server's answer lost on the way, "
      'then the server holds it once, and the box is empty.',
      (tester) async {
        // A server at the app's build, which takes a send's id once.
        await openLocalDatabase(
          tester,
          backend,
          overrides: builds(backend, app: 1400, server: 1400),
        );
        backend.answersLost.add(Future<void>.value());

        await sendNoteInBox(tester, 'Say it needs a test of its own.');

        expect(
          (sent: threadOf(backend).length, box: boxShows(tester).words),
          (sent: 1, box: ''),
        );
      },
    );

    testWidgets(
      'when a note on socket path is too long is sent and Escape pressed, '
      'then its thread lets go of those words, the margin still beside the issue.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path is too long');
        await sendInMargin(tester, 'Which berth hits it?');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          (
            marks: marksInIssue(tester).length,
            margins: find.byType(PageMargin).evaluate().length,
            issues: find.byType(IssueBar).evaluate().length,
          ),
          (marks: 0, margins: 1, issues: 1),
        );
      },
    );

    testWidgets('when Threads in its head is clicked and Escape pressed, '
        'then the margin goes, the issue still open.', (tester) async {
      await openLocalDatabase(tester, backend);
      await tester.tap(threadsInHead);
      await settle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(
        (
          margins: find.byType(PageMargin).evaluate().length,
          issues: find.byType(IssueBar).evaluate().length,
        ),
        (margins: 0, issues: 1),
      );
    });

    testWidgets('when Threads in its head is clicked and Escape pressed twice, '
        'then the Issues list is back.', (tester) async {
      await openLocalDatabase(tester, backend);
      await tester.tap(threadsInHead);
      await settle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(
        (
          issues: find.byType(IssueBar).evaluate().length,
          rows: issueRow(number).evaluate().length,
        ),
        (issues: 0, rows: 1),
      );
    });

    testWidgets(
      "when Note in its head is clicked, Escape pressed and quayside's comment clicked, "
      "then no card opens, the issue still open.",
      (tester) async {
        await openLocalDatabase(tester, backend);
        await tester.tap(noteInHead);
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await tester.tap(commentText);
        await settle(tester);

        expect(
          (
            cards: marginCard.evaluate().length,
            issues: find.byType(IssueBar).evaluate().length,
          ),
          (cards: 0, issues: 1),
        );
      },
    );

    testWidgets('when Threads in its head is clicked, '
        'then its talk builds nothing as the margin slides in.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      await tester.tap(threadsInHead);
      await tester.pump();
      final builds = await buildsUnder<IssueTalk>(() => settle(tester));

      expect(builds, 0);
    });
  });

  group(
    "Given harbor's #6150 opened in the Issues' place, its notes waiting for Send notes,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = backendOn(chat: HarborAsk.releaseNotes.id);
        final page = await backend.openIssue(MadeUp.harbor.id, number);
        await backend.setPageNotes(page.id, PageNotes.together);
      });

      testWidgets(
        'when a note is sent from its box and Send notes clicked in its head, '
        'then Release notes is given it, and Send notes goes.',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, 'Say it needs a test of its own.');
          await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
          await settle(tester);

          await tester.tap(sendNotes);
          await settle(tester);

          expect(
            (
              given: backend.notesSent.single,
              offers: sendNotes.evaluate().length,
            ),
            (given: FakeBackend.issuePageOf(number), offers: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place, twenty more comments on it and its threads beside it, "
    'when the wheel turns 100 px down over its margin, '
    'then its talk scrolls 100 px down (L95).',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id)
        ..tellIssue(
          MadeUp.harbor.id,
          [
            for (var index = 1; index <= 20; index++)
              IssueComment(
                id: 61600 + index,
                login: 'quayside',
                at: DateTime(2026, 12, 18, 9, index),
                body: 'Another berth it fails on, number $index.',
              ),
          ].fold(
            HarborIssues.localDatabaseGlance.answeredBy(
              HarborAsk.releaseNotes.id,
            ),
            (issue, comment) => issue.commented(comment),
          ),
        );
      await openLocalDatabase(tester, backend);
      await tester.tap(threadsInHead);
      await settle(tester);
      final talk = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(IssueTalk),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      final from = talk.pixels;

      await tester.sendEventToBinding(
        PointerScrollEvent(
          position:
              tester.getRect(find.byType(PageMargin)).bottomCenter -
              const Offset(0, 20),
          scrollDelta: const Offset(0, 100),
        ),
      );
      await settle(tester);

      expect(talk.pixels - from, 100);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place, its connection gone, and On it. typed in its box, "
    'when you click ‹ and the connection is back, '
    "then the server keeps it as #6150's box's draft.",
    (tester) async {
      final backend = cutOffHarbor();
      await openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      backend.goAway();
      await tester.pump(const Duration(seconds: 5));
      await writeInBox(tester, 'On it.');
      await tester.pump(draftPause);

      await tester.tap(find.byType(BackButtonGhost));
      await settle(tester);
      backend.comeBack();
      await deliver(tester);
      await settle(tester);

      expect(backend.issueDraftsWritten, [
        (MadeUp.harbor.id, number, 'On it.', false),
      ]);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place as its connection went, "
    'when the connection is back and a paragraph is Ctrl+clicked, '
    "then a new note's card opens on it (A620).",
    (tester) async {
      final backend = cutOffHarbor();
      await startOnIssues(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await showIssueTab(tester, IssueTab.community);
      backend.goAway();
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(issueRow(number));
      await settle(tester);

      backend.comeBack();
      await deliver(tester);
      await ctrlClickIssueWords(tester, commentText);

      expect(marginCard, findsOneWidget);
    },
  );

  group(
    "Given harbor's #6150 opened in the Issues' place, your reply First answer. waiting on it (A620),",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendReplied('First answer.');
      });

      /// Presses Enter in its box.
      Future<void> enter(WidgetTester tester) async {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets(
        'when Second thought. is written in its box and Enter pressed, '
        'then one reply waits, Second thought. under First answer., a blank line between.',
        (tester) async {
          await openLocalDatabase(tester, backend);

          await writeInBox(tester, 'Second thought.');
          await enter(tester);

          expect(repliesWaiting(tester), ['First answer.\n\nSecond thought.']);
        },
      );

      testWidgets(
        'when Half a comment is written in its box, ✎ clicked on the reply, it is changed to First answer, shorter. and Enter pressed, '
        'then one reply waits, as changed, and its box still holds Half a comment (L727).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, 'Half a comment');
          await editReply(tester);
          await writeInDraft(
            tester,
            inIssue(find.byType(IssueReplyCard)),
            'First answer, shorter.',
          );

          await enter(tester);

          expect(
            (
              waits: repliesWaiting(tester).join('|'),
              box: boxShows(tester).words,
            ),
            (waits: 'First answer, shorter.', box: 'Half a comment'),
          );
        },
      );

      testWidgets(
        'when ✎ is clicked on the reply, its words changed, and the issue left and opened again before Enter is pressed, '
        'then one reply waits, as changed.',
        (tester) async {
          await openLocalDatabase(tester, backend);
          final card = inIssue(find.byType(IssueReplyCard));

          await editReply(tester);
          await writeInDraft(tester, card, 'First answer, shorter.');
          await tester.tap(find.byType(BackButtonGhost));
          await settle(tester);
          await tester.tap(issueRow(number));
          await settle(tester);
          await tester.showKeyboard(draftFieldIn(card));
          await enter(tester);

          expect(repliesWaiting(tester), ['First answer, shorter.']);
        },
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place, Release notes on it, and See this with a picture in its box, on Note, "
    'when its box is turned to Comment, Enter pressed, and it is turned back to Note, '
    'then none waits, its box having said that GitHub takes no pictures from here, and both are still in it (S516; A620).',
    (tester) async {
      await openLocalDatabase(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        overrides: [
          GivenImages(
            files: [
              YourImage(
                name: 'gauge.png',
                bytes: searchScreen(width: 320, height: 160),
              ),
            ],
          ).override,
        ],
      );
      await writeInBox(tester, 'See this');
      await tester.tap(
        find.descendant(
          of: inIssue(find.byType(IssueBox)),
          matching: find.byType(AttachButton),
        ),
      );
      await deliver(tester);
      await settle(tester);

      await turnBoxTo(tester, BoxSwitch.commentLabel);
      await tester.showKeyboard(boxField);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);
      await settle(tester);
      final said = inIssue(
        find.textContaining(wordsAloneOnGitHub),
      ).evaluate().length;
      await turnBoxTo(tester, BoxSwitch.noteLabel);

      expect(
        (
          waiting: repliesWaiting(tester).length,
          words: withoutImageMarks(boxShows(tester).words).trim(),
          pictures: tester
              .widgetList<ImageChip>(inIssue(find.byType(ImageChip)))
              .map((chip) => chip.image.name)
              .join(', '),
          said: said,
        ),
        (waiting: 0, words: 'See this', pictures: 'gauge.png', said: 1),
      );
    },
  );

  group(
    "Given harbor's #6150 opened in the Issues' place, Release notes on it, and See this with gauge.png in its box, on Note,",
    () {
      /// Opens the issue, with a screenshot on the clipboard, writes in its
      /// box and attaches gauge.png.
      Future<void> open(WidgetTester tester) async {
        final screen = searchScreen(width: 320, height: 160);
        await openLocalDatabase(
          tester,
          backendOn(chat: HarborAsk.releaseNotes.id),
          overrides: [
            GivenImages(
              clipboard: screen,
              files: [YourImage(name: 'gauge.png', bytes: screen)],
            ).override,
          ],
        );
        await writeInBox(tester, 'See this');
        await tester.tap(inBox(find.byType(AttachButton)));
        await deliver(tester);
        await settle(tester);
      }

      testWidgets(
        'when its box is turned to Comment, '
        'then gauge.png still shows in it, and the box offers no clip (L735).',
        (tester) async {
          await open(tester);

          await turnBoxTo(tester, BoxSwitch.commentLabel);

          expect(
            (
              images: imagesIn(tester, inIssue(find.byType(IssueBox))),
              clips: inBox(find.byType(AttachButton)).evaluate().length,
            ),
            (images: (waiting: 'gauge.png', said: null), clips: 0),
          );
        },
      );

      testWidgets(
        'when its box is turned to Comment and a screenshot pasted with Ctrl+V, '
        'then the screenshot stays out, and the box says that GitHub takes no images (L735).',
        (tester) async {
          await open(tester);

          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await tester.showKeyboard(boxField);
          await pasteWithCtrlV(tester);
          await settle(tester);

          expect(imagesIn(tester, inIssue(find.byType(IssueBox))), (
            waiting: 'gauge.png',
            said: stayedOut,
          ));
        },
      );

      testWidgets(
        'when its box is turned to Comment, the × of gauge.png clicked and Enter pressed, '
        'then your reply waits with its words alone (L735).',
        (tester) async {
          await open(tester);

          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await tester.tap(
            find.descendant(
              of: inBox(find.byType(ImageChip)),
              matching: findGlyph(Glyphs.x),
            ),
          );
          await settle(tester);
          await tester.showKeyboard(boxField);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);
          await settle(tester);

          expect(
            [for (final reply in repliesWaiting(tester)) reply.trim()],
            ['See this'],
          );
        },
      );
    },
  );

  group("Given harbor's #6150 at a glance by Shift+click, no chat on it,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendOn();
    });

    testWidgets("when its side's Start is clicked, "
        "then Start's sheet opens for #6150.", (tester) async {
      await glanceLocalDatabase(tester, backend);

      await tester.tap(buttonIn(issueGlance, 'Start'));
      await settle(tester);

      expect(startSheet, findsOneWidget);
    });

    testWidgets(
      'when Say it needs a test of its own is sent from its box as a note and Release notes picked in its Start, '
      'then Release notes has it on the whole issue.',
      (tester) async {
        await glanceLocalDatabase(tester, backend);
        await sendNoteInGlance(tester, 'Say it needs a test of its own.');

        await clickInStart(tester, HarborAsk.releaseNotes.name);

        final note = threadOf(backend).single;
        expect(
          (
            to: backend.issueNotesTo.single.$3,
            path: note.path,
            words: note.words,
          ),
          (
            to: HarborAsk.releaseNotes.id,
            path: issueNotePath,
            words: 'Say it needs a test of its own.',
          ),
        );
      },
    );

    testWidgets(
      'when a note is sent from its box, Release notes picked in its Start, Undo clicked and #6150 shown at a glance again, '
      "then its box holds the note's words again.",
      (tester) async {
        await glanceLocalDatabase(tester, backend);
        await sendNoteInGlance(tester, 'Say it needs a test of its own.');
        await clickInStart(tester, HarborAsk.releaseNotes.name);

        await undoStart(tester);
        await shiftClickIssueRow(tester, number);
        await settle(tester);

        expect(
          tester
              .widget<EditableText>(
                find.descendant(
                  of: issueGlance,
                  matching: find.byType(EditableText),
                ),
              )
              .controller
              .text,
          'Say it needs a test of its own.',
        );
      },
    );

    testWidgets(
      'when a note is sent from its box, Release notes picked in its Start, Undo clicked and Start clicked beside #6150 at a glance again, '
      "then Start's sheet holds the issue's own ask.",
      (tester) async {
        await glanceLocalDatabase(tester, backend);
        await sendNoteInGlance(tester, 'Say it needs a test of its own.');
        await clickInStart(tester, HarborAsk.releaseNotes.name);
        await undoStart(tester);
        await shiftClickIssueRow(tester, number);
        await settle(tester);

        await tester.tap(buttonIn(issueGlance, 'Start'));
        await settle(tester);

        expect(askInStart(tester), issueAskOf(number));
      },
    );
  });

  testWidgets(
    "Given harbor's #6150 at a glance by Shift+click, Release notes on it, "
    'when Say it needs a test of its own is sent from its box as a note, '
    'then the server takes it on the whole issue.',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id);
      await glanceLocalDatabase(tester, backend);

      await sendNoteInGlance(tester, 'Say it needs a test of its own.');

      final note = threadOf(backend).single;
      expect(
        (path: note.path, words: note.words),
        (path: issueNotePath, words: 'Say it needs a test of its own.'),
      );
    },
  );

  group(
    "Given harbor's #6150 with Release notes on it, quayside's comment saying cache three times after a link whose address says it too,",
    () {
      const body =
          'See [the guide](https://harbor.example/docs/guides/berths/windows/sockets/paths/cache) first.\n\n'
          'The cache fails on start. The cache fails on stop. The cache fails on resume.';
      late FakeBackend backend;

      setUp(() {
        backend = backendSaying(body, chat: HarborAsk.releaseNotes.id);
      });

      testWidgets(
        'when a note on its second cache is sent, '
        "then the server takes it on that one, where the comment's Markdown has it.",
        (tester) async {
          await openLocalDatabase(tester, backend);
          await noteOnWords(
            tester,
            'cache',
            text: inIssue(
              find.textContaining('The cache fails', findRichText: true),
            ),
            after: 1,
          );

          await sendInMargin(tester, 'Why here?');

          final quoted = threadOf(backend).single.quoted!;
          expect(
            body.substring(quoted.start),
            'cache fails on stop. The cache fails on resume.',
          );
        },
      );

      testWidgets('when a note on its second cache is sent, '
          'then the second is the one marked.', (tester) async {
        await openLocalDatabase(tester, backend);
        final fails = inIssue(
          find.textContaining('The cache fails', findRichText: true),
        );
        await noteOnWords(tester, 'cache', text: fails, after: 1);

        await sendInMargin(tester, 'Why here?');

        final second = wordsRectIn(tester, fails, 'cache', after: 1);
        expect(second.contains(marksInIssue(tester).single.center), isTrue);
      });
    },
  );

  testWidgets(
    "Given harbor's #6150 with Release notes on it, quayside's comment ending in one word of 65,000 letters, "
    'when a note on the words before it is sent, '
    'then those words are marked, in a moment.',
    (tester) async {
      final body = 'The cache fails on start.\n\n${'a' * 65000}';
      final backend = backendSaying(body, chat: HarborAsk.releaseNotes.id);
      await openLocalDatabase(tester, backend);
      final fails = inIssue(
        find.textContaining('The cache fails', findRichText: true),
      );
      await noteOnWords(tester, 'cache', text: fails);
      final clock = Stopwatch()..start();

      await sendInMargin(tester, 'Why here?');

      final took = clock.elapsed;
      final words = wordsRectIn(tester, fails, 'cache');
      expect(
        (words.contains(marksInIssue(tester).single.center), took < aMoment),
        (true, true),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 with Release notes on it, quayside's comment ending in 65,000 opening brackets, "
    'when a note on the words before them is sent, '
    'then those words are marked, in a moment.',
    (tester) async {
      final body = 'The cache fails on start.\n\n${'[' * 65000}';
      final backend = backendSaying(body, chat: HarborAsk.releaseNotes.id);
      await openLocalDatabase(tester, backend);
      final fails = inIssue(
        find.textContaining('The cache fails', findRichText: true),
      );
      await noteOnWords(tester, 'cache', text: fails);
      final clock = Stopwatch()..start();

      await sendInMargin(tester, 'Why here?');

      final took = clock.elapsed;
      final words = wordsRectIn(tester, fails, 'cache');
      expect(
        (words.contains(marksInIssue(tester).single.center), took < aMoment),
        (true, true),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 with Release notes on it, quayside's comment saying cache in an image, in a link's address and in code, then in its last words, "
    'when a note on its last cache is sent, '
    "then the server takes it there, where the comment's Markdown has it.",
    (tester) async {
      const body =
          'See ![the cache](https://harbor.example/cache.png), '
          '[its log](https://harbor.example/cache) and `cache.clear()`: '
          'the cache fails.';
      final backend = backendSaying(body, chat: HarborAsk.releaseNotes.id);
      await openLocalDatabase(tester, backend);
      await noteOnWords(
        tester,
        'cache',
        text: inIssue(find.textContaining('its log', findRichText: true)),
        after: 2,
      );

      await sendInMargin(tester, 'Why here?');

      final quoted = threadOf(backend).single.quoted!;
      expect(body.substring(quoted.start), 'cache fails.');
    },
  );

  testWidgets(
    "Given harbor's #6150 with Release notes on it, quayside's comment saying cache in a template's comment, an image's tag and a summary, which aren't drawn, then in its last line, "
    'when a note on its cache is sent, '
    "then the server takes it in the last line, where the comment's Markdown has it.",
    (tester) async {
      const body =
          '<!-- Say what the cache does here -->\n\n'
          '<img alt="the cache" src="https://harbor.example/cache.png">\n\n'
          '<details><summary>The cache log</summary>\n\n'
          'all fine\n\n'
          '</details>\n\n'
          'The cache fails on start.';
      final backend = backendSaying(body, chat: HarborAsk.releaseNotes.id);
      await openLocalDatabase(tester, backend);
      await noteOnWords(
        tester,
        'cache',
        text: inIssue(
          find.textContaining('fails on start', findRichText: true),
        ),
      );

      await sendInMargin(tester, 'Why here?');

      final quoted = threadOf(backend).single.quoted!;
      expect(body.substring(quoted.start), 'cache fails on start.');
    },
  );

  testWidgets(
    "Given harbor's #6150 with Release notes on it, quayside's comment holding a tag among its words that says cache too, which shows nothing (L772), "
    'when a note on its last cache is sent, '
    "then the server takes it on that one, where the comment's Markdown has it.",
    (tester) async {
      const body =
          'Its <b class="cache">cache</b> is cold, and the cache fails.';
      final backend = backendSaying(body, chat: HarborAsk.releaseNotes.id);
      await openLocalDatabase(tester, backend);
      await noteOnWords(
        tester,
        'cache',
        text: inIssue(find.textContaining('is cold', findRichText: true)),
        after: 1,
      );

      await sendInMargin(tester, 'Why here?');

      final quoted = threadOf(backend).single.quoted!;
      expect(body.substring(quoted.start), 'cache fails.');
    },
  );

  group(
    "Given harbor's #6150 with Release notes on it, quayside's comment linking the guide, and Note on in its head,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendSaying(
          'Read [the guide](https://harbor.example/guide) now.',
          chat: HarborAsk.releaseNotes.id,
        );
      });

      Future<Offset> openedOnNote(WidgetTester tester) async {
        await openLocalDatabase(
          tester,
          backend,
          // Where a link would open, beside the issue.
          overrides: [pageWebProvider.overrideWithValue(siteWeb())],
        );
        await tester.tap(noteInHead);
        await settle(tester);
        return wordsRectIn(
          tester,
          inIssue(find.textContaining('Read', findRichText: true)),
          'the guide',
        ).center;
      }

      testWidgets('when the guide is clicked, '
          "then a new note's card opens on its paragraph, and no link.", (
        tester,
      ) async {
        final guide = await openedOnNote(tester);

        await tester.tapAt(guide);
        await settle(tester);

        expect(
          (
            on: tester.widget<NewNoteCard>(marginCard).element,
            pages: find.byType(WebPagePane).evaluate().length,
          ),
          (on: 'Read the guide now.', pages: 0),
        );
      });

      testWidgets('when the guide is right-clicked, '
          'then no card opens.', (tester) async {
        final guide = await openedOnNote(tester);

        await rightClickAt(tester, guide);

        expect(marginCard, findsNothing);
      });
    },
  );

  group(
    "Given harbor reading harbor-dev/harbor, the source of your fork harbor-owner/harbor, and its #6150 opened in the Issues' place, no chat on it,",
    () {
      late FakeBackend backend;

      Project harborOn(String reads) => harborForked(
        source: 'harbor-dev/harbor',
        fork: 'harbor-owner/harbor',
        ghDefault: 'harbor-dev/harbor',
        reads: reads,
      );

      setUp(() {
        backend = backendOn();
        tellHarbor(backend, harborOn('harbor-dev/harbor'));
      });

      testWidgets(
        'when On it. is typed in its box and harbor told to read harbor-owner/harbor before the pause ends, '
        "then the server keeps none of it for that one's #6150 (S673).",
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, 'On it.');

          tellHarbor(backend, harborOn('harbor-owner/harbor'));
          await deliver(tester);
          await tester.pump(draftPause);
          await settle(tester);

          expect(backend.issueDraftsWritten, isEmpty);
        },
      );

      testWidgets(
        'when On it. is typed in its box, harbor told to read harbor-owner/harbor and then harbor-dev/harbor again, and #6150 opened there, '
        'then its box holds On it. again (S673).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, 'On it.');

          tellHarbor(backend, harborOn('harbor-owner/harbor'));
          await deliver(tester);
          await settle(tester);
          tellHarbor(backend, harborOn('harbor-dev/harbor'));
          await deliver(tester);
          await settle(tester);
          await tester.tap(issueRow(number));
          await settle(tester);

          expect(boxShows(tester).words, 'On it.');
        },
      );
    },
  );
}
