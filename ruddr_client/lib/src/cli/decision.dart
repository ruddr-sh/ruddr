import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';

import 'arguments.dart';
import 'command.dart';

final class DecisionCommand extends RuddrFamily {
  DecisionCommand(super.context) {
    action(
      'open',
      ArgumentShape(
        options: const {
          'topic': CliOption.value,
          'goes-on-with': CliOption.value,
          'answer': CliOption.value,
          'at': CliOption.value,
          'on': CliOption.value,
          'from': CliOption.value,
          'waits': CliOption.flag,
          'several': CliOption.flag,
          'check': CliOption.flag,
        },
        validate: (raw, args) {
          requireArguments(
            args.value('topic') != null &&
                !(args.flag('several') && args.flag('check')),
          );
        },
      ),
      (client, token, args) async => client.decisions.open(
        token,
        args.value('topic')!,
        args.flag('several')
            ? DecisionKind.several
            : args.flag('check')
            ? DecisionKind.check
            : DecisionKind.one,
        args.flag('waits'),
        args.value('goes-on-with'),
        await context.piped(),
        pageAt: args.value('at'),
        pageOn: args.value('on'),
        fromNote: args.value('from'),
        checkAnswer: args.value('answer'),
      ),
    );
    action(
      'show',
      ArgumentShape(
        positional: const ['id'],
        options: const {'version': CliOption.value},
        validate: (raw, args) {
          if (args.value('version') case final version?) {
            final number = int.tryParse(version);
            requireArguments(number != null && number >= 1);
          }
        },
      ),
      (client, token, args) => client.decisions.show(
        token,
        args[0],
        args.value('version') == null
            ? null
            : int.parse(args.value('version')!),
      ),
    );
    action(
      'list',
      ArgumentShape(
        options: const {'open': CliOption.flag},
        validate: (raw, args) => requireArguments(args.flag('open')),
      ),
      (client, token, args) => client.decisions.listOpen(token),
    );
    action(
      'find',
      const ArgumentShape(rest: 'text', minimumRest: 1),
      (client, token, args) =>
          client.decisions.find(token, args.tail(0).join(' ')),
    );
    action(
      'patch',
      const ArgumentShape(positional: ['id', 'block']),
      (client, token, args) async => client.decisions.patch(
        token,
        args[0],
        args[1],
        await context.piped(),
      ),
    );
    action(
      'capture',
      const ArgumentShape(positional: ['id'], rest: 'paths', minimumRest: 1),
      (client, token, args) => client.decisions.addCaptures(token, args[0], [
        for (final path in args.tail(1)) File(path).absolute.path,
      ]),
    );
    action(
      'wait',
      const ArgumentShape(positional: ['id']),
      (client, token, args) => client.decisions.wait(token, args[0]),
    );
    action(
      'settle',
      const ArgumentShape(positional: ['id'], rest: 'options'),
      (client, token, args) =>
          client.decisions.settle(token, args[0], args.tail(1)),
    );
    action(
      'withdraw',
      const ArgumentShape(positional: ['id']),
      (client, token, args) async =>
          client.decisions.withdraw(token, args[0], await context.piped()),
    );
    action(
      'link',
      const ArgumentShape(positional: ['id'], rest: 'commits', minimumRest: 1),
      (client, token, args) =>
          client.decisions.link(token, args[0], args.tail(1)),
    );
    action(
      'watch',
      const ArgumentShape(),
      (client, token, args) => nextNotes(client, token),
    );
    action(
      'reply',
      const ArgumentShape(positional: ['id', 'note']),
      (client, token, args) async => client.decisions.reply(
        token,
        args[0],
        args[1],
        await context.piped(),
      ),
    );
    action(
      'ask',
      const ArgumentShape(),
      (client, token, args) async =>
          client.decisions.ask(token, await context.piped()),
      hidden: true,
    );
  }

  @override
  String get name => 'decision';
}
