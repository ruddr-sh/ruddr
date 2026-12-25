import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

import 'support/free_ports.dart';

/// The ports the tests name before anything binds them (L648): one from the
/// system's own range was once taken by another program before its test
/// bound it ("Address already in use").
void main() {
  group(
    'Given a hundred binds of port 0, each closed before the next, as other programs on the machine make,',
    () {
      late Future<List<int>> Function() binds;

      setUp(() {
        binds = () async {
          final given = <int>[];
          for (var bind = 0; bind < 100; bind++) {
            final socket = await ServerSocket.bind(
              InternetAddress.loopbackIPv4,
              0,
            );
            given.add(socket.port);
            await socket.close();
          }
          return given;
        };
      });

      group('when a hundred ports are named meanwhile,', () {
        late List<int> given;
        late List<int> named;

        setUp(() async {
          (given, named) = await (binds(), freePorts(100)).wait;
        });

        test('then each stands below every port the system gave.', () {
          given.sort();

          expect(named, everyElement(lessThan(given.first)));
        });

        test('then they are a hundred different ports.', () {
          expect(named.toSet(), hasLength(100));
        });
      });
    },
  );

  group(
    'Given another process that has named a hundred ports, and still runs,',
    () {
      late Set<int> others;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('free-ports.');
        addTearDown(() => folder.delete(recursive: true));
        final library = File('test/support/free_ports.dart').absolute.uri;
        final program = File('${folder.path}/names_ports.dart');
        await program.writeAsString('''
import 'dart:convert';
import 'dart:io';

import '$library';

Future<void> main() async {
  print(jsonEncode(await freePorts(100)));
  await stdin.drain<void>();
  exit(0);
}
''');
        final other = await Process.start(Platform.resolvedExecutable, [
          program.path,
        ]);
        addTearDown(() async {
          await other.stdin.close();
          await other.exitCode.timeout(const Duration(seconds: 10));
        });
        final said = await other.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first
            .timeout(const Duration(seconds: 30));
        others = {...(jsonDecode(said) as List<Object?>).cast<int>()};
      });

      test('when two isolates of this one each name a hundred at once, '
          'then the three hundred are different ports.', () async {
        final (first, second) = await (
          Isolate.run(() => freePorts(100)),
          Isolate.run(() => freePorts(100)),
        ).wait;

        expect({...others, ...first, ...second}, hasLength(300));
      });
    },
  );

  test(
    'Given a program listening on the port after one that was named, '
    'when three more are named, '
    'then that program\'s is none of them.',
    () async {
      final [port] = await freePorts(1);
      final program = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        port + 1,
      );
      addTearDown(program.close);

      final named = await freePorts(3);

      expect(named, isNot(contains(program.port)));
    },
  );
}
