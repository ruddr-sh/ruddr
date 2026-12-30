import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/image_marks.dart'
    show withoutImageMarks;
import 'package:ruddr_flutter/src/shell/mentions.dart' show withoutChipEdges;
import 'package:ruddr_flutter/src/shell/page_acts.dart' show postingDrafts;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NoteCard, OnGitHubMark, PendingReply, PostedComment, ReviewThreadCards;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/begun.dart' show heldIn;
import '../support/draft_first.dart' show downIn, talkHead;
import '../support/images.dart' show searchScreen;
import '../support/links.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart' show fieldOf, gitHubCardOfNote;
import 'review_github_threads_test.dart'
    show gitHubCard, inGitHubCard, restOn, talkCard;

// A comment you post with your review stays in the thread you wrote it in
// (A724; review.md, *What Post review sends*): in GitHub's card, in its draft's
// place from the press of Post review on, to open there once GitHub took it, a
// draft again where it didn't, and in GitHub's thread it made as that's read. The
// phone's is in
// test/phone/posted_comment_test.dart.

/// What your comment on the picker's lines 42 to 43 says.
const _says = 'so a second pick keeps nothing';

/// What [card] shows of your comment: how many times its words stand in it,
/// how many of those as a draft, and what each comment in it says of GitHub, as
/// one deleted there does.
({int words, int drafts, String marks}) commentIn(
  WidgetTester tester,
  Finder card,
) => (
  words: find
      .descendant(
        of: card,
        matching: find.textContaining(_says, findRichText: true),
      )
      .evaluate()
      .length,
  drafts: find
      .descendant(of: card, matching: find.byType(PendingReply))
      .evaluate()
      .length,
  marks: [
    for (final mark
        in find
            .descendant(of: card, matching: find.byType(OnGitHubMark))
            .evaluate())
      tester
          .widget<Text>(
            find.descendant(
              of: find.byElementPredicate((element) => element == mark),
              matching: find.byType(Text),
            ),
          )
          .data!,
  ].join(', '),
);

/// The thread's cards in the code, GitHub's and your talk's.
Finder get _cards => inReviewCode(find.byType(ReviewThreadCards));

/// Open on GitHub, among the actions of the comment in GitHub's card that the
/// pointer rests on.
Finder get _opens => inGitHubCard(find.bySemanticsLabel(OnGitHubMark.opens));

/// Your comments begun by Start a review on the picker's lines 41 to 45, one a
/// line, by their notes, with what each says: those on 43 and 44 the same.
const _five = [
  (note: 'n1', line: 41, says: 'Why clear it here?'),
  (note: 'n2', line: 42, says: 'Say what it keeps.'),
  (note: 'n3', line: 43, says: 'Keep it once.'),
  (note: 'n4', line: 44, says: 'Keep it once.'),
  (note: 'n5', line: 45, says: 'Is this needed?'),
];

/// What each of [_five] shows in its card: its words as often as they stand
/// there, whether it's a draft, and what Open on GitHub opens, the pointer resting
/// on it, where it has that.
Future<List<String>> _eachOf(WidgetTester tester, OpenedLinks links) async {
  final read = <String>[];
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  for (final (:note, line: _, :says) in _five) {
    final card = gitHubCardOfNote(note);
    Finder inCard(Finder finder) => find.descendant(of: card, matching: finder);
    links.opened.clear();
    await mouse.moveTo(
      tester.getCenter(inCard(find.textContaining(says, findRichText: true))),
    );
    await letPageSettle(tester);
    final opens = inCard(find.bySemanticsLabel(OnGitHubMark.opens));
    if (opens.evaluate().isNotEmpty) {
      await tester.tap(opens);
      await tester.pump();
    }
    read.add(
      [
        note,
        '"$says" ${inCard(find.textContaining(says, findRichText: true)).evaluate().length}',
        if (inCard(find.byType(PendingReply)).evaluate().isNotEmpty) 'draft',
        for (final (link, _) in links.opened) link.fragment,
      ].join(' '),
    );
  }
  await mouse.removePointer();
  return read;
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, the comment its agent drafted in your note's thread on the picker's lines 42 to 43, and Post's sheet open on it,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(threads: const [], login: 'you-there'),
          sheet: PullReview.sheetOf(
            comments: const [
              ReviewPostComment(
                note: 'n1',
                path: ReviewPage.picker,
                line: 43,
                startLine: 42,
                side: CodeSide.head,
                body:
                    'Return before keeping it, so a second pick keeps nothing.',
              ),
            ],
            replies: const [],
            summary: null,
          ),
        );
        links = OpenedLinks();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend, overrides: [links.override]);
        await openReviewOnFile(tester, 'picker.dart');
        await openPostSheet(tester);
      }

      /// Clicks Post review on the sheet, and waits out what that moves.
      Future<void> press(WidgetTester tester) async {
        await tester.tap(postOnSheet);
        await letPageSettle(tester);
      }

      testWidgets(
        'when Post review is clicked, GitHub slow to answer, '
        "then its comment stands in GitHub's card, once, a draft no more (A724).",
        (tester) async {
          final answer = Completer<void>();
          addTearDown(answer.complete);
          backend.reviewPostHeld = answer.future;
          await open(tester);

          await press(tester);

          expect(commentIn(tester, _cards), (words: 1, drafts: 0, marks: ''));
        },
      );

      testWidgets(
        'when Post review is clicked, GitHub slow to answer, '
        "then it stands first, in GitHub's card, as its draft did, then your talk with its agent, here only (L736).",
        (tester) async {
          final answer = Completer<void>();
          addTearDown(answer.complete);
          backend.reviewPostHeld = answer.future;
          await open(tester);

          await press(tester);

          expect(
            downIn(tester, _cards, [ReviewPage.note.words!, talkHead, _says]),
            [_says, talkHead, ReviewPage.note.words!],
          );
        },
      );

      testWidgets(
        'when Post review is clicked, GitHub takes it, the pointer rests on it and Open on GitHub is clicked, '
        "then it stands in GitHub's card, once, by You, and the comment itself opens there (A724; thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await press(tester);
          await restOn(
            tester,
            inGitHubCard(find.textContaining(_says, findRichText: true)),
          );
          await tester.tap(_opens);
          await tester.pump();

          expect(
            (
              comment: commentIn(tester, _cards),
              byYou: find
                  .descendant(
                    of: inGitHubCard(find.byType(PostedComment)),
                    matching: find.textContaining('You · '),
                  )
                  .evaluate()
                  .length,
              opened: links.opened.single,
            ),
            (
              comment: (words: 1, drafts: 0, marks: ''),
              byYou: 1,
              opened: (
                Uri.parse(
                  'https://github.com/acme/rocket-sled/pull/212#discussion_r9001',
                ),
                LaunchMode.externalApplication,
              ),
            ),
          );
        },
      );

      testWidgets('when Post review is clicked, and GitHub refuses it, '
          "then its comment is a draft in GitHub's card again (A724).", (
        tester,
      ) async {
        backend.reviewPostRefusals[ReviewPage.id] = [
          'GitHub took nothing: your review was refused',
        ];
        await open(tester);

        await press(tester);

        expect(commentIn(tester, _cards), (words: 1, drafts: 1, marks: ''));
      });

      testWidgets(
        "when Post review is clicked, and the server's answer is lost with nothing posted, "
        "then its comment is a draft in GitHub's card again (A724).",
        (tester) async {
          backend.reviewPostRefusals[ReviewPage.id] = [
            TimeoutException('reviews.post', const Duration(seconds: 30)),
          ];
          await open(tester);

          await press(tester);

          expect(commentIn(tester, _cards), (words: 1, drafts: 1, marks: ''));
        },
      );

      testWidgets(
        "when Post review is clicked, GitHub takes it, and its thread there is read, "
        "then the lines hold one card of GitHub's, your comment in it, once, and one talk under it, your words to its agent (A724).",
        (tester) async {
          await open(tester);

          await press(tester);
          backend.tellReview(
            PullReview.reviewOf(
              github: PullReview.githubOf(
                login: 'you-there',
                threads: [
                  ReviewGitHubThread(
                    id: 9001,
                    path: ReviewPage.picker,
                    line: 43,
                    startLine: 42,
                    side: CodeSide.head,
                    commit: ReviewPage.second,
                    comments: [
                      ReviewGitHubComment(
                        id: 9001,
                        who: 'you-there',
                        at: DateTime.utc(2026, 11, 23, 12),
                        body:
                            'Return before keeping it, so a second pick keeps nothing.',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              gitHubs: gitHubCard.evaluate().length,
              comment: commentIn(tester, gitHubCard),
              talks: find
                  .descendant(
                    of: talkCard,
                    matching: find.textContaining(
                      ReviewPage.note.words!,
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
              under:
                  tester.getTopLeft(talkCard).dy >=
                  tester.getBottomLeft(gitHubCard).dy,
            ),
            (
              gitHubs: 1,
              comment: (words: 1, drafts: 0, marks: ''),
              talks: 1,
              under: true,
            ),
          );
        },
      );

      testWidgets(
        'when Post review is clicked, GitHub takes it, and you delete it there, '
        "then its words stay in GitHub's card, deleted on GitHub (A724).",
        (tester) async {
          await open(tester);

          await press(tester);
          backend.postedInPageNote(
            ReviewPage.id,
            'n1',
            url:
                'https://github.com/acme/rocket-sled/pull/212#discussion_r9001',
            github: 9001,
            sent: 'n10',
            goneAt: DateTime.utc(2026, 11, 24),
          );
          await letPageSettle(tester);

          expect(commentIn(tester, _cards), (
            words: 1,
            drafts: 0,
            marks: 'deleted on GitHub',
          ));
        },
      );

      testWidgets(
        "when Post review is clicked, GitHub takes it, and gives its review's page before it names the comment, "
        'then it stands there with nothing to open, until its own page is known, which it opens (A724).',
        (tester) async {
          await open(tester);

          backend.postedInPageNote(
            ReviewPage.id,
            'n1',
            url:
                'https://github.com/acme/rocket-sled/pull/212#pullrequestreview-9001',
          );
          // The sheet it was posted from goes from over it.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await restOn(
            tester,
            inGitHubCard(find.textContaining(_says, findRichText: true)),
          );
          final before = _opens.evaluate().length;
          backend.postedInPageNote(
            ReviewPage.id,
            'n1',
            url:
                'https://github.com/acme/rocket-sled/pull/212#discussion_r90011',
            github: 90011,
            sent: 'n10',
          );
          await letPageSettle(tester);
          await tester.tap(_opens);
          await tester.pump();

          expect(
            (before: before, after: links.opened.single.$1.fragment),
            (before: 0, after: 'discussion_r90011'),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, five comments of yours drafted on the picker's lines 41 to 45, those on 43 and 44 in the same words, and Post's sheet open on them,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        final at = DateTime(2026, 11, 23, 11);
        backend = PullReview.backend(
          thread: [
            for (final (:note, :line, says: _) in _five)
              PageEntry(
                kind: PageEntryKind.note,
                at: at,
                id: note,
                note: note,
                words: '',
                path: '${ReviewPage.picker}:$line',
                address: ReviewPage.second,
              ),
            for (final (:note, line: _, :says) in _five)
              PageEntry(
                kind: PageEntryKind.draft,
                at: at,
                id: '${note}1',
                note: note,
                words: says,
                byYou: true,
              ),
          ],
          github: PullReview.githubOf(threads: const [], login: 'you-there'),
          sheet: PullReview.sheetOf(
            comments: [
              for (final (:note, :line, :says) in _five)
                ReviewPostComment(
                  note: note,
                  path: ReviewPage.picker,
                  line: line,
                  side: CodeSide.head,
                  body: says,
                ),
            ],
            replies: const [],
            summary: null,
          ),
        );
        links = OpenedLinks();
      });

      /// Opens the review in a window tall enough for its five cards, and
      /// Post's sheet.
      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          size: const Size(1440, 3200),
          overrides: [links.override],
        );
        await openReviewOnFile(tester, 'picker.dart');
        await openPostSheet(tester);
      }

      testWidgets(
        'when Post review is clicked, and GitHub takes them after a while, '
        'then each stands in its own card from the press on, and opens its own comment there once GitHub took it (A724).',
        (tester) async {
          final answer = Completer<void>();
          backend.reviewPostHeld = answer.future;
          await open(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);
          final held = await _eachOf(tester, links);
          answer.complete();
          await letPageSettle(tester);
          final taken = await _eachOf(tester, links);

          expect(held, [
            'n1 "Why clear it here?" 1',
            'n2 "Say what it keeps." 1',
            'n3 "Keep it once." 1',
            'n4 "Keep it once." 1',
            'n5 "Is this needed?" 1',
          ]);
          expect(taken, [
            'n1 "Why clear it here?" 1 discussion_r9001',
            'n2 "Say what it keeps." 1 discussion_r9002',
            'n3 "Keep it once." 1 discussion_r9003',
            'n4 "Keep it once." 1 discussion_r9004',
            'n5 "Is this needed?" 1 discussion_r9005',
          ]);
        },
      );

      testWidgets(
        'when Post review is clicked, GitHub takes them, and their threads there are read, '
        "then each is one card, GitHub's, with nothing said to its agent under it, and opens its own comment (A724).",
        (tester) async {
          await open(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);
          backend.tellReview(
            PullReview.reviewOf(
              github: PullReview.githubOf(
                login: 'you-there',
                threads: [
                  for (final (at, (note: _, :line, :says)) in _five.indexed)
                    ReviewGitHubThread(
                      id: 9001 + at,
                      path: ReviewPage.picker,
                      line: line,
                      side: CodeSide.head,
                      commit: ReviewPage.second,
                      comments: [
                        ReviewGitHubComment(
                          id: 9001 + at,
                          who: 'you-there',
                          at: DateTime.utc(2026, 11, 23, 12),
                          body: says,
                          url:
                              'https://github.com/acme/rocket-sled/pull/212#discussion_r${9001 + at}',
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
          await letPageSettle(tester);
          final read = await _eachOf(tester, links);

          expect(
            (
              noteCards: inReviewCode(find.byType(NoteCard)).evaluate().length,
              read: read.join('\n'),
            ),
            (
              noteCards: 0,
              read: [
                'n1 "Why clear it here?" 1 discussion_r9001',
                'n2 "Say what it keeps." 1 discussion_r9002',
                'n3 "Keep it once." 1 discussion_r9003',
                'n4 "Keep it once." 1 discussion_r9004',
                'n5 "Is this needed?" 1 discussion_r9005',
              ].join('\n'),
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, a comment drafted in your note's thread on the picker's lines 42 to 43, "
    'and drafted again since, which its thread here has not heard yet and Post\'s sheet has, '
    'when Post review is clicked, GitHub slow to answer, '
    "then GitHub's card holds the comment as drafted last, once, a draft no more (A724).",
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note, PullReview.lineDrafted],
        github: PullReview.githubOf(threads: const [], login: 'you-there'),
        sheet: PullReview.sheetOf(
          comments: const [
            ReviewPostComment(
              note: 'n1',
              path: ReviewPage.picker,
              line: 43,
              startLine: 42,
              side: CodeSide.head,
              body: 'Return first, so a second pick keeps nothing.',
            ),
          ],
          replies: const [],
          summary: null,
        ),
      );
      final never = Completer<void>();
      addTearDown(never.complete);
      backend
        ..reviewPostHeld = never.future
        ..notesHeardAfter = never.future;
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      backend.draftInPageNote(
        ReviewPage.id,
        'n1',
        'Return first, so a second pick keeps nothing.',
      );
      await openPostSheet(tester);

      await tester.tap(postOnSheet);
      await letPageSettle(tester);

      expect(
        (
          comment: commentIn(tester, _cards),
          last: find
              .descendant(
                of: gitHubCard,
                matching: find.textContaining(
                  'Return first,',
                  findRichText: true,
                ),
              )
              .evaluate()
              .length,
        ),
        (comment: (words: 1, drafts: 0, marks: ''), last: 1),
      );
    },
  );

  test(
    "Given Post's sheet sending your comment n2 in note n1's thread, read from Unposted before the review's page was, "
    'when Post review is clicked, and the page is read after it, the comment a draft there still, '
    'then its thread holds the comment on its way, and no draft (A724).',
    () {
      final at = DateTime.utc(2026, 11, 23, 12);
      final posting = postingDrafts(
        ReviewPage.id,
        PullReview.sheetOf(
          comments: const [
            ReviewPostComment(
              note: 'n1',
              draft: 'n10',
              path: ReviewPage.picker,
              line: 43,
              side: CodeSide.head,
              body: 'Return before keeping it.',
            ),
          ],
          replies: const [],
        ),
        at: at,
      );

      final read = posting.over(
        ReviewPage.viewOf([ReviewPage.note, PullReview.lineDrafted]),
      );

      expect(
        (
          posted: [
            for (final entry in read.thread)
              if (entry.kind == PageEntryKind.posted)
                '${entry.note} ${entry.sent} ${entry.words}',
          ].join(),
          drafts: reviewDraftsOf(read.thread).length,
        ),
        (posted: 'n1 n10 Return before keeping it.', drafts: 0),
      );
    },
  );

  group(
    "Given a single comment you posted on the picker's line 44 as GitHub's thread 601, and words begun in its box before this version, kept by GitHub's thread, a picture between their two paragraphs,",
    () {
      const above = 'Look at this.\n';
      const words = '$above\nAnd the list?';
      final byThread = DraftPlace.page(ReviewPage.id, 'reply:gh601');
      final byNote = DraftPlace.page(ReviewPage.id, 'reply:n1');
      final byTalk = DraftPlace.page(ReviewPage.id, 'talk:n1');
      final byGitHub = DraftPlace.page(ReviewPage.id, 'github:n1');
      late FakeBackend backend;
      late String picture;

      setUp(() async {
        final at = DateTime(2026, 11, 23, 11);
        backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: at,
              id: 'n1',
              note: 'n1',
              words: '',
              path: '${ReviewPage.picker}:44',
              address: ReviewPage.second,
            ),
            PageEntry(
              kind: PageEntryKind.draft,
              at: at,
              id: 'n2',
              note: 'n1',
              words: 'Keep it once.',
              byYou: true,
            ),
            PageEntry(
              kind: PageEntryKind.posted,
              at: at,
              note: 'n1',
              sent: 'n2',
              github: 601,
              url:
                  'https://github.com/acme/rocket-sled/pull/212#discussion_r601',
            ),
          ],
          github: PullReview.githubOf(
            login: 'you-there',
            threads: [
              ReviewGitHubThread(
                id: 601,
                path: ReviewPage.picker,
                line: 44,
                side: CodeSide.head,
                commit: ReviewPage.second,
                comments: [
                  ReviewGitHubComment(
                    id: 601,
                    who: 'you-there',
                    at: DateTime.utc(2026, 11, 23, 11),
                    body: 'Keep it once.',
                  ),
                ],
              ),
            ],
          ),
        );
        picture = await backend.boxDrafts.putUp(
          YourImage(name: 'belt.png', bytes: searchScreen()),
        );
        backend.boxDrafts.write(
          byThread,
          BoxDraft(
            text: words,
            images: [
              DraftImage(id: picture, name: 'belt.png', at: above.length),
            ],
          ),
        );
      });

      /// Opens the thread whole, and lets what it moves reach the server.
      Future<void> openThread(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openWhole(tester, gitHubCard);
        await tester.pump(draftPause);
        await letPageSettle(tester);
      }

      /// What the server keeps [by] a box: its words, then each picture, with how
      /// many of the words' letters stand before it.
      List<String> keptBy(DraftPlace by) {
        final kept = backend.boxDrafts.heldAt(by);
        return [
          ?kept?.text,
          for (final image in kept?.images ?? const <DraftImage>[])
            '${image.id} at ${image.at}',
        ];
      }

      testWidgets(
        'when the thread is opened whole, '
        "then your talk's box holds the words, and the server keeps them by it, the picture between the same two paragraphs, and nothing by GitHub's thread (A724; thread-apart/p1 A).",
        (tester) async {
          await openThread(tester);

          expect(
            (
              box: withoutImageMarks(
                withoutChipEdges(heldIn(tester, fieldOf(talkCard))),
              ),
              byTalk: keptBy(byTalk).join(' | '),
              byThread: backend.boxDrafts.heldAt(byThread)?.text ?? '',
            ),
            (
              box: words,
              byTalk: '$words | $picture at ${above.length}',
              byThread: '',
            ),
          );
        },
      );

      testWidgets(
        'when the thread is opened whole, its box by your note holding the same words with no picture, '
        'then the server keeps the words once there, the picture between the same two paragraphs (A724).',
        (tester) async {
          backend.boxDrafts.write(byNote, const BoxDraft(text: words));

          await openThread(tester);

          expect(keptBy(byTalk), [words, '$picture at ${above.length}']);
        },
      );

      testWidgets(
        'when the words begun are kept by your note alone, Comment last chosen in the review, and the thread is opened whole, '
        "then your talk's box holds them, and the server keeps them by it alone, none by GitHub's (thread-apart/p1 A).",
        (tester) async {
          await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
          backend.boxDrafts
            ..write(byThread, const BoxDraft())
            ..write(byNote, const BoxDraft(text: 'And the list?'));

          await openThread(tester);

          expect(
            (
              box: heldIn(tester, fieldOf(talkCard)),
              gitHubs: heldIn(tester, fieldOf(gitHubCard)),
              byTalk: keptBy(byTalk).join(' | '),
              byGitHub: keptBy(byGitHub).join(' | '),
              byNote: backend.boxDrafts.heldAt(byNote)?.text ?? '',
            ),
            (
              box: 'And the list?',
              gitHubs: '',
              byTalk: 'And the list?',
              byGitHub: '',
              byNote: '',
            ),
          );
        },
      );
    },
  );
}
