import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show TypeItScreen;
import 'package:ruddr_flutter/src/shell/agent_card.dart' show NewChatCard;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/decision_field.dart' show DecisionFoot;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../shell/copy_test.dart' show answerOpens;
import '../support/app.dart';
import '../support/chat_menu.dart' show archivedBar;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/motion.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pages.dart'
    show
        FakePageWeb,
        doorTo,
        openPageIn,
        openThreads,
        startPhoneWithPage,
        thePage,
        theSheet;
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show showOverChat;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show cardOf, newThreadBox, startThreadedPhone;
import 'tablet_test.dart' show startOnTablet, tablet;

// What you read and write in stands in the middle of a tablet's screen, no
// wider than a chat's thread, and a sheet in the middle too; a phone turned
// sideways keeps its whole width, as its height is what it's short of (A655;
// shell.md, *Sideways, a phone keeps the phone's frame*).

/// How [finder] stands across the screen: in its middle, with room on both
/// sides, from side to side, with the same narrow margin at each, or aside.
String _across(WidgetTester tester, Finder finder) {
  final screen = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final at = tester.getRect(finder);
  final (left, right) = (at.left, screen - at.right);
  if ((left - right).abs() > 2) return 'aside';
  return left > screen / 10 ? 'in the middle' : 'from side to side';
}

/// Whether [one] and [other] start and end at the same places across the
/// screen, to the pixel they're drawn on.
bool _inLine(WidgetTester tester, Finder one, Finder other) {
  final (a, b) = (tester.getRect(one), tester.getRect(other));
  return (a.left - b.left).abs() <= 1 && (a.right - b.right).abs() <= 1;
}

/// Whether [one] starts no later than [other] across the screen, and ends no
/// sooner.
bool _spans(WidgetTester tester, Finder one, Finder other) {
  final (a, b) = (tester.getRect(one), tester.getRect(other));
  return a.left <= b.left && b.right <= a.right;
}

/// The chat's box.
Finder get _box => find.byType(MessageBox);

/// A chat at rest whose agent answered at length.
FakeBackend _answered() => FakeBackend(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: FormattedState.thread},
);

void main() {
  readsSemantics();

  testWidgets('Given a chat whose agent answered at length, '
      'when it is opened on a tablet, '
      'then its answer stands in the middle, in line with its box (A655).', (
    tester,
  ) async {
    await startOnTablet(tester, _answered());

    await showChat(tester, ChatState.search.id);

    expect(
      (
        answer: _across(tester, messageOf(answerOpens)),
        inLine: _inLine(tester, messageOf(answerOpens), _box),
      ),
      (answer: 'in the middle', inLine: true),
    );
  });

  testWidgets(
    'Given a chat whose agent answered at length, '
    'when it is opened on a phone turned sideways, '
    'then its answer goes from side to side, its box as wide at the least (A655).',
    (tester) async {
      setWindowSize(tester, phoneSideways);
      await pumpApp(tester, backend: _answered(), onPhone: true);

      await showChat(tester, ChatState.search.id);

      expect(
        (
          answer: _across(tester, messageOf(answerOpens)),
          box: _spans(tester, _box, messageOf(answerOpens)),
        ),
        (answer: 'from side to side', box: true),
      );
    },
  );

  testWidgets('Given an archived chat whose agent answered at length, '
      'when it is opened on a phone turned sideways, '
      'then the bar with its Reopen is as wide as its answer (A655).', (
    tester,
  ) async {
    setWindowSize(tester, phoneSideways);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          ChatState.search.copyWith(archivedAt: DateTime(2026, 11, 6, 14)),
        ],
        threads: {ChatState.search.id: FormattedState.thread},
      ),
      onPhone: true,
    );

    await showChat(tester, ChatState.search.id);

    // The card it draws, its margin around it.
    final bar = find
        .descendant(of: archivedBar, matching: find.byType(Container))
        .first;
    expect(_spans(tester, bar, messageOf(answerOpens)), isTrue);
  });

  testWidgets("Given a chat with threads on a tablet, "
      'when its Threads is opened, '
      "then its cards and a new thread's box stand in the middle (A655).", (
    tester,
  ) async {
    await startThreadedPhone(tester, Threaded.backend(), size: tablet);

    await tester.tap(doorTo(PanelKind.threads));
    await settle(tester);

    expect(
      (
        card: _across(tester, cardOf(Threaded.context)),
        box: _across(tester, newThreadBox),
      ),
      (card: 'in the middle', box: 'in the middle'),
    );
  });

  testWidgets(
    'Given a decision of three options, '
    'when it is opened over its chat on a tablet, '
    'then what it asks starts in line with the box at its foot, which stands in the middle (A655).',
    (tester) async {
      await startOnTablet(tester, DecisionsPage.backend());
      await showChat(tester, DecisionsPage.designPages.id);

      await showOverChat(
        tester,
        DecisionsPage.p8.id,
        DecisionsPage.designPages.id,
      );

      final box = find.descendant(
        of: find.byType(DecisionFoot),
        matching: _box,
      );
      final asks = tester.getRect(find.text(DecisionsPage.p8Question));
      expect(
        (
          box: _across(tester, box),
          asks: (asks.left - tester.getRect(box).left).abs() <= 1,
        ),
        (box: 'in the middle', asks: true),
      );
    },
  );

  testWidgets(
    'Given Home on a tablet, '
    'when New chat is tapped, '
    "then the new chat's card stands in the middle, in line with its box (A655).",
    (tester) async {
      await startOnTablet(tester, FakeBackend(chats: ChatState.atRest));

      await tapPlus(tester);
      await settle(tester);

      expect(
        (
          card: _across(tester, find.byType(NewChatCard)),
          inLine: _inLine(tester, find.byType(NewChatCard), _box),
        ),
        (card: 'in the middle', inLine: true),
      );
    },
  );

  testWidgets(
    'Given a tablet that keeps no PC, '
    'when Type it instead is tapped, '
    'then its Pair stands in the middle, in line with the fields over it (A655).',
    (tester) async {
      await showPairingPhone(
        tester,
        unpairedPhone(),
        scanner: StillScanner(),
        size: tablet,
      );

      await tapAndSlide(tester, find.text('Type it instead'));

      final pair = find.descendant(
        of: find.byType(TypeItScreen),
        matching: find.widgetWithText(Button, 'Pair'),
      );
      final fields = find.descendant(
        of: find.byType(TypeItScreen),
        matching: find.byType(EditableText),
      );
      final (at, first) = (tester.getRect(pair), tester.getRect(fields.first));
      expect(
        (
          pair: _across(tester, pair),
          fields: at.left <= first.left && first.right <= at.right,
        ),
        (pair: 'in the middle', fields: true),
      );
    },
  );

  testWidgets('Given Home on a tablet, '
      "when a chat's row is held, "
      'then its sheet rises in the middle (A655).', (tester) async {
    await startOnTablet(tester, FakeBackend(chats: ChatState.atRest));

    await tester.longPress(chatRowOf('Search'));
    await settle(tester);

    expect(_across(tester, find.byType(MenuPanel)), 'in the middle');
  });

  testWidgets('Given Home on a tablet, '
      "when a chat's row is held, and the screen tapped beside its sheet, "
      'then its sheet closes (A655).', (tester) async {
    await startOnTablet(tester, FakeBackend(chats: ChatState.atRest));
    await tester.longPress(chatRowOf('Search'));
    await settle(tester);
    final sheet = tester.getRect(find.byType(MenuPanel));

    await tester.tapAt(Offset(sheet.left / 2, sheet.center.dy));
    await settle(tester);

    expect(find.byType(MenuPanel), findsNothing);
  });

  testWidgets('Given Home on a phone turned sideways, '
      "when a chat's row is held, "
      'then its sheet spans the screen (A655).', (tester) async {
    setWindowSize(tester, phoneSideways);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      onPhone: true,
    );

    await tester.longPress(chatRowOf('Search'));
    await settle(tester);

    expect(_across(tester, find.byType(MenuPanel)), 'from side to side');
  });

  testWidgets(
    'Given a page open over its chat on a tablet, '
    'when its Threads is tapped, '
    'then its sheet rises in the middle, the page as wide as the screen under it (A655).',
    (tester) async {
      await startPhoneWithPage(
        tester,
        PagesPage.backend(),
        FakePageWeb(),
        size: tablet,
      );
      await showChat(tester, PagesPage.chat.id);
      await openPageIn(tester);

      await openThreads(tester);

      expect(
        (sheet: _across(tester, theSheet), page: _across(tester, thePage)),
        (sheet: 'in the middle', page: 'from side to side'),
      );
    },
  );
}
