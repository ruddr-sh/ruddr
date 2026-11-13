import 'arguments.dart';
import 'command.dart';

final class WorktreeCommand extends RuddrFamily {
  WorktreeCommand(super.context) {
    action(
      'add',
      const ArgumentShape(positional: ['branch']),
      (client, token, args) => client.team.addWorktree(token, args[0]),
    );
  }

  @override
  String get name => 'worktree';
}
