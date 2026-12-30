import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/late_start.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/machine_world.dart';
import '../support/sessions.dart';

/// The late start after a boot (S278; platform.md, *A late start*): an
/// installed server outside WSL reaches for hc, its core, then the
/// gateway's connection to it, and all that follows, on its first start
/// since a boot only once the machine has been up 3 minutes, or once an
/// app connects; a later start in that boot never waits. Its record tells
/// the machine's restart from the server's own too, in WSL as elsewhere,
/// until what goes by it is done (S700).
void main() {
  late Directory folder;
  late FakeClock clock;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('late-start.');
    addTearDown(() => folder.delete(recursive: true));
    clock = FakeClock(DateTime.utc(2026, 12, 2, 9));
  });

  /// What [start]'s reach for hc did, in order, as it does it: `core` as it
  /// starts hc's core, `gateway` as the gateway connects.
  Future<List<String>> reachOf(LateStart start) async {
    final reached = <String>[];
    await start.reachHc(
      startCore: () async => reached.add('core'),
      connect: () => reached.add('gateway'),
    );
    return reached;
  }

  group(
    'Given an installed server outside WSL starting for the first time since a boot 1 minute ago, its reach for hc handed to the late start,',
    () {
      late LateStart start;
      late List<String> reached;

      setUp(() async {
        start = LateStart(
          waits: true,
          boot: () async => (id: 'boot-a', uptime: const Duration(minutes: 1)),
          record: '${folder.path}/boot',
          timer: clock.timer,
        );
        reached = await reachOf(start);
      });

      test('when 1 minute 59 seconds pass, '
          'then neither hc\'s core starts nor the gateway connects.', () async {
        clock.moveTo(DateTime.utc(2026, 12, 2, 9, 1, 59));
        await pumpEventQueue();

        expect(reached, isEmpty);
      });

      test('when 2 minutes pass, '
          'then hc\'s core starts, then the gateway connects.', () async {
        clock.moveTo(DateTime.utc(2026, 12, 2, 9, 2));
        await start.ready;
        await pumpEventQueue();

        expect(reached, ['core', 'gateway']);
      });

      test('when an app connects, '
          'then hc\'s core starts, then the gateway connects.', () async {
        start.appConnected();
        await pumpEventQueue();

        expect(reached, ['core', 'gateway']);
      });

      test('when the server starts again in that boot, as after a crash, '
          'then the new start reaches for hc at once.', () async {
        final again = LateStart(
          waits: true,
          boot: () async => (id: 'boot-a', uptime: const Duration(minutes: 1)),
          record: '${folder.path}/boot',
          timer: clock.timer,
        );

        final reachedAgain = await reachOf(again);

        expect(reachedAgain, ['core', 'gateway']);
      });
    },
  );

  group(
    'Given an installed server outside WSL starting in a boot 1 minute ago, whose last start was in an earlier boot,',
    () {
      late LateStart start;

      setUp(() async {
        await File('${folder.path}/boot').writeAsString('boot-a\n');
        start = LateStart(
          waits: true,
          boot: () async => (id: 'boot-b', uptime: const Duration(minutes: 1)),
          record: '${folder.path}/boot',
          timer: clock.timer,
        );
      });

      test('when it starts, '
          'then it doesn\'t reach for hc yet.', () async {
        final reached = await reachOf(start);
        await pumpEventQueue();

        expect(reached, isEmpty);
      });
    },
  );

  group(
    'Given an installed server outside WSL starting for the first time since a boot 5 minutes ago,',
    () {
      late LateStart start;

      setUp(() async {
        start = LateStart(
          waits: true,
          boot: () async => (id: 'boot-a', uptime: const Duration(minutes: 5)),
          record: '${folder.path}/boot',
          timer: clock.timer,
        );
      });

      test('when it starts, '
          'then it reaches for hc at once.', () async {
        final reached = await reachOf(start);

        expect(reached, ['core', 'gateway']);
      });
    },
  );

  group(
    "Given an installed server outside WSL starting for the first time since a boot it can't read,",
    () {
      late LateStart start;

      setUp(() async {
        start = LateStart(
          waits: true,
          boot: () async => null,
          record: '${folder.path}/boot',
          timer: clock.timer,
        );
      });

      test('when it starts, '
          'then it reaches for hc at once.', () async {
        final reached = await reachOf(start);

        expect(reached, ['core', 'gateway']);
      });
    },
  );

  group(
    'Given an installed server in WSL starting for the first time since a boot 1 minute ago,',
    () {
      late LateStart start;

      setUp(() async {
        start = LateStart.of(
          installed: true,
          onWsl: true,
          dataFolder: folder.path,
          boot: () async => (id: 'boot-a', uptime: const Duration(minutes: 1)),
          timer: clock.timer,
        );
      });

      test('when it starts, '
          'then it reaches for hc at once.', () async {
        final reached = await reachOf(start);

        expect(reached, ['core', 'gateway']);
      });
    },
  );

  group(
    'Given an installed server in WSL whose services still start, its journal kept,',
    () {
      late LateStart start;
      late List<String> journal;

      setUp(() {
        journal = [];
        start = LateStart.of(
          installed: true,
          onWsl: true,
          dataFolder: folder.path,
          boot: () async => (id: 'boot-a', uptime: const Duration(minutes: 1)),
          timer: clock.timer,
          log: journal.add,
        );
      });

      test('when an app connects, '
          'then its journal says nothing of hc, which nothing asked yet.', () {
        start.appConnected();

        expect(journal, isEmpty);
      });

      test(
        'when they have started, and hc answers its first ask, '
        'then its journal says hc is asked before its core is looked for, and how long it took once it answered.',
        () async {
          await start.reachHc(
            startCore: () async => journal.add('core'),
            connect: () => journal.add('gateway'),
            answered: () async => true,
          );
          await pumpEventQueue();

          expect(journal, [
            'asking hc for its terminals',
            'core',
            'gateway',
            matches(r'^hc answered in \d+ ms$'),
          ]);
        },
      );

      test('when they have started, and hc doesn\'t answer its first ask, '
          'then its journal says hc is asked, and no answer.', () async {
        await start.reachHc(
          startCore: () async => journal.add('core'),
          connect: () => journal.add('gateway'),
          answered: () async => false,
        );
        await pumpEventQueue();

        expect(journal, ['asking hc for its terminals', 'core', 'gateway']);
      });
    },
  );

  group(
    'Given a development run outside WSL starting for the first time since a boot 1 minute ago,',
    () {
      late LateStart start;

      setUp(() async {
        start = LateStart.of(
          installed: false,
          onWsl: false,
          dataFolder: folder.path,
          boot: () async => (id: 'boot-a', uptime: const Duration(minutes: 1)),
          timer: clock.timer,
        );
      });

      test('when it starts, '
          'then it reaches for hc at once.', () async {
        final reached = await reachOf(start);

        expect(reached, ['core', 'gateway']);
      });
    },
  );

  test(
    'Given an installed server in WSL that keeps no boot yet, '
    'when it starts, '
    'then it tells of no restart, as an install\'s own start is none.',
    () async {
      final start = LateStart.of(
        installed: true,
        onWsl: true,
        dataFolder: folder.path,
        boot: () async => (id: 'boot-a', uptime: const Duration(minutes: 1)),
      );
      await start.begin();

      expect(start.restartedAt, isNull);
    },
  );

  group(
    'Given an installed server in WSL whose last start was in boot-a, and WSL up since 08:59 in boot-b,',
    () {
      /// The server's start at 09:00 and after, by the clock.
      LateStart startNow() => LateStart(
        waits: false,
        boot: () async => (
          id: 'boot-b',
          uptime: clock.now().difference(DateTime.utc(2026, 12, 2, 8, 59)),
        ),
        record: '${folder.path}/boot',
        now: clock.now,
        timer: clock.timer,
      );

      setUp(() async {
        await File('${folder.path}/boot').writeAsString('boot-a\n');
      });

      test(
        'when it starts at 09:00, '
        'then it tells that the machine restarted at 08:59.',
        () async {
          final start = startNow();
          await start.begin();

          expect(start.restartedAt, DateTime.utc(2026, 12, 2, 8, 59));
        },
      );

      test(
        'when it starts at 09:00 and again at 09:05, what goes by the restart not done, '
        'then the second tells of 08:59\'s restart still.',
        () async {
          await startNow().begin();
          clock.moveTo(DateTime.utc(2026, 12, 2, 9, 5));
          final again = startNow();
          await again.begin();

          expect(again.restartedAt, DateTime.utc(2026, 12, 2, 8, 59));
        },
      );

      test(
        'when it starts, what goes by the restart is done, and it starts again, '
        'then the second tells of no restart.',
        () async {
          final first = startNow();
          await first.begin();
          await first.restartOver();
          final again = startNow();
          await again.begin();

          expect(again.restartedAt, isNull);
        },
      );

      test(
        'when it starts, and what goes by the restart is done, '
        'then it still tells that the machine booted at 08:59 (S866).',
        () async {
          final start = startNow();
          await start.begin();
          await start.restartOver();

          expect(start.bootedAt, DateTime.utc(2026, 12, 2, 8, 59));
        },
      );

      test(
        'when it starts, leaves with its app before what goes by the restart is done, and starts again, '
        'then the second tells of no restart.',
        () async {
          final first = startNow();
          await first.begin();
          await first.forget();
          await first.restartOver();
          final again = startNow();
          await again.begin();

          expect(again.restartedAt, isNull);
        },
      );
    },
  );

  group(
    'Given a development run whose last start was in another boot,',
    () {
      setUp(() async {
        await File('${folder.path}/boot').writeAsString('boot-a\n');
      });

      test(
        'when it starts, '
        'then it tells of no restart.',
        () async {
          final start = LateStart.of(
            installed: false,
            onWsl: true,
            dataFolder: folder.path,
            boot: () async =>
                (id: 'boot-b', uptime: const Duration(minutes: 1)),
          );
          await start.begin();

          expect(start.restartedAt, isNull);
        },
      );
    },
  );

  group(
    'Given a proc folder whose boot id is 6f1c and whose uptime is 61.53 seconds,',
    () {
      late String proc;

      setUp(() async {
        proc = '${folder.path}/proc';
        await Directory('$proc/sys/kernel/random').create(recursive: true);
        await File('$proc/sys/kernel/random/boot_id').writeAsString('6f1c\n');
        await File('$proc/uptime').writeAsString('61.53 240.12\n');
      });

      test('when Linux\'s boot is read, '
          'then it is 6f1c, up 61.53 seconds.', () async {
        final boot = await linuxBoot(proc: proc);

        expect(boot, (
          id: '6f1c',
          uptime: const Duration(seconds: 61, milliseconds: 530),
        ));
      });
    },
  );

  test(
    'Given this Mac, '
    'when its boot is read 61 seconds after the second kern.boottime gives, '
    'then its id is kern.bootsessionuuid, up 61 seconds.',
    () async {
      final session = await Process.run('/usr/sbin/sysctl', [
        '-n',
        'kern.bootsessionuuid',
      ]);
      final booted = await Process.run('/usr/sbin/sysctl', [
        '-n',
        'kern.boottime',
      ]);
      final second = int.parse(
        RegExp(r'sec = (\d+)').firstMatch('${booted.stdout}')![1]!,
      );

      final boot = macBoot(
        now: () => DateTime.fromMillisecondsSinceEpoch((second + 61) * 1000),
      );

      expect(boot, (
        id: '${session.stdout}'.trim(),
        uptime: const Duration(seconds: 61),
      ));
    },
    testOn: 'mac-os',
  );

  withServerpod('Watching the machine after a boot', (
    sessionBuilder,
    endpoints,
  ) {
    group(
      'Given an installed server outside WSL starting for the first time since a boot 1 minute ago,',
      () {
        late LateStart start;

        setUpAll(() async {
          final world = await MachineWorld.start();
          RuddrServices.machine = world.machine;
          addTearDown(() => RuddrServices.machine = null);
          final scratch = await Directory.systemTemp.createTemp('late-start.');
          addTearDown(() => scratch.delete(recursive: true));
          start = RuddrServices.lateStart = LateStart(
            waits: true,
            boot: () async =>
                (id: 'boot-a', uptime: const Duration(minutes: 1)),
            record: '${scratch.path}/boot',
            timer: FakeClock(DateTime.utc(2026, 12, 2, 9)).timer,
          );
          addTearDown(() => RuddrServices.lateStart = null);
          await start.begin();
        });

        group('when the app watches the machine through its endpoint,', () {
          setUpAll(() async {
            final events = <MachineEvent>[];
            final subscription = endpoints.machine
                .watch(asOwner(sessionBuilder))
                .listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          test('then it may reach for hc.', () {
            expect(start.isReady, isTrue);
          });
        });
      },
    );
  });
}
