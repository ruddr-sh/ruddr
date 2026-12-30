import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart' show RuddrApp;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NewNoteCard;

import '../support/app.dart';
import '../support/begun.dart';
import '../support/begun_rows.dart' show newNotePlace;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import 'begun_stays_test.dart' show ruleStands;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'review_notes_test.dart' show ctrlClick, line42;

// A note you've begun on a page waits for its place: it opens again on the
// page's list alone, and its card goes as another of your devices sends it
// (L692).

const begun = 'Too hard for real projects?';

SidePanelNotifier panelOf(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(sidePanelProvider.notifier);

/// Clicks the page's rule on [web] to note it, writes [words] in the new note's
/// box, and has the server keep them.
Future<void> beginOnTheRule(
  WidgetTester tester,
  FakePageWeb web,
  String words,
) async {
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
  await type(tester, pageWords, words);
  await tester.pump(draftPause);
  await deliver(tester);
}

/// Your other device sends the note begun on the page's rule, whose card is
/// open here, with [words].
Future<void> sendFromElsewhere(
  WidgetTester tester,
  FakeBackend backend,
  String words,
) async {
  final on = ruleClicked();
  await backend.noteOnPage(
    PagesPage.id,
    version: 1,
    path: on.path,
    text: on.text,
    address: on.address,
    words: words,
    sendId: 'from-elsewhere',
    box: newNotePlace(tester),
  );
  await deliver(tester);
  await letPageSettle(tester);
}

/// The agent publishes the page's v2, told to every device of yours.
Future<void> publishV2(WidgetTester tester, FakeBackend backend) async {
  backend.publishPage(PagesPage.id, PagesPage.v2);
  backend.tellPage(PagesPage.id, PagesPage.v2);
  await deliver(tester);
  await letPageSettle(tester);
}

/// The versions [web]'s views loaded, in order.
List<int> versionsOf(FakePageWeb web) => [
  for (final surface in web.surfaces)
    for (final load in surface.loads)
      for (final part in load.pathSegments)
        if (RegExp(r'^v?(\d+)$').firstMatch(part) case final match?)
          int.parse(match[1]!),
];

void main() {
  group(
    "Given a note begun on the page's rule, the page closed since, P9 open on it,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(questions: [PagesPage.p9]);
        web = FakePageWeb();
      });

      Future<void> beginAndLeave(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        await beginOnTheRule(tester, web, begun);
        panelOf(tester).close();
        await letPageSettle(tester);
      }

      testWidgets('when the page is opened on P9, '
          'then P9 shows, and no card of a new note.', (tester) async {
        await beginAndLeave(tester);

        await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
        ruleStands(web);
        await letPageSettle(tester);

        expect(find.byType(DecisionPane), findsOneWidget);
        expect(find.byType(NewNoteCard), findsNothing);
      });

      testWidgets(
        'when the page is opened on P9 and you go back to its threads, '
        'then the note is open again, holding your words.',
        (tester) async {
          await beginAndLeave(tester);
          await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
          await letPageSettle(tester);

          panelOf(tester).focusOnPage(const PageList());
          await letPageSettle(tester);
          ruleStands(web);
          await letPageSettle(tester);

          expect(heldIn(tester, pageWords), begun);
        },
      );
    },
  );

  group(
    "Given a note begun on the page's rule on the desktop, its card open,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb();
      });

      Future<void> begin(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        await beginOnTheRule(tester, web, begun);
      }

      testWidgets(
        'when the agent publishes v2, which waits for it, and your phone sends it, '
        'then its card is gone, and the page shows v2.',
        (tester) async {
          await begin(tester);

          await publishV2(tester, backend);
          final waited = !versionsOf(web).contains(2);
          await sendFromElsewhere(tester, backend, begun);
          await letPageSettle(tester);

          expect(waited, isTrue);
          expect(find.byType(NewNoteCard), findsNothing);
          expect(versionsOf(web), contains(2));
        },
      );

      testWidgets('when you empty its box yourself, '
          'then its card stays open.', (tester) async {
        await begin(tester);

        await type(tester, pageWords, '');
        await tester.pump(draftPause);
        await deliver(tester);
        await letPageSettle(tester);

        expect(find.byType(NewNoteCard), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given a new note begun on a review's line 42 on the desktop, its box open, "
    'when your phone sends it, '
    'then its box is gone.',
    (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      await type(
        tester,
        inReview(find.byType(EditableText)),
        'Why return here?',
      );
      await tester.pump(draftPause);
      await deliver(tester);

      await backend.noteOnPage(
        ReviewPage.id,
        version: 0,
        path: '${ReviewPage.picker}:42',
        text: '',
        address: ReviewPage.second,
        words: 'Why return here?',
        sendId: 'from-the-phone',
        box: newNotePlace(tester),
      );
      await deliver(tester);
      await letPageSettle(tester);

      expect(find.byType(NewNoteCard), findsNothing);
    },
  );
}
