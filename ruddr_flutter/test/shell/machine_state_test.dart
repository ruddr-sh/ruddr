import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart' show Agents;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/machine_fixtures.dart';

/// A GB, as Windows counts them.
const gb = MachinePage.gb;

/// A Claude week [used] percent used.
UsageWindow week(double used) => UsageWindow(
  vendor: AgentKind.claude,
  kind: UsageWindowKind.week,
  usedPercent: used,
);

/// What [figure] reads, and its level.
(String, Level?) read(Figure figure) => (figure.label, figure.level);

/// One of an agent's windows lasting [minutes], none where the server gave
/// no length, with its own [name] where it has one.
UsageWindow lasting(int? minutes, {String? name}) => UsageWindow(
  vendor: const AgentKind('plover'),
  kind: name == null ? UsageWindowKind.other : UsageWindowKind.model,
  name: name,
  usedPercent: 0,
  minutes: minutes,
);

void main() {
  test("Given Windows' CPU at 49.4%, "
      'when its figure is read, '
      'then it reads 49%, green.', () {
    expect(read(cpuOf(const Machine(cpu: 49.4))), ('49%', Level.ok));
  });

  test("Given Windows' CPU at 49.5%, "
      'when its figure is read, '
      'then it reads 50%, orange by the whole percent it reads.', () {
    expect(read(cpuOf(const Machine(cpu: 49.5))), ('50%', Level.warn));
  });

  test("Given Windows' CPU at 70.4%, "
      'when its figure is read, '
      'then it reads 70%, orange.', () {
    expect(read(cpuOf(const Machine(cpu: 70.4))), ('70%', Level.warn));
  });

  test("Given Windows' CPU at 70.5%, "
      'when its figure is read, '
      'then it reads 71%, red.', () {
    expect(read(cpuOf(const Machine(cpu: 70.5))), ('71%', Level.bad));
  });

  test('Given 89 GB of 100 in use, '
      "when RAM's figure is read, "
      'then it reads 89%, green.', () {
    expect(read(ramOf(const Machine(ramTotal: 100 * gb, ramUsed: 89 * gb))), (
      '89%',
      Level.ok,
    ));
  });

  test('Given 90 GB of 100 in use, '
      "when RAM's figure is read, "
      'then it reads 90%, orange.', () {
    expect(read(ramOf(const Machine(ramTotal: 100 * gb, ramUsed: 90 * gb))), (
      '90%',
      Level.warn,
    ));
  });

  test('Given 95 GB of 100 in use, '
      "when RAM's figure is read, "
      'then it reads 95%, orange.', () {
    expect(read(ramOf(const Machine(ramTotal: 100 * gb, ramUsed: 95 * gb))), (
      '95%',
      Level.warn,
    ));
  });

  test('Given 96 GB of 100 in use, '
      "when RAM's figure is read, "
      'then it reads 96%, red.', () {
    expect(read(ramOf(const Machine(ramTotal: 100 * gb, ramUsed: 96 * gb))), (
      '96%',
      Level.bad,
    ));
  });

  test('Given C: of 100 GB with 16 free, '
      "when Disk's figure is read, "
      'then it reads 84%, green.', () {
    expect(
      read(diskOf(const Machine(diskTotal: 100 * gb, diskFree: 16 * gb))),
      ('84%', Level.ok),
    );
  });

  test('Given C: of 100 GB with 15 free, '
      "when Disk's figure is read, "
      'then it reads 85%, orange.', () {
    expect(
      read(diskOf(const Machine(diskTotal: 100 * gb, diskFree: 15 * gb))),
      ('85%', Level.warn),
    );
  });

  test('Given C: of 100 GB with 10 free, '
      "when Disk's figure is read, "
      'then it reads 90%, orange.', () {
    expect(
      read(diskOf(const Machine(diskTotal: 100 * gb, diskFree: 10 * gb))),
      ('90%', Level.warn),
    );
  });

  test('Given C: of 100 GB with 9 free, '
      "when Disk's figure is read, "
      'then it reads 91%, red.', () {
    expect(read(diskOf(const Machine(diskTotal: 100 * gb, diskFree: 9 * gb))), (
      '91%',
      Level.bad,
    ));
  });

  test("Given Claude's week 50.4% used, "
      'when its figure is read, '
      'then it reads 50% left, green.', () {
    expect(read(leftOf(week(50.4))), ('50%', Level.ok));
  });

  test("Given Claude's week 51% used, "
      'when its figure is read, '
      'then it reads 49% left, orange.', () {
    expect(read(leftOf(week(51))), ('49%', Level.warn));
  });

  test("Given Claude's week 80% used, "
      'when its figure is read, '
      'then it reads 20% left, orange.', () {
    expect(read(leftOf(week(80))), ('20%', Level.warn));
  });

  test("Given Claude's week 81% used, "
      'when its figure is read, '
      'then it reads 19% left, red.', () {
    expect(read(leftOf(week(81))), ('19%', Level.bad));
  });

  test(
    "Given Claude's week past its reset, as the server sends it, 0% used with no reset, "
    'when its figure is read, '
    'then it reads 100% left, green, with no time to its reset.',
    () {
      final past = week(0);

      expect(read(leftOf(past)), ('100%', Level.ok));
      expect(resetLabel(past.resetsAt, MachinePage.readAt), isNull);
    },
  );

  test('Given no reading of Windows yet, '
      'when its figures are read, '
      'then CPU, RAM and Disk each read –, with no level.', () {
    const machine = Machine();

    expect(
      [read(cpuOf(machine)), read(ramOf(machine)), read(diskOf(machine))],
      [('–', null), ('–', null), ('–', null)],
    );
  });

  test("Given RAM's use read without Windows' RAM, "
      "when RAM's figure is read, "
      'then it reads –, rather than 0%.', () {
    expect(read(ramOf(const Machine(ramUsed: 44 * gb))), ('–', null));
  });

  test('Given a window resetting in 2 days 18 hours, '
      'when its reset is read, '
      'then it reads 2d 18h.', () {
    final now = MachinePage.readAt;

    expect(
      resetLabel(now.add(const Duration(days: 2, hours: 18)), now),
      '2d 18h',
    );
  });

  test('Given a window resetting in 2 hours 10 minutes, '
      'when its reset is read, '
      'then it reads 2h 10m.', () {
    final now = MachinePage.readAt;

    expect(
      resetLabel(now.add(const Duration(hours: 2, minutes: 10)), now),
      '2h 10m',
    );
  });

  test('Given a window resetting in 45 minutes, '
      'when its reset is read, '
      'then it reads 45m.', () {
    final now = MachinePage.readAt;

    expect(resetLabel(now.add(const Duration(minutes: 45)), now), '45m');
  });

  test('Given a window resetting in 30 seconds, '
      'when its reset is read, '
      'then it reads 1m, its minutes rounded up.', () {
    final now = MachinePage.readAt;

    expect(resetLabel(now.add(const Duration(seconds: 30)), now), '1m');
  });

  test('Given a window whose reset has just come, '
      'when its reset is read, '
      'then it reads none.', () {
    final now = MachinePage.readAt;

    expect(resetLabel(now, now), isNull);
  });

  test('Given a window resetting in 1 day 1 hour, '
      'when its reset is read in words, '
      'then it reads 1 day 1 hour.', () {
    final now = MachinePage.readAt;

    expect(
      resetWords(now.add(const Duration(days: 1, hours: 1)), now),
      '1 day 1 hour',
    );
  });

  test('Given a window resetting in 2 hours 10 minutes, '
      'when its reset is read in words, '
      'then it reads 2 hours 10 minutes.', () {
    final now = MachinePage.readAt;

    expect(
      resetWords(now.add(const Duration(hours: 2, minutes: 10)), now),
      '2 hours 10 minutes',
    );
  });

  test(
    "Given the page's machine, with Claude's five hours resetting in 2h 10m, "
    'when its resets are read, '
    'then the first to read differently does so a minute from now.',
    () {
      final now = MachinePage.readAt;

      expect(
        barResetChange(MachinePage.drawn, now),
        now.add(const Duration(minutes: 1)),
      );
    },
  );

  group("Given the page's machine,", () {
    final now = MachinePage.readAt;

    test("when RAM's tip is read, "
        'then it reads Memory: 44 of 80 GB in use.', () {
      expect(ramTip(MachinePage.drawn), 'Memory: 44 of 80 GB in use');
    });

    test(
      "when Claude's tip is read, "
      "then it reads Claude: 39% of the week left, resets in 2 days 18 hours; Fable's own limit has 71% left.",
      () {
        expect(
          vendorTip(
            MachinePage.drawn,
            FakeAgents.claude,
            now,
            Hours.twentyFour,
          ),
          "Claude: 39% of the week left, resets in 2 days 18 hours; Fable's own limit has 71% left",
        );
      },
    );

    test(
      "when Codex's tip is read, "
      'then it reads Codex: 28% of the week left, resets in 2 days 16 hours.',
      () {
        expect(
          vendorTip(MachinePage.drawn, FakeAgents.codex, now, Hours.twentyFour),
          'Codex: 28% of the week left, resets in 2 days 16 hours',
        );
      },
    );
  });

  group('Given this PC, Windows 11 with WSL in it, its disk C:,', () {
    test("when CPU's tip is read, "
        'then it reads CPU: Windows, 23% in use.', () {
      expect(cpuTip(MachineDrawn.pc), 'CPU: Windows, 23% in use');
    });

    test("when Disk's tip is read, "
        'then it reads Disk: C:, 89% in use, 106 GB free of 1000 GB.', () {
      expect(
        diskTip(MachineDrawn.pc),
        'Disk: C:, 89% in use, 106 GB free of 1000 GB',
      );
    });
  });

  group('Given This Mac, macOS 27, its disk Macintosh HD,', () {
    test("when CPU's tip is read, "
        'then it reads CPU: 12% in use.', () {
      expect(cpuTip(MachineDrawn.mac), 'CPU: 12% in use');
    });

    test(
      "when Disk's tip is read, "
      'then it reads Disk: Macintosh HD, 57% in use, 430 GB free of 1000 GB.',
      () {
        expect(
          diskTip(MachineDrawn.mac),
          'Disk: Macintosh HD, 57% in use, 430 GB free of 1000 GB',
        );
      },
    );
  });

  group('Given a Linux machine, Ubuntu 24.04, its disk /,', () {
    test("when CPU's tip is read, "
        'then it reads CPU: 12% in use.', () {
      expect(cpuTip(MachineDrawn.linux), 'CPU: 12% in use');
    });

    test("when Disk's tip is read, "
        'then it reads Disk: /, 57% in use, 430 GB free of 1000 GB.', () {
      expect(
        diskTip(MachineDrawn.linux),
        'Disk: /, 57% in use, 430 GB free of 1000 GB',
      );
    });
  });

  test(
    'Given a machine of its own whose disk has no name read, '
    "when Disk's tip is read, "
    'then it reads its figures alone, Disk: 57% in use, 430 GB free of 1000 GB.',
    () {
      const machine = Machine(
        diskTotal: 1000 * gb,
        diskFree: 430 * gb,
        os: 'macOS 27',
      );

      expect(diskTip(machine), 'Disk: 57% in use, 430 GB free of 1000 GB');
    },
  );

  test('Given a machine whose disk has 500 MB free of 1000 GB, '
      "when Machine's Disk tile says what's left, "
      'then it reads 500 MB free, never 0 GB (L700).', () {
    const machine = Machine(diskTotal: 1000 * gb, diskFree: 500 << 20);

    final fact = tileFact(machine, MachineTile.disk);

    expect(fact, '500 MB free');
  });

  test('Given a machine whose disk has 300 KB free of 1000 GB, '
      "when Machine's Disk tile says what's left, "
      'then it reads 300 KB free (L700).', () {
    const machine = Machine(diskTotal: 1000 * gb, diskFree: 300 << 10);

    final fact = tileFact(machine, MachineTile.disk);

    expect(fact, '300 KB free');
  });

  group('Given a machine whose disk has 1536 of its 2048 GB free,', () {
    const machine = Machine(diskTotal: 2048 * gb, diskFree: 1536 * gb);

    test("when Machine's Disk tile says what's left, "
        'then it reads 1.5 TB free.', () {
      expect(tileFact(machine, MachineTile.disk), '1.5 TB free');
    });

    test("when Disk's tip is read, "
        'then it reads Disk: 25% in use, 1.5 TB free of 2.0 TB.', () {
      expect(diskTip(machine), 'Disk: 25% in use, 1.5 TB free of 2.0 TB');
    });

    test('when a row says as much as is free, '
        'then it reads 1.5 TB.', () {
      expect(sizeLabel(machine.diskFree), '1.5 TB');
    });
  });

  group(
    "Given This PC with WSL's disk on C:, 89% of it in use, the last reading before WSL's disk moved,",
    () {
      final before = MachineDrawn.pc;

      test("when the next names L:, which can't be read, and Windows on C:, "
          "then nothing of C:'s is L:'s.", () {
        final now = DrivesDrawn.unread.over(before);

        expect(
          (work: drivesOf(now).first, holds: now.wslDiskHolds),
          (work: const MachineDrive(name: 'L:'), holds: null),
        );
      });

      test('when the next names L:, before what WSL holds of it is read, '
          "then what it held of C: isn't L:'s.", () {
        final now = const Machine(
          diskName: 'L:',
          diskTotal: 2000 * gb,
          diskFree: 1504 * gb,
          vm: 'WSL',
        ).over(before);

        expect(now.wslDiskHolds, isNull);
      });
    },
  );

  group("Given This PC with WSL's disk on L: and Windows on C:,", () {
    final before = DrivesDrawn.roomy;

    test("when a reading comes with none of Windows' figures, "
        'then both drives stand as last read.', () {
      final now = const Machine(vm: 'WSL').over(before);

      expect(drivesOf(now), drivesOf(before));
    });

    test("when L: can't be read, "
        'then it has its name alone, beside C: as read.', () {
      final now = DrivesDrawn.unread.over(before);

      expect(drivesOf(now), const [
        MachineDrive(name: 'L:'),
        DrivesDrawn.windows,
      ]);
      expect(now.wslDiskHolds, isNull);
    });

    test('when a reading comes with C: alone, for both, '
        'then it has one drive.', () {
      final now = MachineDrawn.pc.over(before);

      expect(drivesOf(now), const [
        MachineDrive(name: 'C:', total: 1000 * gb, free: 106 * gb),
      ]);
    });
  });

  test(
    "Given This PC with WSL's disk on L:, which can't be read, and Windows on C:, "
    "when a reading comes with none of Windows' figures, "
    'then L: is still named, with no size, beside C:.',
    () {
      final now = const Machine(vm: 'WSL').over(DrivesDrawn.unread);

      expect(drivesOf(now), const [
        MachineDrive(name: 'L:'),
        DrivesDrawn.windows,
      ]);
    },
  );

  test('Given a machine with 700 MB of its 8 GB of memory in use, '
      "when Machine's Memory tile says it, "
      'then it reads 700 MB of 8 GB (L700).', () {
    const machine = Machine(ramTotal: 8 * gb, ramUsed: 700 << 20);

    final fact = tileFact(machine, MachineTile.memory);

    expect(fact, '700 MB of 8 GB');
  });

  test(
    "Given This Mac, its disk Macintosh HD, and a reading after it with none of its disk's figures, "
    "when Disk's tip is read, "
    'then it still names Macintosh HD.',
    () {
      final machine = const Machine(os: 'macOS 27').over(MachineDrawn.mac);

      expect(
        diskTip(machine),
        'Disk: Macintosh HD, 57% in use, 430 GB free of 1000 GB',
      );
    },
  );

  test('Given a machine on Linux Mint 22.1, '
      "when a row says its server's side, "
      'then it reads Linux Mint, whole and without its version.', () {
    const machine = Machine(os: 'Linux Mint 22.1');

    expect(sideOf(machine, inVm: false), 'Linux Mint');
  });

  test('Given a machine on Arch Linux, whose system has no version, '
      "when a row says its server's side, "
      'then it reads Arch Linux.', () {
    const machine = Machine(os: 'Arch Linux');

    expect(sideOf(machine, inVm: false), 'Arch Linux');
  });

  group(
    "Given Windows' figures stopped, as Windows' PowerShell isn't where WSL puts its drive,",
    () {
      final machine = MachineDrawn.stopped;

      test("when CPU's tip is read, "
          "then it reads CPU: Windows' figures stopped updating, then why.", () {
        expect(
          cpuTip(machine),
          "CPU: Windows' figures stopped updating · ${MachineDrawn.stoppedWhy}",
        );
      });

      test(
        "when RAM's tip is read, "
        "then it reads Memory: Windows' figures stopped updating, then why.",
        () {
          expect(
            ramTip(machine),
            "Memory: Windows' figures stopped updating · ${MachineDrawn.stoppedWhy}",
          );
        },
      );

      test("when Disk's tip is read, "
          "then it reads Disk: Windows' figures stopped updating, then why.", () {
        expect(
          diskTip(machine),
          "Disk: Windows' figures stopped updating · ${MachineDrawn.stoppedWhy}",
        );
      });
    },
  );

  group('Given no reading yet,', () {
    const machine = Machine();

    test("when CPU's tip is read, "
        'then it reads CPU: no reading yet.', () {
      expect(cpuTip(machine), 'CPU: no reading yet');
    });

    test("when RAM's tip is read, "
        'then it reads Memory: no reading yet.', () {
      expect(ramTip(machine), 'Memory: no reading yet');
    });

    test("when Disk's tip is read, "
        'then it reads Disk: no reading yet.', () {
      expect(diskTip(machine), 'Disk: no reading yet');
    });

    test("when Claude's tip is read, "
        'then it reads Claude: no reading yet.', () {
      expect(
        vendorTip(
          machine,
          FakeAgents.claude,
          MachinePage.readAt,
          Hours.twentyFour,
        ),
        'Claude: no reading yet',
      );
    });
  });

  test(
    "Given Main on Ultra with 1% of its week left, and Second with no plan set and 97% of its week left, "
    "when Claude's subscriptions are folded, "
    "then the week reads 9% left in all, Second's weighed as Pro's until its plan is set.",
    () {
      final folded = combinedOf(
        PlansDrawn.machineWith([
          PlansDrawn.mainWith(weekUsed: 99),
          PlansDrawn.secondWith(hoursUsed: 0, weekUsed: 3, plan: null),
        ]),
        FakeAgents.claude,
      );

      expect(
        folded.firstWhere((window) => window.name == 'Week').left.shown,
        9,
      );
    },
  );

  test(
    'Given Main on Pro with half its five hours and half its week left, and Second on Max out of its five hours alone, its last reading of them at 40% used, with 80% of its week left, '
    "when Claude's subscriptions are folded, "
    "then the 5 hours read 8% left in all, Second's counting none, and the week 75%, Second's counting its week's room.",
    () {
      final folded = combinedOf(
        PlansDrawn.machineWith([
          Subscription(
            vendor: AgentKind.claude,
            name: 'Main',
            login: true,
            plan: SubscriptionPlan.pro,
            windows: [
              PlansDrawn.fiveHours(50),
              PlansDrawn.window(
                UsageWindowKind.week,
                50,
                PlansDrawn.mainResets,
              ),
            ],
          ),
          Subscription(
            vendor: AgentKind.claude,
            name: 'Second',
            id: 1,
            plan: SubscriptionPlan.max,
            windows: [
              PlansDrawn.fiveHours(40),
              PlansDrawn.window(
                UsageWindowKind.week,
                20,
                PlansDrawn.secondResets,
              ),
            ],
            outUntil: PlansDrawn.hoursReset,
          ),
        ]),
        FakeAgents.claude,
      );

      expect(
        [for (final window in folded) (window.name, window.left.shown)],
        [('5 h', 8), ('Week', 75)],
      );
    },
  );

  test(
    "Given Main and Second each with its five hours and its week left, Main's five hours resetting in an hour and Second's in 4h 33m, "
    "when the 5 hours' tip on its words is read, "
    "then it names each one's reset by its length, the soonest first: Main's 5 h resets 15:31 · Second's 19:04.",
    () {
      final now = PlansDrawn.now;
      final folded = combinedOf(
        PlansDrawn.machineWith([
          Subscription(
            vendor: AgentKind.claude,
            name: 'Main',
            login: true,
            plan: SubscriptionPlan.ultra,
            windows: [
              PlansDrawn.window(
                UsageWindowKind.fiveHours,
                20,
                now.add(const Duration(hours: 1)),
                minutes: 300,
              ),
              PlansDrawn.window(
                UsageWindowKind.week,
                50,
                PlansDrawn.mainResets,
              ),
            ],
            startsNew: true,
          ),
          PlansDrawn.secondWith(hoursUsed: 30, weekUsed: 40),
        ]),
        FakeAgents.claude,
      );

      expect(
        folded
            .firstWhere((window) => window.name == '5 h')
            .resetsTipAt(now, Hours.twentyFour),
        "Main's 5 h resets 15:31 · Second's 19:04",
      );
    },
  );

  test(
    "Given Main and Second each with Fable's own week, Main's resetting Mon 12:31 and Second's Sun 02:31, "
    "when Fable's tip on its words is read, "
    "then it names each one's reset after Fable's name: Second's Fable week resets Sun 02:31 · Main's Mon 12:31.",
    () {
      final folded = combinedOf(
        PlansDrawn.machineWith([
          PlansDrawn.mainWith(weekUsed: 50),
          Subscription(
            vendor: AgentKind.claude,
            name: 'Second',
            id: 1,
            plan: SubscriptionPlan.max,
            windows: [
              PlansDrawn.fiveHours(30),
              PlansDrawn.window(
                UsageWindowKind.week,
                40,
                PlansDrawn.secondResets,
              ),
              PlansDrawn.window(
                UsageWindowKind.model,
                10,
                PlansDrawn.secondResets,
                name: 'Fable',
              ),
            ],
          ),
        ]),
        FakeAgents.claude,
      );

      expect(
        folded
            .firstWhere((window) => window.name == 'Fable · week')
            .resetsTipAt(PlansDrawn.now, Hours.twentyFour),
        "Second's Fable week resets Sun 02:31 · Main's Mon 12:31",
      );
    },
  );

  test(
    'Given a week 4 days in, resetting in 3 days, with 11.8% of it used, '
    "when its pace mark's tip is read, "
    'then it says the room whole, 10×, as it rounds to 10 at one decimal.',
    () {
      final now = PlansDrawn.now;
      final window = UsageWindow(
        vendor: AgentKind.claude,
        kind: UsageWindowKind.week,
        usedPercent: 11.8,
        resetsAt: now.add(const Duration(days: 3)),
        minutes: WindowLength.week,
        readAt: now,
      );

      expect(
        paceTip(window, now, Hours.twentyFour),
        'At this pace it lasts past its reset, with room for 10× this pace',
      );
    },
  );

  test('Given a window of 300 minutes with no name of its own, '
      'when its name is read, '
      'then it reads 5 h.', () {
    expect(windowNameOf(lasting(300)), '5 h');
  });

  test('Given a window of 10080 minutes with no name of its own, '
      'when its name is read, '
      'then it reads Week.', () {
    expect(windowNameOf(lasting(10080)), 'Week');
  });

  test("Given Fable's own window of 10080 minutes, "
      'when its name is read, '
      'then it reads Fable · week.', () {
    expect(windowNameOf(lasting(10080, name: 'Fable')), 'Fable · week');
  });

  test("Given an agent's Auto pool of a 30-day billing period, "
      'when its name is read, '
      'then it reads Auto · month.', () {
    expect(windowNameOf(lasting(30 * 24 * 60, name: 'Auto')), 'Auto · month');
  });

  test('Given a window of 3 days with no name of its own, '
      'when its name is read, '
      'then it reads 3 d.', () {
    expect(windowNameOf(lasting(3 * 24 * 60)), '3 d');
  });

  test('Given a window of 2 hours with no name of its own, '
      'when its name is read, '
      'then it reads 2 h.', () {
    expect(windowNameOf(lasting(120)), '2 h');
  });

  test('Given a window of 90 minutes with no name of its own, '
      'when its name is read, '
      'then it reads 1 h 30 m.', () {
    expect(windowNameOf(lasting(90)), '1 h 30 m');
  });

  test('Given a window of 36 hours with no name of its own, '
      'when its name is read, '
      'then it reads 1 d 12 h.', () {
    expect(windowNameOf(lasting(36 * 60)), '1 d 12 h');
  });

  test("Given an agent's window of 90 minutes and one of 120, "
      'when its rows in Providers are read, '
      'then each has its own: 1 h 30 m, then 2 h.', () {
    final machine = Machine(remaining: [lasting(90), lasting(120)]);

    expect(
      [
        for (final (name, _) in windowsOf(machine, const AgentKind('plover')))
          name,
      ],
      ['1 h 30 m', '2 h'],
    );
  });

  test("Given an agent's API pool of a month, then its Auto pool of a week, "
      'when its windows on the status bar are read, '
      'then Auto · week leads, then API · month.', () {
    final machine = Machine(
      remaining: [
        lasting(30 * 24 * 60, name: 'API'),
        lasting(10080, name: 'Auto'),
      ],
    );

    expect(
      [
        for (final window in barReadingOf(
          machine,
          Agents.none.of(const AgentKind('plover')),
        ).windows)
          window.name,
      ],
      ['Auto · week', 'API · month'],
    );
  });

  test("Given Fable's own window, its length not given, "
      'when its name is read, '
      'then it reads Fable alone.', () {
    expect(windowNameOf(lasting(null, name: 'Fable')), 'Fable');
  });

  test(
    "Given design page 28's Antigravity, its Auto pool with 38% of its month left and its API pool with 90%, "
    "when Antigravity's tip is read, "
    "then it reads Antigravity: 38% of Auto's month left, resets in 24 days 9 hours; API's own limit has 90% left.",
    () {
      expect(
        vendorTip(
          UsageDrawn.machine,
          FakeAgents.antigravity,
          UsageDrawn.now,
          Hours.twentyFour,
        ),
        "Antigravity: 38% of Auto's month left, resets in 24 days 9 hours; API's own limit has 90% left",
      );
    },
  );
}
