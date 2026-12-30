import 'package:ruddr_server/src/agents/agent_programs.dart' show tokenAgent;
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// What the check of a subscription's token tells of what Claude answered
/// (S203, S779): taken by a turn that ended well, or by an account out of
/// its usage; refused by Claude's own 401 or 403 alone; and nothing by any
/// other failure, which leaves a subscription unconfirmed.
void main() {
  /// Checks a token with a Claude that runs [script], in `sh`, once it's
  /// asked: whether it told, and the status it refused the token with.
  Future<(bool, int?)> checked(String script) async {
    final accounts = ProviderAccounts(
      checks: {
        AgentKind.claude: ['/bin/sh', '-c', 'read -r line; $script'],
      },
    );
    addTearDown(accounts.close);
    final check = await accounts.checkToken(tokenAgent, 'a-made-up-token');
    return (check.told, check.refused);
  }

  test(
    'Given a Claude whose turn ends well, '
    'when a token is checked, '
    'then it\'s taken.',
    () async {
      final check = await checked(
        'echo \'{"type":"result","is_error":false,"result":"OK"}\'',
      );

      expect(check, (true, null));
    },
  );

  test(
    'Given a Claude whose account is out of its usage, 429, '
    'when a token is checked, '
    'then it\'s taken.',
    () async {
      final check = await checked(
        'echo \'{"type":"result","is_error":true,"api_error_status":429}\'',
      );

      expect(check, (true, null));
    },
  );

  test(
    'Given a Claude that answers 403, '
    'when a token is checked, '
    'then it\'s refused with 403.',
    () async {
      final check = await checked(
        'echo \'{"type":"result","is_error":true,"api_error_status":403}\'',
      );

      expect(check, (true, 403));
    },
  );

  test(
    'Given a Claude whose servers fail with 500, '
    'when a token is checked, '
    'then nothing is told of it.',
    () async {
      final check = await checked(
        'echo \'{"type":"result","is_error":true,"api_error_status":500}\'',
      );

      expect(check, (false, null));
    },
  );

  test(
    'Given a Claude whose result names 500 and not whether it\'s an error, '
    'when a token is checked, '
    'then nothing is told of it.',
    () async {
      final check = await checked(
        'echo \'{"type":"result","api_error_status":500}\'',
      );

      expect(check, (false, null));
    },
  );

  test(
    'Given a Claude that has no network, its error carrying no status, '
    'when a token is checked, '
    'then nothing is told of it.',
    () async {
      final check = await checked(
        'echo \'{"type":"result","is_error":true,"api_error_status":null}\'',
      );

      expect(check, (false, null));
    },
  );

  test(
    'Given a Claude that ends before it answers, '
    'when a token is checked, '
    'then nothing is told of it.',
    () async {
      final check = await checked('exit 1');

      expect(check, (false, null));
    },
  );

  test(
    'Given a machine with no Claude to check a token, '
    'when a token is checked, '
    'then nothing is told of it.',
    () async {
      final accounts = ProviderAccounts();
      addTearDown(accounts.close);

      final check = await accounts.checkToken(tokenAgent, 'a-made-up-token');

      expect((check.told, check.refused), (false, null));
    },
  );
}
