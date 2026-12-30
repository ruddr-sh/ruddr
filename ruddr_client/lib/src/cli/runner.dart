import 'dart:io';

import 'package:args/args.dart';
import 'package:cli_tools/better_command_runner.dart';
import 'package:config/config.dart';
import 'package:ruddr_client/text_way.dart';

import 'agent.dart';
import 'arguments.dart';
import 'chat.dart';
import 'command.dart';
import 'decision.dart';
import 'feedback.dart';
import 'hook.dart';
import 'note.dart';
import 'page.dart';
import 'pairing.dart';
import 'project.dart';
import 'review.dart';
import 'routine.dart';
import 'rows.dart';
import 'savings.dart';
import 'state.dart';
import 'team.dart';
import 'thread.dart';
import 'unit.dart';
import 'usage.dart';
import 'version.dart';
import 'wake.dart';
import 'worktree.dart';

final class RuddrCommandRunner
    extends BetterCommandRunner<OptionDefinition, int> {
  RuddrCommandRunner(Map<String, String> environment, Stream<List<int>> input)
    : _environment = environment,
      _textWay = TextWay.of(environment),
      super(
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
      TeamCommand(context),
      ChatCommand(context),
      ProjectCommand(context),
      DecisionCommand(context),
      PageCommand(context),
      NoteCommand(context),
      ReviewCommand(context),
      ThreadCommand(context),
      StateCommand(context),
      UnitCommand(context),
      RowsCommand(context),
      WakeCommand(context),
      RoutineCommand(context),
      PairingCommand(context),
      FeedbackCommand(context),
      savingsCommand(context),
      HookCommand(context),
    ]);
  }

  final Map<String, String> _environment;

  /// How the agent that calls gives a text.
  final TextWay _textWay;

  @override
  String get usage => topHelp();

  /// [help]'s text as the agent that calls reads it (S609): a call that
  /// takes a text shows its own way to give it.
  String _textOf(CommandHelp help) {
    final command = commands[help.group ?? help.name];
    final action = help.group == null
        ? command
        : command?.subcommands[help.name];
    return action is RuddrAction && action.shape.text
        ? _textWay.read(help.text)
        : help.text;
  }

  @override
  void printUsage() => stderr.writeln(usage);

  /// The help `--help`, or `-h`, asks for right after the words that name
  /// a group or a command (S122): the top list after none, a group's
  /// commands in full after a group's, a command's alone after its; the
  /// top list for a hidden command, which has none. None when it comes
  /// anywhere else, where it stays a value, as `--title --help`.
  String? _asked(List<String> raw) {
    bool asks(int at) => raw.length > at && _helpFlags.contains(raw[at]);
    if (asks(0)) return topHelp();
    return switch (raw.isEmpty ? null : commands[raw[0]]) {
      RuddrAction() when asks(1) => _helpOfCall(raw[0]),
      RuddrFamily(hidden: true) when asks(1) => topHelp(),
      RuddrFamily() when asks(1) => groupHelp(raw[0], _textOf),
      final RuddrFamily family
          when asks(2) && family.subcommands[raw[1]] is RuddrAction =>
        _helpOfCall(raw[0], raw[1]),
      _ => null,
    };
  }

  /// What a wrong command line prints: the help of what its words name, or
  /// for a group or a command there is none of, one line that says so and
  /// where the help is (S952).
  String _wrong(List<String> raw) => raw.isEmpty
      ? topHelp()
      : switch (commands[raw[0]]) {
          RuddrAction() => _helpOfCall(raw[0]),
          RuddrFamily(hidden: true) when raw.length == 1 => topHelp(),
          RuddrFamily() when raw.length == 1 => groupHelp(raw[0], _textOf),
          final RuddrFamily family
              when family.subcommands[raw[1]] is RuddrAction =>
            _helpOfCall(raw[0], raw[1]),
          RuddrFamily(:final hidden) =>
            'Unknown command: ${raw[0]} ${raw[1]}. See `$cliName '
                '${hidden ? '' : '${raw[0]} '}--help`.',
          _ => 'Unknown command: ${raw[0]}. See `$cliName --help`.',
        };

  String _helpOfCall(String group, [String? name]) =>
      switch (helpOf(group, name)) {
        final help? => commandHelp(help, _textOf),
        null => topHelp(),
      };

  static const _helpFlags = {'--help', '-h'};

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

  /// Runs the command line: help asked for, and its version, go to stdout, a
  /// call's line out, a wrong command line's help to stderr, exit 2.
  @override
  Future<int> run(Iterable<String> args) async {
    final raw = args.toList();
    if (raw case ['--version']) {
      stdout.writeln(versionLine(_environment));
      return 0;
    }
    if (_asked(raw) case final help?) {
      stdout.writeln(help);
      return 0;
    }
    try {
      return (await super.run(raw))!;
    } on UsageException {
      stderr.writeln(_wrong(raw));
      return 2;
    }
  }
}
