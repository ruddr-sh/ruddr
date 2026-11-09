import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// The decision's chat gets its card where its agent opened it, and a line
/// for each of your notes and answers and each patch, from its records,
/// never a copy of the talk (decisions.md, Thread and patch): on its pages,
/// by time among the transcript's items and the pause lines, and on its
/// live stream as each comes. The settle, links and replies get none.
void main() {
  withServerpod('A decision in its chat', (sessionBuilder, _) {
    /// Opens shell/p1 [window] for [caller], waited for, and returns its
    /// row's id.
    Future<int> openWindow(DecisionWorld world, Teammate caller) async {
      await world.decisions.open(
        caller.token,
        topic: 'shell',
        kind: DecisionKind.one,
        waits: true,
        markdown: window,
      );
      return (await world.rowsOf(caller)).single.id!;
    }

    /// The items [events] brought, in order.
    List<ChatItem> itemsIn(List<ChatEvent> events) => [
      for (final event in events) ...?event.items,
    ];

    group(
      'Given shell/p1 "Where does the live app\'s window go?" opened by its agent at 14:00, '
      'your message "Where does the window go?" in its transcript at 14:15, '
      'your note "Too small" on A at 14:30, its patch of A as v2 at 14:31, '
      'your answer A at v1 with "Docked." at 14:32, its settle on A at 14:33, '
      'and its reply to n1 at 14:34,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 9, 14);
          world = await DecisionWorld.start(sessionBuilder, now: () => now);
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          final path = '${(await scratchFolder()).path}/talk.jsonl';
          await writeLines(path, [
            claudePrompt(
              '6c1f0a52-0000-4000-8000-000000000031',
              'Where does the window go?',
              DateTime.utc(2026, 11, 9, 14, 15),
            ),
          ]);
          await world.chats.labelSession(
            agent.agent.id,
            sessionId: '6c1f0a52-0000-4000-8000-000000000030',
            path: path,
          );
          now = DateTime.utc(2026, 11, 9, 14, 30);
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          now = DateTime.utc(2026, 11, 9, 14, 31);
          await world.decisions.patch(
            agent.token,
            'shell/p1',
            'A',
            '## A. Docked, larger, with Pop out {rec}\n'
                'In the side panel, at its full width.',
          );
          now = DateTime.utc(2026, 11, 9, 14, 32);
          await world.decisions.answer(
            decisionId,
            version: 1,
            options: ['A'],
            note: 'Docked.',
          );
          now = DateTime.utc(2026, 11, 9, 14, 33);
          await world.decisions.settle(agent.token, 'shell/p1', ['A']);
          now = DateTime.utc(2026, 11, 9, 14, 34);
          await world.decisions.reply(
            agent.token,
            'shell/p1',
            'n1',
            'Made it bigger in v2.',
          );
        });

        group('when the app reads its chat\'s page,', () {
          late ChatPage page;

          setUpAll(() async {
            page = await world.streams.page(agent.chatId);
          });

          test(
            'then it holds the card, your message, then the lines of n1, v2 and n2, by time, '
            'and none for the settle or the reply.',
            () {
              expect(page.items.map((item) => (item.id, item.kind, item.at)), [
                (
                  'decision:$decisionId',
                  ChatItemKind.decisionCard,
                  DateTime.utc(2026, 11, 9, 14),
                ),
                (
                  '6c1f0a52-0000-4000-8000-000000000031',
                  ChatItemKind.userText,
                  DateTime.utc(2026, 11, 9, 14, 15),
                ),
                (
                  'decision:$decisionId:n1',
                  ChatItemKind.decisionLine,
                  DateTime.utc(2026, 11, 9, 14, 30),
                ),
                (
                  'decision:$decisionId:v2',
                  ChatItemKind.decisionLine,
                  DateTime.utc(2026, 11, 9, 14, 31),
                ),
                (
                  'decision:$decisionId:n2',
                  ChatItemKind.decisionLine,
                  DateTime.utc(2026, 11, 9, 14, 32),
                ),
              ]);
            },
          );

          test('then the card names its decision.', () {
            expect(page.items.first.decisionId, decisionId);
          });

          test(
            'then the note\'s line carries its entry: n1, on A at v1, "Too small".',
            () {
              final line = page.items.singleWhere(
                (item) => item.id == 'decision:$decisionId:n1',
              );

              expect(
                (
                  line.decisionId,
                  line.entry?.kind,
                  line.entry?.pin,
                  line.entry?.version,
                  line.entry?.text,
                ),
                (decisionId, DecisionEntryKind.note, 'A', 1, 'Too small'),
              );
            },
          );

          test('then the patch\'s line carries its entry: A, as v2.', () {
            final line = page.items.singleWhere(
              (item) => item.id == 'decision:$decisionId:v2',
            );

            expect(
              (line.entry?.kind, line.entry?.block, line.entry?.version),
              (DecisionEntryKind.patch, 'A', 2),
            );
          });

          test(
            'then the answer\'s line carries its entry: A at v1, "Docked.".',
            () {
              final line = page.items.singleWhere(
                (item) => item.id == 'decision:$decisionId:n2',
              );

              expect(
                [
                  line.entry?.kind,
                  line.entry?.options,
                  line.entry?.version,
                  line.entry?.text,
                ],
                [
                  DecisionEntryKind.answer,
                  ['A'],
                  1,
                  'Docked.',
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" opened by its agent, '
      'its agent paused after it, and your note "Too small" on A after that,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          await world.pause(
            agent,
            session: '5d0c7a21-0000-4000-8000-000000000011',
          );
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
        });

        test(
          'when the app reads its chat\'s page, '
          'then it holds the card, the pause\'s line, then the note\'s line.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(page.items.map((item) => item.kind), [
              ChatItemKind.decisionCard,
              ChatItemKind.paused,
              ChatItemKind.decisionLine,
            ]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" opened by its agent, '
      'your note "Too small" on A, and a second coordinator in its project,',
      () {
        late DecisionWorld world;
        late Teammate second;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final agent = await world.coordinatorOf('app');
          final decisionId = await openWindow(world, agent);
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          second = await world.coordinatorBeside(agent);
        });

        test(
          'when the app reads the second coordinator\'s page, '
          'then it holds neither the card nor the line.',
          () async {
            final page = await world.streams.page(second.chatId);

            expect(page.items, isEmpty);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" opened by its agent before the server kept its open time, '
      'and your note "Too small" on A,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          final row = (await world.rowsOf(agent)).single;
          await Decision.db.updateRow(
            sessionBuilder.build(),
            row.copyWith(openedAt: null),
            columns: (t) => [t.openedAt],
          );
          await world.restart();
        });

        test(
          'when the app reads its chat\'s page, '
          'then it holds the note\'s line alone, with no card.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(page.items.map((item) => item.id), [
              'decision:$decisionId:n1',
            ]);
          },
        );
      },
    );

    group(
      'Given a coordinator in the project "app", and the app watching its chat,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late List<ChatEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          agent = await world.coordinatorOf('app');
          events = <ChatEvent>[];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(
            () => events.any((event) => event.kind == ChatEventKind.resync),
          );
        });

        test(
          'when its agent opens shell/p1 "Where does the live app\'s window go?", '
          'then the app is told its card.',
          () async {
            final decisionId = await openWindow(world, agent);
            await until(() => itemsIn(events).isNotEmpty);

            expect(
              itemsIn(events).map((item) => (item.id, item.kind)),
              [('decision:$decisionId', ChatItemKind.decisionCard)],
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" opened by its agent, '
      'and the app watching its chat,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;
        late List<ChatEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          events = <ChatEvent>[];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(
            () => events.any((event) => event.kind == ChatEventKind.resync),
          );
        });

        test(
          'when you note "Too small" on A, '
          'then the app is told its line.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => itemsIn(events).isNotEmpty);

            expect(
              itemsIn(
                events,
              ).map((item) => (item.id, item.kind, item.entry?.text)),
              [
                (
                  'decision:$decisionId:n1',
                  ChatItemKind.decisionLine,
                  'Too small',
                ),
              ],
            );
          },
        );

        test(
          'when its agent patches A as v2, '
          'then the app is told the patch\'s line.',
          () async {
            await world.decisions.patch(
              agent.token,
              'shell/p1',
              'A',
              '## A. Docked, larger, with Pop out {rec}\n'
                  'In the side panel, at its full width.',
            );
            await until(() => itemsIn(events).isNotEmpty);

            expect(itemsIn(events).map((item) => (item.id, item.kind)), [
              ('decision:$decisionId:v2', ChatItemKind.decisionLine),
            ]);
          },
        );

        test(
          'when its agent settles on A, and you note "Ship it" on A after it, '
          'then the app is told the note\'s line alone.',
          () async {
            await world.decisions.settle(agent.token, 'shell/p1', ['A']);
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Ship it',
            );
            await until(() => itemsIn(events).isNotEmpty);

            expect(itemsIn(events).map((item) => item.id), [
              'decision:$decisionId:n1',
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
