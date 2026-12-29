import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/composer_test.dart' show written;
import '../shell/on_its_way_test.dart' show Unwritten, send;
import '../shell/staged_foot_test.dart' show inView;
import '../shell/staged_test.dart'
    show box, efforts, onALongThread, serverStages, stagedId, tab;
import '../shell/thread_view_test.dart' show bubbleRect;
import '../shell/to_the_latest_test.dart' show scrollUp;
import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'staged_test.dart' show openSearchOnThePhone;

// On the phone too, what's staged never covers what ends the thread, so a
// tap there is never the tab's (A555), as on the desktop
// (test/shell/staged_foot_test.dart).

void main() {
  readsSemantics();

  testWidgets(
    "Given Search open on the phone, On the picker's card, keep the efforts on one row. staged, B it is. on its way with the computer out of reach, "
    'when Cancel under it is tapped, and the computer is back, '
    'then B it is. is in the box and never reached the server, and what was staged still is.',
    (tester) async {
      final backend = CutOff(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      )..stageElsewhere(ChatState.search.id, efforts);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await showChat(tester, ChatState.search.id);
      backend.goAway();
      await send(tester, 'B it is.');
      await settle(tester);

      await tester.tap(find.text('Cancel'));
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
    "Given Search open on the phone, On the picker's card, keep the efforts on one row. staged, B it is. not sent under its Send again, "
    'when Send again is tapped, '
    'then B it is. goes again, and what was staged still is.',
    (tester) async {
      final backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      )..stageElsewhere(ChatState.search.id, efforts);
      await openSearchOnThePhone(tester, backend);
      await send(tester, 'B it is.');
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);

      await tester.tap(find.text('Send again'));
      await settle(tester);

      expect(
        (sent: '${backend.sent}', staged: '${serverStages(backend)}'),
        (
          sent:
              '[(${ChatState.search.id}, B it is.), (${ChatState.search.id}, B it is.)]',
          staged: '[$efforts]',
        ),
      );
    },
  );

  testWidgets(
    'Given Search open on the phone at the foot of a long thread, nothing staged, '
    "when another device stages On the picker's card, keep the efforts on one row., "
    'then the latest message stands clear of the tab.',
    (tester) async {
      final backend = onALongThread();
      await openSearchOnThePhone(tester, backend);

      await stageThere(tester, backend, efforts);

      expect(
        bubbleRect(tester, 'Message 40').bottom,
        lessThanOrEqualTo(tester.getRect(tab).top),
      );
    },
  );

  testWidgets(
    'Given Search open on the phone scrolled up a long thread, nothing staged, '
    "when another device stages On the picker's card, keep the efforts on one row., "
    'then what you read stays where it is.',
    (tester) async {
      final backend = onALongThread();
      await openSearchOnThePhone(tester, backend);
      await scrollUp(tester, 900);
      final read = inView(tester);
      final stood = bubbleRect(tester, read).top;

      await stageThere(tester, backend, efforts);

      expect(
        bubbleRect(tester, read).top,
        moreOrLessEquals(stood, epsilon: .5),
      );
    },
  );

  testWidgets(
    "Given Search open on the phone at the foot of a long thread, On the picker's card, keep the efforts on one row. staged, "
    'when another device discards it, '
    'then the latest message stands as far over the box as it stood over the tab.',
    (tester) async {
      final backend = onALongThread([efforts]);
      await openSearchOnThePhone(tester, backend);
      final stood =
          tester.getRect(tab).top - bubbleRect(tester, 'Message 40').bottom;

      await discardThere(tester, backend, efforts);

      expect(
        tester.getRect(box).top - bubbleRect(tester, 'Message 40').bottom,
        moreOrLessEquals(stood, epsilon: 1),
      );
    },
  );

  testWidgets(
    "Given Search open on the phone scrolled up a long thread, On the picker's card, keep the efforts on one row. staged, "
    'when another device discards it, '
    'then what you read stays where it is.',
    (tester) async {
      final backend = onALongThread([efforts]);
      await openSearchOnThePhone(tester, backend);
      await scrollUp(tester, 900);
      final read = inView(tester);
      final stood = bubbleRect(tester, read).top;

      await discardThere(tester, backend, efforts);

      expect(
        bubbleRect(tester, read).top,
        moreOrLessEquals(stood, epsilon: .5),
      );
    },
  );
}

/// Another device stages [words] in Search, and what that moves here rests.
Future<void> stageThere(
  WidgetTester tester,
  FakeBackend backend,
  String words,
) async {
  backend.stageElsewhere(ChatState.search.id, words);
  await deliver(tester);
  await settle(tester);
}

/// Another device discards [words], staged in Search, and what that moves
/// here rests.
Future<void> discardThere(
  WidgetTester tester,
  FakeBackend backend,
  String words,
) async {
  backend.discardElsewhere(ChatState.search.id, stagedId(backend, words));
  await deliver(tester);
  await settle(tester);
}
