import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:test/test.dart';

import 'support/fake_servers.dart';

/// Where the server on this machine keeps its data and the port it serves
/// on (S137): its data folder by each system's rule, and its address, as
/// the agents' CLI reaches it. Each folder is a scratch one; the owner's
/// own is never read.
void main() {
  group('Given a home at /home/me on Linux,', () {
    test(
      'when the installed server\'s data folder is asked with XDG_DATA_HOME at /data/me, '
      'then it is ruddr there.',
      () {
        final folder = installedDataFolder({
          'HOME': '/home/me',
          'XDG_DATA_HOME': '/data/me',
        }, macOS: false);

        expect(folder, '/data/me/ruddr');
      },
    );

    test(
      'when the installed server\'s data folder is asked with no XDG_DATA_HOME, '
      'then it is ruddr in the home\'s .local/share.',
      () {
        final folder = installedDataFolder({'HOME': '/home/me'}, macOS: false);

        expect(folder, '/home/me/.local/share/ruddr');
      },
    );

    test(
      'when the installed server\'s data folder is asked with XDG_DATA_HOME a relative data/me, '
      'then it is ruddr in the home\'s .local/share, as XDG takes no relative path.',
      () {
        final folder = installedDataFolder({
          'HOME': '/home/me',
          'XDG_DATA_HOME': 'data/me',
        }, macOS: false);

        expect(folder, '/home/me/.local/share/ruddr');
      },
    );
  });

  test(
    'Given a home at /Users/me on macOS, with XDG_DATA_HOME at /data/me, '
    'when the installed server\'s data folder is asked, '
    'then it is Ruddr in the home\'s Library/Application Support.',
    () {
      final folder = installedDataFolder({
        'HOME': '/Users/me',
        'XDG_DATA_HOME': '/data/me',
      }, macOS: true);

      expect(folder, '/Users/me/Library/Application Support/Ruddr');
    },
  );

  test(
    'Given no home and no XDG_DATA_HOME on Linux, '
    'when the installed server\'s data folder is asked, '
    'then there is none.',
    () {
      final folder = installedDataFolder(const {}, macOS: false);

      expect(folder, isNull);
    },
  );

  group('Given a scratch XDG_DATA_HOME whose ruddr folder holds port 8741,', () {
    late String dataHome;

    setUp(() async {
      dataHome = (await Directory.systemTemp.createTemp('data.')).path;
      addTearDown(() => Directory(dataHome).delete(recursive: true));
      await Directory('$dataHome/ruddr').create();
      await File('$dataHome/ruddr/port').writeAsString('8741\n');
    });

    test(
      'when the server\'s address is asked with no RUDDR_SERVER, '
      'then it is localhost at 8741.',
      () {
        final address = localServerAddress({
          'HOME': '/home/me',
          'XDG_DATA_HOME': dataHome,
        }, macOS: false);

        expect(address, 'http://localhost:8741/');
      },
    );

    test(
      'when Ruddr\'s local server is found, '
      'then it is localhost at 8741.',
      () async {
        final found = await findLocalServer(
          {'HOME': '/home/me', 'XDG_DATA_HOME': dataHome},
          macOS: false,
          ports: await freePorts(3),
        );

        expect(found, Uri.parse('http://localhost:8741/'));
      },
    );

    test(
      'when Ruddr\'s local server is found without reading the folder, as on Windows, '
      'then there is none, as nothing answers on the ports.',
      () async {
        final found = await findLocalServer(
          {'HOME': '/home/me', 'XDG_DATA_HOME': dataHome},
          readsFolder: false,
          macOS: false,
          ports: await freePorts(3),
        );

        expect(found, isNull);
      },
    );

    test(
      'when the server\'s address is asked with RUDDR_SERVER naming http://127.0.0.1:9100, '
      'then it is RUDDR_SERVER\'s, ending in a slash.',
      () {
        final address = localServerAddress({
          'HOME': '/home/me',
          'XDG_DATA_HOME': dataHome,
          'RUDDR_SERVER': 'http://127.0.0.1:9100',
        }, macOS: false);

        expect(address, 'http://127.0.0.1:9100/');
      },
    );
  });

  group('Given a scratch XDG_DATA_HOME with no port in its ruddr folder,', () {
    late String dataHome;

    setUp(() async {
      dataHome = (await Directory.systemTemp.createTemp('data.')).path;
      addTearDown(() => Directory(dataHome).delete(recursive: true));
    });

    test(
      'when the server\'s address is asked with no RUDDR_SERVER, '
      'then it is localhost at 8740.',
      () {
        final address = localServerAddress({
          'HOME': '/home/me',
          'XDG_DATA_HOME': dataHome,
        }, macOS: false);

        expect(address, 'http://localhost:8740/');
      },
    );
  });

  group(
    'Given a scratch XDG_DATA_HOME whose ruddr folder\'s port file holds "starting",',
    () {
      late String dataHome;

      setUp(() async {
        dataHome = (await Directory.systemTemp.createTemp('data.')).path;
        addTearDown(() => Directory(dataHome).delete(recursive: true));
        await Directory('$dataHome/ruddr').create();
        await File('$dataHome/ruddr/port').writeAsString('starting\n');
      });

      test(
        'when the server\'s address is asked with no RUDDR_SERVER, '
        'then it is localhost at 8740.',
        () {
          final address = localServerAddress({
            'HOME': '/home/me',
            'XDG_DATA_HOME': dataHome,
          }, macOS: false);

          expect(address, 'http://localhost:8740/');
        },
      );
    },
  );

  group(
    'Given three scratch ports and no data folder, a server on the first that answers every call with its own name, weather, Ruddr\'s on the second, and nothing on the third,',
    () {
      late List<int> ports;

      setUp(() async {
        final weather = await otherServer(0, name: 'weather');
        final ruddr = await fakeRuddr(0);
        ports = [weather.port, ruddr.server.port, ...await freePorts(1)];
      });

      test(
        'when Ruddr\'s local server is found, '
        'then it is localhost at the second.',
        () async {
          final found = await findLocalServer(
            const {},
            macOS: false,
            ports: ports,
          );

          expect(found, Uri.parse('http://localhost:${ports[1]}/'));
        },
      );
    },
  );

  group(
    'Given three scratch ports and no data folder, Ruddr\'s server on the first, answering only once the second has, Ruddr\'s on the second, and nothing on the third,',
    () {
      late List<int> ports;

      setUp(() async {
        final second = await fakeRuddr(0);
        final first = await fakeRuddr(0, answersAfter: () => second.identified);
        ports = [
          first.server.port,
          second.server.port,
          ...await freePorts(1),
        ];
      });

      test(
        'when Ruddr\'s local server is found, '
        'then it is localhost at the first, as the ports go in their order.',
        () async {
          final found = await findLocalServer(
            const {},
            macOS: false,
            ports: ports,
          );

          expect(found, Uri.parse('http://localhost:${ports[0]}/'));
        },
      );
    },
  );

  group(
    'Given three scratch ports and no data folder, nothing on the first and the third, and Ruddr\'s server on the second, so busy that an ask which waits 2 s gives up before it answers,',
    () {
      late List<int> ports;

      setUp(() async {
        final busy = await busyRuddr();
        final [first, third] = await freePorts(2);
        ports = [first, busy.port, third];
      });

      test(
        'when Ruddr\'s local server is found, '
        'then it is localhost at the second (S942).',
        () async {
          final found = await findLocalServer(
            const {},
            macOS: false,
            ports: ports,
          );

          expect(found, Uri.parse('http://localhost:${ports[1]}/'));
        },
      );
    },
  );

  group(
    'Given two scratch ports and no data folder, a server on the first that takes each call and never answers, and Ruddr\'s on the second,',
    () {
      late List<int> ports;

      setUp(() async {
        final silent = await fakeRuddr(
          0,
          answersAfter: () => Completer<void>().future,
        );
        final ruddrs = await fakeRuddr(0);
        ports = [silent.server.port, ruddrs.server.port];
      });

      test(
        'when Ruddr\'s local server is looked for within an hour, '
        'then it is localhost at the second, with no wait for the first\'s hour (S942).',
        () async {
          final found = await findLocalServer(
            const {},
            macOS: false,
            ports: ports,
            within: const Duration(hours: 1),
          );

          expect(found, Uri.parse('http://localhost:${ports[1]}/'));
        },
      );
    },
  );

  group(
    'Given three scratch ports with nothing on them, and no data folder,',
    () {
      late List<int> ports;

      setUp(() async {
        ports = await freePorts(3);
      });

      test(
        'when Ruddr\'s local server is found, '
        'then there is none.',
        () async {
          final found = await findLocalServer(
            const {},
            macOS: false,
            ports: ports,
          );

          expect(found, isNull);
        },
      );
    },
  );

  group(
    "Given a phone's ways into its PC, the Wi-Fi's then the tailnet's, looked for with a minute's wait ahead, and the tailnet's answering first,",
    () {
      final wifi = Uri.parse('https://192.168.1.23:8744/');
      final tailnet = Uri.parse('https://100.101.102.103:8744/');
      late Map<Uri, Completer<bool>> answering;
      late Future<Uri?> look;

      setUp(() async {
        answering = {wifi: Completer(), tailnet: Completer()};
        look = firstAnswering(
          [wifi, tailnet],
          ahead: const Duration(minutes: 1),
          answers: (address, {within = findWithin}) =>
              answering[address]!.future,
        );
        answering[tailnet]!.complete(true);
        await pumpEventQueue();
      });

      test(
        "when the Wi-Fi's answers after it, within the wait ahead, "
        "then the look takes the Wi-Fi's (A315).",
        () async {
          answering[wifi]!.complete(true);

          expect(await look, wifi);
        },
      );
    },
  );
}
