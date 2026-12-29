import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;

import '../shell/answer_lost_test.dart' show builds, loseNextAnswer;
import '../shell/composer_test.dart' show written;
import '../shell/feedback_test.dart' show sendIt;
import '../shell/goes_once_test.dart' show searchCutOff, sends;
import '../shell/on_its_way_test.dart' show send;
import '../shell/staged_test.dart'
    show efforts, listed, rowOf, searchStaging, serverStages, stack;
import '../support/app.dart' show deliver;
import '../support/cut_off.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart' show settle;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart'
    show pressRowLong, startOnHarborPhone, tapInRowMenu;
import '../support/semantics.dart';
import '../support/sign_in.dart' show clickAndSettle;
import 'feedback_test.dart' show readSearchThenHome, tapSendFeedbackInMachine;
import 'staged_test.dart' show openSearchOnThePhone;

// What you send from the phone goes in once too (A509; S714), as from the
// desktop (test/shell/goes_once_test.dart).

void main() {
  readsSemantics();

  testWidgets(
    "Given Search open on the phone, its box holding On the picker's card, keep the efforts on one row., the server at the app's build, "
    'when Send is pressed long, its answer lost, and the server then takes it, '
    'then the server stages it once.',
    (tester) async {
      final backend = searchStaging();
      final takes = loseNextAnswer(backend);
      await openSearchOnThePhone(
        tester,
        backend,
        words: efforts,
        overrides: builds(backend, app: 1300, server: 1300),
      );

      await tester.longPress(find.byType(SendButton));
      takes.complete();
      await deliver(tester);
      await settle(tester);

      expect(
        [serverStages(backend), sends(backend)],
        [
          [efforts],
          (asked: 2, ids: 1),
        ],
      );
    },
  );

  testWidgets(
    "Given Search open on the phone, its box holding On the picker's card, keep the efforts on one row., the server at the app's build, "
    'when Send is pressed long, its answer lost, 10 s pass and the tab is pressed long, '
    'then its row in the sheet says On its way under its words.',
    (tester) async {
      final backend = searchStaging();
      loseNextAnswer(backend);
      await openSearchOnThePhone(
        tester,
        backend,
        words: efforts,
        overrides: builds(backend, app: 1300, server: 1300),
      );

      await tester.longPress(find.byType(SendButton));
      await tester.pump(Acts.wait);
      await tester.longPress(stack);
      await settle(tester);

      final row = tester.getRect(rowOf(efforts));
      final late = tester.getRect(find.text('On its way'));
      expect(
        (listed: listed(tester).single, under: late.top >= row.bottom),
        (listed: efforts, under: true),
      );
    },
  );

  testWidgets(
    "Given Search open on the phone, On the picker's card, keep the efforts on one row. staged there with the computer out of reach, "
    'when B it is. is sent, its Cancel tapped, and the computer is back, '
    'then B it is. is in the box and never reached the server, which holds the staged one.',
    (tester) async {
      final backend = searchCutOff();
      await openSearchOnThePhone(
        tester,
        backend,
        words: efforts,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      backend.goAway();
      await tester.longPress(find.byType(SendButton));
      await settle(tester);

      await send(tester, 'B it is.');
      // At its end: the tab of what's staged stands over the rest.
      await tester.tapAt(
        tester.getRect(find.text('Cancel')).centerRight - const Offset(4, 0),
      );
      await settle(tester);
      await comeBack(tester, backend);

      expect(
        (
          box: written(tester),
          reached: '${backend.reached}',
          staged: '${serverStages(backend)}',
        ),
        (box: 'B it is.', reached: '[]', staged: '[$efforts]'),
      );
    },
  );

  testWidgets(
    "Given Ask an agent's sheet open from harbor's PR #5602's row on the phone, and the answer to the next ask lost, "
    'when Docs pass is tapped, and again once the server took it, '
    'then Docs pass is given the review once.',
    (tester) async {
      final backend = HarborAsk.backend();
      final takes = loseNextAnswer(backend);
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, HarborAsk.pull.number);
      await tapInRowMenu(tester, 'Ask an agent');

      await clickInSheet(tester, 'Docs pass');
      tester.takeException();
      takes.complete();
      await deliver(tester);
      await clickInSheet(tester, 'Docs pass');

      expect(
        (given: backend.reviewsGiven.length, sends: sends(backend)),
        (given: 1, sends: (asked: 2, ids: 1)),
      );
    },
  );

  testWidgets(
    "Given Send feedback's form open on the phone on Search's reply, and the answer to the next report lost, "
    'when Send it is tapped, and again once the server took it, '
    'then it is reported once.',
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.search],
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await readSearchThenHome(tester, backend);
      await tapSendFeedbackInMachine(tester);
      final takes = loseNextAnswer(backend);

      await clickAndSettle(tester, sendIt);
      takes.complete();
      await deliver(tester);
      await clickAndSettle(tester, sendIt);

      expect(
        (reported: backend.answersReported.length, sends: sends(backend)),
        (reported: 1, sends: (asked: 2, ids: 1)),
      );
    },
  );
}
