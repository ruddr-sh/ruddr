import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewFolder;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show showDecision;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'news_test.dart' show chatsWith, startOn;
import 'page_margin_test.dart' show n1Card, unreadBackend, webWith;
import 'seen_in_front_test.dart' show searchReplies;

// A read says up to what was drawn as it went (S830): a reply that comes to
// the server while it's on its way was never on your screen, so it's unread
// there still, and is read by a call of its own once it's drawn here.

void main() {
  /// What the reads [backend] took of [of] said they had drawn, in order.
  List<Object?> readsOf(FakeBackend backend, Object? of) => [
    for (final read in backend.readsUpTo)
      if (read.$1 == of) read.$2,
  ];

  testWidgets(
    "Given Search's decision open in the side panel, "
    'when its agent replies, and again while that reply\'s read is on its way, '
    'then the first read says the first reply, and the next the second.',
    (tester) async {
      final backend = callsBackend();
      await showDecision(tester, backend, DecisionsPage.search.id);
      backend.readsUpTo.clear();
      final search = DecisionsPage.search.id;

      backend.meanwhile = () =>
          backend.replyToDecision(search, 'And its icon.');
      await searchReplies(tester, backend);
      await settle(tester);

      final first = readsOf(backend, search).first as int;
      expect(readsOf(backend, search), [first, first + 1]);
    },
  );

  testWidgets(
    "Given Design pages' page open in the side panel, your note n1 on it, "
    "when its agent replies in n1's thread, and again while that reply's read is on its way, "
    'then the first read of the page says the first reply, and the next the second.',
    (tester) async {
      final backend = PagesPage.backend();
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester);
      backend.readsUpTo.clear();
      const page = PagesPage.id;

      backend
        ..meanwhile = (() => backend.replyInPageNote(page, 'n1', 'Rounder.'))
        ..replyInPageNote(page, 'n1', 'Softer now.');
      await letPageSettle(tester);

      final first = readsOf(backend, page).first as int;
      expect(readsOf(backend, page), [first, first + 1]);
    },
  );

  testWidgets(
    "Given a page's notes in the margin, n1's card folded with its agent's reply n2 unread, "
    "when the card is clicked, and its agent replies again while the read of n1's thread is on its way, "
    'then the first read of the thread says n2, and the next n5.',
    (tester) async {
      final backend = unreadBackend(
        thread: [PagesPage.note, PagesPage.reply, PagesPage.n4],
        unread: {'n1'},
      );
      // The card is found by its name for a screen reader.
      final semantics = tester.ensureSemantics();
      await startWithPage(tester, backend, webWith());
      await openPageExpanded(tester);
      await openThreads(tester);
      backend.meanwhile = () =>
          backend.replyInPageNote(PagesPage.id, 'n1', 'Rounder.');

      await tester.tap(n1Card);
      await letPageSettle(tester);
      semantics.dispose();

      expect(readsOf(backend, (PagesPage.id, 'n1')), [2, 5]);
    },
  );

  testWidgets('Given A context with no window, its reply of 15:21 unread, '
      'when its line is clicked, and its agent replies at 15:55 while the read is on its way, '
      'then the first read says 15:21, and the next 15:55.', (tester) async {
    final backend = Threaded.backend();
    await startThreaded(tester, backend);
    backend.meanwhile = () => backend
      ..tellThread(Threaded.contextReplied)
      ..writeToThread(Threaded.context.id, [Threaded.laterReply]);

    await tapThenSettle(tester, lineOf(Threaded.context));

    expect(readsOf(backend, Threaded.context.id), [
      Threaded.at(15, 21),
      Threaded.at(15, 55),
    ]);
  });

  group('Given Brief, its last news for you of 14:10,', () {
    late FakeBackend backend;

    Chat brief(DateTime forYouAt, {DateTime? seenAt}) => DecisionsPage.brief
        .copyWith(newsAt: forYouAt, forYouAt: forYouAt, seenAt: seenAt);

    final drawn = DateTime(2026, 11, 6, 14, 10);
    final since = DateTime(2026, 11, 6, 14, 11);

    setUp(() {
      backend = DecisionsPage.backend(decisions: const [])
        ..chats = chatsWith(brief(drawn));
    });

    testWidgets(
      'when you open it, and its agent answers at 14:11 while that is on its way, '
      'then the first call says 14:10, and the next 14:11.',
      (tester) async {
        await startOn(tester, backend);
        backend.readsUpTo.clear();
        backend.meanwhile = () => backend.chats = chatsWith(brief(since));

        await showChat(tester, DecisionsPage.brief.id);
        await settle(tester);

        expect(
          [
            for (final at in readsOf(backend, DecisionsPage.brief.id))
              (at! as DateTime).toLocal(),
          ],
          [drawn, since],
        );
      },
    );
  });

  testWidgets(
    'Given the review, its second commit landed since your last look, '
    'when Seen is pressed, '
    'then it says the head drawn of each of its folders.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(
            seenHead: ReviewPage.first,
            since: [ReviewPage.second],
          ),
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      backend.readsUpTo.clear();

      await tester.tap(inReview(find.text('Seen')));
      await letPageSettle(tester);

      expect(readsOf(backend, ReviewPage.id).single, {
        '': ReviewPage.reviewOf().head,
      });
    },
  );

  test(
    "Given a chat's review that shows its work in ../kestrel-optimizer alone, none in the folder it started in, "
    'when a Seen says what it drew, '
    'then it says that folder alone.',
    () {
      final review = ReviewPage.reviewOf(
        folders: const [
          ReviewFolder(
            key: '../kestrel-optimizer',
            name: 'kestrel-optimizer',
            branch: 'optimizer',
            base: ReviewPage.base,
            head: ReviewPage.second,
          ),
        ],
      );

      final heads = review.heads;

      expect(heads, {'../kestrel-optimizer': ReviewPage.second});
    },
  );
}
