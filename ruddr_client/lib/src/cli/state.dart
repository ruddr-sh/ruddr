import 'package:ruddr_client/ruddr_client.dart';

import 'arguments.dart';
import 'command.dart';

final class StateCommand extends RuddrFamily {
  StateCommand(super.context) {
    // `--who` stays read for a call that still names members, as before
    // round 3, but its help names it no more (S367): only an agent working
    // alone writes these, and it has no members to name.
    action(
      'set',
      const ArgumentShape(
        positional: ['block'],
        options: {'title': CliOption.value, 'who': CliOption.names},
        text: true,
      ),
      (client, token, args) async => client.state.setBlock(
        token,
        args[0],
        args.value('title'),
        args.names('who'),
        await context.textOf(args),
      ),
      shown: true,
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
        text: true,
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
        await context.textOf(args),
      ),
    );
    action(
      'done',
      const ArgumentShape(positional: ['block'], rest: 'line', minimumRest: 1),
      (client, token, args) =>
          client.state.done(token, args[0], args.tail(1).join(' ')),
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
      // Retired (S367; state-r3/p4 A): the server writes nothing and says
      // why, for an agent that still calls it, and help lists it no more.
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
      const ArgumentShape(positional: ['block', 'question'], text: true),
      (client, token, args) async => client.state.reply(
        token,
        args[0],
        args[1],
        await context.textOf(args),
      ),
    );
  }

  @override
  String get name => 'state';
}
