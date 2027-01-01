import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show projectGitHubProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxPreview, BoxSwitch, PendingReply, PostedComment, PreviewToggle;

import '../support/drafts_in_place.dart' show replyDraftedReading;
import '../support/fixtures.dart';
import '../support/github_tags.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart' show startOnIssues;
import '../support/motion.dart';
import '../support/pages.dart'
    show letPageOpen, letPageSettle, siteWeb, startWithPage;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_comment.dart' show pullBox, writeInPullBox;
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show conversation, openConversation;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/shortcuts.dart' show typeIn;
import '../support/thread_cards.dart' show writeIn;
import '../support/unposted.dart';
import '../support/way_back.dart' show desktopShows;
import 'github_words_test.dart' show preview;
import 'review_github_comment_test.dart' show switchTo;
import 'review_github_threads_test.dart' show gitHubCard, openGitHubThread;
import 'review_notes_test.dart' show ctrlClick, line42, newNote;
import 'review_outdated_test.dart' show showThreads;

// GitHub's words show none of their tags (L772; github.md, *GitHub's words*;
// design page 162's table): each is drawn as the Markdown that says the same, in
// an issue, at a glance too, a pull request's Conversation and a comment on a
// line. So are your words and your agent's for GitHub before they go, in Preview
// and as a draft, and in the card that asks before a reply goes. What folds on GitHub folds here, and stays as you left it. An
// agent's words, and yours to one, keep their tags. How the words are read is ruddr_client's
// github_tags_test; the phone's are test/phone's.

void main() {
  readsSemantics();

  testWidgets(
    'Given #6150 whose post raises one word and lowers another, '
    'when it opens, '
    'then the one stands over the words around it, and the other under them.',
    (tester) async {
      final backend = backendOfIssue('H<sub>2</sub>O, 10<sup>3</sup> litres');

      await openLocalDatabase(tester, backend);

      double middle(Finder words) => tester.getCenter(words).dy;
      final around = middle(find.textContaining('litres', findRichText: true));
      expect(
        (
          raised: middle(inIssue(drawn('3'))) < around,
          lowered: middle(inIssue(drawn('2'))) > around,
        ),
        (raised: true, lowered: true),
      );
    },
  );

  testWidgets("Given #6150 whose post raises a link to #6158, "
      'when the link is clicked, '
      'then #6158 opens.', (tester) async {
    final backend = backendOfIssue(
      'As said there<sup>[1](https://github.com/harbor-dev/harbor/issues/6158)'
      '</sup>.',
    )..tellIssue(MadeUp.harbor.id, grpcGlance);
    await openLocalDatabase(tester, backend);

    await tester.tap(inIssue(drawn('1')));
    await settle(tester);

    expect(
      tester
          .widget<IssueHeadline>(inIssue(find.byType(IssueHeadline)))
          .issue
          ?.number,
      grpcGlance.number,
    );
  });

  testWidgets('Given #6150 whose post names two keys, '
      'when it opens, '
      "then each is drawn as one of Ruddr's own.", (tester) async {
    final backend = backendOfIssue('Press <kbd>Ctrl</kbd> <kbd>K</kbd>');

    await openLocalDatabase(tester, backend);

    expect(keysDrawn(tester), ['Ctrl', 'K']);
  });

  testWidgets('Given #6150 whose post breaks a line by its tag, '
      'when it opens, '
      'then its words stand on two lines.', (tester) async {
    final backend = backendOfIssue('High at nine.<br>Low at three.');

    await openLocalDatabase(tester, backend);

    expect(postDrawn(tester), ['High at nine.\nLow at three.']);
  });

  testWidgets(
    'Given #6150 whose post says bold, italic, code, struck words, a link and a heading by their tags, '
    'when it opens, '
    'then each is drawn as the Markdown that says the same.',
    (tester) async {
      final backend = backendOfIssue(
        '<h3>Tides</h3>\n\n'
        '<b>bold</b>, <i>italic</i>, <code>code</code>, <del>struck</del>, '
        '<a href="https://example.com/tides">a link</a>',
      );

      await openLocalDatabase(tester, backend);

      expect(postDrawn(tester), [
        '<b>Tides</b>',
        '<b>bold</b>, <i>italic</i>, <code>code</code>, <s>struck</s>, '
            '<u>a link</u>',
      ]);
    },
  );

  testWidgets('Given #6150 whose post holds a list and a table by their tags, '
      'when it opens, '
      'then its items stand after their marks, and its cells each apart.', (
    tester,
  ) async {
    final backend = backendOfIssue(
      '<ul><li>High at nine</li><li>Low at three</li></ul>\n\n'
      '<table><tr><th>Berth</th><th>Key</th></tr>'
      '<tr><td>4</td><td><kbd>B</kbd></td></tr></table>',
    );

    await openLocalDatabase(tester, backend);

    expect(postDrawn(tester), [
      '•',
      'High at nine',
      '•',
      'Low at three',
      'Berth',
      'Key',
      '4',
      'B',
    ]);
  });

  testWidgets(
    "Given #6150 whose post holds a template's comment and words in the middle of a div, "
    'when it opens, '
    'then the words alone are drawn.',
    (tester) async {
      final backend = backendOfIssue(
        '<!-- Say what you expected -->\n\n'
        '<div align="center">The tide chart</div>',
      );

      await openLocalDatabase(tester, backend);

      expect(postDrawn(tester), ['The tide chart']);
    },
  );

  testWidgets('Given #6150 whose post never closes its bold, '
      'when it opens, '
      'then the bold ends with its paragraph.', (tester) async {
    final backend = backendOfIssue('High <b>at nine.\n\nLow at three.');

    await openLocalDatabase(tester, backend);

    expect(postDrawn(tester), ['High <b>at nine.</b>', 'Low at three.']);
  });

  testWidgets(
    "Given #6150 whose post has a tag in code, and List<String>, which is none of GitHub's, "
    'when it opens, '
    'then both stand as written.',
    (tester) async {
      final backend = backendOfIssue(
        'Use `<sup>` in a List<String> of stations.',
      );

      await openLocalDatabase(tester, backend);

      expect(postDrawn(tester), [
        'Use <code><sup></code> in a List<String> of stations.',
      ]);
    },
  );

  group(
    'Given #6150 opened, its post holding a fold, What the log says, with another in it, Its times,',
    () {
      const post =
          'The chart stays blank.\n\n'
          '<details><summary>What the log says</summary>\n\n'
          'It waits for the **next** sync.\n\n'
          '<details><summary>Its times</summary>\n\n'
          '| Sync | Took |\n|---|---|\n| 1 | 1.8 s |\n\n'
          '</details>\n\n</details>\n\nThat is all.';
      late FakeBackend backend;

      setUp(
        () => backend = backendOfIssue(
          post,
          comments: ['Which sync?', 'The first.'],
        ),
      );

      testWidgets('when nothing is pressed, '
          'then the fold shows its name alone.', (tester) async {
        await openLocalDatabase(tester, backend);

        expect(postDrawn(tester), [
          'The chart stays blank.',
          'What the log says',
          'That is all.',
        ]);
      });

      testWidgets('when What the log says is pressed, '
          'then its words show under it, with the other fold by its name.', (
        tester,
      ) async {
        await openLocalDatabase(tester, backend);

        await pressFold(tester, 'What the log says');

        expect(postDrawn(tester), [
          'The chart stays blank.',
          'What the log says',
          'It waits for the <b>next</b> sync.',
          'Its times',
          'That is all.',
        ]);
      });

      testWidgets('when both folds are pressed, '
          'then the table in the inner one shows.', (tester) async {
        await openLocalDatabase(tester, backend);

        await pressFold(tester, 'What the log says');
        await pressFold(tester, 'Its times');

        expect(postDrawn(tester), [
          'The chart stays blank.',
          'What the log says',
          'It waits for the <b>next</b> sync.',
          'Its times',
          'Sync',
          'Took',
          '1',
          '1.8 s',
          'That is all.',
        ]);
      });

      testWidgets('when What the log says is pressed twice, '
          'then it shows its name alone again.', (tester) async {
        await openLocalDatabase(tester, backend);

        await pressFold(tester, 'What the log says');
        await pressFold(tester, 'What the log says');

        expect(postDrawn(tester), [
          'The chart stays blank.',
          'What the log says',
          'That is all.',
        ]);
      });

      testWidgets('when What the log says is pressed, then a comment comes, '
          'then it stays open, its name where it was.', (tester) async {
        await openLocalDatabase(tester, backend);
        await pressFold(tester, 'What the log says');
        final before = tester.getTopLeft(drawn('What the log says'));

        await saysNow(
          tester,
          backend,
          post,
          comments: ['Which sync?', 'The first.', 'Same here.'],
        );

        expect(
          (
            at: tester.getTopLeft(drawn('What the log says')),
            open: postDrawn(
              tester,
            ).contains('It waits for the <b>next</b> sync.'),
          ),
          (at: before, open: true),
        );
      });
    },
  );

  testWidgets('Given #6150 whose post holds a fold written open, '
      'when it opens, '
      'then what the fold holds shows.', (tester) async {
    final backend = backendOfIssue(
      '<details open><summary>Its log</summary>\n\nAll quiet.\n\n</details>',
    );

    await openLocalDatabase(tester, backend);

    expect(postDrawn(tester), ['Its log', 'All quiet.']);
  });

  testWidgets(
    'Given #6150 opened with twenty comments after its post, the fold in its post pressed open, '
    'when you scroll to its foot and back, '
    'then the fold is open still.',
    (tester) async {
      await openLocalDatabase(
        tester,
        backendOfIssue(
          '<details><summary>Its log</summary>\n\nAll quiet.\n\n</details>',
          comments: [for (var at = 1; at <= 20; at++) 'Comment $at.\n\nMore.'],
        ),
      );
      await pressFold(tester, 'Its log');
      final talk = tester
          .state<ScrollableState>(inIssue(find.byType(Scrollable)).first)
          .position;

      talk.jumpTo(talk.maxScrollExtent);
      await settle(tester);
      talk.jumpTo(0);
      await settle(tester);

      expect(postDrawn(tester), ['Its log', 'All quiet.']);
    },
  );

  testWidgets(
    'Given #6150 opened at its foot, its last comment holding a fold, '
    'when the fold is pressed, '
    'then its name stays where it was pressed.',
    (tester) async {
      await openLocalDatabase(
        tester,
        backendOfIssue(
          'The chart stays blank.',
          comments: [
            for (var at = 1; at <= 20; at++) 'Comment $at.\n\nMore.',
            '<details><summary>Its log</summary>\n\n'
                '${'All quiet.\n\n' * 8}</details>',
          ],
        ),
      );
      final talk = tester
          .state<ScrollableState>(inIssue(find.byType(Scrollable)).first)
          .position;
      talk.jumpTo(talk.maxScrollExtent);
      await settle(tester);
      final before = tester.getTopLeft(drawn('Its log'));

      await pressFold(tester, 'Its log');

      expect(tester.getTopLeft(drawn('Its log')), before);
    },
  );

  testWidgets(
    'Given #6150 opened at its foot, its last comment holding a fold, Its log, over another, Its times, just pressed open, '
    'when Its log is pressed while Its times still opens, '
    'then its name stays where it was pressed.',
    (tester) async {
      await openLocalDatabase(
        tester,
        backendOfIssue(
          'The chart stays blank.',
          comments: [
            for (var at = 1; at <= 20; at++) 'Comment $at.\n\nMore.',
            '<details><summary>Its log</summary>\n\n'
                '${'All quiet.\n\n' * 8}</details>\n\n'
                '<details><summary>Its times</summary>\n\n'
                '${'At noon.\n\n' * 8}</details>',
          ],
        ),
      );
      final talk = tester
          .state<ScrollableState>(inIssue(find.byType(Scrollable)).first)
          .position;
      talk.jumpTo(talk.maxScrollExtent);
      await settle(tester);
      final before = tester.getTopLeft(drawn('Its log'));
      await tester.tap(drawn('Its times'));
      await tester.pump();
      await tester.pump(midMotion);

      await pressFold(tester, 'Its log');

      expect(
        (
          at: tester.getTopLeft(drawn('Its log')),
          open: find.text('At noon.', findRichText: true).evaluate().isNotEmpty,
        ),
        (at: before, open: true),
      );
    },
  );

  testWidgets(
    'Given #6150 opened, two of its comments saying the same, a fold in each, '
    "when the first one's is pressed, "
    "then the other's stays folded.",
    (tester) async {
      const comment =
          '<details><summary>Its log</summary>\n\nAll quiet.\n\n</details>';
      await openLocalDatabase(
        tester,
        backendOfIssue('The chart stays blank.', comments: [comment, comment]),
      );

      await tester.tap(drawn('Its log').first);
      await settle(tester);

      expect(
        (
          folds: drawn('Its log').evaluate().length,
          open: drawn('All quiet.').evaluate().length,
        ),
        (folds: 2, open: 1),
      );
    },
  );

  group("Given #6150 opened, its post holding a fold in a table's cell,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendOfIssue(
        '<table><tr><th>On</th><th>Says</th></tr><tr><td>Linux</td><td>Failed '
        '<details><summary>Its log</summary>\n\n```\nno depths\n```\n\n'
        '</details></td></tr></table>',
      );
    });

    testWidgets('when it shows, then the fold is closed under its name.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      expect(postDrawn(tester).map((words) => words.trim()), [
        'On',
        'Says',
        'Linux',
        'Failed',
        'Its log',
      ]);
    });

    testWidgets('when the fold is pressed, then what it holds shows.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend);

      await pressFold(tester, 'Its log');

      expect(
        inIssue(find.textContaining('no depths', findRichText: true)),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    "Given PR #212's review, tvaldez's comment on the picker's lines holding a fold in a table's cell, "
    'when the thread is opened on the lines and the fold pressed, '
    'then what it holds shows.',
    (tester) async {
      await startWithReview(
        tester,
        backendOfPull(
          description: 'Holds the models.',
          comments: [
            '<table><tr><th>On</th></tr><tr><td>Linux '
                '<details><summary>Its log</summary>\n\nno depths\n\n'
                '</details></td></tr></table>',
          ],
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');

      await openGitHubThread(tester);
      await pressFold(tester, 'Its log');

      expect(drawn('no depths'), findsOneWidget);
    },
  );

  testWidgets(
    'Given #6150 opened with Release notes on it, its post opening a comment that never closes before the socket path, then asking of it again, '
    'when you note the socket path in the question, '
    'then the note is on it where it starts in what was written.',
    (tester) async {
      const post = 'Mind <!-- the socket path\n\nIs the socket path too long?';
      final backend = backendOfIssue(post);
      backend.tellIssue(
        MadeUp.harbor.id,
        issueOf(post).answeredBy(HarborAsk.releaseNotes.id),
      );
      await openLocalDatabase(tester, backend);

      await noteOnWords(
        tester,
        'the socket path',
        text: inIssue(find.textContaining('too long', findRichText: true)),
      );
      await sendInMargin(tester, 'Which one?');

      expect(
        threadOf(backend).single.quoted?.start,
        post.lastIndexOf('the socket path'),
      );
    },
  );

  testWidgets(
    "Given #6150 opened with Release notes on it, its post saying the socket path in a comment of its source, then in bold in a div, then in words, "
    "when you note the socket path's words in the div, "
    'then the note is on them where they start in what was written.',
    (tester) async {
      const post =
          '<!-- the socket path -->\n\n'
          '<div align="center">Mind <b>the socket path</b>.</div>\n\n'
          'Is the socket path too long?';
      final backend = backendOfIssue(post);
      backend.tellIssue(
        MadeUp.harbor.id,
        issueOf(post).answeredBy(HarborAsk.releaseNotes.id),
      );
      await openLocalDatabase(tester, backend);

      await noteOnWords(
        tester,
        'the socket path',
        text: inIssue(find.textContaining('Mind', findRichText: true)),
      );
      await sendInMargin(tester, 'Which one?');

      expect(
        threadOf(backend).single.quoted?.start,
        post.indexOf('the socket path', post.indexOf('Mind')),
      );
    },
  );

  testWidgets(
    "Given #6150 opened, and your note on its comment answered by Release notes, <kbd>K</kbd> in its words, "
    'when the answer shows, '
    'then its tags stand as it wrote them.',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id);
      await openLocalDatabase(tester, backend);
      await noteOnWords(tester, 'socket path is too long');
      await sendInMargin(tester, 'Which key?');

      backend.replyInPageNote(
        FakeBackend.issuePageOf(number),
        'n1',
        'Write it as <kbd>K</kbd>.',
      );
      await settle(tester);

      expect(
        inMargin(
          find.textContaining('Write it as <kbd>K</kbd>.', findRichText: true),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given #6150 whose post names a key and holds a fold, '
      'when it opens at a glance, '
      'then none of its tags shows there.', (tester) async {
    final backend = backendOfIssue(
      'Press <kbd>R</kbd>.\n\n'
      '<details><summary>Its log</summary>\n\nAll quiet.\n\n</details>',
    );

    await glanceLocalDatabase(tester, backend);

    expect(postDrawn(tester), ['Press R.', 'Its log']);
  });

  group(
    "Given PR #212's review, its description raising a word, and tvaldez's comments on the picker's lines, one with keys and one with a fold,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendOfPull(
          description: 'Holds 10<sup>3</sup> models.<!-- a template -->',
          review: 'Two things.',
          comments: [
            'Why does <kbd>Esc</kbd> return?',
            '<details><summary>Its log</summary>\n\nAll quiet.\n\n</details>',
          ],
        );
      });

      testWidgets('when its Conversation opens, '
          'then none of their tags shows in it.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(
          readIn(tester, conversation),
          allOf(
            contains('Holds 10 models.'),
            contains('Why does Esc return?'),
            isNot(contains('<')),
          ),
        );
      });

      testWidgets("when tvaldez's thread is opened on the lines, "
          'then none of their tags shows in it.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        await openGitHubThread(tester);

        final read = readIn(tester, gitHubCard);
        expect(
          (
            comment: read.contains('Why does  return?'),
            fold: read.contains('Its log'),
            tag: read.contains('<'),
          ),
          (comment: true, fold: true, tag: false),
        );
      });

      testWidgets("when the review's Threads opens, "
          "then the thread's row says the comment's words with no tag.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await showThreads(tester);

        expect(
          find.textContaining(
            'tvaldez: Why does Esc return?',
            findRichText: true,
          ),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given PR #212's Conversation scrolled past the head of tvaldez's long review, a fold at its end over their comment on the picker's lines, "
    'when the fold is pressed, '
    'then its name stays where it was pressed.',
    (tester) async {
      await startWithReview(
        tester,
        backendOfPull(
          description: 'The picker keeps the model you pick.',
          review:
              '${'One of many words.\n\n' * 40}'
              '<details><summary>Its log</summary>\n\n'
              '${'All quiet.\n\n' * 6}</details>',
          comments: ['Why return when the model is picked already?'],
        ),
      );
      await openReviewExpanded(tester);
      await openConversation(tester);
      final talk = tester
          .state<ScrollableState>(
            find
                .descendant(of: conversation, matching: find.byType(Scrollable))
                .first,
          )
          .position;
      talk.jumpTo(talk.maxScrollExtent - 40);
      await settle(tester);
      final before = tester.getTopLeft(drawn('Its log'));

      await pressFold(tester, 'Its log');

      expect(tester.getTopLeft(drawn('Its log')), before);
    },
  );

  group(
    "Given PR #212's review open on a new note at line 42, reading that <kbd>Esc</kbd> returns,",
    () {
      Future<void> writeOn(WidgetTester tester, String side) async {
        await startWithReview(tester, PullReview.backend());
        await openReviewOnFile(tester, 'picker.dart');
        await ctrlClick(tester, line42);
        await switchTo(tester, newNote, side);
        await typeIn(
          tester,
          find.descendant(of: newNote, matching: find.byType(EditableText)),
          'Here <kbd>Esc</kbd> returns.',
        );
      }

      testWidgets('when its box is on Comment and Preview is clicked, '
          'then the preview draws the key, as GitHub will.', (tester) async {
        await writeOn(tester, BoxSwitch.commentLabel);

        await preview(tester);

        expect(
          (
            read: readIn(tester, find.byType(BoxPreview)),
            keys: keysDrawn(tester).join(', '),
          ),
          (read: 'Here  returns.\nEsc', keys: 'Esc'),
        );
      });

      testWidgets('when its box is on Note and Preview is clicked, '
          'then the preview keeps its tags, as your agent gets them.', (
        tester,
      ) async {
        await writeOn(tester, BoxSwitch.noteLabel);

        await preview(tester);

        expect(
          readIn(tester, find.byType(BoxPreview)),
          'Here <kbd>Esc</kbd> returns.',
        );
      });
    },
  );

  testWidgets(
    "Given PR #212's review, its agent's draft in tvaldez's thread saying that <kbd>Esc</kbd> returns, "
    'when the thread is opened on the lines, '
    'then the draft draws the key, as GitHub will.',
    (tester) async {
      await startWithReview(
        tester,
        replyDraftedReading('Here <kbd>Esc</kbd> returns.'),
      );
      await openReviewOnFile(tester, 'picker.dart');

      await openGitHubThread(tester);

      expect(
        readIn(tester, find.byType(PendingReply)),
        allOf(contains('Here  returns.\nEsc'), isNot(contains('<'))),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, your reply in tvaldez's thread saying that <kbd>Esc</kbd> returns, sent by Post review and not read back yet, "
    'when the thread is opened on the lines, '
    'then the reply draws the key, as GitHub does.',
    (tester) async {
      final at = DateTime(2026, 11, 23, 11);
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: at,
              id: 'n4',
              note: 'n4',
              words: '',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
            PageEntry(
              kind: PageEntryKind.draft,
              at: at,
              id: 'n5',
              note: 'n4',
              words: 'Here <kbd>Esc</kbd> returns.',
              byYou: true,
            ),
            PageEntry(
              kind: PageEntryKind.posted,
              at: at,
              note: 'n4',
              sent: 'n5',
              github: 502,
            ),
          ],
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');

      await openGitHubThread(tester);

      expect(
        readIn(tester, find.byType(PostedComment)),
        allOf(contains('Here  returns.\nEsc'), isNot(contains('<'))),
      );
    },
  );

  group(
    "Given PR #212 of acme/rocket-sled's review, its project on GitHub at tide-dev/kestrel,",
    () {
      Future<void> startOnFork(WidgetTester tester) => startWithPage(
        tester,
        PullReview.backend(),
        siteWeb(),
        overrides: [
          projectGitHubProvider.overrideWith((ref, _) => 'tide-dev/kestrel'),
        ],
      );

      Future<void> previewsIn(WidgetTester tester, Finder box) async {
        await tester.tap(
          find.descendant(
            of: box,
            matching: find.bySemanticsLabel(PreviewToggle.label),
          ),
        );
        await letPageSettle(tester);
      }

      Future<void> clicksNine(WidgetTester tester) async {
        await tester.tapOnText(find.textRange.ofSubstring('#9'));
        await letPageOpen(tester);
      }

      testWidgets(
        "when a comment for its Conversation says #9, and #9 is clicked in its Preview, "
        "then acme/rocket-sled's opens.",
        (tester) async {
          await startOnFork(tester);
          await openReviewExpanded(tester);
          await openConversation(tester);
          await writeInPullBox(tester, 'As #9 says.');
          await previewsIn(tester, pullBox);

          await clicksNine(tester);

          expect(
            desktopShows(tester),
            contains('https://github.com/acme/rocket-sled/issues/9'),
          );
        },
      );

      testWidgets(
        'when a comment on its line 42 says #9, and #9 is clicked in its Preview, '
        "then acme/rocket-sled's opens.",
        (tester) async {
          await startOnFork(tester);
          await openReviewOnFile(tester, 'picker.dart');
          await ctrlClick(tester, line42);
          await switchTo(tester, newNote, BoxSwitch.commentLabel);
          await typeIn(
            tester,
            find.descendant(of: newNote, matching: find.byType(EditableText)),
            'As #9 says.',
          );
          await previewsIn(tester, newNote);

          await clicksNine(tester);

          expect(
            desktopShows(tester),
            contains('https://github.com/acme/rocket-sled/issues/9'),
          );
        },
      );

      testWidgets(
        "when a reply in tvaldez's thread says #9, and #9 is clicked in its Preview, "
        "then acme/rocket-sled's opens.",
        (tester) async {
          await startOnFork(tester);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await writeIn(tester, gitHubCard, 'As #9 says.');
          await previewsIn(tester, gitHubCard);

          await clicksNine(tester);

          expect(
            desktopShows(tester),
            contains('https://github.com/acme/rocket-sled/issues/9'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given your reply to #5921 under Unposted, saying that <kbd>Esc</kbd> returns, "
    'when its Post reply… is clicked, '
    'then the card that asks draws the key, as GitHub will (L778).',
    (tester) async {
      final backend = HarborUnposted.backend();
      await backend.replyToIssue(
        MadeUp.harbor.id,
        5921,
        'Here <kbd>Esc</kbd> returns.',
      );
      await startOnIssues(tester, backend);
      await chooseTab(tester, 'Unposted');

      await clickInHover(tester, 5921, 'Post reply…');

      expect(
        readIn(tester, find.byType(PostReplySheet)),
        allOf(contains('Here  returns.\nEsc'), isNot(contains('<'))),
      );
    },
  );
}
