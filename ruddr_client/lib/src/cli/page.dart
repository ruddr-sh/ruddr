import 'dart:io';

import 'arguments.dart';
import 'command.dart';

final class PageCommand extends RuddrFamily {
  PageCommand(super.context) {
    action(
      'open',
      ArgumentShape(
        positional: const ['file'],
        options: const {'topic': CliOption.value},
        intermixed: true,
        validate: (raw, args) => requireArguments(args.value('topic') != null),
      ),
      (client, token, args) => client.pages.open(
        token,
        File(args[0]).absolute.path,
        args.value('topic')!,
      ),
    );
    action(
      'publish',
      const ArgumentShape(
        positional: ['topic'],
        options: {'answers': CliOption.remainder},
      ),
      (client, token, args) => client.pages.publish(
        token,
        args[0],
        args.names('answers') ?? const [],
      ),
    );
    action(
      'drop',
      const ArgumentShape(positional: ['topic']),
      (client, token, args) => client.pages.drop(token, args[0]),
    );
  }

  @override
  String get name => 'page';
}
