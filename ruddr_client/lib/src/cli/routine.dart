import 'arguments.dart';
import 'command.dart';

/// `ruddr routine`: what you do by yourself at a time that comes back, in
/// your own chat (S682; routines.md).
final class RoutineCommand extends RuddrFamily {
  RoutineCommand(super.context) {
    action(
      'set',
      ArgumentShape(
        positional: const ['name'],
        options: const {'cron': CliOption.value, 'fresh': CliOption.flag},
        text: true,
        validate: (raw, args) => requireArguments(args.value('cron') != null),
      ),
      (client, token, args) async => client.routines.set(
        token,
        args[0],
        args.value('cron')!,
        await context.textOf(args),
        startsFresh: args.flag('fresh'),
      ),
    );
    action(
      'ls',
      const ArgumentShape(),
      (client, token, args) => client.routines.list(token),
    );
    action(
      'off',
      const ArgumentShape(positional: ['name']),
      (client, token, args) => client.routines.turn(token, args[0], false),
    );
    action(
      'on',
      const ArgumentShape(positional: ['name']),
      (client, token, args) => client.routines.turn(token, args[0], true),
    );
    action(
      'drop',
      const ArgumentShape(positional: ['name']),
      (client, token, args) => client.routines.drop(token, args[0]),
    );
  }

  @override
  String get name => 'routine';
}
