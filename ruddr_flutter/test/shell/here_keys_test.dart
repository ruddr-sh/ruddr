import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/here_keys.dart';

import '../support/wsl.dart';

/// How a desktop's app reads the key by which its computer's server knows the
/// account it runs in (S956): as your files are read, on Windows in its Linux,
/// which no other account of Windows has.
void main() {
  test(
    'Given Ruddr installed on a Linux PC, its server\'s key "here-1" in its data folder, '
    'when the app reads the key, '
    'then it has "here-1".',
    () async {
      final data = await Directory.systemTemp.createTemp('ruddr-data');
      addTearDown(() => data.delete(recursive: true));
      final file = File('${data.path}/ruddr/here.key');
      await file.create(recursive: true);
      await file.writeAsString('here-1\n');

      final keys = await _allOf(
        hereKeysHere({
          'HOME': '/home/mia',
          'XDG_DATA_HOME': data.path,
        }, macOS: false),
      );

      expect(keys, ['here-1']);
    },
  );

  test('Given a server from before the key, or none, on a Linux PC, '
      'when the app reads the key, '
      'then it has none.', () async {
    final data = await Directory.systemTemp.createTemp('ruddr-data');
    addTearDown(() => data.delete(recursive: true));

    final keys = await _allOf(
      hereKeysHere({
        'HOME': '/home/mia',
        'XDG_DATA_HOME': data.path,
      }, macOS: false),
    );

    expect(keys, isEmpty);
  });

  test(
    'Given Ruddr installed on a Linux PC, its server\'s key in a file this account can\'t read, '
    'when the app reads the key, '
    'then it has none.',
    () async {
      final data = await Directory.systemTemp.createTemp('ruddr-data');
      addTearDown(() => data.delete(recursive: true));
      final file = File('${data.path}/ruddr/here.key');
      await file.create(recursive: true);
      await file.writeAsString('here-1\n');
      await Process.run('chmod', ['000', file.path]);

      final keys = await _allOf(
        hereKeysHere({
          'HOME': '/home/mia',
          'XDG_DATA_HOME': data.path,
        }, macOS: false),
      );

      expect(keys, isEmpty);
    },
  );

  group(
    'Given a Windows PC whose Linux runs Ubuntu and Debian, its server last in Debian,',
    () {
      late FakeWsl wsl;

      setUp(() => wsl = FakeWsl(running: {'Ubuntu', 'Debian'}));

      test('when the app reads the key, "here-1" in Debian and none in Ubuntu, '
          'then it has "here-1", asked of Debian first.', () async {
        wsl.answer = (_) => switch (wsl.execs.last.distro) {
          'Debian' => (code: 0, out: 'here-1\n', err: ''),
          _ => (code: 1, out: '', err: 'cat: no such file'),
        };

        final keys = await _allOf(
          hereKeysInWsl(wsl, named: () async => 'Debian'),
        );

        expect(
          [keys, wsl.execs.map((ran) => ran.distro)],
          [
            ['here-1'],
            ['Debian', 'Ubuntu'],
          ],
        );
      });

      test('when the app reads the key, and Debian runs out of its time, '
          'then it has the one in Ubuntu.', () async {
        wsl.answer = (_) => switch (wsl.execs.last.distro) {
          'Debian' => null,
          _ => (code: 0, out: 'here-2\n', err: ''),
        };

        final keys = await _allOf(
          hereKeysInWsl(wsl, named: () async => 'Debian'),
        );

        expect(keys, ['here-2']);
      });
    },
  );

  test('Given a Windows PC whose Linux is off, '
      'when the app reads the key, '
      'then it has none, and nothing is started for it.', () async {
    final wsl = FakeWsl();

    final keys = await _allOf(hereKeysInWsl(wsl, named: () async => 'Debian'));

    expect([keys, wsl.starts, wsl.execs], [isEmpty, isEmpty, isEmpty]);
  });

  test('Given a Windows PC whose Linux doesn\'t answer, '
      'when the app reads the key, '
      'then it has none.', () async {
    final wsl = FakeWsl(running: {'Ubuntu'})..silent = true;

    final keys = await _allOf(hereKeysInWsl(wsl, named: () async => null));

    expect(keys, isEmpty);
  });
}

/// Every key [keys] reads, one place after another, as an app whose claim is
/// refused with each does.
Future<List<String>> _allOf(HereKeys keys) async => [
  for (final read in await keys()) ?await read(),
];
