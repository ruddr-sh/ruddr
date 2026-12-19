import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/card_comes.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_strip.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import 'app.dart';
import 'calls.dart' show containerOf;
import 'captures.dart';
import 'decision_fixtures.dart';
import 'motion.dart';
import 'page_fixtures.dart';
import 'pages.dart';

/// What A351's tests share: a message of yours under a card, which stands
/// where it stood as the card fills in, and the mechanics that open Design
/// pages and bring its records.

/// Your message under the card in Design pages.
final under = YourMessage(
  id: 'under',
  at: DateTime(2026, 11, 6, 14, 40),
  text: 'Under the card.',
);

/// Your message before the card in Design pages, alone in its turn till
/// the card comes after it.
final before = YourMessage(
  id: 'before',
  at: DateTime(2026, 11, 6, 14, 30),
  text: 'Before the card.',
);

/// Your message under the card, as the thread draws it.
Finder get underShown =>
    find.textContaining('Under the card.', findRichText: true);

/// The still bars of what [card] finds, standing for its card while its
/// record is on its way.
Finder barsIn(Finder card) =>
    find.descendant(of: card, matching: find.byType(CardBars));

/// Whether what [within] finds draws [text].
bool drawsIn(Finder within, String text) => find
    .descendant(
      of: within,
      matching: find.textContaining(text, findRichText: true),
    )
    .evaluate()
    .isNotEmpty;

/// P8's question as its card draws it.
Finder get p8Question => find
    .descendant(
      of: find.byType(DecisionCardView),
      matching: find.textContaining(
        DecisionsPage.p8.question,
        findRichText: true,
      ),
    )
    .first;

/// P9's card in Design pages' thread.
Finder get p9CardOf => find.byWidgetPredicate(
  (widget) =>
      widget is DecisionCardView && widget.card.decision == PagesPage.p9.id,
);

/// [count] messages of yours after P8's card, a minute apart from 14:32.
List<ThreadItem> messagesAfterP8(int count) => [
  for (var n = 0; n < count; n++)
    YourMessage(
      id: 'after-p8-$n',
      at: DateTime(2026, 11, 6, 14, 32).add(Duration(minutes: n)),
      text: 'Message ${n + 1} after P8.',
    ),
];

/// Starts the app as a desktop drawing on [backend], shows Design pages,
/// and lets it come to rest.
Future<void> openDesignPages(WidgetTester tester, FakeBackend backend) async {
  await startWithPage(tester, backend, FakePageWeb());
  await settle(tester);
}

/// Starts the app as a desktop drawing on [backend], shows [chat], and
/// lets it come to rest.
Future<void> openOnDesktop(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, chat);
  await settle(tester);
}

/// Starts the app at the phone drawing's size on [backend], pushes Design
/// pages over Home, and lets it come to rest.
Future<void> openDesignPagesOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, DecisionsPage.designPages.id);
  await settle(tester);
}

/// Design pages' records come, held back from its model, each as its own
/// change, and what they fill or fold comes to rest.
Future<void> recordsCome(WidgetTester tester, FakeBackend backend) async {
  backend.partsCome(DecisionsPage.designPages.id, {ModelPart.records});
  await settle(tester);
}

/// Design pages' turn moves on to [items], the records their new cards
/// point at following it (S523), and what it draws comes to rest.
Future<void> turnMovesOn(
  WidgetTester tester,
  FakeBackend backend,
  List<ThreadItem> items,
) async {
  backend.tellModels(
    ChatTurnMoved(
      DecisionsPage.designPages.id,
      ThreadPage(items: items),
      follows: const {ModelPart.records},
    ),
  );
  await settle(tester);
}

/// Design pages' new [items] come, the records their new cards point at
/// following them (S523), and what they draw comes to rest.
Future<void> itemsCome(
  WidgetTester tester,
  FakeBackend backend,
  List<ThreadItem> items,
) async {
  backend.tellModels(
    ChatThreadChanged(
      DecisionsPage.designPages.id,
      ThreadChange(items: items),
      follows: const {ModelPart.records},
    ),
  );
  await settle(tester);
}

/// [page] comes to Design pages, the questions it names following it
/// (S523), and what it draws comes to rest.
Future<void> pageComesAhead(
  WidgetTester tester,
  FakeBackend backend,
  ChatPageState page,
) async {
  backend.tellModels(
    ChatPageChanged(
      DecisionsPage.designPages.id,
      page,
      follows: const {ModelPart.records},
    ),
  );
  await settle(tester);
}

/// [decision]'s record comes after the turn, the items or the page that
/// hold it, then that the records are all in, as the server tells them
/// (S523), and what it fills comes to rest.
Future<void> decisionComesAfter(
  WidgetTester tester,
  FakeBackend backend,
  ChatDecision decision,
) async {
  final chat = DecisionsPage.designPages.id;
  backend
    ..tellModels(ChatDecisionChanged(chat, decision))
    ..tellModels(ChatFollows(chat, const {}));
  await settle(tester);
}

/// Scrolls the open thread up to its top, reading the history above it on
/// the way, and lets it come to rest there.
Future<void> scrollToTop(WidgetTester tester) async {
  for (var drag = 0; drag < 40; drag++) {
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ThreadView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    if (scroll.pixels >= scroll.maxScrollExtent - .5) return;
    await tester.drag(find.byType(ThreadView), const Offset(0, 800));
    await settle(tester);
  }
}

/// Asks [chat]'s state open before it came, when it has no strip to click,
/// as its strip does once it shows, and lets it come to rest.
Future<void> askStateOpen(WidgetTester tester, ChatId chat) async {
  containerOf(tester).read(openStateProvider.notifier).toggle(chat);
  await settle(tester);
}

/// The still bars standing for the blocks of the state open over the
/// thread.
Finder get stateBars => find.descendant(
  of: find.byType(StatePanel),
  matching: find.byType(StillBars),
);

/// The face over the open chat's Threads while they're on their way.
Finder get threadsFace => find.descendant(
  of: find.byType(ChatThreads),
  matching: find.byType(OnItsWayFace),
);
