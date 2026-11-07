import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/widgets/fold.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// The height Needs you takes in the rail.
double needsYouHeight(WidgetTester tester) => tester
    .getSize(
      find.ancestor(of: find.text('NEEDS YOU'), matching: find.byType(Fold)),
    )
    .height;

void main() {
  testWidgets('Given a chat whose agent asks an Allow?, '
      'when the app starts, '
      'then the rail shows Needs you under its header.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.retryFix]));

    final header = tester.getTopLeft(find.text('Chats'));
    final needsYou = tester.getTopLeft(find.text('NEEDS YOU'));
    expect(needsYou.dy, greaterThan(header.dy));
  });

  testWidgets('Given a chat whose agent stopped, '
      'when the app starts, '
      'then the rail shows Needs you.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: const [
          Chat(
            id: ChatId(1),
            name: 'Retry fix',
            project: 'pebble_sync',
            state: AgentState.stopped,
          ),
        ],
      ),
    );

    expect(find.text('NEEDS YOU'), findsOneWidget);
  });

  testWidgets('Given chats whose agents wait on nothing from you, '
      'when the app starts, '
      'then the rail shows no Needs you.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: const [ChatState.search, ChatState.designPages],
      ),
    );

    expect(find.text('NEEDS YOU'), findsNothing);
  });

  group('Given nothing in Needs you,', () {
    testWidgets('when an agent asks an Allow?, '
        'then Needs you starts opening in.', (tester) async {
      final backend = FakeBackend(chats: const [ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [ChatState.retryFix, ChatState.search];
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final opening = needsYouHeight(tester);
      await tester.pumpAndSettle();

      expect(moving, isTrue);
      expect(opening, inExclusiveRange(0, needsYouHeight(tester)));
    });

    testWidgets('when an agent asks an Allow?, '
        'then Needs you is open within motion.md\'s limit.', (tester) async {
      final backend = FakeBackend(chats: const [ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [ChatState.retryFix, ChatState.search];
      await deliver(tester);
      final frames = await tester.pumpAndSettle(midMotion);

      expect(midMotion * frames, lessThanOrEqualTo(motionLimit));
      expect(find.text('NEEDS YOU'), findsOneWidget);
    });
  });

  group('Given an Allow? in Needs you,', () {
    testWidgets('when it is answered, '
        'then Needs you starts folding away.', (tester) async {
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);
      final open = needsYouHeight(tester);

      backend.chats = [_answered(ChatState.retryFix)];
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(needsYouHeight(tester), inExclusiveRange(0, open));
    });

    testWidgets('when it is answered, '
        'then Needs you is gone within motion.md\'s limit.', (tester) async {
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);

      backend.chats = [_answered(ChatState.retryFix)];
      await deliver(tester);
      final frames = await tester.pumpAndSettle(midMotion);

      expect(midMotion * frames, lessThanOrEqualTo(motionLimit));
      expect(find.text('NEEDS YOU'), findsNothing);
    });
  });

  testWidgets('Given reduced motion and nothing in Needs you, '
      'when an agent asks an Allow?, '
      'then one frame opens Needs you and nothing moves.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: const [ChatState.search]);
    await pumpApp(tester, backend: backend);

    backend.chats = [ChatState.retryFix, ChatState.search];
    await deliver(tester);

    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('NEEDS YOU'), findsOneWidget);
  });

  testWidgets('Given reduced motion and an Allow? in Needs you, '
      'when it is answered, '
      'then one frame removes Needs you and nothing moves.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [ChatState.retryFix]);
    await pumpApp(tester, backend: backend);

    backend.chats = [_answered(ChatState.retryFix)];
    await deliver(tester);

    expect(find.text('NEEDS YOU'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}

/// [chat] once its Allow? is answered.
Chat _answered(Chat chat) =>
    Chat(id: chat.id, name: chat.name, project: chat.project);
