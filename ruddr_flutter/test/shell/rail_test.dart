import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// The height Needs you takes in the rail.
double needsYouHeight(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(of: find.text('NEEDS YOU'), matching: find.byType(Fold))
          .first,
    )
    .height;

/// Where Needs you is in the rail.
Rect needsYouRect(WidgetTester tester) => tester.getRect(
  find.ancestor(of: find.text('NEEDS YOU'), matching: find.byType(Fold)).first,
);

/// Twenty chats whose agents stopped on an error, a minute apart, Check 1
/// the longest ago.
List<Chat> twentyStopped() => [
  for (var index = 1; index <= 20; index++)
    Chat(
      id: ChatId(index),
      name: 'Check $index',
      project: 'herdr',
      folder: '~/code/herdr',
      seed: 'check-$index',
      state: AgentState.stopped,
      stop: AgentStop.error,
      since: ChatState.drawnAt.subtract(Duration(minutes: 21 - index)),
    ),
];

void main() {
  group('Given twenty agents stopped in a desktop window,', () {
    testWidgets('when the rail shows, '
        'then Needs you takes half of it at most.', (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(tester, backend: FakeBackend(chats: twentyStopped()));

      expect(
        needsYouHeight(tester),
        lessThanOrEqualTo(tester.getSize(find.byType(Rail)).height / 2),
      );
    });

    testWidgets('when you scroll Needs you to its end, '
        'then its last row shows in it.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: twentyStopped()));

      await tester.drag(find.text('Stopped · Check 1'), const Offset(0, -2000));
      await tester.pump();

      final last = tester.getRect(find.text('Stopped · Check 20'));
      final needsYou = needsYouRect(tester);
      expect(last.top, greaterThanOrEqualTo(needsYou.top));
      expect(last.bottom, lessThanOrEqualTo(needsYou.bottom));
    });

    testWidgets('when the rail shows, '
        'then the chats\' first row shows under Needs you.', (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(tester, backend: FakeBackend(chats: twentyStopped()));

      final first = tester.getRect(find.byType(ChatRow).first);
      expect(first.top, greaterThanOrEqualTo(needsYouRect(tester).bottom));
      expect(
        first.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(Rail)).bottom),
      );
    });
  });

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
      backend: FakeBackend(chats: [ChatState.search, ChatState.designPages]),
    );

    expect(find.text('NEEDS YOU'), findsNothing);
  });

  group('Given nothing in Needs you,', () {
    testWidgets('when an agent asks an Allow?, '
        'then Needs you starts opening in.', (tester) async {
      final backend = FakeBackend(chats: [ChatState.search]);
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
      final backend = FakeBackend(chats: [ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [ChatState.retryFix, ChatState.search];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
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
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(find.text('NEEDS YOU'), findsNothing);
    });
  });

  testWidgets('Given reduced motion and nothing in Needs you, '
      'when an agent asks an Allow?, '
      'then one frame opens Needs you and nothing moves.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [ChatState.search]);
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
Chat _answered(Chat chat) => chat.copyWith(approvals: const []);
