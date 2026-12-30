@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

// `ruddr chat` and `ruddr project`, your housekeeping on your ask (S358):
// each command's request and printed line, against a fake server. All data
// is synthetic.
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
    'Given the chats, when chat ls is called, '
    'then its request carries the token alone and the server\'s lines are printed.',
    () async {
      final result = await cli.run(
        ['chat', 'ls'],
        replies: [
          'chat 12 · Payments · ruddr · idle · 2026-12-06 09:14\n'
              'chat 9 · Old work · ruddr · archived · 2026-12-01 17:02',
        ],
      );

      expect(result, {
        'code': 0,
        'out':
            'chat 12 · Payments · ruddr · idle · 2026-12-06 09:14\n'
            'chat 9 · Old work · ruddr · archived · 2026-12-01 17:02\n',
        'err': '',
        'requests': [
          {
            'path': '/chats/listByAgent',
            'body': {'token': 'test-token'},
          },
        ],
      });
    },
  );

  test(
    'Given a name piped in, when chat rename names no chat, '
    'then its request carries no chat and the name, and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['chat', 'rename'],
        replies: ['chat 12 · renamed'],
        input: 'Payments\n',
      );

      expect(result, {
        'code': 0,
        'out': 'chat 12 · renamed\n',
        'err': '',
        'requests': [
          {
            'path': '/chats/renameByAgent',
            'body': {'token': 'test-token', 'chat': null, 'name': 'Payments'},
          },
        ],
      });
    },
  );

  test(
    'Given a name piped in, when chat rename names two chats, '
    'then the help of chat rename is printed with exit code 2 and nothing is sent.',
    () async {
      final result = await cli.run(
        ['chat', 'rename', 'reviewer', 'chat:12'],
        replies: [],
        input: 'Payments\n',
      );

      expect(result, {
        'code': 2,
        'out': '',
        'err': help.command('chat', 'rename'),
        'requests': [],
      });
    },
  );

  test(
    'Given the member reviewer, when chat archive names it, '
    'then its request carries reviewer and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['chat', 'archive', 'reviewer'],
        replies: ['chat 13 · archived'],
      );

      expect(result, {
        'code': 0,
        'out': 'chat 13 · archived\n',
        'err': '',
        'requests': [
          {
            'path': '/chats/archiveByAgent',
            'body': {'token': 'test-token', 'chat': 'reviewer'},
          },
        ],
      });
    },
  );

  test(
    'Given chat 12, when chat delete names it by its number, '
    'then its request carries chat:12 and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['chat', 'delete', 'chat:12'],
        replies: ['chat 12 · deleted with chats 13, 14'],
      );

      expect(result, {
        'code': 0,
        'out': 'chat 12 · deleted with chats 13, 14\n',
        'err': '',
        'requests': [
          {
            'path': '/chats/deleteByAgent',
            'body': {'token': 'test-token', 'chat': 'chat:12'},
          },
        ],
      });
    },
  );

  test(
    'Given the caller\'s coordinator, when chat delete names it and is refused, '
    'then the server\'s refusal is printed with exit code 1.',
    () async {
      final result = await cli.run(
        ['chat', 'delete', 'coordinator'],
        replies: [
          {
            '__className__': 'AgentException',
            'kind': 'invalid',
            'message':
                'that\'s your coordinator\'s chat, and yours with it: the '
                'owner deletes it from the chat\'s menu',
          },
        ],
        status: 500,
      );

      expect(result, {
        'code': 1,
        'out':
            'refused: that\'s your coordinator\'s chat, and yours with it: '
            'the owner deletes it from the chat\'s menu\n',
        'err': '',
        'requests': [
          {
            'path': '/chats/deleteByAgent',
            'body': {'token': 'test-token', 'chat': 'coordinator'},
          },
        ],
      });
    },
  );

  test(
    'Given no chat, when chat delete is called, '
    'then the help of chat delete is printed with exit code 2 and nothing is sent.',
    () async {
      final result = await cli.run(['chat', 'delete'], replies: []);

      expect(result, {
        'code': 2,
        'out': '',
        'err': help.command('chat', 'delete'),
        'requests': [],
      });
    },
  );

  test(
    'Given a folder and no name piped in, when project new names the folder, '
    'then its request carries the folder and an empty name, and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['project', 'new', '/work/ledger'],
        replies: ['project 4 · made'],
      );

      expect(result, {
        'code': 0,
        'out': 'project 4 · made\n',
        'err': '',
        'requests': [
          {
            'path': '/projects/makeByAgent',
            'body': {
              'token': 'test-token',
              'folder': '/work/ledger',
              'name': '',
            },
          },
        ],
      });
    },
  );

  test(
    'Given a name piped in, when project rename names the project, '
    'then its request carries both and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['project', 'rename', 'payments'],
        replies: ['project 3 · renaming'],
        input: 'ledger\n',
      );

      expect(result, {
        'code': 0,
        'out': 'project 3 · renaming\n',
        'err': '',
        'requests': [
          {
            'path': '/projects/renameByAgent',
            'body': {
              'token': 'test-token',
              'project': 'payments',
              'name': 'ledger',
            },
          },
        ],
      });
    },
  );

  test(
    'Given a colour, when project colour names the project, '
    'then its request carries both and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['project', 'colour', 'payments', '#2f6fcf'],
        replies: ['project 3 · recoloured'],
      );

      expect(result, {
        'code': 0,
        'out': 'project 3 · recoloured\n',
        'err': '',
        'requests': [
          {
            'path': '/projects/colourByAgent',
            'body': {
              'token': 'test-token',
              'project': 'payments',
              'colour': '#2f6fcf',
            },
          },
        ],
      });
    },
  );

  test(
    'Given a project you\'re done with, when project archive names it, '
    'then its request carries it and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['project', 'archive', 'payments'],
        replies: ['project 3 · archived'],
      );

      expect(result, {
        'code': 0,
        'out': 'project 3 · archived\n',
        'err': '',
        'requests': [
          {
            'path': '/projects/archiveByAgent',
            'body': {'token': 'test-token', 'project': 'payments'},
          },
        ],
      });
    },
  );

  test(
    'Given a project you\'re done with, when project reopen names it, '
    'then its request carries it and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['project', 'reopen', 'payments'],
        replies: ['project 3 · reopened'],
      );

      expect(result, {
        'code': 0,
        'out': 'project 3 · reopened\n',
        'err': '',
        'requests': [
          {
            'path': '/projects/reopenByAgent',
            'body': {'token': 'test-token', 'project': 'payments'},
          },
        ],
      });
    },
  );

  test(
    'Given a project you\'re done with, when project delete names it, '
    'then its request carries it and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['project', 'delete', 'payments'],
        replies: ['project 3 · deleted'],
      );

      expect(result, {
        'code': 0,
        'out': 'project 3 · deleted\n',
        'err': '',
        'requests': [
          {
            'path': '/projects/deleteByAgent',
            'body': {'token': 'test-token', 'project': 'payments'},
          },
        ],
      });
    },
  );

  test(
    'Given a note piped in, when project note names the project, '
    'then its request carries both and the server\'s line is printed.',
    () async {
      final result = await cli.run(
        ['project', 'note', 'payments'],
        replies: ['project 3 · note written'],
        input: 'Release checklist\nTag the build.\n',
      );

      expect(result, {
        'code': 0,
        'out': 'project 3 · note written\n',
        'err': '',
        'requests': [
          {
            'path': '/projects/noteByAgent',
            'body': {
              'token': 'test-token',
              'project': 'payments',
              'markdown': 'Release checklist\nTag the build.',
            },
          },
        ],
      });
    },
  );

  test(
    'Given the chat group, when `ruddr chat --help` runs, '
    'then its intro and its commands in full are printed, with exit code 0.',
    () async {
      final result = await cli.run(['chat', '--help'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.group('chat'),
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given the project group, when `ruddr project --help` runs, '
    'then its intro and its commands in full are printed, with exit code 0.',
    () async {
      final result = await cli.run(['project', '--help'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.group('project'),
        'err': '',
        'requests': [],
      });
    },
  );
}
