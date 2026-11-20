@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

// The agents' CLI finds the server on this machine by the port it wrote in
// its data folder (S137), with no RUDDR_SERVER. All data is synthetic, and
// the data folder a scratch one.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  group(
    'Given a scratch XDG_DATA_HOME whose ruddr/port names the port the server serves on, and no RUDDR_SERVER,',
    () {
      late String dataHome;

      setUp(() async {
        dataHome = (await Directory.systemTemp.createTemp('data.')).path;
        addTearDown(() => Directory(dataHome).delete(recursive: true));
      });

      test(
        'when agent ls is called, '
        'then it reaches the server at that port and prints its answer.',
        () async {
          final result = await cli.run(
            ['agent', 'ls'],
            replies: [[]],
            dataHome: dataHome,
          );

          expect(result, {
            'code': 0,
            'out': 'no members\n',
            'err': '',
            'requests': [
              {
                'path': '/team/list',
                'body': {'token': 'test-token'},
              },
            ],
          });
        },
      );
    },
  );
}
