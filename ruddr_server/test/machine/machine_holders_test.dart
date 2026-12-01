import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// Who holds the machine's memory and CPU (S143; machine.md, Where it's
/// busy and where it's held): each agent by its chat, with every process
/// under its terminal's; Ruddr's app and its pages' web views on Windows,
/// and its server with hc's core and holders; the rest of Windows and of
/// WSL apart; and WSL's cache. Memory is what each holds less its shared
/// pages, and the groups sum to the RAM really used. CPU is each one's busy
/// time between two turns, its waited-for children's included, as a share
/// of the whole machine. A figure the server can't read is null. Process
/// trees are started in scratch folders; the scripted readings stand in
/// for a system's whole, for figures exact to the byte and the tick.
void main() {
  group(
    "Given Design pages' agent in chat 5, its terminal's shell running a tool that runs a test, three processes started in a scratch folder, on WSL with no loop from Windows,",
    () {
      late ProcessTree tree;
      late MachineWorld world;

      setUp(() async {
        tree = await ProcessTree.start();
        world = await MachineWorld.start(
          proc: '/proc',
          agents: {5: tree.root},
          meminfo: meminfoOf(total: 60, available: 47),
          every: const Duration(milliseconds: 200),
        );
      });

      group('when the app watches the machine,', () {
        late List<MachineEvent> events;

        setUp(() async {
          events = world.watching();
          await until(
            () => agentOf(events.lastOrNull?.machine, 5) != null,
          );
        });

        test('then chat 5 holds its three processes.', () {
          expect(agentOf(events.last.machine, 5)!.processes, 3);
        });

        test(
          'then chat 5 holds what the three hold, their shared pages left out.',
          () {
            expect(
              agentOf(events.last.machine, 5)!.memory,
              residentAnonymous(tree.pids),
            );
          },
        );
      });

      test(
        'when its test ends, '
        'then chat 5 holds the shell and the tool alone, with what the two hold.',
        () async {
          final events = world.watching();
          await until(
            () => agentOf(events.lastOrNull?.machine, 5)?.processes == 3,
          );

          Process.killPid(tree.grandchild);
          await until(
            () => agentOf(events.last.machine, 5)?.processes == 2,
          );

          expect(
            agentOf(events.last.machine, 5)!.memory,
            residentAnonymous([tree.root, tree.child]),
          );
        },
      );
    },
  );

  group(
    "Given the server's own tree of three processes, hc's core, and hc's holder running a shell for no agent, its own tree of three, all started in scratch folders, on WSL with no loop from Windows,",
    () {
      late ProcessTree server;
      late ProcessTree holder;
      late Process core;
      late MachineWorld world;

      setUp(() async {
        server = await ProcessTree.start();
        holder = await ProcessTree.start();
        core = await Process.start('sleep', ['600']);
        addTearDown(() => Process.killPid(core.pid));
        world = await MachineWorld.start(
          proc: '/proc',
          serverPid: server.root,
          hc: (core: core.pid, holders: [holder.root]),
          meminfo: meminfoOf(total: 60, available: 47),
          every: const Duration(milliseconds: 200),
        );
      });

      test(
        'when the app watches the machine, '
        "then Ruddr's server holds the server's three, hc's core and its holder, and not what the holder runs.",
        () async {
          final events = world.watching();
          await until(
            () =>
                holderOf(
                  events.lastOrNull?.machine,
                  MachineHolderKind.server,
                  inVm: true,
                )?.processes ==
                5,
          );

          expect(
            holderOf(
              events.last.machine,
              MachineHolderKind.server,
              inVm: true,
            )!.memory,
            residentAnonymous([...server.pids, core.pid, holder.root]),
          );
        },
      );
    },
  );

  group(
    "Given the machine sled-pc, Windows 11 with 10 CPUs, its loop reading 40% busy and 80 GiB of RAM with 27 available, the VM holding 22, the app holding 0.5 GiB in one process, busy 0.05 s over the 5 s between two lines, and its pages 0.25 GiB in each of two web views, one busy 0.1 s, and WSL using 13 GiB of its 60, its 5 CPUs busy 300 of every 1000 ticks between readings: chat 5's shell, tool and test holding 1, 2 and 3 GiB, the test busy 100 ticks, the server 1 GiB, and someone else's process 0.5 GiB,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          host: 'sled-pc',
          agents: {5: 100},
          serverPid: 200,
          // Its readings are the start's and the loop's two lines', alone.
          every: const Duration(hours: 1),
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(100, parent: 1, memory: 1),
                processOf(101, parent: 100, memory: 2),
                processOf(102, parent: 101, memory: 3, ticks: 100 * n),
                processOf(200, parent: 1, memory: 1),
                processOf(300, parent: 1, memory: 0.5, ticks: 40 * n),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 5,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
          windows: [
            for (final (ms, step) in [(1000, 0), (6000, 1)])
              windowsLine(
                cpu: 40,
                ramTotal: 80,
                available: 27,
                vm: 22,
                diskTotal: 930,
                diskFree: 105,
                cpus: 10,
                caption: 'Microsoft Windows 11 Pro',
                ms: ms,
                procs: [
                  processRow(
                    10,
                    memory: 0.5,
                    seconds: 3 + step * 0.05,
                    kind: 'app',
                  ),
                  processRow(
                    11,
                    memory: 0.25,
                    seconds: 7 + step * 0.1,
                    kind: 'pages',
                  ),
                  processRow(12, memory: 0.25, seconds: 1, kind: 'pages'),
                ],
              ),
          ],
        );
      });

      group('when the app watches the machine,', () {
        late Machine machine;

        setUpAll(() async {
          final events = world.watching();
          await until(
            () =>
                holderOf(
                  events.lastOrNull?.machine,
                  MachineHolderKind.app,
                  inVm: false,
                )?.cpu !=
                null,
          );
          machine = events.last.machine!;
        });

        test('then its head names sled-pc, Windows 11 and WSL.', () {
          expect(
            [machine.host, machine.os, machine.vm],
            [
              'sled-pc',
              'Windows 11',
              'WSL',
            ],
          );
        });

        test(
          "then chat 5's agent holds its three processes' 6 GiB, busy 5% of the machine, in WSL.",
          () {
            final agent = agentOf(machine, 5)!;

            expect(
              [...figuresOf(agent), agent.inVm],
              [
                MachineGroup.work,
                MachineHolderKind.agent,
                5,
                6 * gib,
                5.0,
                3,
                true,
              ],
            );
          },
        );

        test(
          "then Ruddr's app holds 0.5 GiB in its one process on Windows, busy 0.1%.",
          () {
            expect(
              figuresOf(
                holderOf(machine, MachineHolderKind.app, inVm: false)!,
              ),
              [
                MachineGroup.ruddr,
                MachineHolderKind.app,
                null,
                gib ~/ 2,
                0.1,
                1,
              ],
            );
          },
        );

        test(
          "then the app's pages hold 0.5 GiB in their two web views on Windows, busy 0.2%.",
          () {
            expect(
              figuresOf(
                holderOf(machine, MachineHolderKind.pages, inVm: false)!,
              ),
              [
                MachineGroup.ruddr,
                MachineHolderKind.pages,
                null,
                gib ~/ 2,
                0.2,
                2,
              ],
            );
          },
        );

        test("then Ruddr's server holds its 1 GiB in WSL, idle.", () {
          expect(
            figuresOf(
              holderOf(machine, MachineHolderKind.server, inVm: true)!,
            ),
            [MachineGroup.ruddr, MachineHolderKind.server, null, gib, 0.0, 1],
          );
        });

        test(
          'then the rest of WSL holds its other 6 GiB, busy 10%: its 15% less the agent\'s 5%.',
          () {
            expect(
              figuresOf(
                holderOf(machine, MachineHolderKind.other, inVm: true)!,
              ),
              [
                MachineGroup.other,
                MachineHolderKind.other,
                null,
                6 * gib,
                10.0,
                null,
              ],
            );
          },
        );

        test(
          "then Windows' apps hold the other 30 GiB, busy 24.7%: Windows' 40% less the app's, its pages' and WSL's.",
          () {
            expect(
              figuresOf(
                holderOf(machine, MachineHolderKind.other, inVm: false)!,
              ),
              [
                MachineGroup.other,
                MachineHolderKind.other,
                null,
                30 * gib,
                24.7,
                null,
              ],
            );
          },
        );

        test(
          "then WSL's cache holds the 9 GiB its VM holds beyond its use, held but unused.",
          () {
            expect(
              figuresOf(
                holderOf(machine, MachineHolderKind.cache, inVm: true)!,
              ),
              [
                MachineGroup.held,
                MachineHolderKind.cache,
                null,
                9 * gib,
                null,
                null,
              ],
            );
          },
        );

        test(
          'then all but the cache sum to the 44 GiB really used, and with it to the 53 GiB Windows has in use.',
          () {
            int sum(Iterable<MachineHolder> holders) =>
                holders.fold(0, (bytes, holder) => bytes + holder.memory!);
            final holders = machine.holders!;

            expect(
              [
                sum(holders.where((h) => h.group != MachineGroup.held)),
                sum(holders),
              ],
              [machine.ramUsed, machine.windowsRamUsed],
            );
          },
        );
      });
    },
  );

  group(
    "Given chat 5's agent on WSL, Windows' 10 CPUs and its 5, busy 1000 ticks a reading: its test busy 100 ticks a reading, and a second test busy 50, which ends between the second and third readings, its 150 ticks then the tool's that waited for it,",
    () {
      late MachineWorld world;

      setUp(() async {
        world = await MachineWorld.start(
          agents: {5: 100},
          // Its readings are the start's and the loop's two lines', alone.
          every: const Duration(hours: 1),
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(100, parent: 1, memory: 1),
                processOf(
                  101,
                  parent: 100,
                  memory: 1,
                  childTicks: n >= 3 ? 150 : 0,
                ),
                processOf(102, parent: 101, memory: 1, ticks: 100 * n),
                if (n < 3)
                  processOf(103, parent: 101, memory: 1, ticks: 50 * n),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 5,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
          windows: [
            for (final ms in [1000, 6000])
              windowsLine(
                cpu: 40,
                ramTotal: 80,
                available: 27,
                vm: 22,
                diskTotal: 930,
                diskFree: 105,
                cpus: 10,
                ms: ms,
              ),
          ],
        );
      });

      test(
        'when the third reading comes, with the loop\'s second line, '
        'then the agent is busy 7.5% of the machine over it, as over the one before, its ended test counted through the tool.',
        () async {
          final events = world.watching();
          await until(
            () => agentOf(events.lastOrNull?.machine, 5)?.processes == 3,
          );

          expect(agentOf(events.last.machine, 5)!.cpu, 7.5);
        },
      );
    },
  );

  group(
    "Given sled-box, a Linux machine of its own, Ubuntu 24.04, with 32 GiB of RAM, 20 available, and 4 CPUs busy 300 of every 1000 ticks between readings, chat 5's shell, tool and test holding 1, 2 and 3 GiB, the test busy 100 ticks, the server 1 GiB, the app, ruddr, 0.5 GiB, busy 20 ticks, and someone else's process 0.5 GiB,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          os: 'Ubuntu 24.04',
          host: 'sled-box',
          agents: {5: 100},
          serverPid: 200,
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(100, parent: 1, memory: 1),
                processOf(101, parent: 100, memory: 2),
                processOf(102, parent: 101, memory: 3, ticks: 100 * n),
                processOf(200, parent: 1, memory: 1),
                processOf(
                  400,
                  parent: 1,
                  memory: 0.5,
                  ticks: 20 * n,
                  name: 'ruddr',
                ),
                processOf(300, parent: 1, memory: 0.5, ticks: 40 * n),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 4,
              memoryTotal: 32 * gib,
              memoryAvailable: 20 * gib,
            ),
          ),
        );
      });

      group('when the app watches the machine,', () {
        late Machine machine;

        setUpAll(() async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);
          machine = events.last.machine!;
        });
        test('then its head names sled-box, Ubuntu 24.04 and no VM.', () {
          expect(
            [machine.host, machine.os, machine.vm],
            [
              'sled-box',
              'Ubuntu 24.04',
              null,
            ],
          );
        });

        test('then its CPU is 30% busy, and its RAM 12 of 32 GiB in use.', () {
          expect(
            [machine.cpu, machine.ramUsed, machine.ramTotal],
            [30.0, 12 * gib, 32 * gib],
          );
        });

        test(
          'then the agent, the app, the server and the rest hold its 12 GiB, none in a VM, and nothing is held unused.',
          () {
            expect(
              [
                for (final holder in machine.holders!)
                  [...figuresOf(holder), holder.inVm],
              ],
              [
                [
                  MachineGroup.work,
                  MachineHolderKind.agent,
                  5,
                  6 * gib,
                  10.0,
                  3,
                  false,
                ],
                [
                  MachineGroup.ruddr,
                  MachineHolderKind.app,
                  null,
                  gib ~/ 2,
                  2.0,
                  1,
                  false,
                ],
                [
                  MachineGroup.ruddr,
                  MachineHolderKind.server,
                  null,
                  gib,
                  0.0,
                  1,
                  false,
                ],
                [
                  MachineGroup.other,
                  MachineHolderKind.other,
                  null,
                  (4.5 * gib).round(),
                  18.0,
                  null,
                  false,
                ],
              ],
            );
          },
        );

        test("then it has none of WSL's or Windows' figures.", () {
          expect(
            [
              machine.wslUses,
              machine.wslHolds,
              machine.windowsRamUsed,
              machine.wslDiskUses,
              machine.wslDiskHolds,
            ],
            [null, null, null, null, null],
          );
        });
      });
    },
  );

  group(
    "Given sled-mac, a Mac, macOS 27, with 8 GiB of RAM, 5 available, and 8 CPUs busy 200 of every 1000 ticks between readings, the server 1 GiB, the app, Ruddr, 0.5 GiB, busy 20 ticks, and someone else's process 1.5 GiB,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          os: 'macOS 27',
          host: 'sled-mac',
          appName: ThisMachine.appNameOf(MachineOs.macOS),
          serverPid: 200,
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(200, parent: 1, memory: 1),
                processOf(
                  400,
                  parent: 1,
                  memory: 0.5,
                  ticks: 20 * n,
                  name: 'Ruddr',
                ),
                processOf(300, parent: 1, memory: 1.5),
              ]),
              busy: 200 * n,
              total: 1000 * n,
              cpus: 8,
              memoryTotal: 8 * gib,
              memoryAvailable: 5 * gib,
            ),
          ),
        );
      });

      test(
        'when the app watches the machine, '
        'then the app holds its 0.5 GiB, busy 2%, in Ruddr\'s group.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);

          expect(
            figuresOf(
              events.last.machine!.holders!.singleWhere(
                (holder) => holder.kind == MachineHolderKind.app,
              ),
            ),
            [
              MachineGroup.ruddr,
              MachineHolderKind.app,
              null,
              gib ~/ 2,
              2.0,
              1,
            ],
          );
        },
      );
    },
  );

  group(
    "Given WSL with no loop from Windows, using 13 GiB of its 60, chat 5's agent holding 6 GiB and the server 1 GiB,",
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          agents: {5: 100},
          serverPid: 200,
          system: ScriptedReader(
            (n) => SystemReading(
              processes: processesOf([
                processOf(100, parent: 1, memory: 6, ticks: 100 * n),
                processOf(200, parent: 1, memory: 1),
              ]),
              busy: 300 * n,
              total: 1000 * n,
              cpus: 5,
              memoryTotal: 60 * gib,
              memoryAvailable: 47 * gib,
            ),
          ),
        );
      });

      group('when the app reads the machine off the wire,', () {
        late wire.Machine machine;

        setUpAll(() async {
          final events = world.watching();
          await until(() => agentOf(events.lastOrNull?.machine, 5) != null);
          machine = onTheWire(events.last);
        });

        test(
          "then the app's, its pages' and Windows' apps' figures are null, and the cache's.",
          () {
            expect(
              [
                for (final kind in [
                  wire.MachineHolderKind.app,
                  wire.MachineHolderKind.pages,
                  wire.MachineHolderKind.other,
                ])
                  [
                    wireHolderOf(machine, kind, inVm: false)!.memory,
                    wireHolderOf(machine, kind, inVm: false)!.cpu,
                    wireHolderOf(machine, kind, inVm: false)!.processes,
                  ],
                [
                  wireHolderOf(
                    machine,
                    wire.MachineHolderKind.cache,
                    inVm: true,
                  )!.memory,
                ],
              ],
              [
                [null, null, null],
                [null, null, null],
                [null, null, null],
                [null],
              ],
            );
          },
        );

        test(
          "then no holder in WSL has a CPU share, as Windows' CPUs aren't known.",
          () {
            expect(
              [
                for (final holder in machine.holders!)
                  if (holder.inVm) holder.cpu,
              ],
              [null, null, null, null],
            );
          },
        );

        test(
          "then WSL's own still show: the agent's 6 GiB, the server's 1 GiB and the rest's 6 GiB.",
          () {
            expect(
              [
                wireHolderOf(
                  machine,
                  wire.MachineHolderKind.agent,
                  inVm: true,
                  chatId: 5,
                )!.memory,
                wireHolderOf(
                  machine,
                  wire.MachineHolderKind.server,
                  inVm: true,
                )!.memory,
                wireHolderOf(
                  machine,
                  wire.MachineHolderKind.other,
                  inVm: true,
                )!.memory,
              ],
              [6 * gib, gib, 6 * gib],
            );
          },
        );

        test("then its system's name is null, and its VM WSL.", () {
          expect([machine.os, machine.vm], [null, 'WSL']);
        });
      });
    },
  );

  test(
    'Given a Mac, macOS 27 named sled-mac, whose system can\'t be read at all, '
    'when the app reads the machine off the wire, '
    'then it has no holders, and its head names sled-mac and macOS 27.',
    () async {
      final world = await MachineWorld.start(
        vm: null,
        os: 'macOS 27',
        host: 'sled-mac',
        system: ScriptedReader((_) => null),
      );
      final events = world.watching();
      await until(() => events.isNotEmpty);

      final machine = onTheWire(events.last);
      expect(
        [machine.holders, machine.host, machine.os, machine.vm],
        [null, 'sled-mac', 'macOS 27', null],
      );
    },
  );

  test(
    'Given sled-box, a Linux machine of its own whose /proc can\'t be listed, with 32 GiB of RAM, 20 available, '
    'when the app reads the machine off the wire, '
    'then it has no holders, though its RAM shows.',
    () async {
      final world = await MachineWorld.start(
        vm: null,
        host: 'sled-box',
        proc: '/no-proc-mounted-here',
        meminfo: meminfoOf(total: 32, available: 20),
      );
      final events = world.watching();
      await until(() => events.lastOrNull?.machine?.ramUsed != null);

      final machine = onTheWire(events.last);
      expect(
        [machine.holders, machine.ramUsed, machine.ramTotal],
        [null, 12 * gib, 32 * gib],
      );
    },
  );

  test(
    "Given sled-box, a Linux machine of its own whose /proc is there but denies its listing, with 32 GiB of RAM, 20 available, "
    'when the app reads the machine off the wire, '
    'then it has no holders, though its RAM shows.',
    () async {
      final proc = await Directory.systemTemp.createTemp('s143-denied.');
      addTearDown(() async {
        await Process.run('chmod', ['700', proc.path]);
        await proc.delete(recursive: true);
      });
      final denied = await Process.run('chmod', ['000', proc.path]);
      if (denied.exitCode != 0) {
        throw StateError('chmod 000 failed: ${denied.stderr}');
      }
      final world = await MachineWorld.start(
        vm: null,
        host: 'sled-box',
        proc: proc.path,
        meminfo: meminfoOf(total: 32, available: 20),
      );
      final events = world.watching();
      await until(() => events.lastOrNull?.machine?.ramUsed != null);

      final machine = onTheWire(events.last);
      expect(
        [machine.holders, machine.ramUsed, machine.ramTotal],
        [null, 12 * gib, 32 * gib],
      );
    },
  );

  test(
    "Given the app's pages in two web views on Windows' 10 CPUs, one busy 100 s and one 1 s at the loop's first line, "
    'when the first closes and the other is busy 1 s more by the next line, 5 s on, '
    'then the pages are busy 2%, the one that runs on\'s.',
    () async {
      final world = await MachineWorld.start(
        every: const Duration(hours: 1),
        system: ScriptedReader(
          (n) => SystemReading(
            processes: const {},
            busy: 300 * n,
            total: 1000 * n,
            cpus: 5,
            memoryTotal: 60 * gib,
            memoryAvailable: 47 * gib,
          ),
        ),
        windows: [
          for (final (ms, procs) in [
            (
              1000,
              [
                processRow(11, memory: 0.25, seconds: 100, kind: 'pages'),
                processRow(12, memory: 0.25, seconds: 1, kind: 'pages'),
              ],
            ),
            (6000, [processRow(12, memory: 0.25, seconds: 2, kind: 'pages')]),
          ])
            windowsLine(
              cpu: 40,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 105,
              cpus: 10,
              ms: ms,
              procs: procs,
            ),
        ],
      );
      final events = world.watching();
      await until(
        () =>
            holderOf(
              events.lastOrNull?.machine,
              MachineHolderKind.pages,
              inVm: false,
            )?.processes ==
            1,
      );

      expect(
        holderOf(
          events.last.machine,
          MachineHolderKind.pages,
          inVm: false,
        )!.cpu,
        2.0,
      );
    },
  );

  test(
    'Given sled-box, a Linux machine of its own with no app running, its 4 CPUs busy 300 of every 1000 ticks between readings, the server busy 100 of them, '
    'when the app watches the machine, '
    'then the app is busy 0% in no process, and the rest 20%.',
    () async {
      final world = await MachineWorld.start(
        vm: null,
        serverPid: 200,
        system: ScriptedReader(
          (n) => SystemReading(
            processes: processesOf([
              processOf(200, parent: 1, memory: 1, ticks: 100 * n),
              processOf(300, parent: 1, memory: 1, ticks: 200 * n),
            ]),
            busy: 300 * n,
            total: 1000 * n,
            cpus: 4,
            memoryTotal: 32 * gib,
            memoryAvailable: 20 * gib,
          ),
        ),
      );
      final events = world.watching();
      await until(() => events.lastOrNull?.machine?.cpu != null);

      final machine = events.last.machine!;
      expect(
        [
          holderOf(machine, MachineHolderKind.app, inVm: false)!.cpu,
          holderOf(machine, MachineHolderKind.app, inVm: false)!.processes,
          holderOf(machine, MachineHolderKind.other, inVm: false)!.cpu,
        ],
        [0.0, 0, 20.0],
      );
    },
  );

  test(
    "Given chat 5's agent on WSL, Windows' 10 CPUs and its 5, busy 1000 ticks a reading: its tool busy 100 ticks a reading, and a process under it busy 50, which leaves between the second and third readings with no wait from the tool, "
    "when the third reading comes, with the loop's second line, "
    "then the agent is busy 5% over it, the tool's own work kept.",
    () async {
      final world = await MachineWorld.start(
        agents: {5: 100},
        every: const Duration(hours: 1),
        system: ScriptedReader(
          (n) => SystemReading(
            processes: processesOf([
              processOf(100, parent: 1, memory: 1),
              processOf(101, parent: 100, memory: 1, ticks: 100 * n),
              if (n < 3) processOf(103, parent: 101, memory: 1, ticks: 50 * n),
            ]),
            busy: 300 * n,
            total: 1000 * n,
            cpus: 5,
            memoryTotal: 60 * gib,
            memoryAvailable: 47 * gib,
          ),
        ),
        windows: [
          for (final ms in [1000, 6000])
            windowsLine(
              cpu: 40,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 105,
              cpus: 10,
              ms: ms,
            ),
        ],
      );
      final events = world.watching();
      await until(
        () => agentOf(events.lastOrNull?.machine, 5)?.processes == 2,
      );

      expect(agentOf(events.last.machine, 5)!.cpu, 5.0);
    },
  );
}
