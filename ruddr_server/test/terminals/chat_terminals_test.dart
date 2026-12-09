import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/terminal_watch.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/terminals_world.dart';

/// A chat's own terminals (S378; terminal.md, *A chat's own terminals*,
/// terminal/p5 D, p7 B, p8 A), each test on a real hc core of its own:
/// your login shell started in hc, its team's, in the coordinator's
/// folder; listed by its team's chats and its project with what hc reports
/// of it; seen for every device as its view opens and closes; typed into
/// through the agent's terminal's path, never narrow; ended by its × or
/// its chat's archive or delete; and listed again after a restart.
void main() {
  withServerpod('A chat\'s own terminals', (sessionBuilder, _) {
    group(
      'Given a coordinator\'s chat in its folder, its member\'s chat in a worktree of its own, and the app watching both chats\' terminals,',
      () {
        late TerminalsWorld world;
        late String folder;
        late Chat coordinator;
        late TerminalsSeen coordinatorSees;
        late TerminalsSeen memberSees;
        late Chat member;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          folder = await world.folder('app');
          final project = await world.project('app', folder);
          coordinator = await world.chat(folder, project: project);
          member = await world.chat(
            await world.folder('app-w1'),
            project: project,
            coordinator: coordinator,
          );
          await world.serverStarts();
          coordinatorSees = world.watching(
            world.terminals.watch(coordinator.id!),
          );
          memberSees = world.watching(world.terminals.watch(member.id!));
          await coordinatorSees.until(
            (listed) => listed.isEmpty,
            what: 'the coordinator\'s chat to list no terminal',
          );
        });

        group('when the coordinator\'s chat starts a terminal,', () {
          late ChatTerminal started;
          late HcTerminal record;

          setUp(() async {
            started = await world.terminals.open(coordinator.id!);
            await memberSees.until(
              (listed) => listed.length == 1,
              what: 'the member\'s chat to list it',
            );
            await coordinatorSees.until(
              (listed) => listed.length == 1,
              what: 'the coordinator\'s chat to list it',
            );
            record = world.inHc(started.address)!;
          });

          test(
            'then hc runs your login shell in the coordinator\'s folder, labelled with its chat.',
            () {
              // Its shell's prompt may have printed by now, which keeps
              // when it last printed beside them (S393).
              final labels = {...record.labels}..remove('ruddr.printed');

              expect(
                [record.argv, record.cwd, labels],
                [
                  ['/bin/bash', '-l'],
                  folder,
                  {'app': 'ruddr', 'ruddr.terminal': '${coordinator.id}'},
                ],
              );
            },
          );

          test(
            'then the coordinator\'s chat lists it, running, named by its command, since hc started it.',
            () {
              final listed = coordinatorSees.listed.single;

              expect(
                (
                  listed.address,
                  listed.chatId,
                  listed.name,
                  listed.running,
                  listed.startedAt,
                  listed.endedAt,
                ),
                (
                  started.address,
                  coordinator.id,
                  'bash',
                  true,
                  DateTime.fromMillisecondsSinceEpoch(
                    record.createdMs,
                    isUtc: true,
                  ),
                  null,
                ),
              );
            },
          );

          test(
            'then the member\'s chat lists the same terminal (terminal/p7 B).',
            () {
              expect(
                memberSees.listed.single.toJson(),
                coordinatorSees.listed.single.toJson(),
              );
            },
          );
        });

        group(
          'when the coordinator\'s chat starts a terminal, then the member\'s chat detaches and starts one of its own,',
          () {
            late ChatTerminal shared;
            late ChatTerminal own;

            setUp(() async {
              shared = await world.terminals.open(coordinator.id!);
              await memberSees.until(
                (listed) => listed.length == 1,
                what: 'the member\'s chat to list the shared one',
              );
              await world.agents.detach(member.id!);
              own = await world.terminals.open(member.id!);
              await memberSees.until(
                (listed) => listed.any((it) => it.address == own.address),
                what: 'the detached chat to list its own',
              );
            });

            test(
              'then the list the member\'s chat had open shows its own terminal alone, under its own chat (SPEC §8.5).',
              () {
                expect(
                  [
                    for (final terminal in memberSees.listed)
                      (terminal.address, terminal.chatId),
                  ],
                  [(own.address, member.id)],
                );
              },
            );

            test(
              'then the coordinator\'s chat lists the shared one alone.',
              () {
                expect(
                  [
                    for (final terminal in coordinatorSees.listed)
                      terminal.address,
                  ],
                  [shared.address],
                );
              },
            );
          },
        );

        group('when the member\'s chat starts a terminal,', () {
          late ChatTerminal started;

          setUp(() async {
            started = await world.terminals.open(member.id!);
            await coordinatorSees.until(
              (listed) => listed.length == 1,
              what: 'the coordinator\'s chat to list it',
            );
            await memberSees.until(
              (listed) => listed.length == 1,
              what: 'the member\'s chat to list it',
            );
          });

          test(
            'then it runs in the coordinator\'s folder, labelled with the coordinator\'s chat.',
            () {
              final record = world.inHc(started.address)!;

              expect(
                (record.cwd, record.labels['ruddr.terminal']),
                (folder, '${coordinator.id}'),
              );
            },
          );

          test(
            'then both chats list it under the coordinator\'s chat.',
            () {
              expect(
                [
                  for (final listed in [coordinatorSees, memberSees])
                    (listed.listed.single.address, listed.listed.single.chatId),
                ],
                [
                  (started.address, coordinator.id),
                  (started.address, coordinator.id),
                ],
              );
            },
          );
        });

        group(
          'when the coordinator\'s chat\'s shell sets its title to "dev server",',
          () {
            late ChatTerminal started;

            setUp(() async {
              started = await world.terminals.open(coordinator.id!);
              await world.types(
                started.address,
                r"printf '\033]0;dev server\007'",
              );
              await coordinatorSees.until(
                (listed) => listed.singleOrNull?.name == 'dev server',
                what: 'the terminal named by its title',
              );
            });

            test('then both chats list it named "dev server".', () {
              expect(
                [
                  coordinatorSees.at(started.address)?.name,
                  memberSees.at(started.address)?.name,
                ],
                ['dev server', 'dev server'],
              );
            });
          },
        );
      },
    );

    group(
      'Given a project whose coordinator\'s chat has a member and a terminal of each, another chat with a terminal of its own, and a third with none, and another project\'s chat with a terminal,',
      () {
        late TerminalsWorld world;
        late Project project;
        late Chat coordinator;
        late Chat other;
        late List<String> team;
        late String others;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('shop');
          project = await world.project('shop', folder);
          coordinator = await world.chat(folder, project: project);
          final member = await world.chat(
            await world.folder('shop-w1'),
            project: project,
            coordinator: coordinator,
          );
          other = await world.chat(folder, project: project);
          // The third, which starts none.
          await world.chat(folder, project: project);
          final elsewhere = await world.chat(
            await world.folder('blog'),
            project: await world.project('blog', await world.folder('blog')),
          );
          await world.serverStarts();
          team = [
            (await world.terminals.open(coordinator.id!)).address,
            (await world.terminals.open(member.id!)).address,
          ];
          others = (await world.terminals.open(other.id!)).address;
          await world.terminals.open(elsewhere.id!);
        });

        group('when the app watches the project\'s terminals,', () {
          late TerminalsSeen projectSees;

          setUp(() async {
            projectSees = world.watching(
              world.terminals.watchProject(project.id!),
            );
            await projectSees.until(
              (listed) => listed.length >= 3,
              what: 'the project\'s terminals',
            );
          });

          test(
            'then it lists the team\'s under the coordinator\'s chat and the other chat\'s under its own, by chat, and neither the chat with none nor the other project\'s (terminal/p8 A).',
            () {
              expect(
                [
                  for (final terminal in projectSees.listed)
                    (terminal.chatId, terminal.address),
                ],
                [
                  (coordinator.id, team[0]),
                  (coordinator.id, team[1]),
                  (other.id, others),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator\'s chat with a terminal never looked at, and two devices watching its terminals,',
      () {
        late TerminalsWorld world;
        late ChatTerminal terminal;
        late TerminalsSeen desktop;
        late TerminalsSeen phone;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          final coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts();
          terminal = await world.terminals.open(coordinator.id!);
          desktop = world.watching(world.terminals.watch(coordinator.id!));
          phone = world.watching(world.terminals.watch(coordinator.id!));
          await desktop.until(
            (listed) => listed.length == 1 && listed.single.seenAt == null,
            what: 'the terminal listed, never seen',
          );
        });

        group('when the desktop opens its view at 9:10,', () {
          setUp(() async {
            world.now = DateTime.utc(2026, 12, 8, 9, 10);
            final view = TerminalWatch.sized(
              (view) => world.terminals.view(terminal.address, view),
            )..size(80, 24);
            addTearDown(view.close);
            await phone.until(
              (listed) => listed.single.seenAt != null,
              what: 'the phone to read it seen',
            );
            await desktop.until(
              (listed) => listed.single.seenAt != null,
              what: 'the desktop to read it seen',
            );
          });

          test('then both devices read it seen at 9:10.', () {
            expect(
              [desktop.listed.single.seenAt, phone.listed.single.seenAt],
              [
                DateTime.utc(2026, 12, 8, 9, 10),
                DateTime.utc(2026, 12, 8, 9, 10),
              ],
            );
          });
        });

        group(
          'when the desktop opens its view at 9:10 and closes it at 9:25,',
          () {
            setUp(() async {
              world.now = DateTime.utc(2026, 12, 8, 9, 10);
              final view = TerminalWatch.sized(
                (view) => world.terminals.view(terminal.address, view),
              )..size(80, 24);
              addTearDown(view.close);
              await desktop.until(
                (listed) =>
                    listed.single.seenAt == DateTime.utc(2026, 12, 8, 9, 10),
                what: 'the desktop to read it seen as the view opened',
              );
              world.now = DateTime.utc(2026, 12, 8, 9, 25);
              await view.close();
              await phone.until(
                (listed) =>
                    listed.single.seenAt == DateTime.utc(2026, 12, 8, 9, 25),
                what: 'the phone to read it seen as the view closed',
              );
              await desktop.until(
                (listed) =>
                    listed.single.seenAt == DateTime.utc(2026, 12, 8, 9, 25),
                what: 'the desktop to read it seen as the view closed',
              );
            });

            test('then both devices read it seen at 9:25.', () {
              expect(
                [desktop.listed.single.seenAt, phone.listed.single.seenAt],
                [
                  DateTime.utc(2026, 12, 8, 9, 25),
                  DateTime.utc(2026, 12, 8, 9, 25),
                ],
              );
            });
          },
        );
      },
    );

    group('Given a coordinator\'s chat with a terminal of yours,', () {
      late TerminalsWorld world;
      late ChatTerminal terminal;

      setUp(() async {
        world = await TerminalsWorld.make(sessionBuilder);
        final folder = await world.folder('app');
        final coordinator = await world.chat(
          folder,
          project: await world.project('app', folder),
        );
        await world.serverStarts();
        terminal = await world.terminals.open(coordinator.id!);
      });

      group(
        'when a view of 60 × 20 opens on it and types "echo typed-\$((6*7))" and Enter, as bytes,',
        () {
          late TerminalWatch view;
          late (int, int) inHc;

          setUp(() async {
            view = TerminalWatch.sized(
              (view) => world.terminals.view(terminal.address, view),
            )..size(60, 20);
            addTearDown(view.close);
            await until(
              () => view.sizes.contains((60, 20)),
              what: 'the terminal at the view\'s size',
            );
            view.type(r'echo typed-$((6*7))'.codeUnits + [13]);
            await view.untilOutputHas('typed-42');
            final record = await world.core.hc([
              'get',
              terminal.address,
              '--json',
            ]);
            inHc = (record['cols']! as int, record['rows']! as int);
          });

          test(
            'then hc sizes the terminal to the view, which is never told it\'s narrow, as no reader watches it.',
            () {
              expect(
                [
                  inHc,
                  {
                    for (final event in view.events)
                      if (event.kind == TerminalEventKind.size) event.narrow,
                  },
                ],
                [
                  (60, 20),
                  {false},
                ],
              );
            },
          );

          test('then the shell ran what was typed.', () {
            expect(view.text, contains('typed-42'));
          });
        },
      );
    });

    group(
      'Given a coordinator\'s chat with a terminal of yours, and the app watching its terminals,',
      () {
        late TerminalsWorld world;
        late Chat coordinator;
        late ChatTerminal terminal;
        late TerminalsSeen chatSees;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts();
          terminal = await world.terminals.open(coordinator.id!);
          chatSees = world.watching(world.terminals.watch(coordinator.id!));
          await chatSees.until(
            (listed) => listed.singleOrNull?.running ?? false,
            what: 'the terminal listed, running',
          );
        });

        group('when its shell prints "all done" and exits with code 3,', () {
          setUp(() async {
            await world.types(terminal.address, 'echo all done; exit 3');
            await chatSees.until(
              (listed) => !listed.single.running,
              what: 'the terminal listed, ended',
            );
          });

          test(
            'then the chat still lists it, ended when hc says its shell finished.',
            () {
              final record = world.inHc(terminal.address)!;

              expect(
                (
                  chatSees.listed.single.running,
                  chatSees.listed.single.endedAt,
                ),
                (
                  false,
                  DateTime.fromMillisecondsSinceEpoch(
                    record.finishedMs!,
                    isUtc: true,
                  ),
                ),
              );
            },
          );
        });

        group(
          'when its shell prints "all done" and exits with code 3, and a view opens on it,',
          () {
            late TerminalWatch view;

            setUp(() async {
              // Its words as the shell prints them, never as its line typed
              // shows them, which reads "all %s".
              await world.types(
                terminal.address,
                "printf 'all %s\\n' done; exit 3",
              );
              await chatSees.until(
                (listed) => !listed.single.running,
                what: 'the terminal listed, ended',
              );
              view = TerminalWatch.sized(
                (view) => world.terminals.view(terminal.address, view),
              )..size(80, 24);
              addTearDown(view.close);
              await untilDone(view.ended, 'the view\'s end');
            });

            test(
              'then the view gives its last screen, "all done" on it, then its end, with code 3.',
              () {
                expect(
                  [
                    view.text,
                    [for (final event in view.events) event.kind],
                    view.events.last.exitCode,
                  ],
                  [
                    contains('all done'),
                    [
                      TerminalEventKind.size,
                      TerminalEventKind.output,
                      TerminalEventKind.ended,
                    ],
                    3,
                  ],
                );
              },
            );
          },
        );

        group('when its shell exits and its × closes it,', () {
          setUp(() async {
            await world.types(terminal.address, 'exit 3');
            await chatSees.until(
              (listed) => !listed.single.running,
              what: 'the terminal listed, ended',
            );
            await world.terminals.end(terminal.address);
            await chatSees.until(
              (listed) => listed.isEmpty,
              what: 'the chat to list none',
            );
          });

          test('then hc holds it no more, and the chat lists none.', () {
            expect(
              [world.inHc(terminal.address), chatSees.listed],
              [isNull, isEmpty],
            );
          });
        });

        group('when its × closes it while its shell runs,', () {
          setUp(() async {
            await world.terminals.end(terminal.address);
            await chatSees.until(
              (listed) => listed.isEmpty,
              what: 'the chat to list none',
            );
          });

          test('then hc holds it no more, and the chat lists none.', () {
            expect(
              [world.inHc(terminal.address), chatSees.listed],
              [isNull, isEmpty],
            );
          });
        });
      },
    );

    group(
      'Given a coordinator\'s chat with two terminals of yours, as the app listed them,',
      () {
        late TerminalsWorld world;
        late Chat coordinator;
        late List<Map<String, Object?>> before;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts();
          await world.terminals.open(coordinator.id!);
          await world.terminals.open(coordinator.id!);
          final listed = world.watching(
            world.terminals.watch(coordinator.id!),
          );
          await listed.until(
            (listed) => listed.length == 2,
            what: 'both terminals listed',
          );
          before = [for (final terminal in listed.listed) asStarted(terminal)];
        });

        group('when the server restarts,', () {
          late TerminalsSeen after;

          setUp(() async {
            await world.serverStops();
            await world.serverStarts();
            after = world.watching(world.terminals.watch(coordinator.id!));
            await after.until(
              (listed) => listed.isNotEmpty,
              what: 'the terminals listed after the restart',
            );
          });

          test('then the chat lists the same terminals, still running.', () {
            expect([
              for (final terminal in after.listed) asStarted(terminal),
            ], before);
          });
        });

        group('when hc restarts,', () {
          late TerminalsSeen after;

          setUp(() async {
            final resynced = next<HcResync>(world.agents.gateway);
            await world.core.restart();
            await resynced;
            after = world.watching(world.terminals.watch(coordinator.id!));
            await after.until(
              (listed) => listed.isNotEmpty,
              what: 'the terminals listed after hc\'s restart',
            );
          });

          test('then the chat lists the same terminals, still running.', () {
            expect([
              for (final terminal in after.listed) asStarted(terminal),
            ], before);
          });
        });
      },
    );

    group(
      'Given a coordinator\'s chat with a terminal of yours, and another chat with one of its own,',
      () {
        late TerminalsWorld world;
        late Chat coordinator;
        late String own;
        late String others;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          final project = await world.project('app', folder);
          coordinator = await world.chat(folder, project: project);
          final other = await world.chat(folder, project: project);
          await world.serverStarts();
          own = (await world.terminals.open(coordinator.id!)).address;
          others = (await world.terminals.open(other.id!)).address;
        });

        group('when the coordinator\'s chat is archived,', () {
          setUp(() async {
            await world.agents.ask(coordinator.id!, const m.Archive());
            await until(
              () => world.inHc(own) == null,
              what: 'its terminal gone from hc',
            );
          });

          test(
            'then its terminal is gone from hc, and the other chat\'s runs on.',
            () {
              expect(
                [world.inHc(own), world.inHc(others)?.live],
                [isNull, isTrue],
              );
            },
          );
        });

        group('when the coordinator\'s chat is deleted,', () {
          setUp(() async {
            await world.agents.forget([coordinator.id!]);
            await until(
              () => world.inHc(own) == null,
              what: 'its terminal gone from hc',
            );
          });

          test(
            'then its terminal is gone from hc, and the other chat\'s runs on.',
            () {
              expect(
                [world.inHc(own), world.inHc(others)?.live],
                [isNull, isTrue],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator\'s chat whose agent runs in hc, and a terminal of the chat\'s own running,',
      () {
        late TerminalsWorld world;
        late Chat coordinator;
        late String agent;
        late String own;
        late TerminalsSeen chatSees;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          final project = await world.project('app', folder);
          coordinator = await world.chat(
            folder,
            project: project,
            paused: false,
          );
          agent = await world.agentRuns(coordinator);
          await world.serverStarts();
          await until(
            () => world.agents.recordOf(coordinator.id!)?.liveTerminal != null,
            what: 'the chat\'s agent live',
          );
          own = (await world.terminals.open(coordinator.id!)).address;
          chatSees = world.watching(world.terminals.watch(coordinator.id!));
          await chatSees.until(
            (listed) => listed.length == 1,
            what: 'the chat to list its terminal',
          );
        });

        group(
          'when Pause all now stops its agent, then a line is typed into its own terminal and a view opens on it,',
          () {
            late TerminalWatch view;

            setUp(() async {
              await world.agents.ask(
                coordinator.id!,
                const m.Pause(why: m.PauseCause.pauseAll, now: true),
              );
              await until(
                () => !(world.inHc(agent)?.live ?? false),
                what: 'its agent stopped',
              );
              // On the server's one connection to hc, after anything that
              // ended the terminal as the pause went: its words print only
              // in a terminal that runs.
              await world.types(own, "printf 'still %s\\n' here");
              view = TerminalWatch.sized(
                (view) => world.terminals.view(own, view),
              )..size(80, 24);
              addTearDown(view.close);
              await until(
                () => view.text.contains('still here'),
                what: 'the line printed',
              );
            });

            test(
              'then the line prints in it, listed running, as it\'s no agent.',
              () {
                expect(
                  [view.text, chatSees.listed.single.running],
                  [contains('still here'), isTrue],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a terminal in hc labelled for the server that isn\'t one of yours, as an agent\'s is,',
      () {
        late TerminalsWorld world;
        late String agentsTerminal;

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          await world.serverStarts();
          agentsTerminal = (await world.agents.gateway.run(
            argv: ['sh', '-c', 'sleep 600'],
            cwd: world.core.home,
            labels: {'app': 'ruddr', 'ruddr.chat': '999999'},
          )).address;
          await until(
            () => world.inHc(agentsTerminal) != null,
            what: 'the terminal in the server\'s mirror',
          );
        });

        test(
          'when a × asks to close it, then it\'s refused as no terminal of yours, and it runs on.',
          () async {
            final refused = await world.terminals
                .end(agentsTerminal)
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              [refused, world.inHc(agentsTerminal)?.live],
              [
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
                isTrue,
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [terminal] as hc reports it, less what the server's watch of its output
/// tells (S393), which a server's restart starts over.
Map<String, Object?> asStarted(ChatTerminal terminal) =>
    terminal.copyWith(printing: null, printedAt: null, unseen: null).toJson();
