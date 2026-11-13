import 'package:ruddr_client/ruddr_client.dart';

import 'arguments.dart';
import 'command.dart';

final class StateCommand extends RuddrFamily {
  StateCommand(super.context) {
    action(
      'set',
      const ArgumentShape(
        positional: ['block'],
        options: {'title': CliOption.value, 'who': CliOption.names},
      ),
      (client, token, args) async => client.state.setBlock(
        token,
        args[0],
        args.value('title'),
        args.names('who'),
        await context.piped(),
      ),
    );
    action(
      'item',
      ArgumentShape(
        positional: const ['block'],
        options: const {
          'feature': CliOption.value,
          'fix': CliOption.value,
          'who': CliOption.names,
          'waits': CliOption.value,
        },
        validate: (raw, args) => requireArguments(
          args.value('feature') == null || args.value('fix') == null,
        ),
      ),
      (client, token, args) async => client.state.item(
        token,
        args[0],
        args.value('feature') != null
            ? StateItemKind.feature
            : args.value('fix') != null
            ? StateItemKind.fix
            : null,
        args.value('feature') ?? args.value('fix'),
        args.names('who'),
        args.value('waits'),
        await context.piped(),
      ),
      hidden: true,
    );
    action(
      'done',
      const ArgumentShape(positional: ['block'], rest: 'line', minimumRest: 1),
      (client, token, args) =>
          client.state.done(token, args[0], args.tail(1).join(' ')),
      hidden: true,
    );
    action(
      'next',
      ArgumentShape(
        positional: const ['block', 'kind', 'title'],
        rest: 'line',
        minimumRest: 1,
        validate: (raw, args) =>
            requireArguments(args[1] == '--feature' || args[1] == '--fix'),
      ),
      (client, token, args) => client.state.next(
        token,
        args[0],
        args[1] == '--feature' ? StateItemKind.feature : StateItemKind.fix,
        args[2],
        args.tail(3).join(' '),
      ),
      hidden: true,
    );
    action(
      'fact',
      const ArgumentShape(
        positional: ['block', 'label'],
        rest: 'value',
        minimumRest: 1,
      ),
      (client, token, args) =>
          client.state.fact(token, args[0], args[1], args.tail(2).join(' ')),
      hidden: true,
    );
    action(
      'flag',
      const ArgumentShape(
        positional: ['block', 'title'],
        rest: 'line',
        minimumRest: 1,
      ),
      (client, token, args) =>
          client.state.flag(token, args[0], args[1], args.tail(2).join(' ')),
      hidden: true,
    );
    action(
      'drop',
      const ArgumentShape(positional: ['block'], rest: 'line'),
      (client, token, args) => client.state.drop(
        token,
        args[0],
        args.tail(1).isEmpty ? null : args.tail(1).join(' '),
      ),
    );
    action(
      'show',
      const ArgumentShape(),
      (client, token, args) => client.state.show(token),
    );
    action(
      'reply',
      const ArgumentShape(positional: ['block', 'question']),
      (client, token, args) async =>
          client.state.reply(token, args[0], args[1], await context.piped()),
    );
  }

  @override
  String get name => 'state';
}
