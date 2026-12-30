import 'arguments.dart';
import 'command.dart';

/// `ruddr project`: your housekeeping on your ask (S358; SPEC §20): a new
/// project, and a project's rename, colour, note, archive, reopening and
/// delete.
final class ProjectCommand extends RuddrFamily {
  ProjectCommand(super.context) {
    action(
      'new',
      const ArgumentShape(positional: ['folder'], text: true),
      (client, token, args) async => client.projects.makeByAgent(
        token,
        args[0],
        await context.textIfAnyOf(args),
      ),
    );
    action(
      'rename',
      const ArgumentShape(positional: ['project'], text: true),
      (client, token, args) async => client.projects.renameByAgent(
        token,
        args[0],
        await context.textOf(args),
      ),
    );
    action(
      'colour',
      const ArgumentShape(positional: ['project', 'colour']),
      (client, token, args) =>
          client.projects.colourByAgent(token, args[0], args[1]),
    );
    action(
      'note',
      const ArgumentShape(positional: ['project'], text: true),
      (client, token, args) async => client.projects.noteByAgent(
        token,
        args[0],
        await context.textOf(args),
      ),
    );
    action(
      'archive',
      const ArgumentShape(positional: ['project']),
      (client, token, args) => client.projects.archiveByAgent(token, args[0]),
    );
    action(
      'reopen',
      const ArgumentShape(positional: ['project']),
      (client, token, args) => client.projects.reopenByAgent(token, args[0]),
    );
    action(
      'delete',
      const ArgumentShape(positional: ['project']),
      (client, token, args) => client.projects.deleteByAgent(token, args[0]),
    );
  }

  @override
  String get name => 'project';
}
