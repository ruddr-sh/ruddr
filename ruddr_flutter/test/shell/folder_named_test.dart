import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/github_words.dart'
    show NamesYourFolder, homeFolderIn;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueReplyCard, PostReplyButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/folder_named.dart';
import '../support/issue_threads.dart';
import '../support/keys.dart' show shownTip;
import '../support/motion.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_cards.dart' show writeIn;
import 'notes_test.dart' show noteCard;
import 'post_issue_test.dart' show fieldOf, openNotes, openPost;
import 'review_github_comment_test.dart' show switchTo;
import 'review_github_threads_test.dart' show gitHubCard, openGitHubThread;
import 'review_notes_test.dart' show ctrlClick, line42, newNote;

// Before you post on GitHub, each place that posts says when its words name
// a folder on your computer (L649): over its buttons, stopping nothing, and
// gone as you mend them. The phone's are in test/phone/folder_named_test.dart.

/// The summary's words, on Post review's sheet.
Finder get summary => inPostSheet(find.byType(EditableText));

/// The new note's words.
Finder get newWords =>
    find.descendant(of: newNote, matching: find.byType(EditableText));

/// Writes [words] in Post review's summary, and waits out what that moves.
Future<void> writeSummary(WidgetTester tester, String words) async {
  await tester.enterText(summary, words);
  await settle(tester);
}

void main() {
  readsSemantics();

  group('Given your home folder is /home/you,', () {
    const homes = ['/home/you'];

    test('when words name two files in it, '
        'then the first is read, up to the mark that ends its sentence.', () {
      expect(
        homeFolderIn(
          'It logs to (/home/you/code/a.log), not /home/you/b.log.',
          homes,
        ),
        '/home/you/code/a.log',
      );
    });

    test('when words name it by itself at their end, '
        'then it is read.', () {
      expect(homeFolderIn('It is in /home/you.', homes), '/home/you');
    });

    test('when words link to a file in it, '
        'then its path is read.', () {
      expect(
        homeFolderIn('[log](file:///home/you/a.log)', homes),
        '/home/you/a.log',
      );
    });

    test("when words quote a compiler's -I flag with a folder in it, "
        "then the folder's path is read.", () {
      expect(
        homeFolderIn('gcc -I/home/you/include -c a.c', homes),
        '/home/you/include',
      );
    });

    test("when words quote a compiler's -isystem flag with a folder in it, "
        "then the folder's path is read.", () {
      expect(
        homeFolderIn('"-isystem/home/you/sdk/include",', homes),
        '/home/you/sdk/include',
      );
    });

    test("when words quote a linker's -L flag, passed on after a comma, "
        "then its folder's path is read.", () {
      expect(
        homeFolderIn('cc a.o -Wl,-L/home/you/lib -lz', homes),
        '/home/you/lib',
      );
    });

    test('when words quote --sysroot= with a folder in it, '
        "then the folder's path is read.", () {
      expect(
        homeFolderIn('clang --sysroot=/home/you/sdk a.c', homes),
        '/home/you/sdk',
      );
    });

    test('when words quote a list of folders, one in it after a colon, '
        'then its path is read.', () {
      expect(
        homeFolderIn('PATH is /usr/bin:/home/you/bin', homes),
        '/home/you/bin',
      );
    });

    test('when words quote a flag with one after a comma, '
        'then its path is read.', () {
      expect(
        homeFolderIn('cc a.o -Wl,-rpath,/home/you/lib', homes),
        '/home/you/lib',
      );
    });

    test('when words quote a line that a diff removed, a file in it, '
        'then its path is read.', () {
      expect(
        homeFolderIn('@@ -1 +1 @@\n-/home/you/a.log\n+a.log', homes),
        '/home/you/a.log',
      );
    });

    test('when words name a folder inside one whose name ends in a dash, '
        'then none is read.', () {
      expect(homeFolderIn('It is in /srv/old-/home/you/a', homes), isNull);
    });

    test('when words link to a file in it by its computer, '
        'then its path is read.', () {
      expect(
        homeFolderIn('[log](file://localhost/home/you/a.log)', homes),
        '/home/you/a.log',
      );
    });

    test(r'when words name a file in it under \\wsl.localhost, '
        "then its path is read whole, WSL's name too.", () {
      expect(
        homeFolderIn(r'It is in \\wsl.localhost\Ubuntu\home\you\a.txt.', homes),
        r'\\wsl.localhost\Ubuntu\home\you\a.txt',
      );
    });

    test(r'when words name a file in it under \\wsl$, '
        "then its path is read whole, WSL's name too.", () {
      expect(
        homeFolderIn(r'It is in \\wsl$\Ubuntu-24.04\home\you\a.txt', homes),
        r'\\wsl$\Ubuntu-24.04\home\you\a.txt',
      );
    });

    test(
      r"when words quote a program's text under \\wsl.localhost, its backslashes doubled, "
      'then its path is read whole.',
      () {
        expect(
          homeFolderIn(
            r'{"path": "\\\\wsl.localhost\\Ubuntu\\home\\you\\a.txt"}',
            homes,
          ),
          r'\\\\wsl.localhost\\Ubuntu\\home\\you\\a.txt',
        );
      },
    );

    test('when words link to a file in it as Windows reaches WSL, '
        'then its path is read.', () {
      expect(
        homeFolderIn('file://wsl.localhost/Ubuntu/home/you/a.txt', homes),
        '//wsl.localhost/Ubuntu/home/you/a.txt',
      );
    });

    test(
      "when words name other folders of WSL's and another computer's that hold its name, "
      'then none is read.',
      () {
        expect(
          homeFolderIn(
            r'See \\wsl$\Ubuntu\home\younger\a, \\wsl$\Ubuntu\backup\home\you and \\nas\old\home\you.',
            homes,
          ),
          isNull,
        );
      },
    );

    test('when words name folders with a hyphen that hold its name, '
        'then none is read.', () {
      expect(
        homeFolderIn(
          'See /srv/old-disk/home/you, /srv/-disk/home/you and old-I/home/you.',
          homes,
        ),
        isNull,
      );
    });

    test('when words name ~/code, '
        'then none is read, as it names nobody.', () {
      expect(homeFolderIn('It is in ~/code/harbor.', homes), isNull);
    });

    test('when words name paths outside it that hold its name, '
        'then none is read.', () {
      expect(
        homeFolderIn(
          'See /home/younger/a, /backup/home/you/a and https://a.dev/home/you.',
          homes,
        ),
        isNull,
      );
    });

    test('when words hold a file picked with # in it, '
        'then none is read, as GitHub gets it by its name.', () {
      expect(
        homeFolderIn(
          'See #/home/you/a.dart and #"/home/you/sea charts/b.md".',
          homes,
        ),
        isNull,
      );
    });
  });

  group(
    r'Given your home folder is /home/you, and C:\Users\you two on the Windows beside it,',
    () {
      const homes = ['/home/you', r'C:\Users\you two', '/mnt/c/Users/you two'];

      test('when words name a file there as Windows writes it, '
          'then its path is read whole, its space too.', () {
        expect(
          homeFolderIn(r'It is in C:\Users\you two\logs\a.txt.', homes),
          r'C:\Users\you two\logs\a.txt',
        );
      });

      test("when words quote a compiler's -I flag with a folder there, "
          "then the folder's path is read.", () {
        expect(
          homeFolderIn(r'cl "-IC:\Users\you two\include" a.c', homes),
          r'C:\Users\you two\include',
        );
      });

      test('when words name it in small letters and with slashes, '
          'then its path is read as it is written.', () {
        expect(
          homeFolderIn('It is in c:/users/you two/a.txt', homes),
          'c:/users/you two/a.txt',
        );
      });

      test('when words name a file there as WSL reaches it, '
          'then its path is read.', () {
        expect(
          homeFolderIn('It is in /mnt/c/Users/you two/a.txt', homes),
          '/mnt/c/Users/you two/a.txt',
        );
      });

      test("when words quote a program's text, its backslashes doubled, "
          'then its path is read.', () {
        expect(
          homeFolderIn(r'{"path": "C:\\Users\\you two\\a.txt"}', homes),
          r'C:\\Users\\you two\\a.txt',
        );
      });
    },
  );

  group("Given PR #212's review, no words of Post's sheet naming a folder,", () {
    late FakeBackend backend;

    setUp(() => backend = reviewSending());

    Future<void> open(WidgetTester tester) async {
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewExpanded(tester);
      await openPostSheet(tester);
    }

    testWidgets('when /home/you/code/harbor is written in its summary, '
        'then a line says so under the summary, over Post review.', (
      tester,
    ) async {
      await open(tester);

      await writeSummary(tester, 'It runs in /home/you/code/harbor now.');

      final line = tester.getRect(folderLine);
      expect(
        (
          read: folderLinesRead(tester).join(),
          under: line.top >= tester.getBottomLeft(summary).dy,
          over: line.bottom <= tester.getTopLeft(postOnSheet).dy,
        ),
        (
          read: 'This names a folder on your PC: /home/you/code/harbor',
          under: true,
          over: true,
        ),
      );
    });

    testWidgets(
      'when ~/code/harbor and /srv/harbor are written in its summary, '
      'then no line stands.',
      (tester) async {
        await open(tester);

        await writeSummary(
          tester,
          'It moved from ~/code/harbor to /srv/harbor.',
        );

        expect(folderLinesRead(tester), isEmpty);
      },
    );

    testWidgets(
      'when a file of your home folder is picked with # in its summary, '
      'then no line stands.',
      (tester) async {
        holdFile(backend, Projects.kestrel, 'lib/greeting.dart');
        await open(tester);

        await typeIn(tester, summary, 'See #greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(
          (
            picks: picksIn(tester, summary).join(),
            lines: folderLinesRead(tester).join(),
          ),
          (picks: 'lib/greeting.dart', lines: ''),
        );
      },
    );

    testWidgets('when a folder is written in its summary, then mended, '
        'then no line stands.', (tester) async {
      await open(tester);
      await writeSummary(tester, 'It runs in /home/you/code/harbor.');

      await writeSummary(tester, 'It runs in harbor.');

      expect(folderLinesRead(tester), isEmpty);
    });

    testWidgets(
      'when a folder is written in its summary and Post review clicked, '
      'then the review is posted, once, as you wrote it.',
      (tester) async {
        await open(tester);
        await writeSummary(tester, 'It runs in /home/you/code/harbor.');

        await tester.tap(postOnSheet);
        await letPageSettle(tester);

        expect(
          [for (final post in backend.reviewsPosted) post.summary],
          ['It runs in /home/you/code/harbor.'],
        );
      },
    );

    testWidgets(
      "when a path longer than the line is written, and the pointer rests on the line, "
      'then the line stands on one row and its tip reads the path whole.',
      (tester) async {
        final path = '/home/you/${'code/' * 30}harbor';
        await open(tester);
        await writeSummary(tester, 'Short: /home/you/a');
        final row = tester.getSize(folderLine).height;
        await writeSummary(tester, 'It runs in $path');

        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(folderLine));
        await settle(tester);

        expect(
          (
            oneRow: tester.getSize(folderLine).height == row,
            tip: find
                .descendant(
                  of: shownTip,
                  matching: find.text(path, findRichText: true),
                )
                .evaluate()
                .length,
          ),
          (oneRow: true, tip: 1),
        );
      },
    );

    testWidgets('when a folder is written in its summary, '
        'then midway the line stands partly open.', (tester) async {
      await open(tester);

      await tester.enterText(summary, '/home/you/a');
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getSize(find.byType(NamesYourFolder)).height;
      await settle(tester);
      final whole = tester.getSize(find.byType(NamesYourFolder)).height;

      expect(
        (opens: midway > 0, stillOpening: midway < whole),
        (opens: true, stillOpening: true),
      );
    });

    testWidgets('when a folder is written in its summary, then mended, '
        'then midway the line still stands, partly folded.', (tester) async {
      await open(tester);
      await writeSummary(tester, '/home/you/a');
      final whole = tester.getSize(find.byType(NamesYourFolder)).height;

      await tester.enterText(summary, 'a');
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getSize(find.byType(NamesYourFolder)).height;
      await settle(tester);

      expect(
        (stands: midway > 0, folds: midway < whole),
        (stands: true, folds: true),
      );
    });

    testWidgets('when a folder is written in its summary, in reduced motion, '
        'then the line stands whole in one frame.', (tester) async {
      setReducedMotion(tester);
      await open(tester);

      await tester.enterText(summary, '/home/you/a');
      await tester.pump();
      final first = tester.getSize(find.byType(NamesYourFolder)).height;
      await settle(tester);

      expect(
        (first > 0, tester.getSize(find.byType(NamesYourFolder)).height),
        (true, first),
      );
    });
  });

  testWidgets(
    "Given PR #212's review, its agent's comment on lines naming /home/you/code/a.log and its reply another, "
    'when Post review is clicked, '
    "then its sheet's line names the comment's alone.",
    (tester) async {
      final backend = reviewSending(
        comment: 'It fails in /home/you/code/a.log.',
        reply: 'As /home/you/code/b.log says.',
      );
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewExpanded(tester);

      await openPostSheet(tester);

      expect(folderLinesRead(tester), [
        'This names a folder on your PC: /home/you/code/a.log',
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review, its agent's reply in a thread on GitHub naming /home/you/code/b.log, "
    'when Post review is clicked, '
    'then its sheet says so.',
    (tester) async {
      final backend = reviewSending(reply: 'As /home/you/code/b.log says.');
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewExpanded(tester);

      await openPostSheet(tester);

      expect(folderLinesRead(tester), [
        'This names a folder on your PC: /home/you/code/b.log',
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review, its agent's draft of your summary naming /home/you/code/c.log, "
    'when Post review is clicked, '
    'then its sheet says so.',
    (tester) async {
      final backend = reviewSending(summary: 'All in /home/you/code/c.log.');
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewExpanded(tester);

      await openPostSheet(tester);

      expect(folderLinesRead(tester), [
        'This names a folder on your PC: /home/you/code/c.log',
      ]);
    },
  );

  group(
    "Given PR #212's review open on a new note at line 42, its box on Comment,",
    () {
      Future<void> comment(WidgetTester tester) async {
        await startWithReview(tester, PullReview.backend(), frame: FakeFrame());
        await openReviewOnFile(tester, 'picker.dart');
        await ctrlClick(tester, line42);
        await switchTo(tester, newNote, BoxSwitch.commentLabel);
      }

      testWidgets('when /home/you/code/a.log is written in it, '
          'then a line says so over Add single comment.', (tester) async {
        await comment(tester);

        await tester.enterText(newWords, 'As /home/you/code/a.log says');
        await letFootOpen(tester);

        expect(
          (
            read: folderLinesRead(tester).join(),
            over:
                tester.getBottomLeft(folderLine).dy <=
                tester.getTopLeft(find.text('Add single comment')).dy,
          ),
          (
            read: 'This names a folder on your PC: /home/you/code/a.log',
            over: true,
          ),
        );
      });

      testWidgets(
        'when /home/you/code/a.log is written in it and the box turned to Note, '
        'then no line stands, as your agent reads it here.',
        (tester) async {
          await comment(tester);
          await tester.enterText(newWords, 'As /home/you/code/a.log says');
          await letFootOpen(tester);

          await switchTo(tester, newNote, BoxSwitch.noteLabel);

          expect(folderLinesRead(tester), isEmpty);
        },
      );
    },
  );

  testWidgets("Given tvaldez's thread on GitHub open in PR #212's review, "
      'when /home/you/code/a.log is written in its box, '
      'then a line says so.', (tester) async {
    await startWithReview(tester, PullReview.backend(), frame: FakeFrame());
    await openReviewOnFile(tester, 'picker.dart');
    await openGitHubThread(tester);

    await writeIn(tester, gitHubCard, 'As /home/you/code/a.log says');

    expect(folderLinesRead(tester), [
      'This names a folder on your PC: /home/you/code/a.log',
    ]);
  });

  testWidgets("Given harbor's issue #6150 opened, its box on Comment, "
      'when /home/you/code/a.log is written in it, '
      'then a line says so over Post reply.', (tester) async {
    await openLocalDatabase(tester, backendOn());
    await turnBoxTo(tester, BoxSwitch.commentLabel);

    await writeInBox(tester, 'As /home/you/code/a.log says');

    expect(
      (
        read: folderLinesRead(tester).join(),
        over:
            tester.getBottomLeft(folderLine).dy <=
            tester.getTopLeft(inIssue(find.text(PostReplyButton.label))).dy,
      ),
      (
        read: 'This names a folder on your PC: /home/you/code/a.log',
        over: true,
      ),
    );
  });

  testWidgets(
    "Given harbor's issue #6150 opened, Release notes' draft of your reply naming /home/you/code/a.log, "
    'when it opens, '
    'then its card says so over Post reply (A804).',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id)
        ..draftIssueReply(
          MadeUp.harbor.id,
          number,
          'As /home/you/code/a.log says.',
          by: HarborAsk.releaseNotes.id,
        );

      await openLocalDatabase(tester, backend);

      expect(
        (
          read: folderLinesRead(tester).join(),
          over:
              tester.getBottomLeft(folderLine).dy <=
              tester
                  .getTopLeft(
                    find.descendant(
                      of: inIssue(find.byType(IssueReplyCard)),
                      matching: find.text(PostReplyButton.label),
                    ),
                  )
                  .dy,
        ),
        (
          read: 'This names a folder on your PC: /home/you/code/a.log',
          over: true,
        ),
      );
    },
  );

  group(
    "Given kestrel's note 'Fix it' saying where it logs, /home/you/code/a.log,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = noteOnGitHub(
          Projects.kestrel,
          title: 'Fix it',
          text: 'It logs to /home/you/code/a.log.',
        ),
      );

      testWidgets('when its Post as an issue is clicked, '
          'then the sheet says so.', (tester) async {
        await openNotes(tester, backend);

        await openPost(tester, noteCard('Fix it'));

        expect(folderLinesRead(tester), [
          'This names a folder on your PC: /home/you/code/a.log',
        ]);
      });

      testWidgets(
        "when its Post as an issue is clicked and the sheet's title names /home/you/code/b, "
        "then the line names the title's.",
        (tester) async {
          await openNotes(tester, backend);
          await openPost(tester, noteCard('Fix it'));

          await tester.enterText(fieldOf('Title'), 'Fix /home/you/code/b');
          await settle(tester);

          expect(folderLinesRead(tester), [
            'This names a folder on your PC: /home/you/code/b',
          ]);
        },
      );

      testWidgets(
        "when its Post as an issue is clicked and the sheet's text mended, "
        'then no line stands.',
        (tester) async {
          await openNotes(tester, backend);
          await openPost(tester, noteCard('Fix it'));

          await tester.enterText(fieldOf('Text'), 'It logs to a.log.');
          await settle(tester);

          expect(folderLinesRead(tester), isEmpty);
        },
      );
    },
  );
}
