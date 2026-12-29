import 'dart:io';

import 'package:hc_client/hc_client.dart' show hcSocketPath;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/core_start.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/machine_world.dart';

/// Why hc's core didn't start (L554; startup.md, *The first minutes*: "a
/// failure says why and offers retry"): the machine's readings tell the
/// server's last start's reason, in your words (S839), while the core doesn't
/// answer, whichever asked for it, and none once one does. On a fake core, its
/// start a script of the test's.
void main() {
  group(
    'Given a starting server, hc\'s core down, and the app watching the machine,',
    () {
      late MachineWorld world;
      late CoreStart core;
      late List<MachineEvent> events;
      late String? hc;

      setUp(() async {
        world = await MachineWorld.start(hcDown: true, vm: null);
        hc = '/bin/true';
        core = await coreStartOn(world, hc: () => hc);
        world.machine.core = core;
        core.onChange = () => world.machine.tellNow();
        events = world.watching();
        await until(() => events.isNotEmpty, what: 'the first reading');
      });

      Machine? last() => events.last.machine;

      test(
        'when the server\'s start of the core fails, saying "no user manager", '
        'then the machine says the core doesn\'t answer, and that hc didn\'t start and what to do.',
        () async {
          await startFails(world, core, saying: 'no user manager');
          await until(
            () => last()?.coreAnswers == false,
            what: 'the failed start read',
          );

          expect(last()?.coreFailure, didNotStart);
        },
      );

      test(
        'when the server\'s start of the core fails with no hc on this machine, and your click\'s then fails with hc there, '
        'then the machine says why your click\'s failed.',
        () async {
          hc = null;
          await startFails(world, core, saying: '');
          await until(
            () => last()?.coreFailure?.contains('Install it') ?? false,
            what: 'the first reason read',
          );

          hc = '/bin/true';
          await startFails(world, core, saying: 'exit 1');
          await until(
            () => !(last()?.coreFailure?.contains('Install it') ?? false),
            what: 'the first reason gone',
          );

          expect(last()?.coreFailure, didNotStart);
        },
      );

      test(
        'when the server\'s start of the core fails, and the core comes up, '
        'then the machine says it answers, with no reason.',
        () async {
          await startFails(world, core, saying: 'no user manager');
          await until(
            () => last()?.coreFailure == didNotStart,
            what: 'the reason read',
          );

          await world.hcComesBack();
          await until(
            () => last()?.coreAnswers ?? false,
            what: 'the core answering',
          );

          expect(last()?.coreFailure, isNull);
        },
      );

      test(
        'when the server\'s start of the core fails, and the core comes up by itself and goes again, '
        'then the machine says it doesn\'t answer, with no reason from before.',
        () async {
          await startFails(world, core, saying: 'no user manager');
          await until(
            () => last()?.coreFailure == didNotStart,
            what: 'the reason read',
          );
          await world.hcComesBack();
          await until(
            () => last()?.coreAnswers ?? false,
            what: 'the core answering',
          );

          await world.core.down();
          await until(
            () => last()?.coreAnswers == false,
            what: 'the core gone',
          );

          expect(last()?.coreFailure, isNull);
        },
      );
    },
  );
}

/// Why a start of hc's core failed, as you read it.
const didNotStart =
    'hc didn\'t start. Try again, or run `hc server start` in a terminal.';

/// The server's start of hc's core on [world], with [hc] as it's found then,
/// whose script says what [startFails] wrote and fails.
Future<CoreStart> coreStartOn(
  MachineWorld world, {
  required String? Function() hc,
}) async {
  final environment = {'XDG_RUNTIME_DIR': '${world.folder}/run'};
  await Directory(
    File(hcSocketPath(environment)).parent.path,
  ).create(recursive: true);
  final script = writeExecutable(
    '${world.folder}/start-core.sh',
    '#!/bin/sh\n/bin/cat "\$0.says" >&2\nexit 3\n',
  );
  return CoreStart(
    script: script.path,
    hc: null,
    hcAdded: hc,
    shell: '/bin/sh',
    environment: environment,
  );
}

/// Has [core]'s start on [world] fail, [saying] why, as the server takes
/// it: no core answers.
Future<void> startFails(
  MachineWorld world,
  CoreStart core, {
  required String saying,
}) async {
  await File('${core.script}.says').writeAsString(saying);
  try {
    await core.start();
  } on CoreStartException {
    return world.machine.coreAsked(false);
  }
  throw StateError('the core started, its script told to fail');
}
