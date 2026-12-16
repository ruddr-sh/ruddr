import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart' show NeedCard;
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/corners.dart' show cornerIn;
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import 'forward_test.dart' show restOnSearch;

/// The chat's row with a line that reads [line]: its name and project, or
/// what it says under them, as the newest thing that needs you there.
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// What each row of Focus's Needs you says, top to bottom: its chat's name,
/// how long it has waited, and the newest thing that needs you there
/// (needs-you/p2 E).
List<String> needsShown(WidgetTester tester) {
  final lines = focusLines(tester);
  final start = lines.indexOf(FocusPart.needsYou.label);
  if (start < 0) return const [];
  final labels = {for (final part in FocusPart.values) part.label};
  return [
    for (final name
        in lines.skip(start + 1).takeWhile((line) => !labels.contains(line)))
      switch (rowReads(tester, name)) {
        (:final line, :final time) => '$name | $time | $line',
      },
  ];
}

/// How much of the row of the chat named [name] shows as it opens or
/// folds.
double shownOf(WidgetTester tester, String name) => tester
    .getSize(
      find
          .ancestor(
            of: chatRowOf(name),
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
      'when Focus lists Needs you, '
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

    await lookThrough(tester, 'Focus');

    expect(needsShown(tester), [
      'Retry fix | 11 min | Stopped · Its program exited',
      'Search | 1 min | Stopped · Stopped on an error',
    ]);
  });

  testWidgets('Given twenty agents stopped in a desktop window, '
      'when Focus lists them under Needs you, '
      'then the rail fits its available space without a layout error.', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final chats = [
      for (var index = 1; index <= 20; index++)
        Chat(
          id: ChatId(index),
          name: 'Check $index',
          project: 'kestrel',
          folder: '~/code/kestrel',
          seed: 'check-$index',
          state: AgentState.stopped,
          stop: AgentStop.error,
          since: ChatState.drawnAt,
        ),
    ];

    await pumpApp(tester, backend: FakeBackend(chats: chats));
    await lookThrough(tester, 'Focus');

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Given the chat state, with Retry fix\'s Allow? asked six minutes ago, '
    'when Focus lists Needs you, '
    "then it has Retry fix's row: 6 min, and Allow? with what it asks to run.",
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await lookThrough(tester, 'Focus');

      expect(needsShown(tester), [
        'Retry fix | 6 min | Allow? · git push origin fix/sync-retry',
      ]);
    },
  );

  testWidgets(
    'Given Search\'s agent stopped on an error after Retry fix\'s Allow? came, '
    'when Focus lists Needs you, '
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

      await lookThrough(tester, 'Focus');

      expect(needsShown(tester), [
        'Search | 1 min | Stopped · Stopped on an error',
        'Retry fix | 6 min | Allow? · git push origin fix/sync-retry',
      ]);
    },
  );

  testWidgets('Given Search\'s Allow? asked before Retry fix\'s, '
      'when Focus lists Needs you, '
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

    await lookThrough(tester, 'Focus');

    expect(needsShown(tester), [
      'Search | 11 min | Allow? · flutter test',
      'Retry fix | 6 min | Allow? · git push origin fix/sync-retry',
    ]);
  });

  testWidgets('Given Retry fix stopped at Claude\'s own dialog, '
      'when Focus lists Needs you, '
      'then it has one row for it, its dialog\'s Allow?.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: FailedState.atRest(FailedState.blocked)),
      clock: Clock.fixed(FailedState.drawnAt),
    );

    await lookThrough(tester, 'Focus');

    expect(needsShown(tester), [
      'Retry fix | now | Allow? · git push origin fix/sync-retry',
    ]);
  });

  testWidgets(
    'Given Retry fix stopped at Claude\'s own dialog, '
    'when the rail shows, '
    'then Retry fix\'s row in the list names its dialog\'s Allow?, which stands for the stop.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: FailedState.atRest(FailedState.blocked)),
        clock: Clock.fixed(FailedState.drawnAt),
      );

      expect(
        find.descendant(
          of: find.byType(ChatRow),
          matching: find.text('Allow? · git push origin fix/sync-retry'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given Search\'s agent that reported no status after its launch, '
      'when Focus lists Needs you, '
      'then its row says so, as a stop of Search.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          stopped(ChatState.search, AgentStop.noStatus, ChatState.drawnAt),
        ],
      ),
    );

    await lookThrough(tester, 'Focus');

    expect(needsShown(tester), [
      'Search | now | Stopped · No status 20 s after launch',
    ]);
  });

  testWidgets('Given Retry fix\'s Allow?, '
      'when you tap its row, '
      'then Retry fix opens.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(needOf('Allow? · git push origin fix/sync-retry'));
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
      'when a minute passes in Focus, '
      'then its row says 1 min.', (tester) async {
    final start = clock.now();
    await pumpApp(
      tester,
      backend: FakeBackend(chats: FailedState.atRest(FailedState.asking)),
      clock: Clock(
        () => FailedState.askedAt.add(clock.now().difference(start)),
      ),
    );

    await lookThrough(tester, 'Focus');

    await tester.pump(const Duration(minutes: 1));

    expect(needsShown(tester), [
      'Retry fix | 1 min | Allow? · git push origin fix/sync-retry',
    ]);
  });

  testWidgets('Given Search\'s Allow? and Retry fix\'s in Focus\'s Needs you, '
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
    await lookThrough(tester, 'Focus');
    final open = shownOf(tester, 'Search');

    await backend.answer(ChatState.search.id, searchTests, allow: true);
    await deliver(tester);
    await tester.pump(midMotion);

    expect(shownOf(tester, 'Search'), inExclusiveRange(0, open));
  });

  testWidgets(
    'Given Search\'s Allow? and Retry fix\'s in Focus\'s Needs you, '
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
      await lookThrough(tester, 'Focus');
      final first = tester.getTopLeft(chatRowOf('Search')).dy;

      await backend.answer(ChatState.search.id, searchTests, allow: true);
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(chatRowOf('Search'), findsNothing);
      expect(tester.getTopLeft(chatRowOf('Retry fix')).dy, first);
    },
  );

  testWidgets('Given Retry fix\'s Allow? alone in Focus\'s Needs you, '
      'when it is answered, '
      'then within motion.md\'s limit Needs you is gone.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await lookThrough(tester, 'Focus');

    await backend.answer(
      ChatState.retryFix.id,
      ChatState.retryFix.approvals.single,
      allow: true,
    );
    await deliver(tester);
    final moved = await settle(tester);

    expect(moved, lessThanOrEqualTo(motionLimit));
    expect(focusLines(tester), isNot(contains(FocusPart.needsYou.label)));
  });

  testWidgets('Given Retry fix\'s Allow? alone in Focus\'s Needs you, '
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
    await lookThrough(tester, 'Focus');

    backend.chats = [
      for (final chat in ChatState.atRest)
        chat.id == ChatState.search.id
            ? asking(ChatState.search, searchTests)
            : chat,
    ];
    await deliver(tester);
    await tester.pump(midMotion);
    final full = tester
        .getSize(needOf('Allow? · git push origin fix/sync-retry'))
        .height;
    final opening = shownOf(tester, 'Search');
    await tester.pump(motionLimit - midMotion);

    expect(opening, inExclusiveRange(0, full));
    expect(needsShown(tester).first, startsWith('Search'));
    expect(shownOf(tester, 'Search'), greaterThanOrEqualTo(full));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    "Given Search's agent stopped on the desktop, "
    'when the pointer rests on its row, '
    "then its card's Stopped row takes the card's corners less how far in from the card's edge it stands.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            stopped(TeamState.search, AgentStop.error, ChatState.drawnAt),
          ],
        ),
      );

      await restOnSearch(tester);

      final card = find.byType(NeedCard);
      final (:corner, :inset) = cornerIn(
        tester,
        find
            .ancestor(
              of: find.descendant(
                of: card,
                matching: find.textContaining('Stopped'),
              ),
              matching: find.byType(DecoratedBox),
            )
            .first,
        find
            .descendant(
              of: card,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).borderRadius ==
                        BorderRadius.circular(Radii.float),
              ),
            )
            .first,
      );
      expect(corner, Radii.inside(Radii.float, inset));
    },
  );
}
