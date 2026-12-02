@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

/// A session brought in names its agent with `--agent <name>`, by its
/// kind's wire name, and `--codex` still names Codex (S180). All data is
/// synthetic.
void main() {
  late CliHarness cli;
  final help = HelpGoldens();
  final bringInUsage = File(
    'test/goldens/bring_in_usage.txt',
  ).readAsStringSync();

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    'Given a member to bring in from a Codex session, '
    'when its start names the agent with --agent codex, '
    'then it asks for Codex\'s session, as --codex does.',
    () async {
      final result = await cli.run(
        [
          'agent',
          'start',
          'reviewer',
          '--session',
          'scratch-session',
          '--agent',
          'codex',
          '--name',
          'review',
        ],
        replies: ['brought in review, chat 12'],
      );

      expect(result, {
        'code': 0,
        'out': 'brought in review, chat 12\n',
        'err': '',
        'requests': [
          {
            'path': '/team/bringIn',
            'body': {
              'token': 'test-token',
              'role': 'reviewer',
              'name': 'review',
              'sessionId': 'scratch-session',
              'kind': 'codex',
              'stop': false,
            },
          },
        ],
      });
    },
  );

  test(
    'Given a member to bring in from a Claude session, '
    'when its start names the agent with --agent claude, '
    'then it asks for Claude\'s session.',
    () async {
      final result = await cli.run(
        [
          'agent',
          'start',
          'reviewer',
          '--session',
          'scratch-session',
          '--agent',
          'claude',
          '--name',
          'review',
        ],
        replies: ['brought in review, chat 12'],
      );

      expect(result, {
        'code': 0,
        'out': 'brought in review, chat 12\n',
        'err': '',
        'requests': [
          {
            'path': '/team/bringIn',
            'body': {
              'token': 'test-token',
              'role': 'reviewer',
              'name': 'review',
              'sessionId': 'scratch-session',
              'kind': 'claude',
              'stop': false,
            },
          },
        ],
      });
    },
  );

  test(
    'Given a member to bring in, '
    'when its start names an agent no kind has with --agent, '
    'then it is refused with the agents\' names and nothing is asked.',
    () async {
      final result = await cli.run([
        'agent',
        'start',
        'reviewer',
        '--session',
        'scratch-session',
        '--agent',
        'gemini',
        '--name',
        'review',
      ], replies: []);

      expect(result, {
        'code': 1,
        'out':
            'refused: no agent is named gemini: claude or codex or cursor or antigravity\n',
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given a member to bring in, '
    'when its start names the agent with both --agent and --codex, '
    'then the help of agent start is printed with exit code 2.',
    () async {
      final result = await cli.run([
        'agent',
        'start',
        'reviewer',
        '--session',
        'scratch-session',
        '--agent',
        'codex',
        '--codex',
        '--name',
        'review',
      ], replies: []);

      expect(result, {
        'code': 2,
        'out': '',
        'err': help.command('agent', 'start'),
        'requests': [],
      });
    },
  );

  test(
    'Given a member to start with no session, '
    'when its start names an agent with --agent, '
    'then the help of agent start is printed with exit code 2.',
    () async {
      final result = await cli.run([
        'agent',
        'start',
        'reviewer',
        '--agent',
        'codex',
      ], replies: []);

      expect(result, {
        'code': 2,
        'out': '',
        'err': help.command('agent', 'start'),
        'requests': [],
      });
    },
  );

  test(
    'Given a folder\'s sessions to list, '
    'when bring_in names the agent with --agent codex, '
    'then it asks for Codex\'s sessions there.',
    () async {
      final result = await cli.run(
        ['--list', '/scratch', '--agent', 'codex'],
        replies: [<Object?>[]],
        entry: 'bring_in',
      );

      expect(result, {
        'code': 0,
        'out': 'No sessions to bring in.\n',
        'err': '',
        'requests': [
          {
            'path': '/agents/sessions',
            'body': {'kind': 'codex', 'folder': '/scratch'},
          },
        ],
      });
    },
  );

  test(
    'Given a session to bring in, '
    'when bring_in names an agent no kind has with --agent, '
    'then it is refused with the agents\' names and nothing is asked.',
    () async {
      final result = await cli.run(
        ['/scratch', 'session', '--agent', 'gemini'],
        replies: [],
        entry: 'bring_in',
      );

      expect(result, {
        'code': 1,
        'out': '',
        'err':
            'refused (invalid): no agent is named gemini: claude or codex or cursor or antigravity\n',
        'requests': [],
      });
    },
  );

  test(
    'Given a session to bring in, '
    'when bring_in names the agent with both --agent and --codex, '
    'then its usage is printed with exit code 2.',
    () async {
      final result = await cli.run(
        ['/scratch', 'session', '--agent', 'codex', '--codex'],
        replies: [],
        entry: 'bring_in',
      );

      expect(result, {
        'code': 2,
        'out': '',
        'err': bringInUsage,
        'requests': [],
      });
    },
  );
}
