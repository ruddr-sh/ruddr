import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

/// The row of Needs you whose first line reads [line].
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(NeedRow));

/// What each row of Needs you says, top to bottom: its first line, its wait
/// and its second line.
List<String> needsShown(WidgetTester tester) => [
  for (final row in tester.widgetList<NeedRow>(find.byType(NeedRow)))
    tester
        .widgetList<Text>(
          find.descendant(of: find.byWidget(row), matching: find.byType(Text)),
        )
        .map((text) => text.data ?? text.textSpan?.toPlainText())
        .join(' | '),
];

/// How much of the row of Needs you whose first line reads [line] shows as
/// it opens or folds.
double shownOf(WidgetTester tester, String line) => tester
    .getSize(
      find
          .ancestor(
            of: needOf(line),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

/// [chat], with its agent stopped as [stop] says at [since].
Chat stopped(Chat chat, AgentStop stop, DateTime since) => Chat(
  id: chat.id,
  name: chat.name,
  project: chat.project,
  folder: chat.folder,
  seed: chat.seed,
  latest: chat.latest,
  latestAt: chat.latestAt,
  state: AgentState.stopped,
  stop: stop,
  since: since,
);

/// [chat], with its agent asking [approval].
Chat asking(Chat chat, Approval approval) => Chat(
  id: chat.id,
  name: chat.name,
  project: chat.project,
  folder: chat.folder,
  seed: chat.seed,
  latest: chat.latest,
  latestAt: chat.latestAt,
  approvals: [approval],
);

void main() {
  testWidgets('Given two stopped agents listed newest first, '
      'when Needs you shows, '
      'then it puts the older stop first.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          stopped(
            ChatState.search,
            AgentStop.error,
            DateTime(2026, 11, 6, 14, 30),
          ),
          stopped(
            ChatState.retryFix,
            AgentStop.exited,
            DateTime(2026, 11, 6, 14, 20),
          ),
        ],
      ),
    );

    expect(needsShown(tester), [
      'Its program exited | 11 min | Stopped · Retry fix',
      'Stopped on an error | 1 min | Stopped · Search',
    ]);
  });

  testWidgets('Given twenty agents stopped in a desktop window, '
      'when Needs you shows their rows, '
      'then the rail fits its available space without a layout error.', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final chats = [
      for (var index = 1; index <= 20; index++)
        Chat(
          id: ChatId(index),
          name: 'Check $index',
          project: 'herdr',
          folder: '~/code/herdr',
          seed: 'check-$index',
          state: AgentState.stopped,
          stop: AgentStop.error,
          since: ChatState.drawnAt,
        ),
    ];

    await pumpApp(tester, backend: FakeBackend(chats: chats));

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Given the chat state, with Retry fix\'s Allow? asked six minutes ago, '
    'when the rail shows, '
    'then Needs you has its row: what it asks to run, 6 min, and Allow? in Retry fix.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      expect(needsShown(tester), [
        'git push origin fix/sync-retry | 6 min | Allow? · Retry fix',
      ]);
    },
  );

  testWidgets(
    'Given Search\'s agent stopped on an error after Retry fix\'s Allow? came, '
    'when the rail shows, '
    'then the stop comes first.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ChatState.retryFix,
            stopped(
              ChatState.search,
              AgentStop.error,
              DateTime(2026, 11, 6, 14, 30),
            ),
          ],
        ),
      );

      expect(needsShown(tester), [
        'Stopped on an error | 1 min | Stopped · Search',
        'git push origin fix/sync-retry | 6 min | Allow? · Retry fix',
      ]);
    },
  );

  testWidgets('Given Search\'s Allow? asked before Retry fix\'s, '
      'when the rail shows, '
      'then the oldest comes first.', (tester) async {
    final searchTests = Approval(
      id: 'tests',
      summary: 'flutter test',
      requestedAt: DateTime(2026, 11, 6, 14, 20),
    );
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.retryFix, asking(ChatState.search, searchTests)],
      ),
    );

    expect(needsShown(tester), [
      'flutter test | 11 min | Allow? · Search',
      'git push origin fix/sync-retry | 6 min | Allow? · Retry fix',
    ]);
  });

  testWidgets('Given Retry fix stopped at Claude\'s own dialog, '
      'when the rail shows, '
      'then Needs you has one row for it, its dialog\'s Allow?.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: FailedState.atRest(FailedState.blocked)),
      clock: Clock.fixed(FailedState.drawnAt),
    );

    expect(needsShown(tester), [
      "git push origin fix/sync-retry | now | Allow?, at Claude's dialog · "
          'Retry fix',
    ]);
  });

  testWidgets('Given Retry fix stopped at Claude\'s own dialog, '
      'when the rail shows, '
      'then Retry fix\'s row in the list says why it stopped.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: FailedState.atRest(FailedState.blocked)),
      clock: Clock.fixed(FailedState.drawnAt),
    );

    expect(
      find.descendant(
        of: find.byType(ChatRow),
        matching: find.text("Blocked at Claude's own dialog."),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given Search\'s agent that reported no status after its launch, '
      'when the rail shows, '
      'then its row says so, as a stop of Search.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          stopped(ChatState.search, AgentStop.noStatus, ChatState.drawnAt),
        ],
      ),
    );

    expect(needsShown(tester), [
      'No status 20 s after launch | now | Stopped · Search',
    ]);
  });

  testWidgets('Given Retry fix\'s Allow? in Needs you, '
      'when you tap its row, '
      'then Retry fix opens.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(needOf('git push origin fix/sync-retry'));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(
      find.descendant(
        of: find.byType(ChatArea),
        matching: find.text('Retry fix'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given Retry fix\'s Allow? asked at 14:30, '
      'when a minute passes, '
      'then its row says 1 min.', (tester) async {
    final start = clock.now();
    await pumpApp(
      tester,
      backend: FakeBackend(chats: FailedState.atRest(FailedState.asking)),
      clock: Clock(
        () => FailedState.askedAt.add(clock.now().difference(start)),
      ),
    );

    await tester.pump(const Duration(minutes: 1));

    expect(needsShown(tester), [
      'git push origin fix/sync-retry | 1 min | Allow? · Retry fix',
    ]);
  });

  testWidgets('Given Search\'s Allow? and Retry fix\'s in Needs you, '
      'when Search\'s is answered, '
      'then its row starts folding away.', (tester) async {
    final searchTests = Approval(
      id: 'tests',
      summary: 'flutter test',
      requestedAt: DateTime(2026, 11, 6, 14, 20),
    );
    final backend = FakeBackend(
      chats: [ChatState.retryFix, asking(ChatState.search, searchTests)],
    );
    await pumpApp(tester, backend: backend);
    final open = shownOf(tester, 'flutter test');

    await backend.answer(ChatState.search.id, searchTests, allow: true);
    await deliver(tester);
    await tester.pump(midMotion);

    expect(shownOf(tester, 'flutter test'), inExclusiveRange(0, open));
  });

  testWidgets(
    'Given Search\'s Allow? and Retry fix\'s in Needs you, '
    'when Search\'s is answered, '
    'then within motion.md\'s limit its row is gone and Retry fix\'s has glided up into its place.',
    (tester) async {
      final searchTests = Approval(
        id: 'tests',
        summary: 'flutter test',
        requestedAt: DateTime(2026, 11, 6, 14, 20),
      );
      final backend = FakeBackend(
        chats: [ChatState.retryFix, asking(ChatState.search, searchTests)],
      );
      await pumpApp(tester, backend: backend);
      final first = tester.getTopLeft(needOf('flutter test')).dy;

      await backend.answer(ChatState.search.id, searchTests, allow: true);
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(needOf('flutter test'), findsNothing);
      expect(
        tester.getTopLeft(needOf('git push origin fix/sync-retry')).dy,
        first,
      );
    },
  );

  testWidgets('Given Retry fix\'s Allow? alone in Needs you, '
      'when it is answered, '
      'then within motion.md\'s limit Needs you is gone.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);

    await backend.answer(
      ChatState.retryFix.id,
      ChatState.retryFix.approvals.single,
      allow: true,
    );
    await deliver(tester);
    final moved = await settle(tester);

    expect(moved, lessThanOrEqualTo(motionLimit));
    expect(find.text('NEEDS YOU'), findsNothing);
  });

  testWidgets('Given Retry fix\'s Allow? alone in Needs you, '
      'when Search asks an Allow? too, '
      'then its row opens first and settles within the motion limit.', (
    tester,
  ) async {
    final searchTests = Approval(
      id: 'tests',
      summary: 'flutter test',
      requestedAt: DateTime(2026, 11, 6, 14, 20),
    );
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);

    backend.chats = [
      for (final chat in ChatState.atRest)
        chat.id == ChatState.search.id
            ? asking(ChatState.search, searchTests)
            : chat,
    ];
    await deliver(tester);
    await tester.pump(midMotion);
    final full = tester
        .getSize(needOf('git push origin fix/sync-retry'))
        .height;
    final opening = shownOf(tester, 'flutter test');
    await tester.pump(motionLimit - midMotion);

    expect(opening, inExclusiveRange(0, full));
    expect(needsShown(tester).first, startsWith('flutter test'));
    expect(shownOf(tester, 'flutter test'), greaterThanOrEqualTo(full));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
