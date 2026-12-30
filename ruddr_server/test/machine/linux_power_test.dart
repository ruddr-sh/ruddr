@TestOn('linux')
library;

import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:ruddr_server/src/machine/linux_power.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../units/support/unit_world.dart' show HeldTimers;
import 'support/linux_services.dart';

/// How a Linux machine is held awake (S892; machine.md, *Who holds it*), against
/// stand-ins for its own services on a bus of the test's: logind's lock, and on
/// GNOME its session's, only while nobody uses it, so a Sleep you pick is never
/// refused; and what it does as the computer goes to sleep.
void main() {
  late List<String> said;

  setUp(() => said = []);

  /// What holds the computer of [services], as the server does, noting in
  /// [said] what it hears of a sleep, which waits for [out] when given.
  LinuxHolder holderOn(
    LinuxServices services, {
    Future<void>? out,
    HeldTimers? timers,
  }) {
    final holder = LinuxHolder(
      timer: timers?.create,
      goesToSleep: () async {
        said.add('sleeps');
        await out;
      },
      woke: () => said.add('woke'),
      system: services.connect,
      session: services.connect,
    );
    addTearDown(holder.close);
    return holder;
  }

  group('Given a Linux machine with no desktop, on its adapter,', () {
    late LinuxServices services;
    late LinuxHolder holder;

    setUp(() async {
      services = await LinuxServices.start();
      holder = holderOn(services);
      await until(
        () => services.login.held.contains('sleep delay'),
        what: 'logind\'s sleep waiting for its word',
      );
    });

    test(
      'when it\'s to be held, '
      'then logind holds its idle sleep, and no other.',
      () async {
        holder.want(true);
        await until(
          () => services.login.held.length > 1,
          what: 'logind\'s idle held',
        );

        expect(services.login.held, ['sleep delay', 'idle block']);
        expect(holder.held, isTrue);
      },
    );

    test(
      'when it was held, and isn\'t to be any more, '
      'then logind\'s hold is let go of.',
      () async {
        holder.want(true);
        await until(
          () => services.login.held.contains('idle block'),
          what: 'logind\'s idle held',
        );
        holder.want(false);
        await until(
          () => !services.login.held.contains('idle block'),
          what: 'logind\'s idle let go of',
        );

        expect(holder.held, isFalse);
      },
    );

    test(
      'when it was held, and goes on its battery, '
      'then logind\'s hold is let go of, and the battery is why.',
      () async {
        holder.want(true);
        await until(
          () => services.login.held.contains('idle block'),
          what: 'logind\'s idle held',
        );
        await services.power.goesOnBattery(battery: true);
        await until(
          () => !services.login.held.contains('idle block'),
          what: 'logind\'s idle let go of',
        );

        expect([holder.held, holder.onBattery], [false, true]);
      },
    );
  });

  test(
    'Given a Linux machine that a server holds, '
    'when that server is killed, then logind\'s hold goes with it.',
    () async {
      final services = await LinuxServices.start();
      final server = await Process.start(Platform.resolvedExecutable, [
        'test/machine/support/holds_awake.dart',
        services.address.value,
      ]);
      addTearDown(() => server.kill(ProcessSignal.sigkill));
      await until(
        () => services.login.held.contains('idle block'),
        what: 'logind\'s idle held',
      );

      server.kill(ProcessSignal.sigkill);
      await until(
        () => services.login.held.isEmpty,
        what: 'logind\'s locks let go of',
      );

      expect(services.login.held, isEmpty);
    },
  );

  group('Given a Linux machine with GNOME, to be held, used just now,', () {
    late LinuxServices services;

    setUp(() async {
      services = await LinuxServices.start();
      await services.desktop();
      holderOn(services).want(true);
      await until(
        () => services.uses.watches == 1,
        what: 'GNOME watched for nobody using it',
      );
    });

    test(
      'when nobody uses it for a minute, '
      'then its session holds the suspend, and leaves the screen to go off and lock.',
      () async {
        final before = {...services.session.held};
        await services.uses.unusedFor(const Duration(minutes: 1));
        await until(
          () => services.session.held.isNotEmpty,
          what: 'GNOME\'s suspend held',
        );

        expect(before, isEmpty);
        expect(services.session.held.values, [4]);
      },
    );

    test(
      'when nobody uses it for a minute, and then you press a key, '
      'then its session holds nothing, so a Sleep you pick is taken.',
      () async {
        await services.uses.unusedFor(const Duration(minutes: 1));
        await until(
          () => services.session.held.isNotEmpty && services.uses.watchesUse,
          what: 'GNOME\'s suspend held, and watched for your next key',
        );
        await services.uses.used();
        await until(
          () => services.session.held.isEmpty,
          what: 'GNOME\'s suspend let go of',
        );

        expect(services.uses.watches, 1);
      },
    );
  });

  test(
    'Given a Linux machine with GNOME, its session held as nobody uses it, '
    'when GNOME\'s shell starts again, and you press a key, '
    'then its session holds nothing, so a Sleep you pick is taken.',
    () async {
      final services = await LinuxServices.start();
      await services.desktop();
      holderOn(services).want(true);
      await until(
        () => services.uses.watches == 1,
        what: 'GNOME watched for nobody using it',
      );
      await services.uses.unusedFor(const Duration(minutes: 1));
      await until(
        () => services.session.held.isNotEmpty,
        what: 'GNOME\'s suspend held',
      );

      await services.shellAgain();
      await until(
        () =>
            services.uses.watches == 1 &&
            services.uses.watchesUse &&
            services.session.held.length == 1,
        what: 'the new shell watched, for your next key too, and one hold',
      );
      await services.uses.used();
      await until(
        () => services.session.held.isEmpty,
        what: 'GNOME\'s suspend let go of',
      );

      expect(services.session.held, isEmpty);
    },
  );

  test(
    'Given a Linux machine whose logind refuses each lock as the server starts, '
    'when it\'s to be held, and a minute on logind takes them, '
    'then it counts as not held until then, and as held from then on.',
    () async {
      final services = await LinuxServices.start();
      services.login.refuses = true;
      final timers = HeldTimers();
      final holder = holderOn(services, timers: timers)..want(true);
      await until(() => !holder.held, what: 'the refusal told');
      services.login.refuses = false;
      timers.fireFor(LinuxHolder.asksAgain);
      await until(
        () => holder.held && services.login.held.length == 2,
        what: 'it counted as held, by logind\'s two locks',
      );

      expect(services.login.held.toSet(), {'sleep delay', 'idle block'});
    },
  );

  test(
    'Given a Linux machine to be held, with nobody signed in, '
    'when you sign in to GNOME, then its session is held once nobody uses it.',
    () async {
      final services = await LinuxServices.start();
      holderOn(services).want(true);
      await until(
        () => services.login.held.contains('idle block'),
        what: 'logind\'s idle held',
      );

      await services.desktop();
      await until(
        () => services.uses.watches == 1,
        what: 'GNOME watched for nobody using it',
      );
      await services.uses.unusedFor(const Duration(minutes: 1));
      await until(
        () => services.session.held.isNotEmpty,
        what: 'GNOME\'s suspend held',
      );

      expect(services.session.held.values, [4]);
    },
  );

  group(
    'Given a Linux machine whose word that it sleeps is on its way out,',
    () {
      late LinuxServices services;
      late Completer<void> out;

      setUp(() async {
        services = await LinuxServices.start();
        out = Completer<void>();
        holderOn(services, out: out.future);
        await until(
          () => services.login.held.contains('sleep delay'),
          what: 'logind\'s sleep waiting for its word',
        );
      });

      test(
        'when logind says that it goes to sleep, '
        'then the sleep waits for that word, and no longer.',
        () async {
          await services.login.prepares(sleep: true);
          await until(() => said.isNotEmpty, what: 'the sleep heard');
          final meanwhile = [...services.login.held];
          out.complete();
          await until(
            () => services.login.held.isEmpty,
            what: 'the sleep waiting for nothing',
          );

          expect(said, ['sleeps']);
          expect(meanwhile, ['sleep delay']);
        },
      );

      test(
        'when it slept, and logind says that it woke, '
        'then that\'s heard, and the next sleep waits for its word too.',
        () async {
          out.complete();
          await services.login.prepares(sleep: true);
          await until(
            () => services.login.held.isEmpty,
            what: 'the sleep waiting for nothing',
          );
          await services.login.prepares(sleep: false);
          await until(
            () => services.login.held.isNotEmpty,
            what: 'the next sleep waiting for its word',
          );

          expect(said, ['sleeps', 'woke']);
          expect(services.login.held, ['sleep delay']);
        },
      );
    },
  );

  test(
    'Given a machine with none of those services, as in a container, '
    'when it\'s to be held, then it counts as held, as nothing there puts it to sleep.',
    () async {
      final folder = await scratchFolder('no-bus');
      DBusClient none() => DBusClient(DBusAddress.unix(path: '$folder/none'));
      final holder = LinuxHolder(
        goesToSleep: () async {},
        woke: () {},
        system: none,
        session: none,
      );
      addTearDown(holder.close);
      final told = holder.changes.first;

      holder.want(true);
      await untilDone(told, 'the holder told');

      expect(holder.held, isTrue);
    },
  );
}
