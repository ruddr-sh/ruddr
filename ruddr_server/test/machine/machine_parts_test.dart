import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_holders.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// What each agent and the server hold, by part (S163; machine.md, An
/// agent's parts, Server and hc's parts): an agent's own process, then what
/// runs under it by kind, as the runners' table finds it from each
/// process's command line, each part naming the unit it has in hand; the
/// server's own process, hc, each land's runs by its units and command, the
/// language servers by what they serve, and the rest. The scripted
/// readings stand in for a system's whole, for figures exact to the byte
/// and the tick.
void main() {
  group(
    "Given, on a Linux machine of its own, chat 5's agent, a member with A131 in hand: its Claude at 100 holding 0.5 GiB, running a shell of 0.125 GiB that runs `flutter test`, Flutter's tool of 1 GiB running a tester of 2 GiB busy 100 ticks of the machine's 1000 a reading, `git status` of 0.0625 GiB, and `a131_run`, a program the runners' table doesn't know, of 0.25 GiB,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          agents: {5: 100},
          known: () => MachineKnown(
            unitOf: (chatId) => chatId == 5 ? 'A131' : null,
          ),
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(
                  100,
                  parent: 1,
                  memory: 0.5,
                  command: ['claude', '--settings', 'claude-settings.json'],
                ),
                processOf(
                  101,
                  parent: 100,
                  memory: 0.125,
                  command: ['/bin/bash', '-c', 'flutter test'],
                ),
                processOf(
                  102,
                  parent: 101,
                  memory: 1,
                  command: [
                    '/flutter/bin/cache/dart-sdk/bin/dart',
                    '--packages=/flutter/packages/flutter_tools/.dart_tool/package_config.json',
                    '/flutter/bin/cache/flutter_tools.snapshot',
                    'test',
                  ],
                ),
                processOf(
                  103,
                  parent: 102,
                  memory: 2,
                  ticks: 100 * n,
                  command: [
                    '/flutter/bin/cache/artifacts/engine/linux-x64/flutter_tester',
                    '--disable-vm-service',
                  ],
                ),
                processOf(
                  104,
                  parent: 100,
                  memory: 0.0625,
                  command: ['git', 'status'],
                ),
                processOf(
                  105,
                  parent: 100,
                  memory: 0.25,
                  command: ['/tmp/a131/a131_run'],
                ),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 4,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
        );
      });

      group('when the app watches the machine, past its second reading,', () {
        late MachineEvent event;
        late MachineHolder agent;

        setUpAll(() async {
          final events = world.watching();
          await until(
            () => agentOf(events.lastOrNull?.machine, 5)?.cpu != null,
          );
          event = events.last;
          agent = agentOf(event.machine, 5)!;
        });

        test(
          'then its parts are its own process, Tests, Agent tools and Other processes, in that order.',
          () {
            expect(
              [for (final part in agent.parts!) part.kind],
              [
                MachinePartKind.agent,
                MachinePartKind.tests,
                MachinePartKind.tools,
                MachinePartKind.other,
              ],
            );
          },
        );

        test(
          "then its own process holds Claude's 0.5 GiB alone, naming A131 and no command.",
          () {
            final own = partOf(agent, MachinePartKind.agent)!;

            expect(
              [own.memory, own.processes, factOf(own)],
              [
                gib ~/ 2,
                1,
                {
                  'units': ['A131'],
                  'commands': <String>[],
                },
              ],
            );
          },
        );

        test(
          "then its Tests hold Flutter's tool and its tester, 3 GiB in 2 processes, and read A131 · flutter test.",
          () {
            final tests = partOf(agent, MachinePartKind.tests)!;

            expect(
              [tests.memory, tests.processes, factOf(tests)],
              [
                3 * gib,
                2,
                {
                  'units': ['A131'],
                  'commands': ['flutter test'],
                },
              ],
            );
          },
        );

        test(
          "then its Tests are busy 10% of the machine, the whole of the agent's.",
          () {
            expect(
              [partOf(agent, MachinePartKind.tests)!.cpu, agent.cpu],
              [10.0, 10.0],
            );
          },
        );

        test(
          'then its Agent tools hold the shell and git, 0.1875 GiB in 2 processes, and read A131 · bash, then git.',
          () {
            final tools = partOf(agent, MachinePartKind.tools)!;

            expect(
              [tools.memory, tools.processes, factOf(tools)],
              [
                3 * gib ~/ 16,
                2,
                {
                  'units': ['A131'],
                  'commands': ['bash', 'git'],
                },
              ],
            );
          },
        );

        test(
          "then a131_run, which the runners' table doesn't know, goes under Other processes, and reads A131 · a131_run.",
          () {
            final other = partOf(agent, MachinePartKind.other)!;

            expect(
              [other.memory, other.processes, factOf(other)],
              [
                gib ~/ 4,
                1,
                {
                  'units': ['A131'],
                  'commands': ['a131_run'],
                },
              ],
            );
          },
        );

        test('then its parts sum to its memory and its processes.', () {
          expect(
            [
              agent.parts!.fold(0, (sum, part) => sum + part.memory!),
              agent.parts!.fold(0, (sum, part) => sum + part.processes),
            ],
            [agent.memory, agent.processes],
          );
        });

        test(
          'then the app reads its Tests off the wire as they were sent.',
          () {
            final tests =
                wireHolderOf(
                      onTheWire(event),
                      wire.MachineHolderKind.agent,
                      inVm: false,
                      chatId: 5,
                    )!.parts!
                    .where((part) => part.kind == wire.MachinePartKind.tests)
                    .single;

            expect(
              [tests.memory, tests.processes, tests.units, tests.commands],
              [
                3 * gib,
                2,
                ['A131'],
                ['flutter test'],
              ],
            );
          },
        );
      });
    },
  );

  group(
    "Given, on a Linux machine of its own, chat 6's agent, a member with S90 in hand, running `python3 -m pytest` of 1 GiB; chat 7's, a member with C3 in hand, running `cargo test` of 0.5 GiB whose test binary of 2 GiB runs under it; and chat 9's, a member with M5 in hand, running `mvn -f module/pom.xml test` of 1 GiB,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          agents: {6: 600, 7: 700, 9: 900},
          known: () => MachineKnown(
            unitOf: (chatId) => {6: 'S90', 7: 'C3', 9: 'M5'}[chatId],
          ),
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(600, parent: 1, memory: 0.5, command: ['codex']),
                processOf(
                  601,
                  parent: 600,
                  memory: 1,
                  command: ['/usr/bin/python3', '-m', 'pytest', '-x', 'tests'],
                ),
                processOf(700, parent: 1, memory: 0.5, command: ['claude']),
                processOf(
                  701,
                  parent: 700,
                  memory: 0.5,
                  command: ['/home/u/.cargo/bin/cargo', 'test', '--workspace'],
                ),
                processOf(
                  702,
                  parent: 701,
                  memory: 2,
                  command: ['/w/sled/target/debug/deps/sled-4f2a9c'],
                ),
                processOf(900, parent: 1, memory: 0.5, command: ['claude']),
                processOf(
                  901,
                  parent: 900,
                  memory: 1,
                  command: [
                    '/usr/lib/jvm/bin/java',
                    '-classpath',
                    '/usr/share/maven/boot/plexus-classworlds.jar',
                    'org.codehaus.plexus.classworlds.launcher.Launcher',
                    '-f',
                    'module/pom.xml',
                    'test',
                  ],
                ),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 4,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
        );
      });

      group('when the app watches the machine,', () {
        late Machine machine;

        setUpAll(() async {
          final events = world.watching();
          await until(
            () =>
                agentOf(events.lastOrNull?.machine, 6) != null &&
                agentOf(events.lastOrNull?.machine, 7) != null &&
                agentOf(events.lastOrNull?.machine, 9) != null,
          );
          machine = events.last.machine!;
        });

        test(
          "then chat 9's Tests read M5 · mvn test, its pom.xml read as -f's value, not its goal.",
          () {
            expect(
              factOf(partOf(agentOf(machine, 9), MachinePartKind.tests)!),
              {
                'units': ['M5'],
                'commands': ['mvn test'],
              },
            );
          },
        );

        test("then chat 6's Tests read S90 · pytest.", () {
          expect(
            factOf(partOf(agentOf(machine, 6), MachinePartKind.tests)!),
            {
              'units': ['S90'],
              'commands': ['pytest'],
            },
          );
        });

        test(
          "then chat 7's Tests read C3 · cargo test, its test binary with it, 2.5 GiB in 2 processes.",
          () {
            final tests = partOf(agentOf(machine, 7), MachinePartKind.tests)!;

            expect(
              [factOf(tests), tests.memory, tests.processes],
              [
                {
                  'units': ['C3'],
                  'commands': ['cargo test'],
                },
                5 * gib ~/ 2,
                2,
              ],
            );
          },
        );
      });
    },
  );

  group(
    "Given, on a Linux machine of its own, the server at 300 holding 1 GiB; hc's core at 310 of 0.0625 GiB; L203's land's runner at 320 of 0.0625 GiB, detached, holding its lock /w/app/.ruddr/land-3f9a1c0b7d2e4a68.lock, its shell at 321 of 0.0625 GiB running `flutter test` at 322 of 2 GiB; the Dart analysis server at 330 of 0.5 GiB, serving /w/review for the review whose page is files-r2; gopls at 340 of 0.25 GiB, serving /w/app for no review; and git at 350 of 0.0625 GiB,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          serverPid: 300,
          hc: (core: 310, holders: []),
          known: () => const MachineKnown(
            lands: {
              '/w/app/.ruddr/land-3f9a1c0b7d2e4a68.lock': (
                units: ['L203'],
                command: 'flutter test',
              ),
            },
            languageServers: {330: '/w/review', 340: '/w/app'},
            reviews: {
              330: ['files-r2'],
            },
          ),
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(
                  300,
                  parent: 1,
                  memory: 1,
                  command: ['/opt/ruddr/ruddr-server', '--mode', 'production'],
                ),
                processOf(
                  310,
                  parent: 1,
                  memory: 0.0625,
                  command: ['/home/u/.local/bin/herdr-core', 'serve'],
                ),
                processOf(
                  320,
                  parent: 1,
                  memory: 0.0625,
                  command: [
                    '/opt/ruddr/ruddr-server',
                    '--land-run',
                    '/w/app/.ruddr/land-3f9a1c0b7d2e4a68.lock',
                    '/w/app/.ruddr/land-3f9a1c0b7d2e4a68.exit',
                    '/w/app/.ruddr/land-3f9a1c0b7d2e4a68.log',
                    '/bin/bash',
                    '-lc',
                  ],
                ),
                processOf(
                  321,
                  parent: 320,
                  memory: 0.0625,
                  command: ['/bin/bash', '-c', '(\nflutter test\n)'],
                ),
                processOf(
                  322,
                  parent: 321,
                  memory: 2,
                  command: [
                    '/flutter/bin/cache/dart-sdk/bin/dart',
                    '/flutter/bin/cache/flutter_tools.snapshot',
                    'test',
                  ],
                ),
                processOf(
                  330,
                  parent: 300,
                  memory: 0.5,
                  command: [
                    '/sdk/bin/dart',
                    'language-server',
                    '--protocol=lsp',
                  ],
                ),
                processOf(
                  340,
                  parent: 300,
                  memory: 0.25,
                  command: ['/home/u/go/bin/gopls'],
                ),
                processOf(
                  350,
                  parent: 300,
                  memory: 0.0625,
                  command: ['git', '-C', '/w/app', 'status'],
                ),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 4,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
        );
      });

      group('when the app watches the machine,', () {
        late MachineHolder server;

        setUpAll(() async {
          final events = world.watching();
          await until(
            () =>
                holderOf(
                  events.lastOrNull?.machine,
                  MachineHolderKind.server,
                  inVm: false,
                )?.processes ==
                8,
          );
          server = holderOf(
            events.last.machine,
            MachineHolderKind.server,
            inVm: false,
          )!;
        });

        test(
          "then the server's parts are its own process, hc, Land checks, Language servers and Other processes, in that order.",
          () {
            expect(
              [for (final part in server.parts!) part.kind],
              [
                MachinePartKind.server,
                MachinePartKind.hc,
                MachinePartKind.landChecks,
                MachinePartKind.languageServers,
                MachinePartKind.other,
              ],
            );
          },
        );

        test(
          'then its own process holds its 1 GiB alone, as ruddr-server.',
          () {
            final own = partOf(server, MachinePartKind.server)!;

            expect(
              [own.memory, own.processes, own.commands],
              [
                gib,
                1,
                ['ruddr-server'],
              ],
            );
          },
        );

        test("then hc's part holds its core alone, as herdr-core.", () {
          final hc = partOf(server, MachinePartKind.hc)!;

          expect(
            [hc.memory, hc.processes, hc.commands],
            [
              gib ~/ 16,
              1,
              ['herdr-core'],
            ],
          );
        });

        test(
          'then its Land checks hold the runner and what it runs, 2.125 GiB in 3 processes, and read L203 · flutter test.',
          () {
            final lands = partOf(server, MachinePartKind.landChecks)!;

            expect(
              [lands.memory, lands.processes, factOf(lands)],
              [
                17 * gib ~/ 8,
                3,
                {
                  'units': ['L203'],
                  'commands': ['flutter test'],
                },
              ],
            );
          },
        );

        test(
          "then its Language servers hold both, named by the review files-r2 and, for gopls, which serves none, by /w/app, as the Dart analysis server, then gopls.",
          () {
            final servers = partOf(server, MachinePartKind.languageServers)!;

            expect(
              [
                servers.processes,
                servers.reviews,
                servers.folders,
                servers.commands,
              ],
              [
                2,
                ['files-r2'],
                ['/w/app'],
                ['Dart analysis server', 'gopls'],
              ],
            );
          },
        );

        test(
          'then git, which it runs for none of them, goes under Other processes.',
          () {
            final other = partOf(server, MachinePartKind.other)!;

            expect(
              [other.processes, other.commands],
              [
                1,
                ['git'],
              ],
            );
          },
        );
      });
    },
  );

  group(
    "Given, on a Linux machine of its own, the server at 300, and S80's land's runner at 330, detached, holding its lock /w/app/.ruddr/land-5b1e0c9d2a7f3e61.lock, the land's check `./tool/check.sh`, which runs at 331 and runs `dart run tool/lint.dart` at 332, neither of which the runners' table knows,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          serverPid: 300,
          known: () => const MachineKnown(
            lands: {
              '/w/app/.ruddr/land-5b1e0c9d2a7f3e61.lock': (
                units: ['S80'],
                command: './tool/check.sh',
              ),
            },
          ),
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(
                  300,
                  parent: 1,
                  memory: 1,
                  command: ['/opt/ruddr/ruddr-server'],
                ),
                processOf(
                  330,
                  parent: 1,
                  memory: 0.0625,
                  command: [
                    '/opt/ruddr/ruddr-server',
                    '--land-run',
                    '/w/app/.ruddr/land-5b1e0c9d2a7f3e61.lock',
                    '/w/app/.ruddr/land-5b1e0c9d2a7f3e61.exit',
                    '/w/app/.ruddr/land-5b1e0c9d2a7f3e61.log',
                    '/bin/bash',
                    '-lc',
                  ],
                ),
                processOf(
                  331,
                  parent: 330,
                  memory: 0.0625,
                  command: ['/bin/bash', './tool/check.sh'],
                ),
                processOf(
                  332,
                  parent: 331,
                  memory: 0.5,
                  command: ['dart', 'run', 'tool/lint.dart'],
                ),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 4,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
        );
      });

      test(
        "when the app watches the machine, then the server's Land checks read S80 · ./tool/check.sh, the land's own command.",
        () async {
          final events = world.watching();
          await until(
            () =>
                partOf(
                  holderOf(
                    events.lastOrNull?.machine,
                    MachineHolderKind.server,
                    inVm: false,
                  ),
                  MachinePartKind.landChecks,
                ) !=
                null,
          );

          final lands = partOf(
            holderOf(
              events.last.machine,
              MachineHolderKind.server,
              inVm: false,
            ),
            MachinePartKind.landChecks,
          )!;
          expect(
            [lands.processes, factOf(lands)],
            [
              3,
              {
                'units': ['S80'],
                'commands': ['./tool/check.sh'],
              },
            ],
          );
        },
      );
    },
  );

  group(
    "Given, on a Linux machine of its own, chat 8's agent running `python3 tools/tidy.py`, a script the runners' table doesn't know,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          agents: {8: 800},
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(800, parent: 1, memory: 0.5, command: ['claude']),
                processOf(
                  801,
                  parent: 800,
                  memory: 0.25,
                  command: ['/usr/bin/python3', 'tools/tidy.py', '--all'],
                ),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 4,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
        );
      });

      test(
        'when the app watches the machine, then the script goes under Agent tools as python, the tool that runs it.',
        () async {
          final events = world.watching();
          await until(() => agentOf(events.lastOrNull?.machine, 8) != null);

          final tools = partOf(
            agentOf(events.last.machine, 8),
            MachinePartKind.tools,
          );
          expect(
            [tools?.processes, tools?.commands],
            [
              1,
              ['python'],
            ],
          );
        },
      );
    },
  );
}
