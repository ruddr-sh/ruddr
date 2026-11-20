import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:test/test.dart';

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
}
