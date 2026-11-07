import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

/// Finds [text] in the open chat's composer.
Finder inComposer(String text) =>
    find.descendant(of: find.byType(Composer), matching: find.text(text));

/// How much of the composer's status line whose words are [text] shows, as
/// it opens or folds.
double shownOf(WidgetTester tester, String text) => tester
    .getSize(
      find
          .ancestor(of: inComposer(text), matching: find.byType(SizeTransition))
          .first,
    )
    .height;

/// Opens [chat] and waits for its view to arrive.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given Design pages open, its agent working on the Projects view, '
    'when the composer shows, '
    'then it says what the agent is doing.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in ChatState.chats)
            if (chat.id == ChatState.designPages.id)
              ChatState.designPages.copyWith(
                status: 'Drawing the Projects view',
              )
            else
              chat,
        ],
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        inComposer('Claude is working: Drawing the Projects view'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Design pages open, its agent working on the Projects view, '
    'when the agent says it does something else, '
    'then the line says so at once, in its place.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in ChatState.chats)
            if (chat.id == ChatState.designPages.id)
              ChatState.designPages.copyWith(
                status: 'Drawing the Projects view',
              )
            else
              chat,
        ],
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      final line = tester.getRect(
        inComposer('Claude is working: Drawing the Projects view'),
      );

      backend.chats = [
        for (final chat in ChatState.chats)
          if (chat.id == ChatState.designPages.id)
            ChatState.designPages.copyWith(
              status: 'Capturing the Projects view',
            )
          else
            chat,
      ];
      await deliver(tester);

      final now = inComposer('Claude is working: Capturing the Projects view');
      expect(tester.getRect(now).topLeft, line.topLeft);
      expect(opacityOf(tester, now), 1);
    },
  );

  testWidgets(
    'Given Design pages open, its agent working on the Projects view, '
    'when its turn ends, '
    'then the line starts folding away.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in ChatState.chats)
            if (chat.id == ChatState.designPages.id)
              ChatState.designPages.copyWith(
                status: 'Drawing the Projects view',
              )
            else
              chat,
        ],
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      final open = shownOf(
        tester,
        'Claude is working: Drawing the Projects view',
      );

      backend.chats = [
        for (final chat in ChatState.chats)
          if (chat.id == ChatState.designPages.id)
            ChatState.designPages.copyWith(
              status: 'Drawing the Projects view',
              state: AgentState.idle,
            )
          else
            chat,
      ];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        shownOf(tester, 'Claude is working: Drawing the Projects view'),
        inExclusiveRange(0, open),
      );
    },
  );

  testWidgets(
    'Given Design pages open, its agent working on the Projects view, '
    'when its turn ends, '
    'then within motion.md\'s limit the line is gone.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in ChatState.chats)
            if (chat.id == ChatState.designPages.id)
              ChatState.designPages.copyWith(
                status: 'Drawing the Projects view',
              )
            else
              chat,
        ],
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = [
        for (final chat in ChatState.chats)
          if (chat.id == ChatState.designPages.id)
            ChatState.designPages.copyWith(
              status: 'Drawing the Projects view',
              state: AgentState.idle,
            )
          else
            chat,
      ];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        inComposer('Claude is working: Drawing the Projects view'),
        findsNothing,
      );
    },
  );

  testWidgets('Given Design pages open with its agent done, '
      'when it starts working on the Projects view, '
      'then the line starts opening.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.chats = [
      for (final chat in ChatState.chats)
        if (chat.id == ChatState.designPages.id)
          ChatState.designPages.copyWith(status: 'Drawing the Projects view')
        else
          chat,
    ];
    await deliver(tester);
    await tester.pump(midMotion);
    final shown = shownOf(
      tester,
      'Claude is working: Drawing the Projects view',
    );
    await tester.pump(motionLimit);

    expect(
      shown,
      inExclusiveRange(
        0,
        shownOf(tester, 'Claude is working: Drawing the Projects view'),
      ),
    );
  });

  testWidgets('Given Search open with its agent done, '
      'when the composer shows, '
      'then it has no status line.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(
      find.descendant(
        of: find.byType(Composer),
        matching: find.textContaining('is working'),
      ),
      findsNothing,
    );
  });
}
