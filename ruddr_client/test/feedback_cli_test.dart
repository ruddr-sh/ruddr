@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

/// `ruddr feedback` (S652): each command's request and what it prints,
/// against a fake server, with no RUDDR_TOKEN, as in a nightly step. All
/// data is synthetic.
void main() {
  late CliHarness cli;
  final help = HelpGoldens();

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    'Given a server with two reports, when feedback ls runs with no RUDDR_TOKEN, '
    'then its request asks for them all, with no bearer, and their lines are printed.',
    () async {
      final result = await cli.run(
        ['feedback', 'ls'],
        replies: ['A synthetic report.\nAnother one.'],
        token: null,
        bearers: true,
      );

      expect(result, {
        'code': 0,
        'out': 'A synthetic report.\nAnother one.\n',
        'err': '',
        'requests': [
          {
            'path': '/reportedAnswers/list',
            'body': {'onlyNew': false},
          },
        ],
        'bearers': [null],
      });
    },
  );

  test(
    'Given a server with no new report, when feedback ls --new runs, '
    'then its request asks for the new ones, and nothing at all is printed, with exit code 0.',
    () async {
      final result = await cli.run(
        ['feedback', 'ls', '--new'],
        replies: [''],
        token: null,
      );

      expect(result, {
        'code': 0,
        'out': '',
        'err': '',
        'requests': [
          {
            'path': '/reportedAnswers/list',
            'body': {'onlyNew': true},
          },
        ],
      });
    },
  );

  test(
    'Given a report 00000000-0000-4000-8000-000000000001, when feedback show runs with its id, '
    'then its request names it, and the report is printed.',
    () async {
      final result = await cli.run(
        ['feedback', 'show', '00000000-0000-4000-8000-000000000001'],
        replies: ['A synthetic report.\n> Whole.'],
        token: null,
      );

      expect(result, {
        'code': 0,
        'out': 'A synthetic report.\n> Whole.\n',
        'err': '',
        'requests': [
          {
            'path': '/reportedAnswers/show',
            'body': {'id': '00000000-0000-4000-8000-000000000001'},
          },
        ],
      });
    },
  );

  test(
    'Given a report 00000000-0000-4000-8000-000000000001, when feedback remove runs with its id, '
    'then its request names it, and its line is printed.',
    () async {
      final result = await cli.run(
        ['feedback', 'remove', '00000000-0000-4000-8000-000000000001'],
        replies: ['00000000-0000-4000-8000-000000000001 · removed'],
        token: null,
      );

      expect(result, {
        'code': 0,
        'out': '00000000-0000-4000-8000-000000000001 · removed\n',
        'err': '',
        'requests': [
          {
            'path': '/reportedAnswers/remove',
            'body': {'id': '00000000-0000-4000-8000-000000000001'},
          },
        ],
      });
    },
  );

  test(
    'Given a server that refuses the reports, when feedback ls --new runs, '
    'then its refusal is printed, with exit code 1.',
    () async {
      final result = await cli.run(
        ['feedback', 'ls', '--new'],
        replies: [
          {
            '__className__': 'AgentException',
            'kind': 'unauthorized',
            'message': 'Synthetic refusal.',
          },
        ],
        status: 500,
        token: null,
      );

      expect(
        (result['code'], result['out']),
        (1, 'refused: Synthetic refusal.\n'),
      );
    },
  );

  test(
    'Given the feedback group, when `ruddr feedback --help` runs, '
    'then its intro and its commands in full are printed, with exit code 0.',
    () async {
      final result = await cli.run(['feedback', '--help'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.group('feedback'),
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given feedback, which an admin alone can call, when `ruddr --help` runs, '
    'then no line of the list every agent reads names it.',
    () async {
      final result = await cli.run(['--help'], replies: []);

      expect(
        [
          for (final line in (result['out']! as String).split('\n'))
            if (line.contains('feedback')) line,
        ],
        isEmpty,
      );
    },
  );
}
