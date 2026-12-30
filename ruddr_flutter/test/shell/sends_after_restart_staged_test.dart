import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/cut_off.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/handed_view.dart' show closeRuddr;
import '../support/images.dart';
import '../support/long_lists.dart' show takeListToFoot;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'composer_test.dart' show notSentUnderBox, written;
import 'review_pull_test.dart' show yourReviewCard;
import 'staged_test.dart'
    show
        codex,
        efforts,
        listed,
        openSearch,
        pressCtrlS,
        restOnTheTab,
        searchStaging,
        serverStages,
        tab,
        tabCount;

// A message you staged, and Draft comment on your review, with no connection,
// go by themselves after a restart of the app too (A509, A517; chat.md, *Your
// message shows as you send it*), for a day.

void main() {
  readsSemantics();

  group(
    "Given Check that a Codex chat's card shows terra's efforts. staged in Search, then On the picker's card, keep the efforts on one row. with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = searchStaging([codex]);
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester, {String words = ''}) => openSearch(
        tester,
        backend,
        words: words,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> stageAndClose(WidgetTester tester) async {
        await open(tester, words: efforts);
        cutOff(backend);
        await pressCtrlS(tester);
        await settle(tester);
        await closeWindow(tester);
      }

      testWidgets(
        'when it starts again with the server still out of reach, and the pointer rests on the staged tab, '
        'then its list has it on top of the other, and the box is empty.',
        (tester) async {
          await stageAndClose(tester);

          await open(tester);
          await restOnTheTab(tester);

          expect(
            (listed: listed(tester).join(' / '), box: written(tester)),
            (listed: '$efforts / $codex', box: ''),
          );
        },
      );

      testWidgets(
        'when it starts again with the server there, '
        'then the server stages it once, its box empty, and this device keeps nothing of it.',
        (tester) async {
          await stageAndClose(tester);
          reachAgain(backend);

          await open(tester);

          expect(
            (
              server: serverStages(backend).join(' / '),
              count: tabCount(2).evaluate().length,
              box: written(tester),
              kept: sends.holds,
            ),
            (server: '$efforts / $codex', count: 1, box: '', kept: null),
          );
        },
      );

      testWidgets(
        'when it starts again over a day later with the server there, '
        "then it isn't staged: its words are in the box, saying why.",
        (tester) async {
          await stageAndClose(tester);
          sends.waitADay();
          reachAgain(backend);

          await open(tester);

          expect(
            (
              server: serverStages(backend).join(' / '),
              box: written(tester),
              why: notSentUnderBox('It waited over a day.').evaluate().length,
            ),
            (server: codex, box: efforts, why: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given On the picker's card, keep the efforts on one row. staged in Search with the server out of reach, and brought back into its box, "
    'when Ruddr is closed and starts again with the server there, '
    'then the box holds it, and the server stages nothing.',
    (tester) async {
      final backend = searchStaging();
      final sends = SendsOnDevice();
      Future<void> open({String words = ''}) => openSearch(
        tester,
        backend,
        words: words,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open(words: efforts);
      cutOff(backend);
      await pressCtrlS(tester);
      await settle(tester);
      await tester.tap(tab);
      await settle(tester);

      await closeRuddr(tester);
      reachAgain(backend);
      await open();

      expect(
        (box: written(tester), server: serverStages(backend).length),
        (box: efforts, server: 0),
      );
    },
  );

  testWidgets(
    'Given a picture pasted in Search after "Look at " and staged with the server out of reach, which had not kept the picture yet, '
    'when Ruddr is closed and starts again with the server there, '
    'then the server stages the words with the picture.',
    (tester) async {
      final backend = searchStaging();
      final sends = SendsOnDevice();
      final given = GivenImages(clipboard: searchScreen());
      await openSearch(
        tester,
        backend,
        words: 'Look at ',
        overrides: [
          ...cutOffStart(backend, sends: sends),
          given.override,
        ],
      );
      backend.boxDrafts.putUpsWait.add(Completer<void>().future);
      cutOff(backend);
      await pasteWithCtrlV(tester);
      await pressCtrlS(tester);
      await settle(tester);

      await closeWindow(tester);
      reachAgain(backend);
      await openSearch(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

      final staged = backend.draftOf(ChatState.search.id)!.staged.single.box;
      expect(
        (
          staged.text.trim(),
          [for (final image in staged.images) image.at],
        ).toString(),
        ('Look at', [8]).toString(),
      );
    },
  );

  group(
    "Given a comment of your review of PR #212 drafted, Draft comment clicked on it with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
        );
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewExpanded(tester);
        await openConversation(tester);
        await takeListToFoot(tester, conversation);
      }

      Future<void> askAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await tester.tap(inConversation(find.text('Draft comment')));
        await letPageSettle(tester);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server there, '
          'then its agent is asked once, under the id it first went with.', (
        tester,
      ) async {
        await askAndClose(tester);
        reachAgain(backend);

        await open(tester);

        expect(
          (
            asked: backend.pageNotes.length,
            ids: backend.noteSendIds.toSet().length,
            kept: sends.holds,
          ),
          (asked: 1, ids: 1, kept: null),
        );
      });

      testWidgets(
        'when it starts again over a day later with the server there, '
        "then its agent isn't asked, and Draft comment takes a click.",
        (tester) async {
          await askAndClose(tester);
          sends.waitADay();
          reachAgain(backend);

          await open(tester);

          final button = tester.widget<Button>(
            yourReviewCard(find.widgetWithText(Button, 'Draft comment')),
          );
          expect(
            (
              asked: backend.pageNotes.length,
              clicks: button.onPressed != null,
              kept: sends.holds,
            ),
            (asked: 0, clicks: true, kept: null),
          );
        },
      );
    },
  );
}
