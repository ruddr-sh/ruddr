import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/app_holder.dart';
import 'package:ruddr_server/src/machine/awake_holder.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../support/executables.dart' show writeExecutable;
import '../units/support/unit_world.dart' show HeldTimers;

/// What keeps the computer awake as its system has it (S892; machine.md, *Who
/// holds it*): Windows by its own app, and a Mac by its `caffeinate`. Linux's
/// is linux_power_test.dart.
void main() {
  group(
    'Given a computer its app holds, to be held, and the app\'s word that it does,',
    () {
      late FakeAsync clock;
      late AppHolder holder;
      late StreamController<AwakeHeld> app;
      late List<bool> answers;

      setUp(() {
        clock = FakeAsync();
        clock.run((_) {
          holder = AppHolder()..want(true);
          answers = [];
          app = StreamController<AwakeHeld>();
          holder.heldBy(app.stream).listen(answers.add);
          app.add(AwakeHeld(held: true, onBattery: false));
        });
        clock.elapse(const Duration(minutes: 1));
      });

      test(
        'when a minute passes, '
        'then it\'s held, and the app was answered once.',
        () {
          expect(holder.held, isTrue);
          expect(answers, [true]);
        },
      );

      test(
        'when the app says it runs on its battery and lets go, '
        'then it isn\'t held, and the battery is why.',
        () {
          clock.run((_) => app.add(AwakeHeld(held: false, onBattery: true)));
          clock.elapse(const Duration(seconds: 1));

          expect([holder.held, holder.onBattery], [false, true]);
        },
      );

      test(
        'when the app quits, '
        'then it counts as held for 20 seconds, for the app to come back, and then not.',
        () {
          clock.run((_) => unawaited(app.close()));
          clock.elapse(const Duration(seconds: 19));
          final before = holder.held;
          clock.elapse(const Duration(seconds: 2));

          expect([before, holder.held], [true, false]);
        },
      );

      test(
        'when another app takes its place, and the first one quits, '
        'then it\'s held all along by the other.',
        () {
          final other = StreamController<AwakeHeld>();
          clock.run((_) {
            holder.heldBy(other.stream).listen((_) {});
            other.add(AwakeHeld(held: true, onBattery: false));
            unawaited(app.close());
          });
          clock.elapse(const Duration(minutes: 1));

          expect(holder.held, isTrue);
        },
      );
    },
  );

  test(
    'Given a computer its app holds, and no app there, '
    'when it\'s to be held and a minute passes, then it isn\'t held.',
    () {
      final clock = FakeAsync();
      late AppHolder holder;
      clock.run((_) => holder = AppHolder());
      clock.elapse(const Duration(minutes: 1));

      clock.run((_) => holder.want(true));
      clock.elapse(const Duration(minutes: 1));

      expect(holder.held, isFalse);
    },
  );

  group(
    'Given a Mac on its adapter, its caffeinate a stand-in that notes its words and runs on,',
    () {
      late String folder;
      late HeldTimers timers;
      late bool battery;
      late MacHolder holder;

      /// The pid of each run of caffeinate, in order.
      List<int> runs() => [
        if (File('$folder/runs') case final file when file.existsSync())
          for (final line in file.readAsLinesSync()) int.parse(line),
      ];

      bool runsOn(int run) => Directory('/proc/$run').existsSync();

      setUp(() async {
        folder = await scratchFolder('caffeinate');
        writeExecutable(
          '$folder/caffeinate',
          '#!/bin/sh\n'
              'echo "\$*" >> "$folder/words"\n'
              'echo \$\$ >> "$folder/runs"\n'
              'exec sleep 600\n',
        );
        timers = HeldTimers();
        battery = false;
        holder = MacHolder(
          caffeinate: '$folder/caffeinate',
          battery: () => battery,
          timer: timers.create,
        );
        addTearDown(holder.close);
      });

      test(
        'when it\'s to be held, '
        'then caffeinate keeps off the sleep of a Mac nobody uses, and no other, for as long as the server runs.',
        () async {
          holder.want(true);
          await until(() => runs().isNotEmpty, what: 'a caffeinate that runs');

          expect(File('$folder/words').readAsLinesSync(), ['-i -w $pid']);
          expect(holder.held, isTrue);
        },
      );

      test(
        'when it was held, and isn\'t to be any more, '
        'then its caffeinate ends.',
        () async {
          holder.want(true);
          await until(() => runs().isNotEmpty, what: 'a caffeinate that runs');
          holder.want(false);
          await until(
            () => !runsOn(runs().single),
            what: 'its caffeinate ended',
          );

          expect(holder.held, isFalse);
        },
        testOn: 'linux',
      );

      test(
        'when it was held, and goes on its battery, then back on its adapter, '
        'then its caffeinate ends on the battery, and another runs after.',
        () async {
          holder.want(true);
          await until(() => runs().isNotEmpty, what: 'a caffeinate that runs');
          battery = true;
          timers.fireFor(MacHolder.looksEvery);
          await until(
            () => !runsOn(runs().single),
            what: 'its caffeinate ended',
          );
          final onBattery = (holder.held, holder.onBattery);
          battery = false;
          timers.fireFor(MacHolder.looksEvery);
          await until(
            () => runs().length == 2,
            what: 'another caffeinate that runs',
          );

          expect(onBattery, (false, true));
          expect(holder.held, isTrue);
        },
        testOn: 'linux',
      );

      test(
        'when its caffeinate is killed, '
        'then another runs by the next look.',
        () async {
          holder.want(true);
          await until(() => runs().isNotEmpty, what: 'a caffeinate that runs');
          Process.killPid(runs().single);
          await until(() => !holder.held, what: 'the hold gone');
          timers.fireFor(MacHolder.looksEvery);
          await until(
            () => runs().length == 2,
            what: 'another caffeinate that runs',
          );

          expect(holder.held, isTrue);
        },
      );
    },
  );

  test(
    'Given this Mac, which a server holds, '
    'when that server is killed, then its own assertions name no hold of it.',
    () async {
      final server = await Process.start(Platform.resolvedExecutable, [
        'test/machine/support/holds_awake.dart',
      ]);
      addTearDown(() => server.kill(ProcessSignal.sigkill));
      await until(() => _macNames(server.pid), what: 'the Mac naming the hold');

      server.kill(ProcessSignal.sigkill);
      await until(
        () async => !await _macNames(server.pid),
        what: 'the Mac naming no hold',
      );

      expect(await _macNames(server.pid), isFalse);
    },
    testOn: 'mac-os',
  );

  test(
    'Given this Mac, on its adapter, '
    'when it\'s to be held, then its own assertions name the hold of a user idle sleep, until it\'s let go.',
    () async {
      final holder = MacHolder(battery: () => false)..want(true);
      addTearDown(holder.close);
      await until(() => _macNames(pid), what: 'the Mac naming the hold');

      holder.want(false);
      await until(
        () async => !await _macNames(pid),
        what: 'the Mac naming no hold',
      );

      expect(holder.held, isFalse);
    },
    testOn: 'mac-os',
  );
}

/// Whether this Mac's own list of what holds it names caffeinate's hold for the
/// process [of] (mechanics only).
Future<bool> _macNames(int of) async {
  final said = await Process.run('/usr/bin/pmset', ['-g', 'assertions']);
  return '${said.stdout}'.contains(
    'caffeinate asserting on behalf of Process ID $of',
  );
}
