@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

// `page shot` (L305): a state of a page's drawing at a capture's size and
// theme, its page named by its topic or by its file, each path the agent
// gives made absolute from its folder, for the server to draw it. All data
// is synthetic.
void main() {
  late CliHarness cli;
  late Directory folder;

  setUpAll(() async {
    cli = await CliHarness.build();
    folder = await Directory.systemTemp.createTemp('designer.');
  });

  tearDownAll(() async {
    await folder.delete(recursive: true);
    await cli.close();
  });

  test(
    'Given a designer in its folder, '
    'when page shot kit #strip-built captures/strip.png is called, '
    'then it asks the server for the kit topic\'s state at the capture\'s absolute path.',
    () async {
      final result = await cli.run(
        ['page', 'shot', 'kit', '#strip-built', 'captures/strip.png'],
        replies: ['${folder.path}/captures/strip.shot.png · #strip-built'],
        workingDirectory: folder.path,
      );

      expect(result['requests'], [
        {
          'path': '/pages/shot',
          'body': {
            'token': 'test-token',
            'address': '#strip-built',
            'capture': '${folder.path}/captures/strip.png',
            'topic': 'kit',
            'file': null,
            'on': null,
            'out': null,
          },
        },
      ]);
    },
  );

  test(
    'Given a designer in its folder, '
    'when page shot design/kit/index.html #rows-dark captures/rows.png --on .lrow --out shots/rows.png is called, '
    'then it asks the server for that file\'s state, the element and the shot\'s absolute path.',
    () async {
      final result = await cli.run(
        [
          'page',
          'shot',
          'design/kit/index.html',
          '#rows-dark',
          'captures/rows.png',
          '--on',
          '.lrow',
          '--out',
          'shots/rows.png',
        ],
        replies: ['${folder.path}/shots/rows.png · #rows-dark'],
        workingDirectory: folder.path,
      );

      expect(result['requests'], [
        {
          'path': '/pages/shot',
          'body': {
            'token': 'test-token',
            'address': '#rows-dark',
            'capture': '${folder.path}/captures/rows.png',
            'topic': null,
            'file': '${folder.path}/design/kit/index.html',
            'on': '.lrow',
            'out': '${folder.path}/shots/rows.png',
          },
        },
      ]);
    },
  );
}
