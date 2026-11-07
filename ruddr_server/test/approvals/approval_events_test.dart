import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

const dialogScreen = '''
 Bash command
   ls -la
 Do you want to proceed?
 ❯ 1. Yes
   2. No
''';

const questionScreen = '''
 Which file should I edit?
 ❯ 1. a.txt
   2. b.txt
''';

void main() {
  withServerpod('Approvals in the chat stream', (sessionBuilder, endpoints) {
    /// [stream]'s events as they come, cancelled after the test or group.
    List<ChatEvent> collect(Stream<ChatEvent> stream) {
      final events = <ChatEvent>[];
      final subscription = stream.listen(events.add);
      addTearDown(subscription.cancel);
      return events;
    }

    List<ChatEvent> ofKind(List<ChatEvent> events, ChatEventKind kind) => [
      for (final event in events)
        if (event.kind == kind) event,
    ];

    group('Given a watched chat whose Claude agent is working,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late List<ChatEvent> events;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.status(agent.id, 'working');
        world.terminals.screens[agent.id] = dialogScreen;
        events = collect(world.streams.watch(agent.chatId));
        await until(() => events.isNotEmpty);
      });

      group('when its hook asks to run ls -la,', () {
        late String id;

        setUpAll(() async {
          world.block(agent.id, turn: 1);
          id = await world.ask(agent.id);
          await until(
            () => ofKind(events, ChatEventKind.approval).isNotEmpty,
          );
        });

        test(
          'then an approval event brings its card, without screen text.',
          () {
            final event = ofKind(events, ChatEventKind.approval).single;

            expect(
              (
                event.approval?.id,
                event.approval?.kind,
                event.approval?.tool,
                event.approval?.summary,
                event.screenText,
              ),
              (id, ApprovalKind.hook, 'Bash', 'ls -la', null),
            );
          },
        );

        group('and the hook takes your Allow,', () {
          setUpAll(() async {
            world.hookTakesReplies();
            await world.approvals.answer(id, allow: true);
            await until(
              () => ofKind(events, ChatEventKind.approvalResolved).isNotEmpty,
            );
          });

          test('then an approvalResolved event names the card that went.', () {
            expect(
              [
                for (final e in ofKind(events, ChatEventKind.approvalResolved))
                  e.approvalId,
              ],
              [id],
            );
          });

          test('then no card for Claude\'s own dialog came in its place.', () {
            expect(
              [
                for (final e in ofKind(events, ChatEventKind.approval))
                  e.approval?.kind,
              ],
              [ApprovalKind.hook],
            );
          });
        });
      });
    });

    group('Given a watched chat whose Claude agent is working,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late List<ChatEvent> events;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.status(agent.id, 'working');
        world.terminals.screens[agent.id] = dialogScreen;
        events = collect(world.streams.watch(agent.chatId));
        await until(() => events.isNotEmpty);
      });

      group(
        'when hc reports it blocked on a permission at turn 4 and no hook asks,',
        () {
          setUpAll(() async {
            world.block(agent.id, turn: 4);
            await until(
              () => ofKind(events, ChatEventKind.approval).isNotEmpty,
            );
          });

          test(
            'then an approval event brings Claude\'s own dialog, named by the turn, with its screen\'s text.',
            () {
              final event = ofKind(events, ChatEventKind.approval).single;

              expect(
                (event.approval?.id, event.approval?.kind, event.screenText),
                ('dialog:${agent.id}:4', ApprovalKind.dialog, dialogScreen),
              );
            },
          );

          test('then nothing asks for attention besides the card.', () {
            expect(ofKind(events, ChatEventKind.needsAttention), isEmpty);
          });
        },
      );
    });

    group('Given a watched chat whose Claude agent is working,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late List<ChatEvent> events;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.status(agent.id, 'working');
        world.terminals.screens[agent.id] = questionScreen;
        events = collect(world.streams.watch(agent.chatId));
        await until(() => events.isNotEmpty);
      });

      group('when hc reports it blocked on a question,', () {
        setUpAll(() async {
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'question',
            turn: 1,
          );
          await until(
            () => ofKind(events, ChatEventKind.needsAttention).isNotEmpty,
          );
          // Past the dialog's wait, so a card would have come by now.
          await Future<void>.delayed(ApprovalWorld.dialogAfter * 2);
        });

        test('then a needsAttention event brings its screen\'s text.', () {
          expect(
            [
              for (final e in ofKind(events, ChatEventKind.needsAttention))
                e.screenText,
            ],
            [questionScreen],
          );
        });

        test('then no approval card comes.', () {
          expect(ofKind(events, ChatEventKind.approval), isEmpty);
        });
      });
    });

    group('Given a Claude agent blocked on its own dialog at turn 2,', () {
      late ApprovalWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.screens[agent.id] = dialogScreen;
        world.block(agent.id, turn: 2);
        await until(
          () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
        );
      });

      test(
        'when its chat is watched, '
        'then the resync holds the dialog\'s card and its screen\'s text.',
        () async {
          final resync = await world.streams
              .watch(agent.chatId)
              .first
              .timeout(const Duration(seconds: 5));

          expect(
            (resync.kind, resync.screenText),
            (
              ChatEventKind.resync,
              dialogScreen,
            ),
          );
          expect(
            [for (final a in resync.approvals ?? <ApprovalRequest>[]) a.id],
            ['dialog:${agent.id}:2'],
          );
        },
      );
    });

    group('Given a Claude agent blocked on a question,', () {
      late ApprovalWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.screens[agent.id] = questionScreen;
        world.terminals.status(agent.id, 'blocked', kind: 'question', turn: 1);
        await until(
          () =>
              world.agents.agents[agent.id]?.status?.state ==
              AgentState.blocked,
        );
      });

      test(
        'when its chat is watched, '
        'then the resync holds its screen\'s text and no card.',
        () async {
          final resync = await world.streams
              .watch(agent.chatId)
              .first
              .timeout(const Duration(seconds: 5));

          expect(resync.screenText, questionScreen);
          expect(resync.approvals, isEmpty);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
