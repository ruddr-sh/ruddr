import 'dart:io';

import 'package:args/args.dart';
import 'package:cli_tools/better_command_runner.dart';
import 'package:config/config.dart';

import 'agent.dart';
import 'arguments.dart';
import 'command.dart';
import 'decision.dart';
import 'note.dart';
import 'page.dart';
import 'state.dart';
import 'usage.dart';
import 'worktree.dart';

final class RuddrCommandRunner
    extends BetterCommandRunner<OptionDefinition, int> {
  RuddrCommandRunner(Map<String, String> environment, Stream<List<int>> input)
    : super(
        cliName,
        '',
        globalOptions: const [],
        env: environment,
        messageOutput: const MessageOutput(),
      ) {
    final context = CliContext(environment, input);
    addCommands([
      AgentCommand(context),
      WorktreeCommand(context),
      DecisionCommand(context),
      PageCommand(context),
      NoteCommand(context),
      StateCommand(context),
    ]);
  }

  @override
  String get usage => ruddrUsage;

  @override
  void printUsage() => stderr.writeln(usage);

  @override
  ArgResults parse(Iterable<String> args) {
    final raw = args.toList();
    requireArguments(raw.length >= 2);
    final family = commands[raw[0]];
    requireArguments(family is RuddrFamily);
    final action = family!.subcommands[raw[1]];
    requireArguments(action is RuddrAction);
    action as RuddrAction;
    final operands = raw.sublist(2);
    final prepared = action.shape.prepare(operands);
    action.emptyLists = prepared.emptyLists;
    final parsed = super.parse([raw[0], raw[1], ...prepared.normalized]);
    action.shape.validate?.call(
      operands,
      CliArguments(parsed.command!.command!, prepared.emptyLists),
    );
    return parsed;
  }

  @override
  Future<int> run(Iterable<String> args) async {
    try {
      return (await super.run(args))!;
    } on UsageException {
      printUsage();
      return 2;
    }
  }
}
