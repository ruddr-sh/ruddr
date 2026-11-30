import 'arguments.dart';
import 'command.dart';

final class NoteCommand extends RuddrFamily {
  NoteCommand(super.context) {
    action(
      'reply',
      const ArgumentShape(positional: ['note']),
      (client, token, args) async =>
          client.pages.reply(token, args[0], await context.piped()),
    );
    action(
      'draft',
      const ArgumentShape(positional: ['note']),
      (client, token, args) async =>
          client.pages.draft(token, args[0], await context.piped()),
    );
    action(
      'resolve',
      const ArgumentShape(positional: ['note']),
      (client, token, args) => client.pages.resolve(token, args[0]),
    );
  }

  @override
  String get name => 'note';
}
