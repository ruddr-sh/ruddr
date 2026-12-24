import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';

/// Claude's login's status (S371): `claude auth status --json`, as its live
/// run recorded it answering (S710), read as the server reads it.
void main() {
  /// The server's login reads, Claude's run as its kit's [recording] plays
  /// it (mechanics only).
  ProviderAccounts claudePlaying(String recording) {
    final accounts = ProviderAccounts(
      logins: {
        AgentKind.claude: Player(Kit.named('claude')).program(recording),
      },
    );
    addTearDown(accounts.close);
    return accounts;
  }

  test(
    'Given Claude\'s login status as its kit recorded it logged in until 19:49 UTC on 5 January 2027, a made-up time, '
    'when the server reads it, '
    'then it\'s in, until then.',
    () async {
      final accounts = claudePlaying('login/logged_in.jsonl');

      final status = await accounts.loginStatus(AgentKind.claude);

      expect(
        (status?.loggedIn, status?.expiresAt),
        (true, DateTime.utc(2027, 1, 5, 19, 49, 13, 255)),
      );
    },
  );

  test(
    'Given Claude\'s login status as its kit recorded it logged out, '
    'when the server reads it, '
    'then it\'s out, with no time it runs out.',
    () async {
      final accounts = claudePlaying('login/logged_out.jsonl');

      final status = await accounts.loginStatus(AgentKind.claude);

      expect((status?.loggedIn, status?.expiresAt), (false, null));
    },
  );
}
