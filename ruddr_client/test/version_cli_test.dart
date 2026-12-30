@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

/// `ruddr --version` (S952): the version of the Ruddr installed on this
/// machine, which its data folder keeps with the server's changes. The data
/// folder is a scratch one.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    'Given Ruddr 0.10.0 installed, over 0.9.2, '
    'when `ruddr --version` runs, '
    'then it prints "ruddr 0.10.0", with exit code 0.',
    () async {
      final data = await Directory.systemTemp.createTemp('data.');
      addTearDown(() => data.delete(recursive: true));
      final config = await Directory(
        '${data.path}/ruddr/config',
      ).create(recursive: true);
      await File('${config.path}/changes.json').writeAsString(
        '{"build": "4b1d", "buildNumber": 812, "changes": ['
        '{"text": "Before it", "version": "0.9.2"}, '
        '{"text": "In it", "version": "0.10.0"}]}\n',
      );

      final result = await cli.run(
        ['--version'],
        replies: [],
        dataHome: data.path,
      );

      expect(result, {
        'code': 0,
        'out': 'ruddr 0.10.0\n',
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given no Ruddr installed on this machine, '
    'when `ruddr --version` runs, '
    'then it says that Ruddr isn\'t installed here, with exit code 0.',
    () async {
      final data = await Directory.systemTemp.createTemp('data.');
      addTearDown(() => data.delete(recursive: true));

      final result = await cli.run(
        ['--version'],
        replies: [],
        dataHome: data.path,
      );

      expect(result, {
        'code': 0,
        'out': 'ruddr has no version: Ruddr isn\'t installed here.\n',
        'err': '',
        'requests': [],
      });
    },
  );
}
