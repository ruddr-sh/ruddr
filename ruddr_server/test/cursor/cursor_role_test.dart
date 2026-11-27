import 'dart:io';
import 'dart:convert';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';

/// A chat world whose one role, [name], runs on Cursor with [body]
/// (mechanics only: the role's file, in a scratch folder of its own).
Future<ChatWorld> worldWithCursorRole(
  TestSessionBuilder sessionBuilder, {
  required String name,
  required String body,
}) async {
  final folder = await Directory.systemTemp.createTemp('roles.');
  addTearDown(() => folder.delete(recursive: true));
  await File(
    '${folder.path}/$name.md',
  ).writeAsString('---\nagent: cursor\n---\n$body\n');
  return ChatWorld.start(sessionBuilder, roles: Roles(directory: folder.path));
}

/// A Cursor agent takes no instructions at launch, so its role is the
/// chat's first message, and goes again after each summary, its own or
/// Ruddr's (other-agents/p8 B; S187): typed in as one `<ruddr-role>`
/// message, ahead of its task, and again once its hook says its session
/// was summarized.
void main() {
  withServerpod('Cursor\'s role as a message', (sessionBuilder, _) {
    group(
      'Given a server whose role "cursor-reviewer" runs on Cursor, its body "You review the change.",',
      () {
        late ChatWorld world;

        setUpAll(() async {
          world = await worldWithCursorRole(
            sessionBuilder,
            name: 'cursor-reviewer',
            body: 'You review the change.',
          );
        });

        group(
          'when a coordinator starts its member "cursor-reviewer" on the task "Review the parser", '
          'and its agent is ready,',
          () {
            late Teammate member;

            setUpAll(() async {
              final coordinator = await coordinatorIn(world);
              member = await startIn(
                world,
                coordinator,
                'cursor-reviewer',
                task: 'Review the parser',
              );
              await readyIn(world, member);
              await until(() => world.typedInto(member.agent.id).length >= 2);
            });

            test(
              'then it is typed its role in a ruddr-role block, then its task.',
              () {
                expect(world.typedInto(member.agent.id), [
                  '<ruddr-role>\nYou review the change.\n</ruddr-role>',
                  'Review the parser',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Cursor member "cursor-reviewer" started on the task "Review the parser", whose title never came, so hc tells no status of it,',
      () {
        late ChatWorld world;
        late Teammate member;

        setUpAll(() async {
          world = await worldWithCursorRole(
            sessionBuilder,
            name: 'cursor-reviewer',
            body: 'You review the change.',
          );
          final coordinator = await coordinatorIn(world);
          member = await startIn(
            world,
            coordinator,
            'cursor-reviewer',
            task: 'Review the parser',
          );
        });

        group('when the server has read its session\'s transcript,', () {
          setUpAll(() async {
            await world.recordFor(
              member.agent,
              const [],
              session: 'c0ffee00-0000-4000-8000-000000000007',
            );
          });

          test('then nothing is typed into it.', () {
            expect(world.typedInto(member.agent.id), isEmpty);
          });

          test('then its role and its task both wait for it.', () {
            expect(world.agents.waitingCount(member.chatId), 2);
          });
        });
      },
    );

    group(
      'Given a Cursor member in its role "You review the change.", typed its role and its task, at work,',
      () {
        late ChatWorld world;
        late Teammate member;

        setUpAll(() async {
          world = await worldWithCursorRole(
            sessionBuilder,
            name: 'cursor-reviewer',
            body: 'You review the change.',
          );
          final coordinator = await coordinatorIn(world);
          member = await startIn(
            world,
            coordinator,
            'cursor-reviewer',
            task: 'Review the parser',
          );
          await readyIn(world, member);
          await until(() => world.typedInto(member.agent.id).length >= 2);
          await world.report(member.agent.id, 'working');
        });

        group(
          'when its hook says its session was summarized at 1795764626713 ms, and its agent is ready again,',
          () {
            setUpAll(() async {
              world.terminals.label(member.agent.id, {
                LaunchRecipe.summarizedLabel: '1795764626713',
              });
              await world.report(member.agent.id, 'idle');
              await until(() => world.typedInto(member.agent.id).length >= 3);
              await hcHolds(
                world.agents.gateway,
                address: member.agent.id,
                shows: (terminal) =>
                    terminal.labels[LaunchRecipe.roleAfterLabel] != null,
              );
            });

            test('then it is typed its role again, after its task.', () {
              expect(world.typedInto(member.agent.id), [
                '<ruddr-role>\nYou review the change.\n</ruddr-role>',
                'Review the parser',
                '<ruddr-role>\nYou review the change.\n</ruddr-role>',
              ]);
            });

            test(
              'then its terminal is labelled with the summary its role answered.',
              () {
                expect(
                  world
                      .agents
                      .gateway
                      .terminals[member.agent.id]
                      ?.labels[LaunchRecipe.roleAfterLabel],
                  '1795764626713',
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Cursor chat started in its role "You review the change." on Luna · low, with no task, typed its role once ready, on a server listing Cursor\'s Luna and Sol,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          final roles = await Directory.systemTemp.createTemp('roles.');
          addTearDown(() => roles.delete(recursive: true));
          await File(
            '${roles.path}/cursor-reviewer.md',
          ).writeAsString('---\nagent: cursor\n---\nYou review the change.\n');
          world = await PauseWorld.start(
            sessionBuilder,
            models: await listing(
              'cursor:\n'
              '  models:\n'
              '    Luna: gpt-5.6-luna\n'
              '    Sol: gpt-5.6-sol\n'
              '  efforts: [low, medium]\n',
            ),
            roles: Roles(directory: roles.path),
            picking: picking,
          );
          agent = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.cursor,
              cwd: (await scratchFolder()).path,
              model: 'Luna',
              effort: 'low',
              role: 'cursor-reviewer',
            ),
          );
          await until(() => world.agents.agents.containsKey(agent.id));
          await world.status(agent.id, 'idle');
          await until(() => world.typedInto(agent.id).isNotEmpty);
        });

        group(
          'when its transcript, chat c0ffee00-0000-4000-8000-000000000012, reads its role going in after it was typed, the agent\'s words and its turn\'s end, '
          'and you pick Sol at medium,',
          () {
            setUpAll(() async {
              final typed = DateTime.now().toUtc();
              String at(int seconds) =>
                  typed.add(Duration(seconds: seconds)).toIso8601String();
              final path = '${(await scratchFolder()).path}/chat.jsonl';
              await File(path).writeAsString(
                [
                  for (final line in [
                    {
                      'type': 'userText',
                      'id': 'role-1',
                      'at': at(1),
                      'text':
                          '<ruddr-role>\nYou review the change.\n</ruddr-role>',
                    },
                    {
                      'type': 'assistantText',
                      'id': 'role-1:0',
                      'at': at(2),
                      'text': 'Ready.',
                    },
                    {'type': 'turnEnded', 'id': 'stop:g1', 'at': at(3)},
                  ])
                    '${jsonEncode(line)}\n',
                ].join(),
              );
              await world.labelSession(
                agent.id,
                sessionId: 'c0ffee00-0000-4000-8000-000000000012',
                path: path,
              );
              await world.picks!.pick(
                agent.chatId,
                model: 'Sol',
                effort: 'medium',
              );
              await until(() => world.runsOf(agent.chatId).length == 2);
            });

            test(
              'then hc runs it again at its rest, resuming its chat on Sol\'s medium slug.',
              () {
                expect(
                  world
                      .runsOf(agent.chatId)
                      .last
                      .skipWhile((word) => word != '--model')
                      .toList(),
                  [
                    '--model',
                    'gpt-5.6-sol-medium',
                    '--resume',
                    'c0ffee00-0000-4000-8000-000000000012',
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
