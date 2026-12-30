import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/awake.dart';
import 'package:ruddr_server/src/machine/app_holder.dart';
import 'package:ruddr_server/src/machine/awake_holder.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/refusals.dart' show yourPc;
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../calls/support/pushes.dart' show pairedPhone;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../support/sessions.dart';
import 'support/awake_world.dart' show NotedHolder;
import 'support/machine_world.dart';

/// What every app hears of a computer kept awake for its agents (S892;
/// machine.md, *Awake while your agents work*; loading.md, *Your computer
/// asleep*), and what each may say of it: `machine.watch`, `setAwakePick`,
/// `awakeHeld`, `goesToSleep` and `wokeUp`.
void main() {
  withServerpod('A computer kept awake', (sessionBuilder, endpoints) {
    late MachineWorld world;
    late String settings;

    setUpAll(() {
      RuddrServices.pairing = Pairing(
        withSession: <T>(action) => action(sessionBuilder.build()),
      );
      addTearDown(() => RuddrServices.pairing = null);
    });

    /// The machine's service and what keeps it awake by [holder], as the
    /// server wires them, with one agent at work (mechanics only).
    Future<void> awakeBy(AwakeHolder holder) async {
      settings = '${await scratchFolder('awake')}/settings.yaml';
      await File(settings).writeAsString('port: 8740\n');
      world = await MachineWorld.start(vm: null, os: 'Ubuntu 24.04');
      final awake = Awake(
        facts: () => {
          1: (works: true, waits: null, resumes: null, paused: false),
        },
        holder: holder,
        tell: world.machine.tellAwake,
        sleeps: world.machine.sleeps,
        woke: world.machine.woke,
        settingsFile: settings,
      );
      world.machine.awake = () => awake.now;
      world.machine.tellAwake();
      RuddrServices.machine = world.machine;
      RuddrServices.awake = awake;
      addTearDown(() async {
        RuddrServices.machine = null;
        RuddrServices.awake = null;
        await awake.close();
      });
    }

    /// What an app that watches hears from now on (mechanics only).
    Future<List<MachineEvent>> watching() async {
      final events = <MachineEvent>[];
      final subscription = endpoints.machine
          .watch(asOwner(sessionBuilder))
          .listen(events.add);
      addTearDown(subscription.cancel);
      await until(() => events.isNotEmpty, what: 'the machine\'s first event');
      return events;
    }

    group(
      'Given a computer held for one agent at work, with an app that watches it,',
      () {
        late List<MachineEvent> events;

        setUp(() async {
          await awakeBy(NotedHolder());
          events = await watching();
        });

        test(
          'when it reads the machine, '
          'then it says the pick, that it\'s held, and for how many agents.',
          () {
            final awake = events.last.machine!.awake!;

            expect(
              [awake.pick, awake.wanted, awake.held, awake.working],
              [AwakePick.working, true, true, 1],
            );
          },
        );

        test(
          'when you pick never on your phone, '
          'then the app hears the pick, that it isn\'t held, and the settings file keeps it.',
          () async {
            await pairedPhone(sessionBuilder.build(), id: 7);

            await endpoints.machine.setAwakePick(
              asOwner(sessionBuilder, app: 7),
              AwakePick.never,
            );
            await until(
              () => events.last.machine?.awake?.pick == AwakePick.never,
              what: 'the pick told',
            );

            expect(events.last.machine!.awake!.held, isFalse);
            expect(loadYaml(await File(settings).readAsString()), {
              'port': 8740,
              'awake': 'never',
            });
          },
        );

        test(
          'when it goes to sleep, a reading changes, and it wakes, '
          'then the app hears the sleep, nothing until it woke, and then a reading.',
          () async {
            final before = events.length;
            await endpoints.machine.goesToSleep(asOwner(sessionBuilder));
            await world.machine.rename('Studio PC');
            await until(() => events.length > before, what: 'the sleep told');
            final asleep = [
              for (final event in events.skip(before)) event.kind,
            ];
            await endpoints.machine.wokeUp(asOwner(sessionBuilder));
            await until(
              () => events.length > before + 1,
              what: 'the wake told',
            );

            expect(asleep, [MachineEventKind.sleeping]);
            expect(events[before].sleepsAt, isNotNull);
            expect(events[before + 1].machine?.name, 'Studio PC');
            expect(
              events[before + 1].machine!.awake!.awakeSince.isAfter(
                events[before].sleepsAt!,
              ),
              isTrue,
            );
          },
        );

        test(
          'when it goes to sleep, and another app begins to watch it, '
          'then that one hears the sleep first.',
          () async {
            await endpoints.machine.goesToSleep(asOwner(sessionBuilder));

            final late = await watching();

            expect(late.first.kind, MachineEventKind.sleeping);
          },
        );

        test(
          'when your phone says that it goes to sleep, '
          'then it\'s refused, and the app hears of no sleep.',
          () async {
            await pairedPhone(sessionBuilder.build(), id: 7);

            await expectLater(
              endpoints.machine.goesToSleep(asOwner(sessionBuilder, app: 7)),
              throwsA(
                isA<AgentException>()
                    .having(
                      (it) => it.kind,
                      'kind',
                      AgentErrorKind.unauthorized,
                    )
                    .having(
                      (it) => it.message,
                      'message',
                      'what $yourPc does, its own app says',
                    ),
              ),
            );

            expect(
              [for (final event in events) event.kind],
              isNot(contains(MachineEventKind.sleeping)),
            );
          },
        );
      },
    );

    group(
      'Given a computer its own app holds, with one agent at work and an app that watches it,',
      () {
        late List<MachineEvent> events;

        setUp(() async {
          await awakeBy(AppHolder());
          events = await watching();
        });

        test(
          'when its app says that it runs on its battery and doesn\'t hold it, '
          'then the app is answered, and each device hears so.',
          () async {
            final says = StreamController<AwakeHeld>();
            addTearDown(says.close);
            final answers = <bool>[];
            final app = endpoints.machine
                .awakeHeld(asOwner(sessionBuilder), says.stream)
                .listen(answers.add);
            addTearDown(app.cancel);
            says.add(AwakeHeld(held: false, onBattery: true));
            await until(
              () => events.last.machine?.awake?.onBattery ?? false,
              what: 'the battery told',
            );
            await until(() => answers.isNotEmpty, what: 'the app answered');

            expect(answers, [true]);
            expect(events.last.machine!.awake!.wanted, isTrue);
            expect(events.last.machine!.awake!.held, isFalse);
          },
        );
      },
    );
  });
}
