import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabMark;

import '../shell/agent_card_models_test.dart'
    show claudeBeyondItsTabs, modelMenu, searchModels;
import '../shell/new_chat_runs_on_test.dart' show inNewCard;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/templates.dart';
import 'new_team_sheet_test.dart' show showBuildTeamsChat;

// An agent's card on the phone says its models' names whole (L657): a new
// chat's and a team member's alike, a name cut only where nothing else can
// give way. Short of room, the tabs' sides narrow, then each is as wide as
// its own name, then the tabs stand under their label.

/// Opens a new chat on a phone [size] large, its text at [scale], Claude's
/// tabs Haiku, Sonnet, Opus and Fable, with more models after them.
Future<void> openNewChatOn(
  WidgetTester tester, {
  required Size size,
  required double scale,
}) async {
  setWindowSize(tester, size);
  setTextScale(tester, scale);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest)
      ..models = const [claudeBeyondItsTabs],
  );
  await chooseNewChat(tester);
  await settle(tester);
}

/// Each of [names] as [card]'s tabs draw it, `Sonn…` as `Sonnet, cut`.
List<String> drawnIn(WidgetTester tester, Finder card, List<String> names) => [
  for (final name in names)
    switch (tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.descendant(of: card, matching: find.text(name)),
        matching: find.byType(RichText),
      ),
    )) {
      final drawn when drawn.didExceedMaxLines => '$name, cut',
      _ => name,
    },
];

void main() {
  testWidgets('Given Home on a phone 412 px wide, its text at 100 %, '
      'when New chat is chosen, '
      "then its card says Claude's four models whole.", (tester) async {
    await openNewChatOn(tester, size: phoneDrawing, scale: 1);

    expect(drawnIn(tester, newChatCard, ['Haiku', 'Sonnet', 'Opus', 'Fable']), [
      'Haiku',
      'Sonnet',
      'Opus',
      'Fable',
    ]);
  });

  testWidgets('Given Home on a phone 412 px wide, its text at 160 %, '
      'when New chat is chosen, '
      "then its card says Claude's four models whole.", (tester) async {
    await openNewChatOn(tester, size: phoneDrawing, scale: 1.6);

    expect(drawnIn(tester, newChatCard, ['Haiku', 'Sonnet', 'Opus', 'Fable']), [
      'Haiku',
      'Sonnet',
      'Opus',
      'Fable',
    ]);
  });

  testWidgets('Given Home on a phone 360 px wide, its text at 100 %, '
      'when New chat is chosen, '
      "then its card says Claude's four models whole.", (tester) async {
    await openNewChatOn(tester, size: narrowPhone, scale: 1);

    expect(drawnIn(tester, newChatCard, ['Haiku', 'Sonnet', 'Opus', 'Fable']), [
      'Haiku',
      'Sonnet',
      'Opus',
      'Fable',
    ]);
  });

  testWidgets('Given Home on a phone 360 px wide, its text at 160 %, '
      'when New chat is chosen, '
      "then its card says Claude's four models whole.", (tester) async {
    await openNewChatOn(tester, size: narrowPhone, scale: 1.6);

    expect(drawnIn(tester, newChatCard, ['Haiku', 'Sonnet', 'Opus', 'Fable']), [
      'Haiku',
      'Sonnet',
      'Opus',
      'Fable',
    ]);
  });

  testWidgets('Given a new chat on a phone 412 px wide, on Opus, '
      'when Sonnet is tapped in its card, '
      'then the raised ground stands under Sonnet.', (tester) async {
    await openNewChatOn(tester, size: phoneDrawing, scale: 1);

    await tester.tap(inNewCard('Sonnet'));
    await settle(tester);

    final mark = tester.getRect(
      find.descendant(of: newChatCard, matching: find.byType(TabMark)),
    );
    final name = tester.getRect(inNewCard('Sonnet'));
    expect(mark.center.dx, moreOrLessEquals(name.center.dx, epsilon: 1));
    expect(mark.expandToInclude(name), mark);
  });

  testWidgets(
    'Given a new chat on a phone 360 px wide, its models searched from ⋯ in its card, '
    'when Opus 4.8 is picked, '
    "then its card says Claude's four models and Opus 4.8 whole.",
    (tester) async {
      await openNewChatOn(tester, size: narrowPhone, scale: 1);
      await searchModels(tester);

      await tester.tap(
        find.descendant(of: modelMenu, matching: find.text('Opus 4.8')),
      );
      await settle(tester);

      expect(
        drawnIn(tester, newChatCard, [
          'Haiku',
          'Sonnet',
          'Opus',
          'Fable',
          'Opus 4.8',
        ]),
        ['Haiku', 'Sonnet', 'Opus', 'Fable', 'Opus 4.8'],
      );
    },
  );

  testWidgets(
    'Given New team from Small team on a phone 360 px wide, its coordinator on Claude, '
    "when the coordinator's row is tapped, "
    "then its card says Claude's four models whole.",
    (tester) async {
      await showBuildTeamsChat(tester, narrowPhone);
      await pickInRole(tester, 'Small team');

      await tester.tap(teamRowOf('coordinator'));
      await settle(tester);

      expect(cardOfMember('coordinator'), findsOneWidget);
      expect(
        drawnIn(tester, cardOfMember('coordinator'), [
          'Haiku',
          'Sonnet',
          'Opus',
          'Fable',
        ]),
        ['Haiku', 'Sonnet', 'Opus', 'Fable'],
      );
    },
  );
}
