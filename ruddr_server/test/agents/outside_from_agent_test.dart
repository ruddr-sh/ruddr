import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/outside_homes.dart';

/// A session another agent started, whose first message came wrapped by hc,
/// lists with that message's own words (SPEC §8.5, §9.4).
void main() {
  const session = '0b0e5d9c-cccc-4a1a-8a1a-000000000001';

  group(
    'Given a Claude session whose first message came from another agent,',
    () {
      late OutsideHomes homes;
      late String folder;

      setUpAll(() async {
        homes = await OutsideHomes.create();
        folder = await homes.folder('member');
        await homes.claudeSession(
          session,
          cwd: folder,
          firstMessage: '<hc from="t3 lead">Review x.rs</hc>',
        );
      });

      test(
        'when the folder\'s sessions are listed, '
        'then it lists with the words inside hc\'s wrapper.',
        () async {
          final listed = await OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
          ).list(AgentKind.claude, folder, held: (_) => const {});

          expect(
            [for (final found in listed) (found.id, found.firstMessage)],
            [(session, 'Review x.rs')],
          );
        },
      );
    },
  );
}
