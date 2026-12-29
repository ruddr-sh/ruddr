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

  test(
    'Given a designer in its folder, '
    'when page shot kit is called with the states #strip-built, #strip-gone and #rows-dark, each with its capture, the server having no state gone, '
    'then it prints a line for each in that order, why gone was refused on its own, and exits 1.',
    () async {
      final result = await cli.run(
        [
          ...['page', 'shot', 'kit'],
          ...['#strip-built', 'strip.png'],
          ...['#strip-gone', 'gone.png'],
          ...['#rows-dark', 'rows.png'],
        ],
        replies: List.filled(3, 'taken'),
        refusing: (body) => body['address'] == '#strip-gone'
            ? '#strip-gone: its section strip has no state gone'
            : null,
        workingDirectory: folder.path,
      );

      expect(
        [result['out'], result['code']],
        [
          'taken\n'
              'refused: #strip-gone: its section strip has no state gone\n'
              'taken\n',
          1,
        ],
      );
    },
  );

  test(
    'Given a designer in its folder, '
    'when page shot kit is called with two states, each with its capture, '
    'then it asks the server for each at its own capture\'s absolute path.',
    () async {
      final result = await cli.run(
        [
          ...['page', 'shot', 'kit'],
          ...['#strip-built', 'strip.png'],
          ...['#rows-dark', 'rows.png'],
        ],
        replies: ['taken', 'taken'],
        workingDirectory: folder.path,
      );

      expect(
        _asked(result),
        unorderedEquals([
          ('#strip-built', '${folder.path}/strip.png', null),
          ('#rows-dark', '${folder.path}/rows.png', null),
        ]),
      );
    },
  );

  test(
    'Given a designer in its folder, '
    'when page shot kit is called with two states at one capture and --out shots, '
    'then each goes to shots, a folder, under its own state\'s name.',
    () async {
      final result = await cli.run(
        [
          ...['page', 'shot', 'kit'],
          ...['#strip-one', 'strip.png'],
          ...['#strip-two', 'strip.png'],
          ...['--out', 'shots'],
        ],
        replies: ['taken', 'taken'],
        workingDirectory: folder.path,
      );

      final capture = '${folder.path}/strip.png';
      expect(
        _asked(result),
        unorderedEquals([
          ('#strip-one', capture, '${folder.path}/shots/strip-one.png'),
          ('#strip-two', capture, '${folder.path}/shots/strip-two.png'),
        ]),
      );
    },
  );

  test(
    'Given a designer in its folder, '
    'when page shot kit is called with two states at one capture and no --out, '
    'then it is refused, naming both, and the server is asked for none.',
    () async {
      final result = await cli.run(
        [
          ...['page', 'shot', 'kit'],
          ...['#strip-one', 'strip.png'],
          ...['#strip-two', 'strip.png'],
        ],
        replies: const [],
        workingDirectory: folder.path,
      );

      expect(
        [result['out'], result['requests']],
        [
          'refused: #strip-one and #strip-two are both shot at '
              '${folder.path}/strip.png, so one would replace the other: name '
              'a folder with --out\n',
          isEmpty,
        ],
      );
    },
  );

  test(
    'Given a designer in its folder, '
    'when page shot kit is called with a state at strip.png, another at ./strip.png and no --out, '
    'then it is refused, as both are one capture, and the server is asked for none.',
    () async {
      final result = await cli.run(
        [
          ...['page', 'shot', 'kit'],
          ...['#strip-one', 'strip.png'],
          ...['#strip-two', './strip.png'],
        ],
        replies: const [],
        workingDirectory: folder.path,
      );

      expect(
        [result['out'], result['requests']],
        [
          startsWith('refused: #strip-one and #strip-two are both shot at '),
          isEmpty,
        ],
      );
    },
  );

  test(
    'Given a designer in its folder, '
    'when page shot kit is called with two states and --out strip.shot.png, '
    'then it is refused, as --out names a folder then, and the server is asked for none.',
    () async {
      final result = await cli.run(
        [
          ...['page', 'shot', 'kit'],
          ...['#strip-one', 'one.png'],
          ...['#strip-two', 'two.png'],
          ...['--out', 'strip.shot.png'],
        ],
        replies: const [],
        workingDirectory: folder.path,
      );

      expect(
        [result['out'], result['requests']],
        ['refused: with several states, --out names a folder\n', isEmpty],
      );
    },
  );
}

/// The state, the capture and the shot's place of each request [result]
/// holds.
List<(Object?, Object?, Object?)> _asked(Map<String, Object?> result) => [
  for (final request in result['requests']! as List)
    if ((request as Map)['body'] case final Map body)
      (body['address'], body['capture'], body['out']),
];
