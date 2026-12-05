import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/agents/owner_voice.dart';
import 'package:ruddr_server/src/machine/app_restart.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart';
import '../support/server_process.dart' show appCarrying, untilListening;

/// The restart a Mac app newer than its server asks for, once as it starts
/// (S309; AppRestart): the server the app carries stops as a planned stop
/// does, then ends with 75, which its LaunchAgent (KeepAlive, SuccessfulExit
/// false) starts again from the app's binary; any other keeps running.
void main() {
  group('Given the server the Mac app carries,', () {
    late List<String> done;
    late AppRestart restart;

    setUp(() {
      done = [];
      restart = AppRestart(
        carried: true,
        stop: () async => done.add('stopped'),
        exit: (code) async => done.add('ended with $code'),
      );
    });

    test('when the app asks it to restart, '
        'then it answers that it restarts.', () {
      expect(restart.ask(), isTrue);
    });

    test('when the app asks it to restart, '
        'then it stops, then ends with 75.', () {
      fakeAsync((async) {
        restart.ask();
        async.flushTimers();

        expect(done, ['stopped', 'ended with 75']);
      });
    });

    test('when the app asks it to restart twice, '
        'then it stops and ends once.', () {
      fakeAsync((async) {
        restart
          ..ask()
          ..ask();
        async.flushTimers();

        expect(done, ['stopped', 'ended with 75']);
      });
    });
  });

  group('Given a server the Mac app doesn\'t carry,', () {
    late List<String> done;
    late AppRestart restart;

    setUp(() {
      done = [];
      restart = AppRestart(
        carried: false,
        stop: () async => done.add('stopped'),
        exit: (code) async => done.add('ended with $code'),
      );
    });

    test('when the app asks it to restart, '
        'then it answers that it doesn\'t, and keeps running.', () {
      fakeAsync((async) {
        final restarts = restart.ask();
        async.flushTimers();

        expect(restarts, isFalse);
        expect(done, isEmpty);
      });
    });
  });

  withServerpod('A restart the Mac app asks for', (sessionBuilder, endpoints) {
    group('Given the server the Mac app carries,', () {
      late List<String> done;

      setUp(() {
        done = [];
        RuddrServices.appRestart = AppRestart(
          carried: true,
          stop: () async => done.add('stopped'),
          exit: (code) async => done.add('ended with $code'),
        );
        addTearDown(() => RuddrServices.appRestart = null);
      });

      test(
        'when the app calls machine.restart, '
        'then it answers true, and the server stops, then ends with 75.',
        () async {
          final restarts = await endpoints.machine.restart(sessionBuilder);
          await until(() => done.length == 2, what: 'the stop and the end');

          expect(restarts, isTrue);
          expect(done, ['stopped', 'ended with 75']);
        },
      );
    });

    test(
      'Given the server the Mac app carries, and work an earlier call in your voice handed on still running, '
      'when the app calls machine.restart, '
      'then the server stops and ends only once that work is done.',
      () async {
        final done = <String>[];
        RuddrServices.appRestart = AppRestart(
          carried: true,
          stop: () async => done.add('stopped'),
          exit: (code) async => done.add('ended with $code'),
        );
        addTearDown(() => RuddrServices.appRestart = null);
        final earlier = Completer<void>();
        await RuddrServices.ownerVoice.speak(sessionBuilder.build(), () async {
          unawaited(
            OwnerVoice.afterReply(() async {
              await earlier.future;
              done.add('earlier work done');
            }),
          );
        });

        await endpoints.machine.restart(sessionBuilder);
        await pumpEventQueue();
        final whileRunning = [...done];
        earlier.complete();
        await until(() => done.length == 3, what: 'the stop and the end');

        expect(
          [whileRunning, done],
          [
            <String>[],
            ['earlier work done', 'stopped', 'ended with 75'],
          ],
        );
      },
    );

    test('Given a server whose start set no restart up, '
        'when the app calls machine.restart, '
        'then it answers false.', () async {
      expect(await endpoints.machine.restart(sessionBuilder), isFalse);
    });
  });

  group(
    'Given the server the Mac app carries, its build b1, run as a development server from the app in a scratch home, and the app paired with it watching its machine,',
    () {
      late String directory;
      late Process server;
      late wire.Client client;
      late List<wire.MachineEvent> events;
      late Completer<void> ended;

      setUpAll(() async {
        directory = await newScratch('app-restart');
        final carried = await appCarrying(
          directory,
          files: {
            'config/development.yaml': await File(
              'config/development.yaml',
            ).readAsString(),
            'config/changes.json': changesOf('b1'),
          },
        );
        await Link(
          '$carried/migrations',
        ).create('${Directory.current.path}/migrations');
        server = await Process.start(
          '$carried/bundle/bin/main',
          ['--mode', 'development', '--apply-migrations', '--from-app'],
          workingDirectory: directory,
          environment: {
            'PATH': Platform.environment['PATH'] ?? '/usr/bin:/bin',
            'HOME': '$directory/home',
            'XDG_DATA_HOME': '$directory/data',
            'XDG_CONFIG_HOME': '$directory/config-home',
            'XDG_STATE_HOME': '$directory/state',
            'XDG_CACHE_HOME': '$directory/cache',
            'XDG_RUNTIME_DIR': '$directory/run',
            'HC_SOCKET': '$directory/no-core.sock',
            'SERVERPOD_API_SERVER_PORT': '0',
            'SERVERPOD_SERVICE_SECRET': 'ruddr-test-only-service-secret',
          },
          includeParentEnvironment: false,
        );
        var running = true;
        unawaited(server.exitCode.then((_) => running = false));
        addTearDown(() async {
          if (running) server.kill(ProcessSignal.sigkill);
          await server.exitCode;
        });
        final log = '$directory/home/Library/Logs/Ruddr/server.log';
        final port = (await untilListening(
          server,
          output: () => textAt(log) ?? '',
        )).first;
        client = wire.Client('http://127.0.0.1:$port/');
        addTearDown(client.close);
        // Paired as the app pairs, the first to claim, its token on each
        // call after (S269).
        client.authKeyProvider = PairedKey(
          await client.pairing.claim(wire.DevicePlatform.macOS, null),
        );
        events = [];
        ended = Completer();
        void end([Object? _]) {
          if (!ended.isCompleted) ended.complete();
        }

        final watching = client.machine.watch().listen(
          events.add,
          onError: end,
          onDone: end,
        );
        addTearDown(watching.cancel);
        await until(() => events.isNotEmpty, what: 'the first reading');
      });

      group('when the app asks it to restart,', () {
        late bool asked;
        late int code;

        setUpAll(() async {
          asked = await client.machine.restart();
          code = await untilDone(server.exitCode, 'the server to end');
          await untilDone(ended.future, 'the watch to end');
        });

        test('then it answers that it restarts.', () {
          expect(asked, isTrue);
        });

        test('then the watch last heard that it\'s restarting.', () {
          expect(events.last.kind, wire.MachineEventKind.restarting);
        });

        test(
          'then it ends with 75, which its LaunchAgent starts again.',
          () {
            expect(code, 75);
          },
        );
      });
    },
  );
}
