import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show LensTabs;
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Finds the row whose first line reads [line]: a chat's name and project.
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// [chat] once its Allow? is answered.
Chat answered(Chat chat) => chat.copyWith(approvals: const []);

void main() {
  testWidgets(
    'Given a chat whose agent asks an Allow?, '
    'when Home shows, '
    "then Chats' lenses come under the app bar, over the chats, the asking chat leading.",
    (tester) async {
      setPhoneDrawingSize(tester);

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      final appBar = tester.getRect(find.byType(PhoneAppBar));
      final lenses = tester.getRect(find.byType(LensTabs));
      expect(
        (
          under: lenses.top >= appBar.bottom,
          over:
              tester.getRect(rowOf('Retry fix · pebble_sync')).top >=
              lenses.bottom,
          first: focusLines(tester).first,
        ),
        (under: true, over: true, first: 'Retry fix'),
      );
    },
  );

  testWidgets('Given chats whose agents wait on nothing from you, '
      'when Home shows, '
      'then no row counts anything.', (tester) async {
    setPhoneDrawingSize(tester);

    await pumpApp(
      tester,
      backend: FakeBackend(chats: [ChatState.search, ChatState.observacoes]),
    );

    expect(find.byType(CountBadge), findsNothing);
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

  testWidgets('Given Home with its + button, '
      'when you tap just outside its drawing within its touch area, '
      'then its sheet rises with New chat.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    final button = tester.getRect(plusButton);

    await tester.tapAt(Offset(button.left - 4, button.center.dy));
    await settle(tester);

    expect(
      find.byWidgetPredicate(
        (widget) => widget is MenuItem && widget.label == 'New chat',
      ),
      findsOneWidget,
    );
  });

  group("Given Retry fix's Allow? counted on its row on Home,", () {
    testWidgets('when it is answered, '
        'then its gold count starts folding away.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);

      backend.chats = [answered(ChatState.retryFix)];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(goldOpen(tester, 'Retry fix'), inExclusiveRange(0, 1));
    });

    testWidgets('when it is answered, '
        "then its gold count is gone within motion.md's limit.", (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);

      backend.chats = [answered(ChatState.retryFix)];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(countsOn(tester, 'Retry fix'), '');
    });
  });

  group('Given Search with nothing counted on its row on Home,', () {
    testWidgets("when Search's agent asks an Allow?, "
        "then its row's gold count starts opening in.", (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [_searchAsking];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(goldOpen(tester, 'Search'), inExclusiveRange(0, 1));
    });

    testWidgets("when Search's agent asks an Allow?, "
        "then its row's gold count is whole within motion.md's limit.", (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [_searchAsking];
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(
        (count: countsOn(tester, 'Search'), open: goldOpen(tester, 'Search')),
        (count: 'gold 1', open: 1.0),
      );
    });
  });

  testWidgets(
    "Given reduced motion and Retry fix's Allow? counted on its row on Home, "
    'when it is answered, '
    'then one frame takes its count away and nothing moves.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setReducedMotion(tester);
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);

      backend.chats = [answered(ChatState.retryFix)];
      await deliver(tester);

      expect(
        (
          count: countsOn(tester, 'Retry fix'),
          moving: tester.hasRunningAnimations,
        ),
        (count: '', moving: false),
      );
    },
  );

  testWidgets(
    'Given reduced motion and Search with nothing counted on its row on Home, '
    "when Search's agent asks an Allow?, "
    "then one frame shows its row's gold count whole and nothing moves.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setReducedMotion(tester);
      final backend = FakeBackend(chats: [ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [_searchAsking];
      await deliver(tester);

      expect(
        (open: goldOpen(tester, 'Search'), moving: tester.hasRunningAnimations),
        (open: 1.0, moving: false),
      );
    },
  );
}

/// Search, its agent asking to run its tests.
final _searchAsking = ChatState.search.copyWith(
  approvals: [
    Approval(
      id: 'tests',
      summary: 'flutter test',
      requestedAt: DateTime(2026, 11, 6, 14, 30),
    ),
  ],
);
