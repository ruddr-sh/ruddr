import 'arguments.dart';
import 'command.dart';

/// `ruddr rows` (S372; checks.md, 1 · A settled rule stays open until it's
/// built): the settled rules of your team's project as rows, which the
/// navigator writes and marks, and a brief names in its `Builds:` line.
final class RowsCommand extends RuddrFamily {
  RowsCommand(super.context) {
    // add and mark take their text piped in or from --file, a Codex
    // navigator's way under its rule.
    action(
      'add',
      const ArgumentShape(
        positional: ['doc'],
        options: {'file': CliOption.value},
      ),
      (client, token, args) async => client.rows.add(
        token,
        args[0],
        await context.textOf(args.value('file')),
      ),
    );
    action(
      'mark',
      const ArgumentShape(
        positional: ['row', 'status'],
        options: {'file': CliOption.value},
      ),
      (client, token, args) async => client.rows.mark(
        token,
        args[0],
        args[1],
        await context.textOf(args.value('file')),
      ),
    );
    action(
      'ls',
      ArgumentShape(
        rest: 'doc',
        validate: (raw, args) => requireArguments(args.tail(0).length <= 1),
      ),
      (client, token, args) =>
          client.rows.list(token, args.tail(0).firstOrNull),
    );
  }

  @override
  String get name => 'rows';
}
