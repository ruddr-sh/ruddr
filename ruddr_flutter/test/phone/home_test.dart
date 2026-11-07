import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/phone/app_bar.dart';
import 'package:command_flutter/src/shell/chat_list.dart';
import 'package:command_flutter/src/widgets/buttons.dart';
import 'package:command_flutter/src/widgets/fold.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Finds the row whose first line reads [line]: a chat's name and project.
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// The height Needs you takes on Home.
double needsYouHeight(WidgetTester tester) => tester
    .getSize(
      find.ancestor(of: find.text('NEEDS YOU'), matching: find.byType(Fold)),
    )
    .height;

/// [chat] once its Allow? is answered.
Chat answered(Chat chat) => chat.copyWith(approvals: const []);

void main() {
  testWidgets('Given a chat whose agent asks an Allow?, '
      'when Home shows, '
      'then Needs you comes under the app bar, before the chats.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);

    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    final appBar = tester.getRect(find.byType(PhoneAppBar));
    final ask = tester.getRect(find.text('git push origin fix/sync-retry'));
    final firstChat = tester.getRect(rowOf('Retry fix · pebble_sync'));
    expect(
      tester.getTopLeft(find.text('NEEDS YOU')).dy,
      greaterThan(appBar.bottom),
    );
    expect(firstChat.top, greaterThan(ask.bottom));
  });

  testWidgets('Given chats whose agents wait on nothing from you, '
      'when Home shows, '
      'then it shows no Needs you.', (tester) async {
    setPhoneDrawingSize(tester);

    await pumpApp(
      tester,
      backend: FakeBackend(chats: [ChatState.search, ChatState.observacoes]),
    );

    expect(find.text('NEEDS YOU'), findsNothing);
  });

  testWidgets('Given Home, '
      'when you tap +, '
      'then a new chat\'s row comes into the list, selected.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(findGlyph(Glyphs.plus));
    await settle(tester);

    expect(
      tester.getRect(find.byType(RowSelection)),
      rectMoreOrLessEquals(tester.getRect(rowOf('New chat · pebble_sync'))),
    );
  });

  testWidgets('Given Home, '
      'when you tap a chat\'s row, '
      'then the row is the one selected.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(rowOf('Search · Larch'));
    await settle(tester);

    expect(
      tester.getRect(find.byType(RowSelection)),
      rectMoreOrLessEquals(tester.getRect(rowOf('Search · Larch'))),
    );
  });

  testWidgets('Given twenty resting chats a minute apart on Home, '
      'when you drag the list up, '
      'then its rows go under the app bar, which stays.', (tester) async {
    setPhoneDrawingSize(tester);
    final chats = [
      for (var index = 1; index <= 20; index++)
        Chat(
          id: ChatId(index),
          name: 'Check $index',
          project: 'herdr',
          folder: '~/code/herdr',
          seed: 'check-$index',
          latest: 'Round $index of the review is up.',
          latestAt: ChatState.drawnAt.subtract(Duration(minutes: index)),
        ),
    ];
    await pumpApp(tester, backend: FakeBackend(chats: chats));
    final appBar = tester.getRect(find.byType(PhoneAppBar));

    await tester.drag(rowOf('Check 5 · herdr'), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(PhoneAppBar)), appBar);
    expect(
      tester.getRect(rowOf('Check 1 · herdr')).top,
      lessThan(appBar.bottom),
    );
  });

  testWidgets('Given Home with its New chat button, '
      'when you tap just outside its drawing within its touch area, '
      'then a new chat is selected.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    final button = tester.getRect(find.byType(IconButtonGhost));

    await tester.tapAt(Offset(button.left - 4, button.center.dy));
    await settle(tester);

    expect(
      tester.getRect(find.byType(RowSelection)),
      rectMoreOrLessEquals(tester.getRect(rowOf('New chat · pebble_sync'))),
    );
  });

  group('Given an Allow? in Needs you on Home,', () {
    testWidgets('when it is answered, '
        'then Needs you starts folding away.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);
      final open = needsYouHeight(tester);

      backend.chats = [answered(ChatState.retryFix)];
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(needsYouHeight(tester), inExclusiveRange(0, open));
    });

    testWidgets('when it is answered, '
        'then Needs you is gone within motion.md\'s limit.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);

      backend.chats = [answered(ChatState.retryFix)];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(find.text('NEEDS YOU'), findsNothing);
    });
  });

  group('Given nothing in Needs you on Home,', () {
    testWidgets('when an agent asks an Allow?, '
        'then Needs you starts opening in.', (tester) async {
      setPhoneDrawingSize(tester);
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
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [ChatState.retryFix, ChatState.search];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(find.text('NEEDS YOU'), findsOneWidget);
    });
  });

  testWidgets('Given reduced motion and an Allow? in Needs you on Home, '
      'when it is answered, '
      'then one frame removes Needs you and nothing moves.', (tester) async {
    setPhoneDrawingSize(tester);
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [ChatState.retryFix]);
    await pumpApp(tester, backend: backend);

    backend.chats = [answered(ChatState.retryFix)];
    await deliver(tester);

    expect(find.text('NEEDS YOU'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and nothing in Needs you on Home, '
      'when an agent asks an Allow?, '
      'then one frame opens Needs you and nothing moves.', (tester) async {
    setPhoneDrawingSize(tester);
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [ChatState.search]);
    await pumpApp(tester, backend: backend);

    backend.chats = [ChatState.retryFix, ChatState.search];
    await deliver(tester);

    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('NEEDS YOU'), findsOneWidget);
  });
}
