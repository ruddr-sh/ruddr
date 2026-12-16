import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Finds the row whose first line reads [line]: a chat's name and project.
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// Where the top of the row whose first line reads [line] is drawn.
double topOf(WidgetTester tester, String line) =>
    tester.getTopLeft(rowOf(line)).dy;

/// How much of the row whose first line reads [line] shows as it opens or
/// folds.
double shownOf(WidgetTester tester, String line) => tester
    .getSize(
      find.ancestor(
        of: rowOf(line),
        matching: find.bySubtype<SizeTransition>(),
      ),
    )
    .height;

/// The rows' first lines, a chat's name and project, from the list's top.
List<String> listedOrder(WidgetTester tester) {
  final rows = tester.widgetList<ChatRow>(find.byType(ChatRow)).toList();
  final lines = [
    for (final row in rows) '${row.chat.name} · ${row.chat.project}',
  ];
  return [
    for (final (_, line) in [
      for (final line in lines) (topOf(tester, line), line),
    ]..sort((a, b) => a.$1.compareTo(b.$1)))
      line,
  ];
}

/// [hour]:[minute] on the day the shell page's rows were drawn.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Retry fix with its push allowed, nothing of it waiting on you, so that
/// no row leads the list for its dot (chat-list/p1 A).
final retryFixAnswered = ChatState.retryFix.copyWith(approvals: const []);

/// The shell page's chats at rest, with [retryFixAnswered], none of them
/// waiting on you.
final atRestAnswered = [
  for (final chat in ChatState.atRest)
    chat.id == retryFixAnswered.id ? retryFixAnswered : chat,
];

/// Where the selection is drawn.
Rect selectionRect(WidgetTester tester) =>
    tester.getRect(find.byType(RowSelection));

/// The colour a row's own ground is drawn in.
Color groundOf(WidgetTester tester, String line) {
  final ground = tester.widget<DecoratedBox>(
    find.descendant(of: rowOf(line), matching: find.byType(DecoratedBox)).first,
  );
  return (ground.decoration as BoxDecoration).color!;
}

void main() {
  testWidgets(
    'Given chats partway through an activity reorder, '
    'when another chat receives activity, '
    'then their rows continue from their drawn positions and keep their state.',
    (tester) async {
      final homeNow = ChatState.home.copyWith(latestAt: ChatState.drawnAt);
      final observacoesNext = ChatState.observacoes.copyWith(
        latestAt: ChatState.drawnAt.add(const Duration(seconds: 1)),
      );
      final backend = FakeBackend(
        chats: [ChatState.search, ChatState.observacoes, ChatState.home],
      );
      await pumpApp(tester, backend: backend);
      const lines = [
        'Search · Larch',
        'Observações · field_notebook',
        'Home · Larch',
      ];
      final elements = [for (final line in lines) tester.element(rowOf(line))];
      backend.chats = [ChatState.search, ChatState.observacoes, homeNow];
      await deliver(tester);
      await tester.pump(midMotion);
      final before = [for (final line in lines) topOf(tester, line)];

      backend.chats = [ChatState.search, observacoesNext, homeNow];
      await deliver(tester);
      final after = [for (final line in lines) topOf(tester, line)];
      final moved = await settle(tester);
      final end = [
        topOf(tester, 'Observações · field_notebook'),
        topOf(tester, 'Home · Larch'),
        topOf(tester, 'Search · Larch'),
      ];

      expect(after, before);
      expect([for (final line in lines) tester.element(rowOf(line))], elements);
      expect(end, orderedEquals([...end]..sort()));
      expect(moved, lessThanOrEqualTo(motionLimit));
    },
  );

  testWidgets('Given a new chat selected while its row opens, '
      'when an existing chat is opened before that arrival finishes, '
      'then the selection fills the existing row after all motion ends.', (
    tester,
  ) async {
    final newChat = Chat(
      id: const ChatId(9),
      name: 'New chat',
      project: 'kestrel',
      latestAt: ChatState.drawnAt,
    );
    final backend = FakeBackend(chats: [ChatState.search]);
    await pumpApp(tester, backend: backend);
    backend.chats = [newChat, ChatState.search];
    openChat(tester, newChat.id);
    await deliver(tester);
    await tester.pump(const Duration(milliseconds: 60));

    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    await tester.pump(const Duration(milliseconds: 140));

    expect(
      selectionRect(tester),
      rectMoreOrLessEquals(tester.getRect(rowOf('Search · Larch'))),
    );
  });

  testWidgets('Given chats, '
      'when the app starts, '
      'then the rail lists them by their latest activity, the latest first.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.home, ChatState.search, ChatState.retryFix],
      ),
    );

    final tops = [
      for (final line in [
        'Retry fix · pebble_sync',
        'Search · Larch',
        'Home · Larch',
      ])
        topOf(tester, line),
    ];

    expect(tops, orderedEquals([...tops]..sort()));
  });

  testWidgets('Given a chat, '
      'when the app starts, '
      'then its row shows its latest message and when it came.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    final row = rowOf('Search · Larch');
    final texts = tester
        .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
        .map((text) => text.data ?? text.textSpan!.toPlainText());

    expect(texts, [
      'Search · Larch',
      '14:29',
      'Two layouts are ready, captured at both widths in light and dark.',
    ]);
  });

  testWidgets('Given no chats, '
      'when the app starts, '
      'then the rail lists no rows.', (tester) async {
    await pumpApp(tester);

    expect(find.byType(ChatRow), findsNothing);
  });

  testWidgets('Given a chat whose latest message came this minute, '
      'when the minute passes, '
      'then its row gives the time it came.', (tester) async {
    final observacoesNow = ChatState.observacoes.copyWith(
      latestAt: ChatState.drawnAt,
    );

    await pumpApp(tester, backend: FakeBackend(chats: [observacoesNow]));
    final before = find.descendant(
      of: rowOf('Observações · field_notebook'),
      matching: find.text('now'),
    );
    final saidNow = before.evaluate().length;

    await tester.pump(const Duration(minutes: 1));

    expect(saidNow, 1);
    expect(
      find.descendant(
        of: rowOf('Observações · field_notebook'),
        matching: find.text('14:31'),
      ),
      findsOneWidget,
    );
  });

  group('Given chats, none of them waiting on you,', () {
    testWidgets('when one has something new, '
        'then its row starts gliding to the top.', (tester) async {
      final observacoesNow = ChatState.observacoes.copyWith(
        latestAt: ChatState.drawnAt,
      );

      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      final from = topOf(tester, 'Observações · field_notebook');
      final to = topOf(tester, 'Retry fix · pebble_sync');

      backend.chats = [retryFixAnswered, ChatState.search, observacoesNow];
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        topOf(tester, 'Observações · field_notebook'),
        inExclusiveRange(to, from),
      );
    });

    testWidgets('when one has something new, '
        'then the rows it passes start gliding down.', (tester) async {
      final observacoesNow = ChatState.observacoes.copyWith(
        latestAt: ChatState.drawnAt,
      );

      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      final from = topOf(tester, 'Retry fix · pebble_sync');
      final to = topOf(tester, 'Search · Larch');

      backend.chats = [retryFixAnswered, ChatState.search, observacoesNow];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        topOf(tester, 'Retry fix · pebble_sync'),
        inExclusiveRange(from, to),
      );
    });

    testWidgets('when one has something new, '
        'then its row is at the top within motion.md\'s limit.', (
      tester,
    ) async {
      final observacoesNow = ChatState.observacoes.copyWith(
        latestAt: ChatState.drawnAt,
      );

      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      final top = topOf(tester, 'Retry fix · pebble_sync');

      backend.chats = [retryFixAnswered, ChatState.search, observacoesNow];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(topOf(tester, 'Observações · field_notebook'), top);
    });

    testWidgets('when a new chat starts, '
        'then its row starts opening in at the top.', (tester) async {
      final newChat = Chat(
        id: const ChatId(9),
        name: 'New chat',
        project: 'Larch',
        latest: 'Not started',
        latestAt: ChatState.drawnAt,
        seed: 'as56',
      );

      final backend = FakeBackend(chats: [retryFixAnswered, ChatState.search]);
      await pumpApp(tester, backend: backend);
      final top = topOf(tester, 'Retry fix · pebble_sync');

      backend.chats = [retryFixAnswered, ChatState.search, newChat];
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final full = tester.getSize(rowOf('New chat · Larch')).height;

      expect(moving, isTrue);
      expect(topOf(tester, 'New chat · Larch'), top);
      expect(shownOf(tester, 'New chat · Larch'), inExclusiveRange(0, full));
    });

    testWidgets('when a new chat starts, '
        'then the rows below start gliding aside.', (tester) async {
      final newChat = Chat(
        id: const ChatId(9),
        name: 'New chat',
        project: 'Larch',
        latest: 'Not started',
        latestAt: ChatState.drawnAt,
        seed: 'as56',
      );

      final backend = FakeBackend(chats: [retryFixAnswered, ChatState.search]);
      await pumpApp(tester, backend: backend);
      final from = topOf(tester, 'Retry fix · pebble_sync');
      final to = topOf(tester, 'Search · Larch');

      backend.chats = [retryFixAnswered, ChatState.search, newChat];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        topOf(tester, 'Retry fix · pebble_sync'),
        inExclusiveRange(from, to),
      );
    });

    testWidgets('when a new chat starts, '
        'then its row is open within motion.md\'s limit.', (tester) async {
      final newChat = Chat(
        id: const ChatId(9),
        name: 'New chat',
        project: 'Larch',
        latest: 'Not started',
        latestAt: ChatState.drawnAt,
        seed: 'as56',
      );

      final backend = FakeBackend(chats: [retryFixAnswered, ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [retryFixAnswered, ChatState.search, newChat];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        shownOf(tester, 'New chat · Larch'),
        shownOf(tester, 'Retry fix · pebble_sync'),
      );
    });

    testWidgets('when a chat leaves the list, '
        'then its row starts folding away.', (tester) async {
      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      final open = shownOf(tester, 'Search · Larch');

      backend.chats = [retryFixAnswered, ChatState.observacoes];
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(shownOf(tester, 'Search · Larch'), inExclusiveRange(0, open));
    });

    testWidgets('when a chat leaves the list, '
        'then its row is gone within motion.md\'s limit.', (tester) async {
      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      final second = topOf(tester, 'Search · Larch');

      backend.chats = [retryFixAnswered, ChatState.observacoes];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(find.text('Search · Larch'), findsNothing);
      expect(topOf(tester, 'Observações · field_notebook'), second);
    });

    testWidgets('when a row is tapped, '
        'then its chat opens.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: atRestAnswered));

      await tester.tap(rowOf('Search · Larch'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(ChatArea),
          matching: find.text('Search'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when a row is tapped, '
        'then the selection starts fading in under it.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: atRestAnswered));

      await tester.tap(rowOf('Search · Larch'));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        selectionRect(tester),
        rectMoreOrLessEquals(tester.getRect(rowOf('Search · Larch'))),
      );
      expect(
        opacityOf(tester, find.byType(RowSelection)),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when a row is tapped, '
        'then the selection is in full under it within motion.md\'s limit.', (
      tester,
    ) async {
      await pumpApp(tester, backend: FakeBackend(chats: atRestAnswered));

      await tester.tap(rowOf('Search · Larch'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        selectionRect(tester),
        rectMoreOrLessEquals(tester.getRect(rowOf('Search · Larch'))),
      );
      expect(opacityOf(tester, find.byType(RowSelection)), 1);
    });

    testWidgets('when the pointer rests on a row, '
        'then its ground starts fading in.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: atRestAnswered));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);

      await mouse.moveTo(tester.getCenter(rowOf('Search · Larch')));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(groundOf(tester, 'Search · Larch').a, inExclusiveRange(0, 1));
    });

    testWidgets('when the pointer rests on a row, '
        'then its ground is in full within motion.md\'s limit.', (
      tester,
    ) async {
      await pumpApp(tester, backend: FakeBackend(chats: atRestAnswered));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);

      await mouse.moveTo(tester.getCenter(rowOf('Search · Larch')));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(groundOf(tester, 'Search · Larch').a, 1);
    });
  });

  group('Given an open chat,', () {
    testWidgets('when another row is tapped, '
        'then the selection starts gliding to it.', (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      openChat(tester, ChatState.retryFix.id);
      await tester.pumpAndSettle();
      final from = selectionRect(tester).top;
      final to = topOf(tester, 'Observações · field_notebook');

      await tester.tap(rowOf('Observações · field_notebook'));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(selectionRect(tester).top, inExclusiveRange(from, to));
    });

    testWidgets('when another row is tapped, '
        'then the selection is under it within motion.md\'s limit.', (
      tester,
    ) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      openChat(tester, ChatState.retryFix.id);
      await tester.pumpAndSettle();

      await tester.tap(rowOf('Observações · field_notebook'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        selectionRect(tester),
        rectMoreOrLessEquals(
          tester.getRect(rowOf('Observações · field_notebook')),
        ),
      );
    });

    testWidgets('when it leaves the list, '
        'then the selection goes with its row.', (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.retryFix, ChatState.search],
      );
      await pumpApp(tester, backend: backend);
      openChat(tester, ChatState.search.id);
      await tester.pumpAndSettle();

      backend.chats = [ChatState.retryFix];
      await deliver(tester);
      await tester.pumpAndSettle();

      expect(find.byType(RowSelection), findsNothing);
    });

    testWidgets('when it has something new, '
        'then its row stays where it is, the selection under it.', (
      tester,
    ) async {
      final observacoesNow = ChatState.observacoes.copyWith(
        latestAt: ChatState.drawnAt,
      );

      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      openChat(tester, ChatState.observacoes.id);
      await tester.pumpAndSettle();
      final third = topOf(tester, 'Observações · field_notebook');

      backend.chats = [retryFixAnswered, ChatState.search, observacoesNow];
      await deliver(tester);
      await settle(tester);

      expect(topOf(tester, 'Observações · field_notebook'), third);
      expect(
        selectionRect(tester),
        rectMoreOrLessEquals(
          tester.getRect(rowOf('Observações · field_notebook')),
        ),
      );
    });
  });

  group(
    'Given Retry fix, its latest line at 14:32 and its news at 14:30, '
    'and Search, its news at 14:29, '
    'and Observações, its news at 14:07, none of them at work or waiting on you,',
    () {
      final retryFix = retryFixAnswered.copyWith(
        latestAt: at(14, 32),
        newsAt: at(14, 30),
      );
      final search = ChatState.search.copyWith(newsAt: at(14, 29));
      final observacoes = ChatState.observacoes.copyWith(newsAt: at(14, 7));

      testWidgets('when Observações\'s agent starts to work, '
          'then its row comes to the top.', (tester) async {
        final backend = FakeBackend(chats: [retryFix, search, observacoes]);
        await pumpApp(tester, backend: backend);

        backend.chats = [
          retryFix,
          search,
          observacoes.copyWith(state: AgentState.working),
        ];
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(listedOrder(tester), [
          'Observações · field_notebook',
          'Retry fix · pebble_sync',
          'Search · Larch',
        ]);
      });

      testWidgets('when Observações\'s agent starts to work, '
          'then its row starts gliding to the top.', (tester) async {
        final backend = FakeBackend(chats: [retryFix, search, observacoes]);
        await pumpApp(tester, backend: backend);
        final from = topOf(tester, 'Observações · field_notebook');
        final to = topOf(tester, 'Retry fix · pebble_sync');

        backend.chats = [
          retryFix,
          search,
          observacoes.copyWith(state: AgentState.working),
        ];
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          topOf(tester, 'Observações · field_notebook'),
          inExclusiveRange(to, from),
        );
      });

      testWidgets('when Observações\'s agent starts to work, '
          'then its row is at the top within motion.md\'s limit.', (
        tester,
      ) async {
        final backend = FakeBackend(chats: [retryFix, search, observacoes]);
        await pumpApp(tester, backend: backend);
        final top = topOf(tester, 'Retry fix · pebble_sync');

        backend.chats = [
          retryFix,
          search,
          observacoes.copyWith(state: AgentState.working),
        ];
        await deliver(tester);
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(topOf(tester, 'Observações · field_notebook'), top);
      });

      testWidgets('when you send "Where are we?" in Observações at 14:31, '
          'and then open Search, '
          "then Observações's row comes to the top.", (tester) async {
        final backend = FakeBackend(
          chats: [retryFix, search, observacoes],
          clock: drawingClock(),
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, observacoes.id);

        await sendFromComposer(tester, 'Where are we?');
        await deliver(tester);
        await tester.tap(rowOf('Search · Larch'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(listedOrder(tester).first, 'Observações · field_notebook');
      });

      testWidgets(
        'when you send in Observações from another device at 14:31, its news then, '
        'then its row comes to the top.',
        (tester) async {
          final backend = FakeBackend(chats: [retryFix, search, observacoes]);
          await pumpApp(tester, backend: backend);

          backend.chats = [
            retryFix,
            search,
            observacoes.copyWith(newsAt: at(14, 31)),
          ];
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(listedOrder(tester), [
            'Observações · field_notebook',
            'Retry fix · pebble_sync',
            'Search · Larch',
          ]);
        },
      );

      testWidgets(
        'when Observações\'s agent answers you at 14:31, its news then, '
        'then its row comes to the top.',
        (tester) async {
          final backend = FakeBackend(chats: [retryFix, search, observacoes]);
          await pumpApp(tester, backend: backend);

          backend.chats = [
            retryFix,
            search,
            observacoes.copyWith(
              latest: 'Done, as you asked.',
              latestAt: at(14, 31),
              answeredAt: at(14, 31),
              newsAt: at(14, 31),
            ),
          ];
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(listedOrder(tester), [
            'Observações · field_notebook',
            'Retry fix · pebble_sync',
            'Search · Larch',
          ]);
        },
      );

      testWidgets(
        'when a check of Observações\'s comes to wait on you at 14:31, its news then, '
        'then its row comes to the top.',
        (tester) async {
          final backend = FakeBackend(chats: [retryFix, search, observacoes]);
          await pumpApp(tester, backend: backend);

          backend
            ..decisions = [DecisionsPage.releaseCheck]
            ..chats = [
              retryFix,
              search,
              observacoes.copyWith(newsAt: at(14, 31)),
            ];
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(listedOrder(tester), [
            'Observações · field_notebook',
            'Retry fix · pebble_sync',
            'Search · Larch',
          ]);
        },
      );
    },
  );

  group(
    'Given Observações at work, its news at 14:07, Retry fix, its news at 14:30, and Search, its news at 14:29, none of them waiting on you,',
    () {
      final observacoes = ChatState.observacoes.copyWith(
        state: AgentState.working,
        newsAt: at(14, 7),
      );
      final retryFix = retryFixAnswered.copyWith(newsAt: at(14, 30));
      final search = ChatState.search.copyWith(newsAt: at(14, 29));

      testWidgets('when Observações\'s agent writes a line at 14:31, '
          'then the list keeps its order.', (tester) async {
        final backend = FakeBackend(chats: [retryFix, search, observacoes]);
        await pumpApp(tester, backend: backend);

        backend.chats = [
          retryFix,
          search,
          observacoes.copyWith(
            latest: "Looking into it.",
            latestAt: at(14, 31),
          ),
        ];
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(listedOrder(tester), [
          'Observações · field_notebook',
          'Retry fix · pebble_sync',
          'Search · Larch',
        ]);
      });

      testWidgets('when Observações\'s agent stops working, '
          'then its row goes below Search\'s, by its news.', (tester) async {
        final backend = FakeBackend(chats: [retryFix, search, observacoes]);
        await pumpApp(tester, backend: backend);

        backend.chats = [
          retryFix,
          search,
          observacoes.copyWith(state: AgentState.idle),
        ];
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(listedOrder(tester), [
          'Retry fix · pebble_sync',
          'Search · Larch',
          'Observações · field_notebook',
        ]);
      });
    },
  );

  testWidgets('Given Retry fix at work, its news at 14:00, '
      'Search idle, its news at 14:29, '
      'and Observações paused, its news at 14:31, the latest, '
      'when the list shows, '
      'then the one at work comes first, then the idle one, then the paused '
      'one.', (tester) async {
    final backend = FakeBackend(
      chats: [
        ChatState.retryFix.copyWith(
          state: AgentState.working,
          newsAt: at(14, 0),
        ),
        ChatState.search.copyWith(newsAt: at(14, 29)),
        ChatState.observacoes.copyWith(
          newsAt: at(14, 31),
          pausedAt: at(14, 31),
        ),
      ],
    );

    await pumpApp(tester, backend: backend);

    expect(listedOrder(tester), [
      'Retry fix · pebble_sync',
      'Search · Larch',
      'Observações · field_notebook',
    ]);
  });

  group(
    'Given Observações, its news at 14:31, the latest, Retry fix, its news at 14:30, and Search, its news at 14:29, none of them at work,',
    () {
      final observacoes = ChatState.observacoes.copyWith(newsAt: at(14, 31));
      final retryFix = ChatState.retryFix.copyWith(newsAt: at(14, 30));
      final search = ChatState.search.copyWith(newsAt: at(14, 29));

      testWidgets('when its agent starts pausing, '
          "then Observações's row goes below Search's.", (tester) async {
        final backend = FakeBackend(chats: [retryFix, search, observacoes]);
        await pumpApp(tester, backend: backend);

        backend.chats = [retryFix, search, observacoes.copyWith(pausing: true)];
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(listedOrder(tester), [
          'Retry fix · pebble_sync',
          'Search · Larch',
          'Observações · field_notebook',
        ]);
      });

      testWidgets("when its agent starts pausing, "
          "then Observações's row starts gliding down.", (tester) async {
        final backend = FakeBackend(chats: [retryFix, search, observacoes]);
        await pumpApp(tester, backend: backend);
        final from = topOf(tester, 'Observações · field_notebook');
        final to = topOf(tester, 'Search · Larch');

        backend.chats = [retryFix, search, observacoes.copyWith(pausing: true)];
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          topOf(tester, 'Observações · field_notebook'),
          inExclusiveRange(from, to),
        );
      });
    },
  );

  testWidgets(
    'Given Observações paused, its news at 14:31, the latest, Retry fix, its news at 14:30, and Search, its news at 14:29, none of them at work or waiting on you, '
    'when Observações resumes, '
    'then its row comes back to the top, by its news.',
    (tester) async {
      final observacoes = ChatState.observacoes.copyWith(
        newsAt: at(14, 31),
        pausedAt: at(14, 31),
      );
      final retryFix = retryFixAnswered.copyWith(newsAt: at(14, 30));
      final search = ChatState.search.copyWith(newsAt: at(14, 29));
      final backend = FakeBackend(chats: [retryFix, search, observacoes]);
      await pumpApp(tester, backend: backend);

      backend.chats = [retryFix, search, observacoes.copyWith(pausedAt: null)];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(listedOrder(tester), [
        'Observações · field_notebook',
        'Retry fix · pebble_sync',
        'Search · Larch',
      ]);
    },
  );

  testWidgets(
    'Given Search at work, its news at 14:00, with its implementer at work, its news at 14:31, '
    'and Retry fix at work, its news at 14:30, nothing of it waiting on you, '
    'when Search\'s agent stops working, '
    'then Search\'s row stays above Retry fix\'s, as its implementer works.',
    (tester) async {
      final search = TeamState.search.copyWith(
        state: AgentState.working,
        newsAt: at(14, 0),
      );
      final implementer = TeamState.implementer.copyWith(
        state: AgentState.working,
        newsAt: at(14, 31),
      );
      final retryFix = retryFixAnswered.copyWith(
        state: AgentState.working,
        newsAt: at(14, 30),
      );
      final backend = FakeBackend(chats: [retryFix, search, implementer]);
      await pumpApp(tester, backend: backend);

      backend.chats = [
        retryFix,
        search.copyWith(state: AgentState.idle),
        implementer,
      ];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(listedOrder(tester), [
        'Search · Larch',
        'Retry fix · pebble_sync',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix, its news at 14:30, nothing of it waiting on you, '
    'and Search, its news at 14:29, with its implementer, its news at 14:00, '
    'when the implementer\'s news comes at 14:31, '
    'then Search\'s row comes to the top.',
    (tester) async {
      final retryFix = retryFixAnswered.copyWith(newsAt: at(14, 30));
      final search = TeamState.search.copyWith(newsAt: at(14, 29));
      final implementer = TeamState.implementer.copyWith(newsAt: at(14, 0));
      final backend = FakeBackend(chats: [retryFix, search, implementer]);
      await pumpApp(tester, backend: backend);

      backend.chats = [
        retryFix,
        search,
        implementer.copyWith(newsAt: at(14, 31)),
      ];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(listedOrder(tester), [
        'Search · Larch',
        'Retry fix · pebble_sync',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix, Search and Observações from a server that tells no news, '
    'and their latest lines at 14:30, 14:29 and 14:07, none waiting on you, '
    'when Observações\'s agent writes a line at 14:31, '
    'then its row comes to the top.',
    (tester) async {
      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);

      backend.chats = [
        retryFixAnswered,
        ChatState.search,
        ChatState.observacoes.copyWith(
          latest: "Looking into it.",
          latestAt: at(14, 31),
        ),
      ];
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(listedOrder(tester), [
        'Observações · field_notebook',
        'Retry fix · pebble_sync',
        'Search · Larch',
      ]);
    },
  );

  group('Given reduced motion and chats, none of them waiting on you,', () {
    testWidgets('when one\'s agent starts to work, '
        'then one frame puts its row at the top and nothing moves.', (
      tester,
    ) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      final top = topOf(tester, 'Retry fix · pebble_sync');

      backend.chats = [
        retryFixAnswered,
        ChatState.search,
        ChatState.observacoes.copyWith(state: AgentState.working),
      ];
      await deliver(tester);

      expect(tester.hasRunningAnimations, isFalse);
      expect(topOf(tester, 'Observações · field_notebook'), top);
    });

    testWidgets('when one has something new, '
        'then one frame puts its row at the top and nothing moves.', (
      tester,
    ) async {
      final observacoesNow = ChatState.observacoes.copyWith(
        latestAt: ChatState.drawnAt,
      );

      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);
      final top = topOf(tester, 'Retry fix · pebble_sync');

      backend.chats = [retryFixAnswered, ChatState.search, observacoesNow];
      await deliver(tester);

      expect(tester.hasRunningAnimations, isFalse);
      expect(topOf(tester, 'Observações · field_notebook'), top);
    });

    testWidgets('when a new chat starts, '
        'then one frame opens its row and nothing moves.', (tester) async {
      final newChat = Chat(
        id: const ChatId(9),
        name: 'New chat',
        project: 'Larch',
        latest: 'Not started',
        latestAt: ChatState.drawnAt,
        seed: 'as56',
      );

      setReducedMotion(tester);
      final backend = FakeBackend(chats: [retryFixAnswered, ChatState.search]);
      await pumpApp(tester, backend: backend);

      backend.chats = [retryFixAnswered, ChatState.search, newChat];
      await deliver(tester);

      expect(tester.hasRunningAnimations, isFalse);
      expect(
        shownOf(tester, 'New chat · Larch'),
        shownOf(tester, 'Retry fix · pebble_sync'),
      );
    });

    testWidgets('when a chat leaves the list, '
        'then one frame removes its row and nothing moves.', (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: [retryFixAnswered, ChatState.search, ChatState.observacoes],
      );
      await pumpApp(tester, backend: backend);

      backend.chats = [retryFixAnswered, ChatState.observacoes];
      await deliver(tester);

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('Search · Larch'), findsNothing);
    });

    testWidgets('when a row is tapped, '
        'then one frame shows the selection under it and nothing moves.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: atRestAnswered));

      await tester.tap(rowOf('Search · Larch'));
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(
        selectionRect(tester),
        rectMoreOrLessEquals(tester.getRect(rowOf('Search · Larch'))),
      );
      expect(opacityOf(tester, find.byType(RowSelection)), 1);
    });
  });

  testWidgets('Given reduced motion and an open chat, '
      'when another row is tapped, '
      'then one frame moves the selection there and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    openChat(tester, ChatState.retryFix.id);
    await tester.pump();

    await tester.tap(rowOf('Observações · field_notebook'));
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(
      selectionRect(tester),
      rectMoreOrLessEquals(
        tester.getRect(rowOf('Observações · field_notebook')),
      ),
    );
  });
}
