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
import 'review.dart';
import 'savings.dart';
import 'state.dart';
import 'thread.dart';
import 'unit.dart';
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
      ReviewCommand(context),
      ThreadCommand(context),
      StateCommand(context),
      UnitCommand(context),
      savingsCommand(context),
    ]);
  }

  @override
  String get usage => ruddrUsage;

  @override
  void printUsage() => stderr.writeln(usage);

  /// A family's action, as `state show`, or an action of its own, as
  /// `savings`, with its operands.
  @override
  ArgResults parse(Iterable<String> args) {
    final raw = args.toList();
    requireArguments(raw.isNotEmpty);
    final (names, action) = switch (commands[raw[0]]) {
      final RuddrAction own => ([raw[0]], own),
      final RuddrFamily family when raw.length >= 2 => (
        [raw[0], raw[1]],
        family.subcommands[raw[1]],
      ),
      _ => (const <String>[], null),
    };
    requireArguments(action is RuddrAction);
    action as RuddrAction;
    final operands = raw.sublist(names.length);
    final prepared = action.shape.prepare(operands);
    action.emptyLists = prepared.emptyLists;
    final parsed = super.parse([...names, ...prepared.normalized]);
    final results = names.length == 1
        ? parsed.command!
        : parsed.command!.command!;
    action.shape.validate?.call(
      operands,
      CliArguments(results, prepared.emptyLists),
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
