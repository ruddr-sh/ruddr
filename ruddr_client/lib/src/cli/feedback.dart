import 'arguments.dart';
import 'command.dart';

/// `ruddr feedback` (S652; feedback.md, *How it travels*): the agents'
/// answers people reported to Ruddr's makers, for a machine signed in to an
/// account on ruddr.sh's admin list. It calls without RUDDR_TOKEN too, as
/// from a nightly step, which the server takes from this machine alone.
/// `ls --new` prints nothing at all when there's none.
final class FeedbackCommand extends RuddrFamily {
  FeedbackCommand(super.context) {
    action(
      'ls',
      const ArgumentShape(options: {'new': CliOption.flag}),
      (client, token, args) =>
          client.reportedAnswers.list(onlyNew: args.flag('new')),
      tokenless: true,
      silent: true,
    );
    action(
      'show',
      const ArgumentShape(positional: ['id']),
      (client, token, args) => client.reportedAnswers.show(args[0]),
      tokenless: true,
    );
    action(
      'remove',
      const ArgumentShape(positional: ['id']),
      (client, token, args) => client.reportedAnswers.remove(args[0]),
      tokenless: true,
    );
  }

  @override
  String get name => 'feedback';
}
