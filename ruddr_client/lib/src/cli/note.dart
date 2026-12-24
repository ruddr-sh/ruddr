import 'arguments.dart';
import 'command.dart';

final class NoteCommand extends RuddrFamily {
  NoteCommand(super.context) {
    // Your own note on your review's lines, or on the review itself (S333).
    action(
      'open',
      ArgumentShape(
        positional: const ['topic'],
        options: const {'on': CliOption.value, 'at': CliOption.value},
        text: true,
        validate: (raw, args) => requireArguments(
          args.value('on')?.trim().isNotEmpty ?? false,
        ),
      ),
      (client, token, args) async => client.pages.openNote(
        token,
        args[0],
        args.value('on')!,
        await context.textOf(args),
        at: args.value('at'),
      ),
    );
    action(
      'reply',
      const ArgumentShape(positional: ['note'], text: true),
      (client, token, args) async =>
          client.pages.reply(token, args[0], await context.textOf(args)),
    );
    action(
      'draft',
      const ArgumentShape(positional: ['note'], text: true),
      (client, token, args) async =>
          client.pages.draft(token, args[0], await context.textOf(args)),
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
