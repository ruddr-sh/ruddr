import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A member whose program ends as it was to come back (S770; the
/// coordinator's 2026-12-25): it stands stopped, whoever asked for it, its
/// coordinator hears it once each time, and what waited for it is left Not
/// sent, never typed later (S766): its next word brings it back.
void main() {
  withServerpod(
    'A member that can\'t come back',
    (builder, _) {
      /// A coordinator, idle, and its member "implementer", ready
      /// (mechanics only).
      Future<({CallWorld world, Teammate coordinator, Teammate member})>
      team() async {
        final world = await CallWorld.start(
          builder,
          roles: await teamRoles(),
          typesNotes: true,
        );
        final coordinator = await coordinatorIn(world.chats);
        await world.statusOf(coordinator.agent, 'idle');
        final member = await startIn(
          world.chats,
          coordinator,
          'implementer',
          name: 'implementer',
        );
        await readyIn(world.chats, member);
        return (world: world, coordinator: coordinator, member: member);
      }

      /// The lines typed into [coordinator] in [world] that name its member.
      List<String> toldOf(CallWorld world, Teammate coordinator) => [
        for (final typed in world.decisions.typedInto(coordinator.agent.id))
          for (final line in typed.split('\n'))
            if (line.startsWith('implementer ')) line,
      ];

      group(
        'Given a coordinator, idle, and its paused member "implementer", which the coordinator\'s message "Go on." resumes,',
        () {
          late CallWorld world;
          late Teammate coordinator;
          late Teammate member;

          List<String> told() => toldOf(world, coordinator);

          /// Its new program ends at once, with [exitCode], and its row
          /// shows it stopped.
          Future<void> endsAtOnce(int exitCode) async {
            await until(
              () => world.chats.agents.agentOf(member.chatId)?.live ?? false,
              what: 'its new terminal',
            );
            await world.exit(
              world.chats.agents.agentOf(member.chatId)!,
              exitCode,
            );
          }

          /// What `ruddr agent ls` says of it.
          Future<(String, String?)> listed() async {
            final [view] = await world.chats.team.list(coordinator.token);
            return (view.state, view.message);
          }

          setUp(() async {
            (:world, :coordinator, :member) = await team();
            await world.decisions.pause(member, session: 's770-member');
            await world.chats.team.send(
              coordinator.token,
              'implementer',
              'Go on.',
            );
          });

          test(
            'when its program ends with code 1 before it is in, '
            'then its coordinator is typed one line, saying why.',
            () async {
              await endsAtOnce(1);
              await until(() => told().isNotEmpty, what: 'its line');
              await world.made();

              expect(told(), [
                'implementer couldn\'t come back: its program ended as it '
                    'started, code 1, chat '
                    '${member.chatId} (stop s${await world.stopRowOf(member.chatId)}) · '
                    'ruddr agent forward implementer '
                    's${await world.stopRowOf(member.chatId)}',
              ]);
            },
          );

          test(
            'when its program ends with code 1 before it is in, '
            'then its list says it stopped, and why.',
            () async {
              await endsAtOnce(1);

              expect(
                await listed(),
                (
                  'stopped',
                  'couldn\'t come back: its program ended as it started, '
                      'code 1',
                ),
              );
            },
          );

          test(
            'when its program ends with code 1 before it is in, '
            'then its row says its program exited, never that it is paused.',
            () async {
              await endsAtOnce(1);

              final row = world.chats.list.rowOf(member.chatId)!;
              expect(
                (row.stopped, row.pausedAt, row.stoppedAt == null),
                (AgentStop.exited, null, false),
              );
            },
          );

          test(
            'when its program ends with code 1 before it is in, '
            'then its chat shows its pause and its resume, and no second pause.',
            () async {
              await endsAtOnce(1);
              await until(() => told().isNotEmpty, what: 'its line');

              expect(
                [
                  for (final line in world.chats.agents.pauseLinesOf(
                    member.chatId,
                  ))
                    line.kind,
                ],
                [ChatItemKind.paused, ChatItemKind.resumed],
              );
            },
          );

          test(
            'when its program ends twice, as another message has it tried again, '
            'then its coordinator is typed a line each time.',
            () async {
              await endsAtOnce(1);
              await until(() => told().length == 1, what: 'its first line');
              await world.chats.team.send(
                coordinator.token,
                'implementer',
                'And then this.',
              );
              await until(
                () => !world.chats.agents.endedComingBack(member.chatId),
                what: 'its next try',
              );
              await endsAtOnce(1);
              await until(() => told().length == 2, what: 'its second line');

              expect(
                told().last,
                startsWith(
                  'implementer couldn\'t come back: its program ended as it '
                  'started, code 1, chat ',
                ),
              );
            },
          );

          test(
            'when its program ends before it is in, and "Carry on." resumes it, ready, '
            'then "Carry on." alone goes in.',
            () async {
              await endsAtOnce(1);
              await until(
                () => world.chats.agents.endedComingBack(member.chatId),
                what: 'its end',
              );
              await world.chats.team.send(
                coordinator.token,
                'implementer',
                'Carry on.',
              );
              final back = await world.decisions.readyBack(member.chatId);
              List<Object?> typed() => [
                for (final (terminal, text, _) in sends(world.chats.core))
                  if (terminal == back.id) text,
              ];
              await until(() => typed().isNotEmpty, what: 'its words typed');

              expect(typed(), ['Carry on.']);
            },
          );
        },
      );

      group(
        'Given a coordinator, idle, and its member "implementer", whose program exited with code 1, that you resume, your message "While it launches." waiting,',
        () {
          late CallWorld world;
          late Teammate coordinator;
          late Teammate member;

          List<String> told() => toldOf(world, coordinator);

          setUp(() async {
            (:world, :coordinator, :member) = await team();
            await world.decisions.pause(member, session: 's770-exited');
            await world.chats.agents.resume(member.chatId);
            final back = await world.decisions.readyBack(member.chatId);
            await world.exit(back, 1);
            await until(() => told().isNotEmpty, what: 'its exit\'s line');
            await world.chats.agents.resume(member.chatId);
            await world.chats.agents.sendToChat(
              member.chatId,
              'While it launches.',
            );
          });

          /// Its new program ends at once, with [exitCode], and its row
          /// shows it stopped.
          Future<void> endsAtOnce(int exitCode) => world.exit(
            world.chats.agents.agentOf(member.chatId)!,
            exitCode,
          );

          test(
            'when its new program ends with code 1 before it is in, '
            'then its coordinator is typed why.',
            () async {
              await endsAtOnce(1);
              await until(() => told().length == 2, what: 'its second line');

              expect(
                told().last,
                startsWith(
                  'implementer couldn\'t come back: its program ended as it '
                  'started, code 1, chat ',
                ),
              );
            },
          );

          test(
            'when its new program ends with code 0 before it is in, '
            'then its list says it stopped, and why.',
            () async {
              await endsAtOnce(0);

              final [view] = await world.chats.team.list(coordinator.token);
              expect(
                (view.state, view.message),
                (
                  'stopped',
                  'couldn\'t come back: its program ended as it started, '
                      'code 0',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
