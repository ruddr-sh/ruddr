import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_send_notes.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// While your notes on a page wait to go together, the phone's bar has Send
// notes left of Threads (L608), as the desktop's has it (S81).

/// A server out of reach, which takes no Send notes.
final class _OutOfReach extends FakeBackend {
  _OutOfReach()
    : super(
        chats: [PagesPage.chat],
        threads: {
          PagesPage.chat.id: [PagesPage.card],
        },
        pages: [PagesPage.together],
        pageViews: {PagesPage.id: pageWithNotes(1)},
      );

  @override
  Future<void> sendPageNotes(PageId id) =>
      Future.error(const Refused('Ruddr is out of reach'));
}

void main() {
  readsSemantics();

  group(
    'Given the decisions page going together open on the phone, none of your notes waiting,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: pageWithNotes(0),
        ),
      );

      testWidgets('when it shows, '
          'then its bar has no Send notes.', (tester) async {
        await openPageOnPhone(tester, backend);

        expect(phoneSendNotes, findsNothing);
      });

      testWidgets('when you add a note, '
          'then its bar has Send notes counting 1, left of Threads.', (
        tester,
      ) async {
        await openPageOnPhone(tester, backend);

        backend.tellPage(PagesPage.id, pageWithNotes(1));
        await letPageSettle(tester);

        expect(phoneSendCount('1'), findsOneWidget);
        expect(
          tester.getRect(phoneSendNotes).right,
          lessThanOrEqualTo(tester.getRect(phoneBarButton(Glyphs.thread)).left),
        );
      });

      testWidgets(
        'when you add a note, '
        'then midway Send notes is opening in, narrower than once it stands.',
        (tester) async {
          await openPageOnPhone(tester, backend);

          backend.tellPage(PagesPage.id, pageWithNotes(1));
          await deliver(tester);
          await tester.pump(midMotion);
          final fold = find
              .ancestor(
                of: phoneSendNotes,
                matching: find.bySubtype<SizeTransition>(),
              )
              .first;
          final midway = tester.getSize(fold).width;
          await letPageSettle(tester);

          expect(midway, inExclusiveRange(0, tester.getSize(fold).width));
        },
      );

      testWidgets('when you add two notes, '
          'then Send notes counts 2.', (tester) async {
        await openPageOnPhone(tester, backend);

        backend.tellPage(PagesPage.id, pageWithNotes(2));
        await letPageSettle(tester);

        expect(phoneSendCount('2'), findsOneWidget);
      });
    },
  );

  group(
    'Given the decisions page going together open on the phone, a note of yours waiting,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.together,
          view: pageWithNotes(1),
        ),
      );

      testWidgets(
        'when it shows, '
        'then Send notes is its icon alone, its words read out and in its tip.',
        (tester) async {
          await openPageOnPhone(tester, backend);

          expect(phoneSendCount('Send notes'), findsNothing);
          expect(
            find.descendant(
              of: phoneSendNotes,
              matching: find.bySemanticsLabel(RegExp('Send notes')),
              matchRoot: true,
            ),
            findsWidgets,
          );
          expect(inPhoneBar(findTip('Send notes')), findsOneWidget);
        },
      );

      testWidgets('when you tap Send notes, '
          "then the server sends the page's notes, and Send notes goes.", (
        tester,
      ) async {
        await openPageOnPhone(tester, backend);

        await tester.tap(phoneSendNotes);
        await letPageSettle(tester);

        expect(backend.notesSent, [PagesPage.id]);
        expect(phoneSendNotes, findsNothing);
      });
    },
  );

  testWidgets(
    'Given the decisions page open on the phone, a note of yours waiting, the server out of reach, '
    'when you tap Send notes, '
    'then it stays, still counting 1.',
    (tester) async {
      await openPageOnPhone(tester, _OutOfReach());

      await tester.tap(phoneSendNotes);
      await letPageSettle(tester);
      final refused = tester.takeException();

      expect(refused, isA<Refused>());
      expect(phoneSendCount('1'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the decisions page open on the phone, its notes going at once, a note of yours on it, '
    'when it shows, '
    'then its bar has no Send notes.',
    (tester) async {
      await openPageOnPhone(
        tester,
        PagesPage.backend(row: PagesPage.atOnce, view: pageWithNotes(1)),
      );

      expect(phoneSendNotes, findsNothing);
    },
  );

  testWidgets(
    'Given Design pages open on the phone, your note on its review waiting, '
    'when the review opens, '
    "then the review's bar has Send notes counting 1.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
      );

      expect(phoneSendCount('1'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone 360 points wide, twelve of your notes waiting on the decisions page, '
    'when it shows, '
    'then its title ends before Send notes, and Threads stands whole inside the bar.',
    (tester) async {
      await openPageOnPhone(
        tester,
        PagesPage.backend(row: PagesPage.together, view: pageWithNotes(12)),
        size: const Size(360, 800),
      );

      final title = tester.getRect(
        inPhoneBar(find.textContaining('v1', findRichText: true)).first,
      );
      expect(
        title.right,
        lessThanOrEqualTo(tester.getRect(phoneSendNotes).left),
      );
      expect(
        tester.getRect(phoneBarButton(Glyphs.thread)).right,
        lessThanOrEqualTo(360),
      );
    },
  );
}
