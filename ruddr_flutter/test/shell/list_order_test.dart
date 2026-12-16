import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/rail_choices.dart';

import '../support/app.dart';
import '../support/chat_filter.dart'
    show KeptRailChoices, listLines, showDesktopKept;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart' show openRolesAndTeams;
import 'chat_list_test.dart' show at, listedOrder, rowOf, topOf;

// What needs you comes first (design page 33, chat-list/p1 A to p3 A;
// shell.md, *One list by activity*): a row whose dot calls you leads, then
// the chats at work as their machines tell it, a team's while any of its
// agents is, then the rest, each part by its news, and the paused last. A
// row you open keeps its place until you leave it. A command left running
// in the background holds no place, and the row names it. A row's time is
// its news.

/// What the row whose first line reads [line] says, from its name to its
/// line under it.
List<String> rowTexts(WidgetTester tester, String line) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: rowOf(line), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// The time the row whose first line reads [line] says.
String timeOf(WidgetTester tester, String line) => rowTexts(tester, line)[1];

/// Lets what the backend just reported reach the list, and its rows glide
/// to their places.
Future<void> deliverAndGlide(WidgetTester tester) async {
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given Retry fix and Search at work, their news at 14:00 and 14:29, '
    'and Observações at rest, its news at 14:07, seen at 14:10, '
    "when Observações's agent answers you at 14:31, its event for you then, "
    'then its row leads the two at work.',
    (tester) async {
      final retryFix = ChatState.retryFix.copyWith(
        approvals: const [],
        machineAtWork: true,
        newsAt: at(14, 0),
      );
      final search = ChatState.search.copyWith(
        machineAtWork: true,
        newsAt: at(14, 29),
      );
      final observacoes = ChatState.observacoes.copyWith(
        newsAt: at(14, 7),
        forYouAt: at(14, 7),
        seenAt: at(14, 10),
      );
      final backend = FakeBackend(chats: [retryFix, search, observacoes]);
      await pumpApp(tester, backend: backend);

      backend.chats = [
        retryFix,
        search,
        observacoes.copyWith(
          latest: 'Done, as you asked.',
          latestAt: at(14, 31),
          newsAt: at(14, 31),
          forYouAt: at(14, 31),
        ),
      ];
      await deliverAndGlide(tester);

      expect(listedOrder(tester), [
        'Observações · field_notebook',
        'Search · Larch',
        'Retry fix · pebble_sync',
      ]);
    },
  );

  group(
    "Given Observações's answer for you at 14:31, seen at 14:00, leading the list, "
    'and Retry fix at work, its news at 14:30, '
    'and Search at rest, its news at 14:29,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            ChatState.retryFix.copyWith(
              approvals: const [],
              machineAtWork: true,
              newsAt: at(14, 30),
            ),
            ChatState.search.copyWith(newsAt: at(14, 29)),
            ChatState.observacoes.copyWith(
              latestAt: at(14, 31),
              newsAt: at(14, 31),
              forYouAt: at(14, 31),
              seenAt: at(14, 0),
            ),
          ],
        ),
      );

      testWidgets('when you open Observações, '
          'then its row stays at the top.', (tester) async {
        await pumpApp(tester, backend: backend);

        await tester.tap(rowOf('Observações · field_notebook'));
        await deliverAndGlide(tester);

        expect(listedOrder(tester), [
          'Observações · field_notebook',
          'Retry fix · pebble_sync',
          'Search · Larch',
        ]);
      });

      testWidgets('when you open Observações, and then Search, '
          "then Observações's row goes below Retry fix's.", (tester) async {
        await pumpApp(tester, backend: backend);
        await tester.tap(rowOf('Observações · field_notebook'));
        await deliverAndGlide(tester);

        await tester.tap(rowOf('Search · Larch'));
        await deliverAndGlide(tester);

        expect(listedOrder(tester), [
          'Retry fix · pebble_sync',
          'Observações · field_notebook',
          'Search · Larch',
        ]);
      });

      testWidgets('when you open Observações, and then Search, '
          "then Observações's row starts gliding down.", (tester) async {
        await pumpApp(tester, backend: backend);
        await tester.tap(rowOf('Observações · field_notebook'));
        await deliverAndGlide(tester);
        final from = topOf(tester, 'Observações · field_notebook');
        final to = topOf(tester, 'Retry fix · pebble_sync');

        await tester.tap(rowOf('Search · Larch'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          topOf(tester, 'Observações · field_notebook'),
          inExclusiveRange(from, to),
        );
      });

      testWidgets(
        'when you open Observações, and then Search, '
        "then Observações's row is where Retry fix's was within motion.md's limit.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await tester.tap(rowOf('Observações · field_notebook'));
          await deliverAndGlide(tester);
          final second = topOf(tester, 'Retry fix · pebble_sync');

          await tester.tap(rowOf('Search · Larch'));
          await tester.pump();
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(topOf(tester, 'Observações · field_notebook'), second);
        },
      );

      testWidgets(
        'and with reduced motion, '
        'when you open Observações, and then Search, '
        "then one frame puts its row where Retry fix's was and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          await pumpApp(tester, backend: backend);
          await tester.tap(rowOf('Observações · field_notebook'));
          await deliverAndGlide(tester);
          final second = topOf(tester, 'Retry fix · pebble_sync');

          await tester.tap(rowOf('Search · Larch'));
          await tester.pump();

          expect(tester.hasRunningAnimations, isFalse);
          expect(topOf(tester, 'Observações · field_notebook'), second);
        },
      );
    },
  );

  group(
    'Given Search open, second, under Retry fix, its news at 14:30, '
    'and over Observações, its news at 14:07, none of them at work or waiting on you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            ChatState.retryFix.copyWith(
              approvals: const [],
              newsAt: at(14, 30),
            ),
            ChatState.search.copyWith(newsAt: at(14, 29)),
            ChatState.observacoes.copyWith(newsAt: at(14, 7)),
          ],
          clock: drawingClock(),
        ),
      );

      testWidgets(
        "when Observações's agent answers you at 14:31, its event for you then, "
        "then Search's row stays second, under Observações's.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.search.id);

          backend.chats = [
            for (final chat in backend.chats)
              chat.id == ChatState.observacoes.id
                  ? chat.copyWith(
                      latest: 'Done, as you asked.',
                      latestAt: at(14, 31),
                      newsAt: at(14, 31),
                      forYouAt: at(14, 31),
                    )
                  : chat,
          ];
          await deliverAndGlide(tester);

          expect(listedOrder(tester), [
            'Observações · field_notebook',
            'Search · Larch',
            'Retry fix · pebble_sync',
          ]);
        },
      );

      testWidgets('when you send "Is B ready?" in Search at 14:31, '
          'then its row stays second.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        await sendFromComposer(tester, 'Is B ready?');
        await deliverAndGlide(tester);

        expect(listedOrder(tester), [
          'Retry fix · pebble_sync',
          'Search · Larch',
          'Observações · field_notebook',
        ]);
      });
    },
  );

  testWidgets(
    'Given the list grouped by project, Search and Home in Larch, their news at 14:30 and 14:20, '
    'and Observações in field_notebook, its news at 14:07, none of them at work or waiting on you, '
    'and Home open, '
    "when Observações's agent answers you at 14:31, its event for you then, "
    "then Larch's group and Home's row stay where they stood, over field_notebook's group.",
    (tester) async {
      final kept = KeptRailChoices();
      await kept.write(const RailChoices(grouped: true));
      final backend = FakeBackend(
        chats: [
          ChatState.search.copyWith(newsAt: at(14, 30)),
          ChatState.home.copyWith(newsAt: at(14, 20)),
          ChatState.observacoes.copyWith(newsAt: at(14, 7)),
        ],
        projects: Projects.all,
        clock: drawingClock(),
      );
      await showDesktopKept(tester, backend, kept);
      await showChat(tester, ChatState.home.id);

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.observacoes.id
              ? chat.copyWith(
                  latest: 'Done, as you asked.',
                  latestAt: at(14, 31),
                  newsAt: at(14, 31),
                  forYouAt: at(14, 31),
                )
              : chat,
      ];
      await deliverAndGlide(tester);

      expect(listLines(tester), [
        'Larch',
        'Search',
        'Home',
        'field_notebook',
        'Observações',
      ]);
    },
  );

  testWidgets(
    'Given the list grouped by project, Retry fix in pebble_sync, its news at 14:30, Home in Larch, its news at 14:20, '
    'and Observações and Contagens in field_notebook, their news at 14:10 and 14:05, none of them at work or waiting on you, '
    'and Home open, '
    "when Observações's agent answers you at 14:31, its event for you then, "
    "then Home's row stays where it stood, pebble_sync's group over it and field_notebook's under it.",
    (tester) async {
      final kept = KeptRailChoices();
      await kept.write(const RailChoices(grouped: true));
      final backend = FakeBackend(
        chats: [
          ChatState.retryFix.copyWith(approvals: const [], newsAt: at(14, 30)),
          ChatState.home.copyWith(newsAt: at(14, 20)),
          ChatState.observacoes.copyWith(newsAt: at(14, 10)),
          ChatState.contagens.copyWith(newsAt: at(14, 5)),
        ],
        projects: Projects.all,
        clock: drawingClock(),
      );
      await showDesktopKept(tester, backend, kept);
      await showChat(tester, ChatState.home.id);

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.observacoes.id
              ? chat.copyWith(
                  latest: 'Done, as you asked.',
                  latestAt: at(14, 31),
                  newsAt: at(14, 31),
                  forYouAt: at(14, 31),
                )
              : chat,
      ];
      await deliverAndGlide(tester);

      expect(listLines(tester), [
        'pebble_sync',
        'Retry fix',
        'Larch',
        'Home',
        'field_notebook',
        'Observações',
        'Contagens',
      ]);
    },
  );

  testWidgets(
    'Given the list grouped by project, Retry fix in pebble_sync, its news at 14:30, Home in Larch, its news at 14:20, '
    'and Observações and Contagens in field_notebook, their news at 14:10 and 14:05, none of them at work or waiting on you, '
    "and Home open as Observações's agent answered you at 14:31, its event for you then, "
    "when you leave Home for Roles and teams, from a new chat's Role, "
    "then the list takes its order, field_notebook's group first, then pebble_sync's, then Larch's.",
    (tester) async {
      final kept = KeptRailChoices();
      await kept.write(const RailChoices(grouped: true));
      final backend = FakeBackend(
        chats: [
          ChatState.retryFix.copyWith(approvals: const [], newsAt: at(14, 30)),
          ChatState.home.copyWith(newsAt: at(14, 20)),
          ChatState.observacoes.copyWith(newsAt: at(14, 10)),
          ChatState.contagens.copyWith(newsAt: at(14, 5)),
        ],
        projects: Projects.all,
        clock: drawingClock(),
      );
      await showDesktopKept(tester, backend, kept);
      await showChat(tester, ChatState.home.id);
      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.observacoes.id
              ? chat.copyWith(
                  latest: 'Done, as you asked.',
                  latestAt: at(14, 31),
                  newsAt: at(14, 31),
                  forYouAt: at(14, 31),
                )
              : chat,
      ];
      await deliverAndGlide(tester);

      await openRolesAndTeams(tester);

      expect(listLines(tester), [
        'field_notebook',
        'Observações',
        'Contagens',
        'pebble_sync',
        'Retry fix',
        'Larch',
        'Home',
      ]);
    },
  );

  testWidgets(
    'Given the list grouped by project, a chat in each, Retry fix in pebble_sync at work, its news at 14:30, '
    'and Home in Larch, its news at 14:20, '
    'and Observações in field_notebook, its news at 14:10, seen at 14:15, '
    'and Home open, '
    "when Observações's agent answers you at 14:31, its event for you then, "
    "then field_notebook's group leads, Home's row stays where it stood, and pebble_sync's group goes under it.",
    (tester) async {
      final kept = KeptRailChoices();
      await kept.write(const RailChoices(grouped: true));
      final backend = FakeBackend(
        chats: [
          ChatState.retryFix.copyWith(
            approvals: const [],
            machineAtWork: true,
            newsAt: at(14, 30),
          ),
          ChatState.home.copyWith(machineAtWork: false, newsAt: at(14, 20)),
          ChatState.observacoes.copyWith(
            machineAtWork: false,
            newsAt: at(14, 10),
            seenAt: at(14, 15),
          ),
        ],
        projects: Projects.all,
        clock: drawingClock(),
      );
      await showDesktopKept(tester, backend, kept);
      await showChat(tester, ChatState.home.id);

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.observacoes.id
              ? chat.copyWith(
                  latest: 'Done, as you asked.',
                  latestAt: at(14, 31),
                  newsAt: at(14, 31),
                  forYouAt: at(14, 31),
                )
              : chat,
      ];
      await deliverAndGlide(tester);

      expect(listLines(tester), [
        'field_notebook',
        'Observações',
        'Larch',
        'Home',
        'pebble_sync',
        'Retry fix',
      ]);
    },
  );

  group(
    'Given Design pages done, flutter build web left running in the background since 14:25, its news at 14:20, seen at 14:21, '
    'and Search at work, its news at 14:00, '
    'and Observações at rest, its news at 14:07,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'flutter build web',
              commandSince: at(14, 25),
              newsAt: at(14, 20),
              forYouAt: at(14, 20),
              seenAt: at(14, 21),
            ),
            ChatState.search.copyWith(machineAtWork: true, newsAt: at(14, 0)),
            ChatState.observacoes.copyWith(newsAt: at(14, 7)),
          ],
        ),
      );

      testWidgets('when the list shows, '
          'then Design pages sorts with the rest, under Search.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        expect(listedOrder(tester), [
          'Search · Larch',
          'Design pages · kestrel',
          'Observações · field_notebook',
        ]);
      });

      testWidgets('when the list shows, '
          "then Design pages' row reads the command and since when it runs.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        // The command is cut short where the rail leaves it no room, its
        // time kept whole (L386).
        final texts = rowTexts(tester, 'Design pages · kestrel');
        expect(texts.take(2), ['Design pages · kestrel', '14:20']);
        expect(
          texts.last,
          allOf(startsWith('flutter build'), endsWith(' · since 14:25')),
        );
      });
    },
  );

  testWidgets(
    'Given Design pages done, flutter build web left running in the background since 14:25, its answer for you at 14:20 not seen yet, '
    'when the list shows, '
    'then its row reads its latest message.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'flutter build web',
              commandSince: at(14, 25),
              latest: 'The build runs on; the page is drawn.',
              newsAt: at(14, 20),
              forYouAt: at(14, 20),
              seenAt: at(14, 10),
            ),
          ],
        ),
      );

      expect(
        rowTexts(tester, 'Design pages · kestrel').last,
        'The build runs on; the page is drawn.',
      );
    },
  );

  testWidgets(
    "Given Search's coordinator at rest, its news at 14:00, its implementer at work, "
    'and Retry fix at rest, its news at 14:30, '
    'when the list shows, '
    "then Search's row comes first, among the chats at work.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            TeamState.search.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              newsAt: at(14, 0),
            ),
            TeamState.implementer.copyWith(
              machineAtWork: true,
              newsAt: at(13, 0),
            ),
            ChatState.retryFix.copyWith(
              approvals: const [],
              newsAt: at(14, 30),
            ),
          ],
        ),
      );

      expect(listedOrder(tester), [
        'Search · Larch',
        'Retry fix · pebble_sync',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix at rest, its news at 14:10 and its latest line at 14:30, '
    'and Search at rest, its news at 14:29 and its latest line at 14:20, '
    'when the list shows, '
    "then the rows' times read 14:29, then 14:10, down the list.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ChatState.retryFix.copyWith(
              approvals: const [],
              latestAt: at(14, 30),
              newsAt: at(14, 10),
            ),
            ChatState.search.copyWith(latestAt: at(14, 20), newsAt: at(14, 29)),
          ],
        ),
      );

      expect(
        [for (final line in listedOrder(tester)) timeOf(tester, line)],
        ['14:29', '14:10'],
      );
    },
  );

  testWidgets('Given Design pages at work, its news at 13:30, '
      'when its agent writes a line at 14:31, '
      "then its row's time still reads 13:30.", (tester) async {
    final designPages = ChatState.designPages.copyWith(
      machineAtWork: true,
      newsAt: at(13, 30),
    );
    final backend = FakeBackend(chats: [designPages]);
    await pumpApp(tester, backend: backend);

    backend.chats = [
      designPages.copyWith(
        latest: 'Drawing the Projects view: its rail.',
        latestAt: at(14, 31),
      ),
    ];
    await deliver(tester);

    expect(timeOf(tester, 'Design pages · kestrel'), '13:30');
  });

  testWidgets(
    "Given Search, its news at 14:00, with its implementer's news at 14:30, "
    'when the list shows, '
    "then Search's row's time reads 14:30.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            TeamState.search.copyWith(newsAt: at(14, 0)),
            TeamState.implementer.copyWith(newsAt: at(14, 30)),
          ],
        ),
      );

      expect(timeOf(tester, 'Search · Larch'), '14:30');
    },
  );
}
