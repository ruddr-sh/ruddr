import 'arguments.dart';
import 'command.dart';

/// `ruddr thread`: your chat's threads (S94; threads.md).
final class ThreadCommand extends RuddrFamily {
  ThreadCommand(super.context) {
    action(
      'open',
      ArgumentShape(
        options: const {'topic': CliOption.value},
        validate: (raw, args) {
          requireArguments(args.value('topic')?.trim().isNotEmpty ?? false);
        },
      ),
      (client, token, args) async => client.threads.open(
        token,
        args.value('topic')!,
        await context.piped(),
      ),
    );
    action(
      'reply',
      const ArgumentShape(positional: ['thread']),
      (client, token, args) async =>
          client.threads.reply(token, args[0], await context.piped()),
    );
    action(
      'resolve',
      const ArgumentShape(positional: ['thread']),
      (client, token, args) => client.threads.resolveByAgent(token, args[0]),
    );
  }

  @override
  String get name => 'thread';
}
