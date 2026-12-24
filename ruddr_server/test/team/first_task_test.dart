import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

/// A member's first task (SPEC §8.3; S120): its coordinator's start
/// (`ruddr agent start`) types it as the coordinator's mail, from the
/// coordinator's terminal, as `ruddr agent send` types one (§20), so the
/// member's chat draws it as the coordinator's and its answer is none to
/// you; yours to it after still is. A chat you start keeps its first
/// message as yours.
void main() {
  withServerpod('A first task', (sessionBuilder, _) {
    group(
      'Given a coordinator that started an implementer with "Fix the parser",',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate implementer;

        setUp(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          implementer = await startIn(
            world,
            coordinator,
            'implementer',
            task: 'Fix the parser',
          );
        });

        test(
          'when its chat is read before the implementer is ready, '
          'then the task waits there as the coordinator\'s mail, from its terminal.',
          () {
            expect(
              [
                for (final item in world.agents.heldOf(implementer.chatId))
                  (item.kind, item.text, item.fromTerminal),
              ],
              [
                (
                  ChatItemKind.fromAgent,
                  'Fix the parser',
                  coordinator.agent.id,
                ),
              ],
            );
          },
        );

        test(
          'when the implementer is ready, '
          'then hc types the task into its terminal as from the coordinator\'s.',
          () async {
            await readyIn(world, implementer);

            expect(sendsTo(world, implementer.agent), [
              (implementer.agent.id, 'Fix the parser', coordinator.agent.id),
            ]);
          },
        );
      },
    );

    group(
      'Given a coordinator\'s implementer that answered "Fix the parser" as hc typed it, its turn ended,',
      () {
        late ChatWorld world;
        late Teammate implementer;
        late String path;
        late DateTime ended;

        setUp(() async {
          world = await teamWorld(sessionBuilder);
          implementer = await startIn(
            world,
            await coordinatorIn(world),
            'implementer',
            task: 'Fix the parser',
          );
          await readyIn(world, implementer);
          (path, ended) = await answeredIn(
            world,
            implementer.agent,
            typedAs(sendsTo(world, implementer.agent).single),
          );
        });

        test('when its row is read, then it has no answeredAt.', () {
          expect(world.list.rowOf(implementer.chatId)!.answeredAt, isNull);
        });

        test(
          'when your message comes, the implementer answers it and its turn ends, '
          'then its row says it answered you as that turn ended.',
          () async {
            final end = await answeredAfter(
              world,
              implementer.agent,
              path,
              'Is the parser done?',
              after: ended,
            );

            expect(world.list.rowOf(implementer.chatId)!.answeredAt, end);
          },
        );
      },
    );

    group(
      'Given a chat you started in the implementer role with "Fix the parser",',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await teamWorld(sessionBuilder);
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
          agent = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder.path,
              role: 'implementer',
              task: 'Fix the parser',
            ),
          );
          await until(() => world.agents.agents.containsKey(agent.id));
        });

        test(
          'when its chat is read before it is ready, '
          'then the message waits there as yours.',
          () {
            expect(
              [
                for (final item in world.agents.heldOf(agent.chatId))
                  (item.kind, item.text, item.fromTerminal),
              ],
              [(ChatItemKind.userText, 'Fix the parser', null)],
            );
          },
        );

        test(
          'when it is ready, '
          'then hc types the message into its terminal as yours, from no other.',
          () async {
            await readyAgent(world, agent);

            expect(sendsTo(world, agent), [(agent.id, 'Fix the parser', null)]);
          },
        );

        test(
          'when it answers the message as hc typed it and its turn ends, '
          'then its row says it answered you as that turn ended.',
          () async {
            await readyAgent(world, agent);
            final (_, end) = await answeredIn(
              world,
              agent,
              typedAs(sendsTo(world, agent).single),
            );

            expect(world.list.rowOf(agent.chatId)!.answeredAt, end);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The `terminal.send` calls hc got for [agent]'s terminal, as (terminal,
/// words, sender).
List<(Object?, Object?, Object?)> sendsTo(ChatWorld world, AgentView agent) => [
  for (final send in sends(world.core))
    if (send.$1 == agent.id) send,
];

/// What [send], a `terminal.send`, puts in its agent's transcript: its text
/// inside hc's wrapper when another terminal sent it (§9.4), else as typed.
String typedAs((Object?, Object?, Object?) send) => switch (send) {
  (_, final String text, final String caller) =>
    '<hc from="$caller">$text</hc>',
  (_, final String text, null) => text,
  _ => throw StateError('no text in $send'),
};

/// Reports [agent] ready, as hc does, and waits until its first message is
/// typed in.
Future<void> readyAgent(ChatWorld world, AgentView agent) async {
  world.terminals.status(agent.id, 'idle');
  await until(
    () =>
        sendsTo(world, agent).isNotEmpty &&
        world.agents.waitingCount(agent.chatId) == 0,
  );
}

/// A whole second from now, as Claude's lines can tell it.
DateTime _second() => DateTime.fromMillisecondsSinceEpoch(
  (DateTime.now().millisecondsSinceEpoch ~/ 1000 + 1) * 1000,
  isUtc: true,
);

/// Labels [agent]'s session with a transcript in a scratch folder, which
/// holds [prompt] as Claude records it, the agent's reply and its turn's
/// end; waits for its row to read that end. Returns the transcript's path
/// and the end.
Future<(String, DateTime)> answeredIn(
  ChatWorld world,
  AgentView agent,
  String prompt,
) async {
  final at = _second();
  final end = at.add(const Duration(seconds: 6));
  final path = '${(await scratchFolder()).path}/transcript.jsonl';
  await writeLines(path, [
    claudePrompt('p1', prompt, at),
    claudeReply(
      'r1',
      'Done: the parser is fixed.',
      at.add(const Duration(seconds: 5)),
      tokens: 40000,
    ),
    claudeTurnEnd('e1', end),
  ]);
  await world.labelSession(
    agent.id,
    sessionId: 'session-${agent.chatId}',
    path: path,
  );
  await rowRead(world.list, agent.chatId, (row) => row.lastTurnEndedAt == end);
  return (path, end);
}

/// Appends to [agent]'s transcript at [path] your message [text], after
/// [after], the agent's reply and its turn's end; waits for its row to read
/// that end, and returns it.
Future<DateTime> answeredAfter(
  ChatWorld world,
  AgentView agent,
  String path,
  String text, {
  required DateTime after,
}) async {
  final at = after.add(const Duration(minutes: 1));
  final end = at.add(const Duration(seconds: 6));
  await appendLines(path, [
    claudePrompt('p2', text, at),
    claudeReply(
      'r2',
      'Yes, it is.',
      at.add(const Duration(seconds: 5)),
      tokens: 41000,
    ),
    claudeTurnEnd('e2', end),
  ]);
  await rowRead(world.list, agent.chatId, (row) => row.lastTurnEndedAt == end);
  return end;
}
