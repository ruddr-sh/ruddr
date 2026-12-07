import 'arguments.dart';
import 'command.dart';

/// `ruddr team` (SPEC §20; agents-cli/p1 2, 4): your team as a whole.
/// Its `check` (agents-cli/p1 2) reads team.yaml and the roles after an
/// edit, and prints each member's lane and reviewer. Its `report` (S357)
/// gives each unit's rounds, its findings by kind and each round's tokens
/// by member, from what the server reads already.
final class TeamCommand extends RuddrFamily {
  TeamCommand(super.context) {
    action(
      'check',
      const ArgumentShape(),
      (client, token, args) => client.team.check(token),
    );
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
