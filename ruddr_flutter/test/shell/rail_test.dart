import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Twenty chats whose agents stopped on an error, a minute apart, Check 1
/// the longest ago.
List<Chat> twentyStopped() => [
  for (var index = 1; index <= 20; index++)
    Chat(
      id: ChatId(index),
      name: 'Check $index',
      project: 'kestrel',
      folder: '~/code/kestrel',
      seed: 'check-$index',
      state: AgentState.stopped,
      stop: AgentStop.error,
      since: ChatState.drawnAt.subtract(Duration(minutes: 21 - index)),
    ),
];

void main() {
  group('Given twenty agents stopped in a desktop window,', () {
    testWidgets(
      'when the rail shows, '
      'then their rows lead the one list, under the lenses, none scrolling apart.',
      (tester) async {
        setDesktopDrawingSize(tester);

        await pumpApp(tester, backend: FakeBackend(chats: twentyStopped()));

        expect(
          (
            under:
                tester.getRect(find.byType(ChatRow).first).top >=
                tester.getRect(find.byType(LensTabs)).bottom,
            first: focusLines(tester).first,
            scrolls: find
                .descendant(
                  of: find.byType(Rail),
                  matching: find.byType(Scrollable),
                )
                .evaluate()
                .length,
          ),
          (under: true, first: 'Check 1', scrolls: 1),
        );
      },
    );

    testWidgets('when you scroll the list to its end, '
        'then the last stopped row shows in the rail.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: twentyStopped()));

      await tester.drag(chatRowOf('Check 1'), const Offset(0, -2000));
      await tester.pump();

      final last = tester.getRect(chatRowOf('Check 20'));
      final rail = tester.getRect(find.byType(Rail));
      expect(
        (top: last.top >= rail.top, bottom: last.bottom <= rail.bottom),
        (top: true, bottom: true),
      );
    });
  });

  testWidgets('Given a chat whose agent asks an Allow?, '
      'when the app starts, '
      "then the rail shows Chats' lenses under its header, over the chats.", (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.retryFix]));

    final header = tester.getRect(find.text('Chats'));
    final lenses = tester.getRect(find.byType(LensTabs));
    expect(
      (
        under: lenses.top > header.bottom,
        over: tester.getRect(chatRowOf('Retry fix')).top >= lenses.bottom,
      ),
      (under: true, over: true),
    );
  });

  testWidgets('Given a chat whose agent stopped, '
      'when the app starts, '
      'then its row counts the stop on gold.', (tester) async {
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

    expect(countsOn(tester, 'Retry fix'), 'gold 1');
  });

  testWidgets('Given chats whose agents wait on nothing from you, '
      'when the app starts, '
      'then no row counts anything.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: [ChatState.search, ChatState.designPages]),
    );

    expect(find.byType(CountBadge), findsNothing);
  });

  group('Given Search with nothing counted on its row,', () {
    testWidgets("when Search's agent asks an Allow?, "
        "then its row's gold count starts opening in.", (tester) async {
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

  group("Given Retry fix's Allow? counted on its row,", () {
    testWidgets('when it is answered, '
        'then its gold count starts folding away.', (tester) async {
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);

      backend.chats = [_answered(ChatState.retryFix)];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(goldOpen(tester, 'Retry fix'), inExclusiveRange(0, 1));
    });

    testWidgets('when it is answered, '
        "then its gold count is gone within motion.md's limit.", (
      tester,
    ) async {
      final backend = FakeBackend(chats: [ChatState.retryFix]);
      await pumpApp(tester, backend: backend);

      backend.chats = [_answered(ChatState.retryFix)];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(countsOn(tester, 'Retry fix'), '');
    });
  });

  testWidgets(
    'Given reduced motion and Search with nothing counted on its row, '
    "when Search's agent asks an Allow?, "
    "then one frame shows its row's gold count whole and nothing moves.",
    (tester) async {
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

  testWidgets("Given reduced motion and Retry fix's Allow? counted on its row, "
      'when it is answered, '
      'then one frame takes its count away and nothing moves.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [ChatState.retryFix]);
    await pumpApp(tester, backend: backend);

    backend.chats = [_answered(ChatState.retryFix)];
    await deliver(tester);

    expect(
      (
        count: countsOn(tester, 'Retry fix'),
        moving: tester.hasRunningAnimations,
      ),
      (count: '', moving: false),
    );
  });
}

/// [chat] once its Allow? is answered.
Chat _answered(Chat chat) => chat.copyWith(approvals: const []);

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
