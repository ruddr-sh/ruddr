import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';
import 'support/subscriptions.dart';

/// The machine across a server restart (S301; startup.md, *A server
/// restart is invisible unless it fails*): its watch's first event is its
/// first reading, never a machine not read yet; whether hc's core answers
/// is what the start's own ask found until the gateway connects, unknown
/// before it asked, never false for a core no one asked; in WSL, the first
/// reading holds Windows' figures; and as the server stops, each watch
/// hears it's restarting.
void main() {
  group(
    'Given a starting server whose proxy for localhost links bound port 8743 before its machine starts, '
    'and Main\'s plan, Pro, read from its login only once any reading begun before it is told, as a slow login is, '
    'and the app watching the machine before it starts, '
    'when it starts,',
    () {
      late Machine first;

      setUpAll(() async {
        late Future<MachineEvent> firstTold;
        var reading = false;
        await MachineWorld.start(
          vm: null,
          subscriptions: mainAlone(),
          system: ScriptedReader((_) {
            reading = true;
            return null;
          }),
          loginPlan: () async {
            if (reading) await firstTold;
            return SubscriptionPlan.pro;
          },
          beforeStart: (machine) {
            firstTold = machine.watch().first;
            machine.proxyAt(8743);
          },
        );
        first = (await untilDone(firstTold, 'the first reading')).machine!;
      });

      test(
        'then the app\'s first reading names Main\'s plan, Pro, and the proxy\'s port, 8743.',
        () {
          expect(
            [
              first.providers!
                  .singleWhere(
                    (provider) => provider.vendor == AgentKind.claude,
                  )
                  .subscriptions!
                  .single
                  .plan,
              first.proxyPort,
            ],
            [SubscriptionPlan.pro, 8743],
          );
        },
      );
    },
  );

  group(
    'Given a starting server whose gateway hasn\'t connected to hc yet, 60 GiB of RAM read from its meminfo, '
    'and the app watching the machine before its first reading,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          hcDown: true,
          vm: null,
          meminfo: meminfoOf(total: 60, available: 47),
          watchedBeforeStart: true,
        );
      });

      group(
        'when the server\'s start finds hc\'s core answering, then its gateway connects,',
        () {
          late List<bool?> told;

          setUpAll(() async {
            bool? answers() =>
                world.startWatch.lastOrNull?.machine?.coreAnswers;
            world.machine.coreAsked(true);
            await until(() => answers() == true, what: 'the start\'s ask read');
            await world.hcComesBack();
            await until(
              () => world.gateway.connected,
              what: 'the gateway connected',
            );
            told = [];
            for (final event in world.startWatch) {
              final answers = event.machine?.coreAnswers;
              if (told.isEmpty || told.last != answers) told.add(answers);
            }
          });

          test(
            'then the app\'s first event is the machine\'s first reading, its 60 GiB of RAM read.',
            () {
              final first = world.startWatch.first;

              expect(
                [first.kind, first.machine?.ramTotal],
                [MachineEventKind.reading, 60 * gib],
              );
            },
          );

          test(
            'then whether the core answers reads unknown, then that it answers, never that it doesn\'t.',
            () {
              expect(told, [null, true]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a starting server whose gateway hasn\'t connected to hc yet, and the app watching the machine,',
    () {
      late MachineWorld world;
      late List<MachineEvent> events;

      setUp(() async {
        world = await MachineWorld.start(hcDown: true, vm: null);
        events = world.watching();
        await until(() => events.isNotEmpty, what: 'the first reading');
      });

      test(
        'when the server\'s start finds no core answering, and couldn\'t start one, '
        'then the machine says the core doesn\'t answer.',
        () async {
          world.machine.coreAsked(false);
          await until(
            () => events.last.machine?.coreAnswers == false,
            what: 'the start\'s ask read',
          );

          expect(events.last.machine?.coreAnswers, isFalse);
        },
      );
    },
  );

  group(
    'Given a server in WSL whose Windows loop reads 80 GiB of RAM, and the app watching the machine before it starts, '
    'when it starts,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 12,
              ramTotal: 80,
              available: 50,
              vm: 8,
              diskTotal: 900,
              diskFree: 400,
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
          watchedBeforeStart: true,
        );
        await until(
          () => world.startWatch.isNotEmpty,
          what: 'the first reading',
        );
      });

      test(
        'then the app\'s first event is a reading with Windows\' 80 GiB of RAM, never one without it.',
        () {
          final first = world.startWatch.first;

          expect(
            [first.kind, first.machine?.ramTotal],
            [MachineEventKind.reading, 80 * gib],
          );
        },
      );
    },
  );

  group('Given the app watching the machine, its first reading come,', () {
    late List<MachineEvent> events;
    late MachineWorld world;

    setUp(() async {
      world = await MachineWorld.start(vm: null);
      events = world.watching();
      await until(() => events.isNotEmpty, what: 'the first reading');
    });

    test(
      'when the server stops, '
      'then the watch hears it\'s restarting.',
      () async {
        await world.machine.restarting();
        await until(
          () => events.any(
            (event) => event.kind == MachineEventKind.restarting,
          ),
          what: 'the watch hearing it restart',
        );

        expect(
          events.map((event) => event.kind),
          contains(MachineEventKind.restarting),
        );
      },
    );
  });
}
