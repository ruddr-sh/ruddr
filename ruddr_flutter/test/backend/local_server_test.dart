import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/call_connections.dart' show CallConnections;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/backend/server_address.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';

import '../support/local_servers.dart';

/// A desktop build that names no server finds this machine's (A121): at the
/// port the server wrote in its data folder, else on the first of its ports
/// that answers as Ruddr's, else at the first, where it waits for it as
/// before; and again each time a stream to it is lost. Each folder is a
/// scratch one and each port a scratch one: the owner's are never asked.
void main() {
  setUpAll(reachLoopback);

  group(
    'Given a scratch XDG_DATA_HOME whose ruddr/port holds 8741, and three scratch ports with nothing on them,',
    () {
      late Map<String, String> environment;
      late List<int> ports;

      setUp(() async {
        final dataHome = await Directory.systemTemp.createTemp('data.');
        addTearDown(() => dataHome.delete(recursive: true));
        await Directory('${dataHome.path}/ruddr').create();
        await File('${dataHome.path}/ruddr/port').writeAsString('8741\n');
        environment = {'HOME': '/home/me', 'XDG_DATA_HOME': dataHome.path};
        ports = await freePorts(3);
      });

      test('when a Linux build that names no server looks for this machine\'s, '
          'then it finds localhost at 8741.', () async {
        final local = await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.linux,
          environment: environment,
          ports: ports,
        );

        expect(local?.address, Uri.parse('http://localhost:8741/'));
      });

      test(
        'when a Linux build that names http://127.0.0.1:9100/ looks for this machine\'s, '
        'then it finds none, as it goes to the server it names.',
        () async {
          final local = await foundAsItStarts(
            defined: 'http://127.0.0.1:9100/',
            platform: TargetPlatform.linux,
            environment: environment,
            ports: ports,
          );

          expect(local, isNull);
        },
      );

      test(
        'when an Android debug build that names no server looks for this machine\'s, '
        'then it finds none, as Android keeps its own rules.',
        () async {
          final local = await foundAsItStarts(
            defined: '',
            platform: TargetPlatform.android,
            environment: environment,
            ports: ports,
          );

          expect(local, isNull);
        },
      );
    },
  );

  group(
    'Given a scratch XDG_DATA_HOME whose ruddr/port holds 8741, and three scratch ports, a server that answers every call with its own name, weather, on the first, Ruddr\'s on the second, and nothing on the third,',
    () {
      late Map<String, String> environment;
      late List<int> ports;

      setUp(() async {
        final dataHome = await Directory.systemTemp.createTemp('data.');
        addTearDown(() => dataHome.delete(recursive: true));
        await Directory('${dataHome.path}/ruddr').create();
        await File('${dataHome.path}/ruddr/port').writeAsString('8741\n');
        environment = {'HOME': '/home/me', 'XDG_DATA_HOME': dataHome.path};
        final weather = await otherServer(0, name: 'weather');
        final ruddr = await fakeRuddr(0);
        ports = [weather.port, ruddr.port, ...await freePorts(1)];
      });

      test(
        'when a Windows build that names no server looks for this machine\'s, '
        'then it finds localhost at the second, as Windows reads no data folder.',
        () async {
          final local = await foundAsItStarts(
            defined: '',
            platform: TargetPlatform.windows,
            environment: environment,
            ports: ports,
          );

          expect(local?.address, Uri.parse('http://localhost:${ports[1]}/'));
        },
      );
    },
  );

  group(
    'Given no data folder, and three scratch ports with nothing on them,',
    () {
      late List<int> ports;

      setUp(() async {
        ports = await freePorts(3);
      });

      test(
        'when a Linux build that names no server looks for this machine\'s, '
        'then it waits for it at localhost on the first, as before.',
        () async {
          final local = await foundAsItStarts(
            defined: '',
            platform: TargetPlatform.linux,
            environment: const {},
            ports: ports,
          );

          expect(local?.address, Uri.parse('http://localhost:${ports[0]}/'));
        },
      );
    },
  );

  group(
    'Given the app\'s client of this machine\'s server, found nowhere at its start on three scratch ports, so waiting for it on the first,',
    () {
      late List<int> ports;
      late ClientApi api;

      setUp(() async {
        ports = await freePorts(3);
        final local = await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.linux,
          environment: const {},
          ports: ports,
        );
        api = ClientApi.local(local!);
        addTearDown(api.close);
      });

      test(
        'when Ruddr\'s server comes up on the second, and the app opens its machine stream, '
        'then the stream reads there.',
        () async {
          await fakeRuddr(ports[1]);
          final events = await api.watchMachine().take(1).toList();

          expect(
            [for (final event in events) event.kind],
            [wire.MachineEventKind.reading],
          );
        },
      );
    },
  );

  group(
    'Given the app\'s client of this machine\'s server, found on the first of three scratch ports, its machine stream reading there,',
    () {
      late List<int> ports;
      late ClientApi api;
      late Future<void> Function() stopFirst;
      late Completer<void> lost;

      setUp(() async {
        ports = await freePorts(3);
        stopFirst = (await fakeRuddr(ports[0], build: 'the first')).stop;
        final local = await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.linux,
          environment: const {},
          ports: ports,
        );
        api = ClientApi.local(local!);
        addTearDown(api.close);
        final read = Completer<void>();
        lost = Completer<void>();
        final subscription = api.watchMachine().listen(
          (_) => read.isCompleted ? null : read.complete(),
          onError: (Object _) {},
          onDone: lost.complete,
        );
        addTearDown(subscription.cancel);
        await read.future;
      });

      test(
        'when Ruddr\'s server comes up on the second, and the first goes away, losing the stream, '
        'then the next call goes to the second.',
        () async {
          await fakeRuddr(ports[1], build: 'the second');
          await stopFirst();
          await lost.future;
          final changes = await api.changes();

          expect(changes.build, 'the second');
        },
      );

      test(
        "when a call that changes nothing is on its way, the first goes away, something that says nothing takes its port, and Ruddr's server is found on the second, "
        'then the call is asked there, sooner than one waits for its answer.',
        () async {
          final asked = Completer<void>();
          await stopFirst();
          final first = await fakeRuddr(
            ports[0],
            calls: {
              '/changes/list': (_) {
                asked.complete();
                return Completer<Object?>().future;
              },
            },
          );
          final going = Stopwatch()..start();
          final changes = api.changes();
          await asked.future.timeout(const Duration(seconds: 20));

          await first.stop();
          final silent = await ServerSocket.bind(
            InternetAddress.loopbackIPv4,
            ports[0],
          );
          addTearDown(silent.close);
          silent.listen((_) {});
          await fakeRuddr(ports[1], build: 'the second');
          final watch = api.watchMachine().listen((_) {}, onError: (_) {});
          addTearDown(watch.cancel);
          final build = (await changes).build;

          expect(
            (build: build, soon: going.elapsed < CallConnections.callWithin),
            (build: 'the second', soon: true),
          );
        },
      );
    },
  );

  group(
    'Given the app\'s machine stream, reconnecting as the app\'s does to this machine\'s server, found on the first of three scratch ports as Windows finds it, its shorter waits cut short, that server gone since, and the stream waiting an hour to open again,',
    () {
      late List<int> ports;
      late Reach reach;
      late StreamController<String> happenings;

      setUp(() async {
        ports = await freePorts(3);
        final first = await fakeRuddr(ports[0]);
        final local = await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.windows,
          environment: const {},
          ports: ports,
        );
        final api = ClientApi.local(local!);
        addTearDown(api.close);
        happenings = StreamController<String>.broadcast(sync: true);
        reach = Reach();
        addTearDown(reach.dispose);
        final waits = Completer<void>();
        final subscription = reconnecting(
          api.watchMachine,
          reach: reach,
          wait: (attempt) {
            happenings.add('a wait');
            if (backoff(attempt) < backoff(attempt + 1)) return Duration.zero;
            if (!waits.isCompleted) waits.complete();
            return const Duration(hours: 1);
          },
        ).listen((_) => happenings.add('a reading'));
        addTearDown(subscription.cancel);
        await happenings.stream.firstWhere((what) => what == 'a reading');
        await first.stop();
        await waits.future.timeout(const Duration(seconds: 20));
      });

      test(
        'when Ruddr\'s server comes up on the second, and you press Try now, '
        'then the stream\'s next is a reading there, with no wait more.',
        () async {
          final next = happenings.stream.first;
          await fakeRuddr(ports[1]);
          reach.tryNow();
          final what = await next;

          expect(what, 'a reading');
        },
      );

      test(
        'when Ruddr\'s server comes back on the first, and you press Try now, '
        'then the stream\'s next is a reading there, with no wait more.',
        () async {
          final next = happenings.stream.first;
          await fakeRuddr(ports[0]);
          reach.tryNow();
          final what = await next;

          expect(what, 'a reading');
        },
      );
    },
  );

  group(
    'Given the app\'s machine stream on Linux, reconnecting as the app\'s does to this machine\'s server, found on the first of three scratch ports as the port its scratch XDG_DATA_HOME\'s ruddr/port names, its shorter waits cut short, that server gone since with its port left in the file, and the stream waiting an hour to open again,',
    () {
      late List<int> ports;
      late File portFile;
      late Reach reach;
      late StreamController<String> happenings;

      setUp(() async {
        ports = await freePorts(3);
        final dataHome = await Directory.systemTemp.createTemp('data.');
        addTearDown(() => dataHome.delete(recursive: true));
        await Directory('${dataHome.path}/ruddr').create();
        portFile = File('${dataHome.path}/ruddr/port');
        await portFile.writeAsString('${ports[0]}\n');
        final first = await fakeRuddr(ports[0]);
        final local = await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.linux,
          environment: {'HOME': '/home/me', 'XDG_DATA_HOME': dataHome.path},
          ports: ports,
        );
        final api = ClientApi.local(local!);
        addTearDown(api.close);
        happenings = StreamController<String>.broadcast(sync: true);
        reach = Reach();
        addTearDown(reach.dispose);
        final waits = Completer<void>();
        final subscription = reconnecting(
          api.watchMachine,
          reach: reach,
          wait: (attempt) {
            happenings.add('a wait');
            if (backoff(attempt) < backoff(attempt + 1)) return Duration.zero;
            if (!waits.isCompleted) waits.complete();
            return const Duration(hours: 1);
          },
        ).listen((_) => happenings.add('a reading'));
        addTearDown(subscription.cancel);
        await happenings.stream.firstWhere((what) => what == 'a reading');
        await first.stop();
        await waits.future.timeout(const Duration(seconds: 20));
      });

      test(
        'when Ruddr\'s server comes up on the second, and writes the second in the file, and you press Try now, '
        'then the stream\'s next is a reading there, with no wait more.',
        () async {
          final next = happenings.stream.first;
          await fakeRuddr(ports[1]);
          await portFile.writeAsString('${ports[1]}\n');
          reach.tryNow();
          final what = await next;

          expect(what, 'a reading');
        },
      );

      test(
        'when Ruddr\'s server comes back on the first, and you press Try now, '
        'then the stream\'s next is a reading there, with no wait more.',
        () async {
          final next = happenings.stream.first;
          await fakeRuddr(ports[0]);
          reach.tryNow();
          final what = await next;

          expect(what, 'a reading');
        },
      );
    },
  );

  group(
    'Given the app started with its look for its server going on still, another PC answering at the first port, and a call asked meanwhile, before it is paired (A614),',
    () {
      late List<MadeCall> elsewhere;
      late List<MadeCall> there;
      late Completer<Uri?> look;
      late FakeServer found;
      late LocalServer local;
      late ClientApi api;
      late Future<wire.ServerChanges> changes;

      setUp(() async {
        final elsewhereHears = StreamController<MadeCall>(sync: true);
        final thereHears = StreamController<MadeCall>(sync: true);
        elsewhereHears.stream.listen((elsewhere = []).add);
        thereHears.stream.listen((there = []).add);
        final first = await fakeRuddr(0, made: elsewhereHears);
        found = await fakeRuddr(0, build: 'found', made: thereHears);
        look = Completer<Uri?>();
        local = LocalServer(
          find: () => look.future,
          fallback: Uri.parse('http://127.0.0.1:${first.port}/'),
        );
        unawaited(local.firstLook());
        api = ClientApi.local(local)..paired = false;
        addTearDown(api.close);
        changes = api.changes();
      });

      test(
        'when the look finds it on another port, and it pairs, '
        'then the call goes there, once, and nothing goes to the first.',
        () async {
          look.complete(Uri.parse('http://127.0.0.1:${found.port}/'));
          await local.firstLook();
          api.paired = true;
          final build = (await changes).build;

          expect(
            (build, there.map((call) => call.path).join(' '), elsewhere.length),
            ('found', '/changes/list', 0),
          );
        },
      );
    },
  );

  group(
    'Given the app\'s client of this machine\'s server, found on the first of three scratch ports, which refuses the machine\'s stream for its token, as before the app pairs (S446),',
    () {
      late LocalServer local;
      late ClientApi api;

      setUp(() async {
        final first = await fakeRuddr(0, refusing: {'machine.watch'});
        final ports = [first.port, ...await freePorts(2)];
        local = (await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.linux,
          environment: const {},
          ports: ports,
        ))!;
        api = ClientApi.local(local);
        addTearDown(api.close);
      });

      group('when the app opens its machine stream and reads it to its end,', () {
        late List<Object> errors;

        setUp(() async {
          errors = [];
          final ended = Completer<void>();
          api.watchMachine().listen(
            (_) {},
            onError: errors.add,
            onDone: ended.complete,
          );
          await ended.future;
        });

        test('then it ends with the server\'s refusal.', () {
          expect(errors, [isA<wire.ServerpodClientUnauthorized>()]);
        });

        test(
          'then the server stays trusted where it was found, as one that answered, never looked for again.',
          () {
            expect(local.trusted, isTrue);
          },
        );
      });
    },
  );

  group(
    'Given the app\'s client of this machine\'s server, found on the first of three scratch ports, which closes the machine\'s stream with an error after its first reading, as a pairing reset revokes it (S446),',
    () {
      late LocalServer local;
      late ClientApi api;

      setUp(() async {
        final first = await fakeRuddr(0, revoking: {'machine.watch'});
        final ports = [first.port, ...await freePorts(2)];
        local = (await foundAsItStarts(
          defined: '',
          platform: TargetPlatform.linux,
          environment: const {},
          ports: ports,
        ))!;
        api = ClientApi.local(local);
        addTearDown(api.close);
      });

      group('when the app opens its machine stream and reads it to its end,', () {
        late List<Object> errors;

        setUp(() async {
          errors = [];
          final ended = Completer<void>();
          api.watchMachine().listen(
            (_) {},
            onError: errors.add,
            onDone: ended.complete,
          );
          await ended.future;
        });

        test('then it ends with the closed connection\'s error.', () {
          expect(errors, [isA<wire.ConnectionClosedException>()]);
        });

        test(
          'then the server stays trusted where it was found, as one that answered, never looked for again.',
          () {
            expect(local.trusted, isTrue);
          },
        );
      });
    },
  );
}
