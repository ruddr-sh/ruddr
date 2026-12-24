import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/star.dart';
import 'package:ruddr_flutter/src/shell/star_ask.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import 'app.dart';
import 'captures.dart' show setDesktopDrawingSize;
import 'fixtures.dart';
import 'links.dart';
import 'motion.dart';

// The ask for a star (stars.md; the stars page): its card at the foot of
// Chats, its thanks, and Star Ruddr behind the R.

/// The card at the foot of Chats, while it shows.
final starCard = find.byType(StarCardView);

/// What [finder] finds in the card.
Finder inStarCard(Finder finder) =>
    find.descendant(of: starCard, matching: finder);

/// The words the card shows, in order: its title, its line and its
/// button's.
List<String> starCardWords(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inStarCard(find.byType(Text))))
    ?text.data,
];

/// The card's ✕.
final starCardClose = inStarCard(
  find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost && widget.label == StarCardView.closeLabel,
  ),
);

/// Docs pass and Ship 2.1, at rest, neither waiting on you.
final quietChats = [MadeUp.docsPass, MadeUp.ship];

/// A decision on Docs pass that waits on you, opened at 14:30.
final docsDecision = Decision(
  id: const DecisionId(81),
  project: MadeUp.harbor.id,
  topic: 'guide',
  code: 'p1',
  chat: MadeUp.docsPass.id,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14, 30),
);

/// [docsDecision]'s question and options.
final docsDecisionView = DecisionView(
  version: 1,
  blocks: const [
    DecisionBlock(id: 'q', text: 'Which guide goes first?'),
    DecisionBlock(id: 'A', title: 'Install'),
    DecisionBlock(id: 'B', title: 'Tour'),
  ],
);

/// The fake server on [chats], asking for a star as [ask] says.
FakeBackend starBackend({
  required List<Chat> chats,
  required StarAsk? ask,
  StarOutcome? outcome,
}) => FakeBackend(
  chats: chats,
  decisionViews: {docsDecision.id: docsDecisionView},
  starAsk: ask,
)..starOutcome = outcome;

/// Starts the window on [backend] at a desktop drawing's size, links
/// opening into [links], and lets it come to rest; [onPhone], on a phone or
/// a tablet, which lays the app out as the desktop's at that size, its rail
/// and all.
Future<void> startForStars(
  WidgetTester tester,
  FakeBackend backend,
  OpenedLinks links, {
  bool onPhone = false,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: onPhone ? null : FakeFrame(),
    onPhone: onPhone,
    overrides: [links.override],
  );
  await settle(tester);
}

/// Lets [starQuiet] pass with nothing typed, clicked or scrolled, and the
/// card come to rest.
Future<void> waitQuiet(WidgetTester tester) async {
  await tester.pump(starQuiet);
  await settle(tester);
}
