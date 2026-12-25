import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_item.dart';
import 'package:ruddr_flutter/src/shell/phone_line.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'app.dart';
import 'decision_fixtures.dart';
import 'motion.dart';
import 'phone.dart';
import 'phone_decision_fixtures.dart';

/// Finds what [finder] finds on the decision's screen.
Finder onDecision(Finder finder) =>
    find.descendant(of: find.byType(DecisionScreen), matching: finder);

/// The screen of decision [id].
Finder screenOf(DecisionId id) => find.byWidgetPredicate(
  (widget) => widget is DecisionScreen && widget.id == id,
);

/// The decision's field, at its screen's foot on every page.
final decisionField = onDecision(find.byType(EditableText));

/// The golden Answer under the field on an option's page.
final answerButton = onDecision(
  find.descendant(
    of: find.byType(Button),
    matching: find.textContaining(RegExp(r'^Answer\b')),
  ),
);

/// Finds the words of a decision's block, drawn as rich text, on the
/// decision's screen.
Finder wordsOnDecision(String words) =>
    onDecision(find.text(words, findRichText: true));

/// Which of the options titled [titles] read ticked on the question's page,
/// to a file that reads semantics.
List<bool> ticked(WidgetTester tester, List<String> titles) => [
  for (final title in titles)
    isSemantics(isChecked: true).matches(
      tester.getSemantics(onDecision(find.text(title))),
      <Object?, Object?>{},
    ),
];

/// Starts the app on [backend] at the phone drawing's size, at [at], the
/// card state's time unless given, with what [overrides] give, as the
/// images the clip picks, and lets Home read the decisions.
Future<void> showHome(
  WidgetTester tester,
  FakeBackend backend, {
  DateTime? at,
  List<Override> overrides = const [],
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(at ?? DecisionsPage.drawnAt),
    overrides: overrides,
  );
  await readDecisions(tester);
}

/// Starts the app as [showHome] does, opens decision [id] on its own screen
/// over Home, as its row does, and lets it slide in.
Future<void> showPhoneDecision(
  WidgetTester tester,
  FakeBackend backend,
  DecisionId id, {
  DateTime? at,
  List<Override> overrides = const [],
}) async {
  await showHome(tester, backend, at: at, overrides: overrides);
  await openPhoneDecision(tester, id);
}

/// Opens decision [id] on its own screen, as its row or its card does, and
/// lets it slide in. A page's question, which those open on its page, has one
/// where a window hands it over so.
Future<void> openPhoneDecision(WidgetTester tester, DecisionId id) async {
  final app = ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));
  final panel = app.read(sidePanelProvider.notifier);
  final onPage = (app.read(decisionsProvider).value ?? const <Decision>[]).any(
    (each) => each.id == id && each.onPage,
  );
  if (onPage) {
    app
        .read(phoneLineProvider.notifier)
        .opening(
          () => panel.giveBack(
            app.read(panelOwnerProvider),
            SidePanel(decision: id),
          ),
        );
  } else {
    panel.open(id);
  }
  await tester.pump();
  await settle(tester);
}

/// Opens decision [id] on its own screen over [chat]'s, or with none, [chat],
/// as a call for it does as you tap it on the phone ([openItem]), without
/// letting it slide in.
void openOverChat(WidgetTester tester, DecisionId? id, ChatId chat) => openItem(
  tester.element(find.byType(PhoneShell)) as WidgetRef,
  chat,
  decision: id,
  shows: DecisionShows.ownScreen,
);

/// Opens decision [id] over [chat]'s as [openOverChat] does, and lets it
/// slide in.
Future<void> showOverChat(
  WidgetTester tester,
  DecisionId? id,
  ChatId chat,
) async {
  openOverChat(tester, id, chat);
  await tester.pump();
  await settle(tester);
}

/// Swipes the decision's pages a page to the left, to the next one, and
/// lets them settle: from the page's own side, clear of what in it takes a
/// swipe across it, as a context's wide table does.
Future<void> swipeLeft(WidgetTester tester) async {
  final pages = tester.getRect(onDecision(find.byType(PageView)));
  await tester.flingFrom(
    pages.centerRight.translate(-6, 0),
    const Offset(-300, 0),
    1000,
  );
  await settle(tester);
}

/// Swipes the decision's pages a page to the right, back to the one
/// before, and lets them settle, as [swipeLeft].
Future<void> swipeRight(WidgetTester tester) async {
  final pages = tester.getRect(onDecision(find.byType(PageView)));
  await tester.flingFrom(
    pages.centerLeft.translate(6, 0),
    const Offset(300, 0),
    1000,
  );
  await settle(tester);
}

/// Tells, as the server does when P13's agent settles it on A at 14:34, its
/// thread with its reply to your answer and the settle, B's captures
/// deleted, then its row, settled.
void agentSettlesP13OnA(FakeBackend backend) {
  backend
    ..tellView(PhoneDecisionPage.p13.id, PhoneDecisionPage.p13Settled)
    ..decisions = PhoneDecisionPage.decisionsWith(
      PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
    );
}

/// Taps what [finder] finds and lets what it moves end.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await settle(tester);
}

/// Lets the frames come, a screen's frame apart, while the decision's pages
/// move, until they turn from the page they showed, halfway to the next, for
/// no longer than motion.md's limit.
Future<void> pumpUntilPagesTurn(WidgetTester tester) async {
  const frame = Duration(milliseconds: 16);
  int shows() => tester
      .widget<PageView>(onDecision(find.byType(PageView)))
      .controller!
      .page!
      .round();
  final from = shows();
  for (var passed = Duration.zero; shows() == from; passed += frame) {
    if (passed > motionLimit) throw StateError('The pages never turned.');
    await tester.pump(frame);
  }
}

/// Swipes [pages] pages left from the question's, to an option's page.
Future<void> swipeToOption(WidgetTester tester, {required int pages}) async {
  for (var page = 0; page < pages; page++) {
    await swipeLeft(tester);
  }
}
