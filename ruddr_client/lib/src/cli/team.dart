import 'arguments.dart';
import 'command.dart';

/// `ruddr team` (SPEC §20; agents-cli/p1 4): your team as a whole. Its
/// `report` (S357) gives each unit's rounds, its findings by kind and each
/// round's tokens by member, from what the server reads already.
final class TeamCommand extends RuddrFamily {
  TeamCommand(super.context) {
    action(
      'report',
      const ArgumentShape(options: {'since': CliOption.value}),
      (client, token, args) => client.units.report(token, args.value('since')),
      // A member's record not read yet is read whole the first time.
      timeout: (_) => const Duration(minutes: 5),
    );
  }

  @override
  String get name => 'team';
}
