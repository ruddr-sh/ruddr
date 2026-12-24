@Timeout(Duration(minutes: 3))
library;

import 'package:ruddr_client/src/cli/command.dart';
import 'package:ruddr_client/src/cli/runner.dart';
import 'package:ruddr_client/src/cli/usage.dart';
import 'package:test/test.dart';

import 'support/cli_harness.dart';
import 'support/help_goldens.dart';

/// `ruddr`'s help by form (S122, SPEC §20): `ruddr --help` a line per
/// command, `ruddr <group> --help` that group's commands in full, and
/// `ruddr <group> <command> --help` that command's alone, each on stdout
/// with exit 0. The ruddr skill keeps only what help can't say, so each
/// call's syntax lives here alone.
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
    'Given the unit group, when `ruddr unit --help` runs, '
    'then its intro and its commands in full are printed, with exit code 0.',
    () async {
      final result = await cli.run(['unit', '--help'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.group('unit'),
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given unit done, when `ruddr unit done --help` runs, '
    'then its help alone is printed, with exit code 0.',
    () async {
      final result = await cli.run(['unit', 'done', '--help'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.command('unit', 'done'),
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given unit done, when `ruddr unit done -h` runs, '
    'then its help alone is printed, with exit code 0.',
    () async {
      final result = await cli.run(['unit', 'done', '-h'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.command('unit', 'done'),
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given agent send, which takes a name, when `ruddr agent send --help` runs, '
    'then its help is printed, with exit code 0, and nothing is sent.',
    () async {
      final result = await cli.run(['agent', 'send', '--help'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.command('agent', 'send'),
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given savings, a command of its own, when `ruddr savings --help` runs, '
    'then its help alone is printed, with exit code 0.',
    () async {
      final result = await cli.run(['savings', '--help'], replies: []);

      expect(result, {
        'code': 0,
        'out': help.command('savings'),
        'err': '',
        'requests': [],
      });
    },
  );

  test(
    'Given the hidden hook ask, which has no help, '
    'when `ruddr hook ask --help` runs, '
    'then the top list is printed, with exit code 0.',
    () async {
      final result = await cli.run(['hook', 'ask', '--help'], replies: []);

      expect(result, {'code': 0, 'out': help.top, 'err': '', 'requests': []});
    },
  );

  test(
    'Given unit done with its unit, when `--help` follows the unit, '
    'then unit done\'s help is printed as for a wrong command line, with exit code 2.',
    () async {
      final result = await cli.run([
        'unit',
        'done',
        'S79',
        '--help',
      ], replies: []);

      expect(result, {
        'code': 2,
        'out': '',
        'err': help.command('unit', 'done'),
        'requests': [],
      });
    },
  );

  test(
    'Given the help goldens, when `ruddr --help` is read, '
    'then it lists each group\'s commands and savings, a line each, but those left to their own help.',
    () {
      // Each command's words fill the 18 columns after the indent.
      final listed = [
        for (final line in help.top.split('\n'))
          if (line.startsWith('  ')) line.substring(2, 20).trim(),
      ];

      expect(listed, [
        for (final help in commandHelps)
          if (help.listed) help.call,
      ]);
    },
  );

  test(
    'Given the CLI\'s commands, when their help is looked up, '
    'then each but the hidden one has it, and help names no other.',
    () {
      final runner = RuddrCommandRunner(const {}, const Stream.empty());
      final calls = [
        for (final command in runner.commands.values)
          if (command is RuddrAction && !command.hidden)
            command.name
          else if (command is RuddrFamily)
            for (final action in command.subcommands.values)
              if (action is RuddrAction && !action.hidden)
                '${command.name} ${action.name}',
      ];

      expect(calls.toSet(), {for (final help in commandHelps) help.call});
    },
  );
}
