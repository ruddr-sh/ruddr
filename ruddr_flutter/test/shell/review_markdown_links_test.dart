import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewCommit, ReviewSource;

import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart' show GitHubPlainText;

import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show inMenuToast;
import '../support/file_links.dart' show docOnScreen;
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/fixtures.dart' show Projects;
import '../support/issue_linked.dart';
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// The links of a Markdown file's page in a review (A706; review.md, *A Markdown
// file reads as its page*): one to a file of the repository opens it here, at
// the heading it names, one outside the review in Files, and any other as a
// site, an issue of the project's too (A753). The phone's are in test/phone/review_markdown_links_test.dart.

const _restore = 'docs/restore.md';
const _keys = 'docs/keys.md';

/// docs/backups.md, whose line 3 links docs/restore.md's heading Before you
/// start by the words the guide, and docs/keys.md by the words the keys.
const _toBoth =
    '# Backups\n\nRead [the guide](./restore.md#before-you-start) and [the keys](./keys.md).\n';

/// docs/backups.md, whose line 3 links [address] by the words the guide.
MarkdownText _linking(String address) => (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n',
  now: '# Backups\n\nRead [the guide]($address) first.\n',
);

/// docs/restore.md, its heading Before you start under 40 paragraphs.
final _far = '${copiesText(40)}\n## Before you start\n\nStop the server.\n';
final MarkdownText _farRestore = (
  path: _restore,
  from: null,
  was: null,
  now: _far,
);

/// docs/restore.md, short, its heading Before you start on line 5.
const _short = '# Restore\n\nTwo steps.\n\n## Before you start\n';

/// What the side panel shows of the site and the issue a link leads to.
({String? web, int? issue}) _siteAndIssue(WidgetTester tester) {
  final panel = containerOf(tester).read(sidePanelProvider);
  return (web: panel.webShown?.toString(), issue: panel.issueShown?.number);
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's review given the window, docs/backups.md linking docs/restore.md's heading Before you start, far down that file, which the review changes too,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            markdownReview(
                _linking('./restore.md#before-you-start'),
                others: [_farRestore],
              )
              ..reviewLinksGiven[(
                BackupsPage.path,
                './restore.md#before-you-start',
              )] = (
                path: _restore,
                heading: 'before-you-start',
                text: _far,
              ),
      );

      testWidgets('when the link is clicked, '
          'then the code stands at that heading.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tapOnPage(tester, 'the guide');
        await letPageSettle(tester);

        expect(
          pageBlock('Before you start').hitTestable().evaluate().length,
          1,
        );
      });

      testWidgets(
        'when the link is Ctrl+clicked, '
        'then a new note opens on its line, and nothing is asked of the link.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tapOnPage(tester, 'the guide');
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            (
              note: find.text('On “backups.md 3”').evaluate().length,
              asked: backend.reviewLinksAsked.join('\n'),
            ),
            (note: 1, asked: ''),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md linking docs/restore.md by the words the guide and docs/keys.md by the words the keys, the server slow to say where the guide leads, "
    'when the guide is clicked, then the keys, and the server answers for the guide last, '
    'then the code stands at docs/keys.md, which was clicked last.',
    (tester) async {
      final backend = markdownReview(
        (path: BackupsPage.path, from: null, was: '# Backups\n', now: _toBoth),
        others: [
          (path: _keys, from: null, was: null, now: '# Keys\n\nKeep one.\n'),
          _farRestore,
        ],
      );
      final guide = Completer<void>();
      backend
        ..reviewLinksHeld['./restore.md#before-you-start'] = guide.future
        ..reviewLinksGiven[(
          BackupsPage.path,
          './restore.md#before-you-start',
        )] = (
          path: _restore,
          heading: 'before-you-start',
          text: _far,
        )
        ..reviewLinksGiven[(BackupsPage.path, './keys.md')] = (
          path: _keys,
          heading: null,
          text: null,
        );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the guide');
      await tapOnPage(tester, 'the keys');
      guide.complete();
      await letPageSettle(tester);

      expect(
        (
          keys: pageBlock('Keep one.').hitTestable().evaluate().length,
          guide: pageBlock('Before you start').hitTestable().evaluate().length,
        ),
        (keys: 1, guide: 0),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the first line of docs/backups.md changed, which links its own heading Before you start, folded far under it, "
    'when the link is clicked, '
    'then the page stands at that heading, unfolded, the server asked nothing.',
    (tester) async {
      final backend = markdownReview((
        path: BackupsPage.path,
        from: null,
        was: 'Read this.\n\n$_far',
        now: 'Read [the guide](#before-you-start) first.\n\n$_far',
      ));
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the guide');
      // Its fold opens, then the code goes to it.
      await letPageSettle(tester);

      expect(
        (
          inSight: pageBlock(
            'Before you start',
          ).hitTestable().evaluate().length,
          asked: backend.reviewLinksAsked.join('\n'),
        ),
        (inSight: 1, asked: ''),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md linking a heading on line 5 of docs/restore.md, which the review doesn't change, "
    'when the link is clicked, '
    'then docs/restore.md opens in Files, at that line.',
    (tester) async {
      final backend = markdownReview(
        _linking('./restore.md#before-you-start'),
        folder: ReviewPage.folder,
        beside: const {_restore: _short},
      );
      backend.reviewLinksGiven[(
        BackupsPage.path,
        './restore.md#before-you-start',
      )] = (
        path: _restore,
        heading: 'before-you-start',
        text: _short,
      );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the guide');

      final app = containerOf(tester);
      final files = app.read(sidePanelProvider).namedShown;
      final place = files == null ? null : app.read(filesPlaceProvider(files));
      expect(
        (worktree: place?.worktree, file: place?.file, line: place?.line),
        (worktree: ReviewPage.folder, file: _restore, line: 5),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md linking a heading on line 5 of docs/restore.md, which stands in a worktree of kestrel's, "
    'when the link is clicked, '
    'then docs/restore.md reads as its page in Files (A731).',
    (tester) async {
      final backend =
          markdownReview(
              _linking('./restore.md#before-you-start'),
              folder: ReviewPage.folder,
              beside: const {_restore: _short},
            )
            ..tellWorktrees(Projects.kestrel.id, CodeFiles.worktrees)
            ..reviewLinksGiven[(
              BackupsPage.path,
              './restore.md#before-you-start',
            )] = (
              path: _restore,
              heading: 'before-you-start',
              text: _short,
            );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the guide');
      await letPageSettle(tester);

      expect(docOnScreen(tester), 'restore.md');
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md linking ../concepts/models, which its repository doesn't have,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview(_linking('../concepts/models#sizes')),
      );

      testWidgets('when the link is clicked, '
          "then the toast says models isn't in this repository.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tapOnPage(tester, 'the guide');

        expect(
          inMenuToast(
            find.text("models isn't in this repository"),
          ).evaluate().length,
          1,
        );
      });

      testWidgets("when the link is clicked and the server can't look, "
          "then the toast says models couldn't be opened, and why.", (
        tester,
      ) async {
        backend.reviewLinksFail = const Refused('Git is busy. Try again.');
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tapOnPage(tester, 'the guide');

        expect(
          (
            what: inMenuToast(
              find.text("Couldn't open models"),
            ).evaluate().length,
            why: inMenuToast(
              find.text('Git is busy. Try again.'),
            ).evaluate().length,
          ),
          (what: 1, why: 1),
        );
      });
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md linking a page on the web, "
    'when the link is clicked, '
    'then that page opens in the panel, the server asked nothing of it.',
    (tester) async {
      final backend = markdownReview(_linking('https://example.com/guide'));
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the guide');

      expect(
        (
          web: '${containerOf(tester).read(sidePanelProvider).webShown}',
          asked: backend.reviewLinksAsked.join('\n'),
        ),
        (web: 'https://example.com/guide', asked: ''),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, kestrel on GitHub at tide-dev/kestrel, docs/backups.md linking its #12, "
    'when the link is clicked, '
    "then the issue opens in the review's place (A770).",
    (tester) async {
      final backend = markdownReview(_linking('$kestrelsIssue'))
        ..projects = [kestrelOnGitHub]
        ..tellIssue(kestrelOnGitHub.id, kestrelsTwelve);
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the guide');

      expect(_siteAndIssue(tester), (web: null, issue: 12));
    },
  );

  testWidgets(
    "Given kestrel's review given the window, kestrel on GitHub at tide-dev/kestrel, docs/backups.md linking its #12, which is none of its issues nor of its open pull requests, "
    'when the link is clicked, '
    'then its page on GitHub opens as a site (A770).',
    (tester) async {
      final backend = markdownReview(_linking('$kestrelsIssue'))
        ..projects = [kestrelOnGitHub];
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the guide');

      expect(_siteAndIssue(tester), (web: '$kestrelsIssue', issue: null));
    },
  );

  testWidgets(
    "Given kestrel's review given the window, kestrel on GitHub at tide-dev/kestrel, docs/backups.md linking its #12 and its own heading After, on a server slow to say what #12 is, "
    "when #12's link is clicked, then the heading's, and the server answers, "
    'then the review stands there, no issue over it (A770).',
    (tester) async {
      final answers = Completer<void>();
      final backend =
          markdownReview((
              path: BackupsPage.path,
              from: null,
              was: '# Backups\n',
              now:
                  '# Backups\n\nRead [the issue]($kestrelsIssue), then [the rest](#after).\n\n'
                  '## After\n\nStop the server.\n',
            ))
            ..projects = [kestrelOnGitHub]
            ..tellIssue(kestrelOnGitHub.id, kestrelsTwelve)
            ..issueOpensAfter = answers.future;
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the issue');
      await tapOnPage(tester, 'the rest');
      answers.complete();
      await letPageSettle(tester);

      expect(
        (shows: _siteAndIssue(tester), asked: backend.issuesOpened.length),
        (shows: (web: null, issue: null), asked: 1),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a paragraph of docs/backups.md that linked ./old.md rewritten whole, "
    'when the link of the paragraph that went is clicked, '
    'then it is looked for as the repository was at the base.',
    (tester) async {
      final backend = markdownReview((
        path: BackupsPage.path,
        from: null,
        was:
            '# Backups\n\nCopy the database by hand, as [the manual](./old.md) says.\n',
        now: '# Backups\n\nRun kestrel restore.\n',
      ));
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'the manual');

      expect(backend.reviewLinksAsked, [
        '${BackupsPage.path} ./old.md ${ReviewPage.base}',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with an address to mail as a link, "
    'when its paragraph is read, '
    'then those words are drawn as the ones around them, with no line under them.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_linking('mailto:hello@example.com')),
        size: wideWindow,
      );

      await openReviewExpanded(tester);

      expect(underlinedOnBlock(tester, 'Read the guide first.'), isEmpty);
    },
  );

  testWidgets(
    "Given History given the window, kestrel on GitHub at tide-dev/kestrel, the review's second commit writing docs/backups.md, which links its #12, "
    'when docs/backups.md is clicked in its files and then the link, '
    "then the issue opens in the review's place (A770).",
    (tester) async {
      final backend =
          historyOfBackups(
              '# Backups\n\nRead [the guide]($kestrelsIssue) first.\n',
            )
            ..projects = [kestrelOnGitHub]
            ..tellIssue(kestrelOnGitHub.id, kestrelsTwelve);
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await letPageSettle(tester);

      expect(_siteAndIssue(tester), (web: null, issue: 12));
    },
  );

  testWidgets(
    "Given History given the window, the review's second commit writing docs/backups.md, which links docs/restore.md's heading Before you start, and docs/restore.md, that heading far down it, "
    'when docs/backups.md is clicked in its files and then the link, '
    'then docs/restore.md stands open under its row at that heading, looked for at the commit.',
    (tester) async {
      final backend = historyOfBackups(
        '# Backups\n\nRead [the guide](./restore.md#before-you-start) first.\n',
        others: {_restore: _far},
      );
      backend.reviewLinksGiven[(
        BackupsPage.path,
        './restore.md#before-you-start',
      )] = (
        path: _restore,
        heading: 'before-you-start',
        text: _far,
      );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await letPageSettle(tester);

      expect(
        (
          inSight: pageBlock(
            'Before you start',
          ).hitTestable().evaluate().length,
          asked: backend.reviewLinksAsked.join('\n'),
        ),
        (
          inSight: 1,
          asked:
              '${BackupsPage.path} ./restore.md#before-you-start ${ReviewPage.second}',
        ),
      );
    },
  );

  testWidgets(
    "Given History given the window with the system's animations off, the review's second commit writing docs/backups.md, which links docs/restore.md's heading Before you start, and changing the first line of docs/restore.md, that heading folded far under it, "
    'when docs/backups.md is clicked in its files and then the link, '
    'then docs/restore.md stands open under its row at that heading, unfolded.',
    (tester) async {
      setReducedMotion(tester);
      final backend = historyOfBackups(
        '# Backups\n\nRead [the guide](./restore.md#before-you-start) first.\n',
        changed: {
          _restore: (was: 'Stop first.\n\n$_far', now: 'Read this.\n\n$_far'),
        },
      );
      backend.reviewLinksGiven[(
        BackupsPage.path,
        './restore.md#before-you-start',
      )] = (
        path: _restore,
        heading: 'before-you-start',
        text: 'Read this.\n\n$_far',
      );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await letPageSettle(tester);

      expect(pageBlock('Before you start').hitTestable().evaluate().length, 1);
    },
  );

  testWidgets(
    "Given History given the window, the review's second commit writing docs/backups.md, which links docs/restore.md's heading Before you start, and docs/keys.md, the server slow to say where the link leads, "
    'when docs/backups.md is clicked in its files, then the link, then docs/keys.md, and the server answers, '
    'then docs/keys.md stays open, and docs/restore.md does not open.',
    (tester) async {
      final backend = historyOfBackups(
        '# Backups\n\nRead [the guide](./restore.md#before-you-start) first.\n',
        others: {_keys: '# Keys\n\nKeep one.\n', _restore: _far},
      );
      final guide = Completer<void>();
      backend
        ..reviewLinksHeld['./restore.md#before-you-start'] = guide.future
        ..reviewLinksGiven[(
          BackupsPage.path,
          './restore.md#before-you-start',
        )] = (
          path: _restore,
          heading: 'before-you-start',
          text: _far,
        );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await tester.tap(historyFileRow(_keys));
      await letPageSettle(tester);
      guide.complete();
      await letPageSettle(tester);

      expect(
        (
          keys: pageBlock('Keep one.').hitTestable().evaluate().length,
          guide: pageBlock('Before you start').evaluate().length,
        ),
        (keys: 1, guide: 0),
      );
    },
  );

  testWidgets(
    "Given History given the window, the review's second commit writing docs/backups.md, which links docs/restore.md's heading Before you start, and docs/keys.md, the server slow to say where the link leads, "
    'when docs/backups.md is clicked in its files, then the link, then docs/keys.md, then docs/backups.md again, and the server answers, '
    'then docs/backups.md stays open, and docs/restore.md does not open.',
    (tester) async {
      final backend = historyOfBackups(
        '# Backups\n\nRead [the guide](./restore.md#before-you-start) first.\n',
        others: {_keys: '# Keys\n\nKeep one.\n', _restore: _far},
      );
      final guide = Completer<void>();
      backend
        ..reviewLinksHeld['./restore.md#before-you-start'] = guide.future
        ..reviewLinksGiven[(
          BackupsPage.path,
          './restore.md#before-you-start',
        )] = (
          path: _restore,
          heading: 'before-you-start',
          text: _far,
        );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await tester.tap(historyFileRow(_keys));
      await letPageSettle(tester);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);
      guide.complete();
      await letPageSettle(tester);

      expect(
        (
          backups: pageBlock(
            'Read the guide first.',
          ).hitTestable().evaluate().length,
          guide: pageBlock('Before you start').evaluate().length,
        ),
        (backups: 1, guide: 0),
      );
    },
  );

  testWidgets(
    "Given History given the window, a commit writing docs/backups.md, which links docs/restore.md's heading Before you start, and that heading renamed Stop the server first since, far down a file the commit does not change, "
    'when docs/backups.md is clicked in its files and then the link, '
    'then docs/restore.md opens in the review at the heading as it is now.',
    (tester) async {
      const linking =
          '# Backups\n\nRead [the guide](./restore.md#before-you-start) first.\n';
      final backend = markdownReview(
        (
          path: _restore,
          from: null,
          was: null,
          now: _far.replaceFirst('Before you start', 'Stop the server first'),
        ),
        others: [(path: BackupsPage.path, from: null, was: null, now: linking)],
        written: {BackupsPage.path: (was: null, now: linking)},
      );
      backend.reviewLinksGiven[(
        BackupsPage.path,
        './restore.md#before-you-start',
      )] = (
        path: _restore,
        heading: 'before-you-start',
        text: _far,
      );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await letPageSettle(tester);

      expect(
        pageBlock('Stop the server first').hitTestable().evaluate().length,
        1,
      );
    },
  );

  testWidgets(
    "Given History given the window, a commit writing docs/keys.md and docs/backups.md, which links docs/restore.md's heading Before you start, outside the review, that file slow to be read, "
    'when docs/backups.md is clicked in its files, then the link, then docs/keys.md, and docs/restore.md is read, '
    'then docs/keys.md stays open, and docs/restore.md does not open in Files.',
    (tester) async {
      const linking =
          '# Backups\n\nRead [the guide](./restore.md#before-you-start) first.\n';
      const keys = '# Keys\n\nKeep one.\n';
      final backend = markdownReview(
        (path: BackupsPage.path, from: null, was: null, now: linking),
        others: [(path: _keys, from: null, was: null, now: keys)],
        folder: ReviewPage.folder,
        beside: const {_restore: _short},
        written: {
          BackupsPage.path: (was: null, now: linking),
          _keys: (was: null, now: keys),
        },
      );
      final restore = Completer<void>();
      backend
        ..filesHeld[(ReviewPage.folder, _restore)] = restore.future
        ..reviewLinksGiven[(
          BackupsPage.path,
          './restore.md#before-you-start',
        )] = (
          path: _restore,
          heading: 'before-you-start',
          text: _short,
        );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await tester.tap(historyFileRow(_keys));
      await letPageSettle(tester);
      restore.complete();
      await letPageSettle(tester);

      expect(
        (
          keys: pageBlock('Keep one.').hitTestable().evaluate().length,
          inFiles: containerOf(tester).read(sidePanelProvider).namedShown,
        ),
        (keys: 1, inFiles: null),
      );
    },
  );

  testWidgets(
    "Given History given the window, a commit writing docs/backups.md, which links docs/restore.md's heading Before you start, that heading renamed Stop the server first since and the line right under it rewritten as 60 steps, "
    'when docs/backups.md is clicked in its files and then the link, '
    'then docs/restore.md opens in the review at the renamed heading, not at the last step.',
    (tester) async {
      const linking =
          '# Backups\n\nRead [the guide](./restore.md#before-you-start) first.\n';
      final steps = [for (var n = 1; n <= 60; n++) '- Step $n.'].join('\n');
      final backend = markdownReview(
        (
          path: _restore,
          from: null,
          was: null,
          now: '${copiesText(40)}\n## Stop the server first\n$steps\n',
        ),
        others: [(path: BackupsPage.path, from: null, was: null, now: linking)],
        written: {BackupsPage.path: (was: null, now: linking)},
      );
      backend.reviewLinksGiven[(
        BackupsPage.path,
        './restore.md#before-you-start',
      )] = (
        path: _restore,
        heading: 'before-you-start',
        text: '${copiesText(40)}\n## Before you start\nStop the server.\n',
      );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the guide');
      await letPageSettle(tester);

      expect(
        pageBlock('Stop the server first').hitTestable().evaluate().length,
        1,
      );
    },
  );

  testWidgets(
    "Given History given the window, a commit taking a paragraph that linked docs/restore.md's heading Before you start out of docs/backups.md, and docs/restore.md, which it does not change, deleted later in the review, "
    'when docs/backups.md is clicked in its files and then the link of the paragraph that went, '
    'then docs/restore.md, as it was, opens in the review at that heading.',
    (tester) async {
      const was =
          '# Backups\n\nCopy it by hand, as [the manual](./restore.md#before-you-start) says.\n';
      const now = '# Backups\n\nRun kestrel restore.\n';
      final backend = markdownReview(
        (path: _restore, from: null, was: _far, now: null),
        others: [(path: BackupsPage.path, from: null, was: was, now: now)],
        written: {BackupsPage.path: (was: was, now: now)},
      );
      backend.reviewLinksGiven[(
        BackupsPage.path,
        './restore.md#before-you-start',
      )] = (
        path: _restore,
        heading: 'before-you-start',
        text: _far,
      );
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tapOnPage(tester, 'the manual');
      await letPageSettle(tester);

      expect(pageBlock('Before you start').hitTestable().evaluate().length, 1);
    },
  );

  testWidgets(
    "Given History given the window, kestrel's pull request on GitHub, its one commit saying no more than fix: Close #12 at night, "
    'when #12 is clicked in it, '
    "then the issue opens in the review's place (A770).",
    (tester) async {
      final backend =
          ReviewPage.backend(
              review: ReviewPage.reviewOf(
                source: ReviewSource.pr,
                url: 'https://github.com/tide-dev/kestrel/pull/31',
                title: 'Close the copies at night',
                commits: [
                  ReviewCommit(
                    sha: ReviewPage.second,
                    subject: 'fix: Close #12 at night',
                    author: 'app-implementer',
                    at: DateTime(2026, 11, 6, 13, 30),
                    files: const [ReviewPage.picker],
                    changes: const ['c1'],
                    parents: const [ReviewPage.base],
                  ),
                ],
              ),
            )
            ..projects = [kestrelOnGitHub]
            ..tellIssue(kestrelOnGitHub.id, kestrelsTwelve);
      await openHistoryExpanded(tester, backend);

      await tester.tapOnText(
        find.textRange.ofSubstring(
          '#12',
          descendentOf: find.byType(GitHubPlainText),
        ),
      );
      await letPageSettle(tester);

      expect(_siteAndIssue(tester), (web: null, issue: 12));
    },
  );
}
