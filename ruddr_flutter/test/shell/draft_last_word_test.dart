import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PendingReply;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadNote;
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabFaced;

import '../support/app.dart' show drawingClock, holdPageActs;
import '../support/drafts_in_place.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'answer_lost_test.dart' show builds;
import 'page_notes_test.dart' show restOn;
import 'page_presses_test.dart' show letServer, toastSays;
import 'review_github_comment_test.dart' show inPending;
import 'review_github_threads_test.dart'
    show gitHubCard, inGitHubCard, inTalkCard;
import 'review_outdated_test.dart' show showThreads;

// A draft for GitHub is a word of whoever wrote it last (A717; review.md, *A
// GitHub thread*): a thread whose draft you edited, deleted, made or posted
// is answered, and Post review counts what waits there; its agent's draft
// waits on you. It shows from the frame you press it, and one the server
// refuses comes back. The phone's is in test/phone/draft_last_word_test.dart.

/// When the review's window starts, after every word its thread holds.
final _later = DateTime.utc(2026, 11, 24);

/// The group of the review's list's Threads its one thread is under, and what its
/// key says of it: that it waits on you, or that it's open alone.
({String under, String key}) standsIn(WidgetTester tester) {
  final listed = reviewListed(tester);
  return (
    under: [
      for (final group in ['WAITING ON YOU', 'ANSWERED', 'RESOLVED'])
        if (listed.contains(group)) group,
    ].join(', '),
    key: tester.widget<TabFaced>(threadsKey).face.says ?? '',
  );
}

/// Opens the review given the window on the picker, [card] in its code whole
/// when given, and its list on Threads, its server as new as the app: it takes
/// each send once, so a draft you save shows before it answers.
Future<void> openOnThreads(
  WidgetTester tester,
  FakeBackend backend, {
  Finder? card,
}) async {
  await startWithReview(
    tester,
    backend,
    clock: drawingClock(_later),
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await openReviewOnFile(tester, 'picker.dart');
  if (card != null) await openWhole(tester, card);
  await showThreads(tester);
}

/// Holds the server from taking your words until the test ends.
void _holdWords(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(held.complete);
  backend.notedAfter = held.future;
}

/// The draft in GitHub's card in the code, and [label] at its end.
Finder get _draft => inGitHubCard(find.byType(PendingReply));
Finder _onDraft(String label) =>
    find.descendant(of: _draft, matching: find.bySemanticsLabel(label));

/// Clicks Edit on the draft in [card], [edit], writes [words] in its place
/// and clicks Save.
Future<void> _editTo(
  WidgetTester tester,
  Finder card,
  Finder edit,
  String words,
) async {
  await tester.tap(edit);
  await letPageSettle(tester);
  await writeInDraft(tester, card, words);
  await pressInDraft(tester, card, DraftInPlace.saveLabel);
}

/// tvaldez's thread on GitHub with [comments] in it, read as you-there.
ReviewGitHub _threadOf(List<ReviewGitHubComment> comments) =>
    PullReview.githubOf(
      login: 'you-there',
      threads: [
        ReviewGitHubThread(
          id: 501,
          path: ReviewPage.picker,
          line: 43,
          startLine: 42,
          side: CodeSide.head,
          commit: ReviewPage.second,
          comments: comments,
        ),
      ],
    );

/// Your question in tvaldez's thread on GitHub, and its agent's answer.
final _asked = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 23, 11),
  id: 'n4',
  note: 'n4',
  words: 'Why return here?',
  path: '${ReviewPage.picker}:42-43',
  github: 501,
);
final _answer = PageEntry(
  kind: PageEntryKind.reply,
  at: DateTime(2026, 11, 23, 11, 2),
  id: 'n5',
  note: 'n4',
  words: 'So that a second pick keeps nothing.',
);

/// Rests on [answer] in your talk's card in tvaldez's thread, and clicks Make it the draft there.
Future<void> _makeItTheDraft(WidgetTester tester, PageEntry answer) async {
  final itself = inTalkCard(
    find.byWidgetPredicate(
      (widget) =>
          widget is ThreadNote &&
          widget.bubble.blocks.any(
            (block) => block is AgentMessage && block.id == answer.id,
          ),
    ),
  );
  await restOn(
    tester,
    find.descendant(
      of: itself,
      matching: find.textContaining(answer.words!, findRichText: true),
    ),
  );
  await tester.tap(
    find
        .descendant(
          of: itself,
          matching: find.bySemanticsLabel('Make it the draft'),
        )
        .hitTestable(),
  );
  await letPageSettle(tester);
}

/// The note your Draft comment began in tvaldez's thread on GitHub, asking
/// its agent for your reply there.
final _begunByAsk = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime.utc(2026, 11, 23, 9),
  id: 'n4',
  note: 'n4',
  words: '',
  path: '${ReviewPage.picker}:42-43',
  github: 501,
  asksDraft: true,
);

/// Your reply there as GitHub has it, posted from here.
final _yourReply = ReviewGitHubComment(
  id: 502,
  who: 'you-there',
  at: DateTime.utc(2026, 11, 23, 9, 4),
  body: 'It returns early.',
);

/// Reads the review from GitHub again, [replies] in tvaldez's thread after
/// their own comment.
Future<void> _readBack(
  WidgetTester tester,
  FakeBackend backend,
  List<ReviewGitHubComment> replies,
) async {
  backend.tellReview(
    PullReview.reviewOf(
      github: _threadOf([...PullReview.thread.comments, ...replies]),
    ),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, its list on Threads, and the comment its agent drafted in your note's thread on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets('when you look at it, '
          'then the thread waits on you, and Threads counts it (A717).', (
        tester,
      ) async {
        await openOnThreads(tester, backend, card: gitHubCard);

        expect(standsIn(tester), (
          under: 'WAITING ON YOU',
          key: '1 waiting on you',
        ));
      });

      testWidgets(
        "when the draft's words are changed and saved, before the server answers, "
        'then the thread is answered, and Threads counts none (A717).',
        (tester) async {
          await openOnThreads(tester, backend, card: gitHubCard);
          _holdWords(backend);

          await _editTo(tester, gitHubCard, _onDraft('Edit'), 'Return first.');

          expect(standsIn(tester), (under: 'ANSWERED', key: '1 open'));
        },
      );

      testWidgets(
        "when the draft's words are changed and saved, and the server refuses them, "
        'then the thread waits on you again (A717).',
        (tester) async {
          await openOnThreads(tester, backend, card: gitHubCard);
          backend.pageRefusals[ReviewPage.id] = 'the review moved on';

          await _editTo(tester, gitHubCard, _onDraft('Edit'), 'Return first.');

          expect(standsIn(tester), (
            under: 'WAITING ON YOU',
            key: '1 waiting on you',
          ));
        },
      );

      testWidgets(
        "when the draft's words are changed and saved, and its agent drafts again, "
        'then the thread waits on you again (A717).',
        (tester) async {
          await openOnThreads(tester, backend, card: gitHubCard);
          await _editTo(tester, gitHubCard, _onDraft('Edit'), 'Return first.');

          backend.draftInPageNote(
            ReviewPage.id,
            ReviewPage.note.id!,
            'Return before the model is kept.',
          );
          await letPageSettle(tester);

          expect(standsIn(tester), (
            under: 'WAITING ON YOU',
            key: '1 waiting on you',
          ));
        },
      );

      testWidgets(
        'when Delete is clicked on the draft, before the server answers, '
        'then the draft is gone and the thread answered (A717).',
        (tester) async {
          await openOnThreads(tester, backend, card: gitHubCard);
          holdPageActs(backend);

          await tester.tap(_onDraft('Delete'));
          await letPageSettle(tester);

          expect(
            (
              drafts: _draft.evaluate().length,
              asked: backend.reviewDraftsDiscarded.length,
              stands: standsIn(tester),
            ),
            (drafts: 0, asked: 0, stands: (under: 'ANSWERED', key: '1 open')),
          );
        },
      );

      testWidgets(
        'when Delete is clicked on the draft and the server refuses it, '
        "then the draft is back, the thread waiting on you, and the toast says why, in the server's words (A717).",
        (tester) async {
          await openOnThreads(tester, backend, card: gitHubCard);
          final held = holdPageActs(backend);
          backend.pageActFailure = const Refused('Its review is closed.');

          await tester.tap(_onDraft('Delete'));
          await letPageSettle(tester);
          await letServer(tester, held);

          expect(tester.takeException(), isA<Refused>());
          expect(
            (
              drafts: _draft.evaluate().length,
              says: toastSays(tester).join(' / '),
              stands: standsIn(tester),
            ),
            (
              drafts: 1,
              says: 'Delete / Its review is closed.',
              stands: (under: 'WAITING ON YOU', key: '1 waiting on you'),
            ),
          );
        },
      );

      testWidgets("when Delete is clicked on the draft, then the toast's Undo, "
          'then the thread waits on you again (A717).', (tester) async {
        await openOnThreads(tester, backend, card: gitHubCard);
        await tester.tap(_onDraft('Delete'));
        await letPageSettle(tester);
        final deleted = standsIn(tester);

        await tester.tap(find.text('Undo'));
        await letPageSettle(tester);

        expect(
          (deleted: deleted, now: standsIn(tester)),
          (
            deleted: (under: 'ANSWERED', key: '1 open'),
            now: (under: 'WAITING ON YOU', key: '1 waiting on you'),
          ),
        );
      });

      testWidgets('when it is posted from another device, '
          'then the thread is answered (A717).', (tester) async {
        await openOnThreads(tester, backend, card: gitHubCard);

        backend.postedInPageNote(
          ReviewPage.id,
          ReviewPage.note.id!,
          url: 'https://github.com/acme/rocket-sled/pull/212#r601',
        );
        await letPageSettle(tester);

        expect(standsIn(tester), (under: 'ANSWERED', key: '1 open'));
      });
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its list on Threads, the comment its agent drafted in your note's thread on the picker's lines 42 to 43, and your words there after it, "
    "when Delete is clicked on the draft, then the toast's Undo, "
    'then the draft is back, and the thread answered as before (A717).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          ReviewPage.note,
          PullReview.lineDrafted,
          PageEntry(
            kind: PageEntryKind.write,
            at: DateTime(2026, 11, 23, 12),
            id: 'n11',
            note: ReviewPage.note.id,
            words: 'Not yet.',
          ),
        ],
        github: PullReview.githubOf(threads: const []),
      );
      await openOnThreads(tester, backend, card: gitHubCard);

      await tester.tap(_onDraft('Delete'));
      await letPageSettle(tester);
      final deleted = _draft.evaluate().length;
      await tester.tap(find.text('Undo'));
      await letPageSettle(tester);

      expect(
        (
          deleted: deleted,
          back: _draft.evaluate().length,
          stands: standsIn(tester),
        ),
        (deleted: 0, back: 1, stands: (under: 'ANSWERED', key: '1 open')),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its list on Threads, your note's thread on the picker's lines 42 to 43 where you asked for a draft, "
    'when its agent drafts your comment there, '
    'then the thread, answered until then, waits on you (A717).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          ReviewPage.note,
          PageEntry(
            kind: PageEntryKind.write,
            at: DateTime(2026, 11, 23, 11),
            id: 'n2',
            note: ReviewPage.note.id,
            words: 'Say it to them.',
            asksDraft: true,
          ),
        ],
        github: PullReview.githubOf(threads: const []),
      );
      await openOnThreads(tester, backend);
      final before = standsIn(tester);

      backend.draftInPageNote(
        ReviewPage.id,
        ReviewPage.note.id!,
        'Return first.',
      );
      await letPageSettle(tester);

      expect(
        (before: before, now: standsIn(tester)),
        (
          before: (under: 'ANSWERED', key: '1 open'),
          now: (under: 'WAITING ON YOU', key: '1 waiting on you'),
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its list on Threads, and the comment you drafted in your note's thread on the picker's lines 42 to 43, resolved, "
    'when you edit the draft on another device, '
    'then the thread stays under Resolved (A717).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          ReviewPage.note,
          PageEntry(
            kind: PageEntryKind.draft,
            at: DateTime(2026, 11, 23, 11),
            id: 'n2',
            note: ReviewPage.note.id,
            words: 'Return first.',
            byYou: true,
          ),
          PageEntry(
            kind: PageEntryKind.resolve,
            at: DateTime(2026, 11, 23, 11, 2),
            note: ReviewPage.note.id,
            upTo: 1,
            byYou: true,
          ),
        ],
        github: PullReview.githubOf(threads: const []),
      );
      await openOnThreads(tester, backend);

      backend.draftInPageNote(
        ReviewPage.id,
        ReviewPage.note.id!,
        'Return before keeping it.',
        byYou: true,
      );
      await letPageSettle(tester);

      expect(standsIn(tester), (under: 'RESOLVED', key: ''));
    },
  );

  group(
    "Given PR #212's review given the window, its list on Threads, and the reply its agent drafted in tvaldez's thread on GitHub,",
    () {
      late FakeBackend backend;

      setUp(() => backend = replyDraftedReading('It returns early.'));

      testWidgets('when you look at it, '
          'then the thread waits on you (A717).', (tester) async {
        await openOnThreads(tester, backend, card: gitHubCard);

        expect(standsIn(tester), (
          under: 'WAITING ON YOU',
          key: '1 waiting on you',
        ));
      });

      testWidgets(
        "when the draft's words are changed and saved, before the server answers, "
        'then the thread is answered (A717).',
        (tester) async {
          await openOnThreads(tester, backend, card: gitHubCard);
          _holdWords(backend);

          await _editTo(
            tester,
            gitHubCard,
            inPending(gitHubCard, find.bySemanticsLabel('Edit')),
            'It keeps nothing.',
          );

          expect(standsIn(tester), (under: 'ANSWERED', key: '1 open'));
        },
      );

      testWidgets(
        'when Delete is clicked on the draft, before the server answers, '
        'then the thread is answered (A717).',
        (tester) async {
          await openOnThreads(tester, backend, card: gitHubCard);
          holdPageActs(backend);

          await tester.tap(
            inPending(gitHubCard, find.bySemanticsLabel('Delete')),
          );
          await letPageSettle(tester);

          expect(standsIn(tester), (under: 'ANSWERED', key: '1 open'));
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its list on Threads, and its agent's answer to your question in tvaldez's thread on GitHub, "
    'when Make it the draft is clicked on the answer, before the server answers, '
    'then the thread is answered (A717).',
    (tester) async {
      final backend = PullReview.backend(thread: [_asked, _answer]);
      await openOnThreads(tester, backend, card: gitHubCard);
      final before = standsIn(tester);
      holdPageActs(backend);

      await _makeItTheDraft(tester, _answer);

      expect(
        (before: before, now: standsIn(tester)),
        (
          before: (under: 'WAITING ON YOU', key: '1 waiting on you'),
          now: (under: 'ANSWERED', key: '1 open'),
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its list on Threads, and its agent's answer in tvaldez's thread on GitHub, which its agent drafted word for word too, "
    'when Make it the draft is clicked on the answer, before the server answers, '
    'then the thread is answered (A717).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          _asked,
          _answer,
          PageEntry(
            kind: PageEntryKind.draft,
            at: DateTime(2026, 11, 23, 11, 3),
            id: 'n6',
            note: _asked.id,
            words: _answer.words,
          ),
        ],
      );
      await openOnThreads(tester, backend, card: gitHubCard);
      final before = standsIn(tester);
      holdPageActs(backend);

      await _makeItTheDraft(tester, _answer);

      expect(
        (before: before, now: standsIn(tester)),
        (
          before: (under: 'WAITING ON YOU', key: '1 waiting on you'),
          now: (under: 'ANSWERED', key: '1 open'),
        ),
      );
    },
  );

  group(
    "Given PR #212's review given the window, its list on Threads, and the reply you drafted in tvaldez's thread on GitHub, resolved here before you posted it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [
            _begunByAsk,
            PageEntry(
              kind: PageEntryKind.draft,
              at: DateTime.utc(2026, 11, 23, 9, 2),
              id: 'n5',
              note: 'n4',
              words: 'It returns early.',
              byYou: true,
            ),
            PageEntry(
              kind: PageEntryKind.resolve,
              at: DateTime.utc(2026, 11, 23, 9, 3),
              note: 'n4',
              upTo: 4,
              byYou: true,
            ),
            PageEntry(
              kind: PageEntryKind.posted,
              at: DateTime.utc(2026, 11, 23, 9, 5),
              note: 'n4',
              sent: 'n5',
              github: 502,
            ),
          ],
        ),
      );

      testWidgets('when your reply is read back from GitHub, '
          'then the thread stays under Resolved (A717).', (tester) async {
        await openOnThreads(tester, backend);

        await _readBack(tester, backend, [_yourReply]);

        expect(standsIn(tester), (under: 'RESOLVED', key: ''));
      });

      testWidgets(
        "when your reply is read back from GitHub with tvaldez's next one, "
        'then the thread waits on you.',
        (tester) async {
          await openOnThreads(tester, backend);

          await _readBack(tester, backend, [
            _yourReply,
            ReviewGitHubComment(
              id: 503,
              who: 'tvaldez',
              at: DateTime.utc(2026, 11, 23, 10),
              body: 'Does a second pick ever come?',
            ),
          ]);

          expect(standsIn(tester), (
            under: 'WAITING ON YOU',
            key: '1 waiting on you',
          ));
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its list on Threads, and the reply its agent drafted in tvaldez's thread on GitHub, drafted again while you posted it, "
    'when the reply you posted is read back from GitHub, '
    "then the thread waits on you, for its agent's draft (A717).",
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          _begunByAsk,
          PageEntry(
            kind: PageEntryKind.draft,
            at: DateTime.utc(2026, 11, 23, 9, 2),
            id: 'n5',
            note: 'n4',
            words: 'It returns early.',
          ),
          PageEntry(
            kind: PageEntryKind.draft,
            at: DateTime.utc(2026, 11, 23, 9, 3),
            id: 'n6',
            note: 'n4',
            words: 'It returns before keeping it.',
          ),
          PageEntry(
            kind: PageEntryKind.posted,
            at: DateTime.utc(2026, 11, 23, 9, 5),
            note: 'n4',
            sent: 'n5',
            github: 502,
          ),
        ],
      );
      await openOnThreads(tester, backend);

      await _readBack(tester, backend, [_yourReply]);

      expect(standsIn(tester), (
        under: 'WAITING ON YOU',
        key: '1 waiting on you',
      ));
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its list on Threads, and the reply its agent drafted in tvaldez's thread on GitHub, which you posted, "
    'when tvaldez comments there after it, '
    'then the thread, answered until then, waits on you again (A717).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime.utc(2026, 11, 23, 9),
            id: 'n4',
            note: 'n4',
            words: '',
            path: '${ReviewPage.picker}:42-43',
            github: 501,
            asksDraft: true,
          ),
          PageEntry(
            kind: PageEntryKind.draft,
            at: DateTime.utc(2026, 11, 23, 9, 2),
            id: 'n5',
            note: 'n4',
            words: 'It returns early.',
          ),
          PageEntry(
            kind: PageEntryKind.posted,
            at: DateTime.utc(2026, 11, 23, 9, 5),
            note: 'n4',
            sent: 'n5',
            github: 502,
          ),
        ],
      );
      await openOnThreads(tester, backend);
      final before = standsIn(tester);

      backend.tellReview(
        PullReview.reviewOf(
          github: _threadOf([
            ...PullReview.thread.comments,
            ReviewGitHubComment(
              id: 503,
              who: 'tvaldez',
              at: DateTime.utc(2026, 11, 23, 10),
              body: 'Does a second pick ever come?',
            ),
          ]),
        ),
      );
      await letPageSettle(tester);

      expect(
        (before: before, now: standsIn(tester)),
        (
          before: (under: 'ANSWERED', key: '1 open'),
          now: (under: 'WAITING ON YOU', key: '1 waiting on you'),
        ),
      );
    },
  );
}
