import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// A member's questions go through its coordinator (S55's rule, 6): it
/// opens no decisions or checks.
void main() {
  withServerpod('A member\'s decision', (sessionBuilder, _) {
    group('Given a coordinator\'s member "implementer",', () {
      late DecisionWorld world;
      late Teammate member;

      setUp(() async {
        world = await DecisionWorld.start(
          sessionBuilder,
          roles: await teamRoles(),
        );
        final coordinator = await world.coordinatorOf('app');
        member = await startIn(
          world.chats,
          coordinator,
          'implementer',
          name: 'implementer',
        );
      });

      test(
        'when it opens a decision on "shell", '
        'then it is refused: it asks its coordinator.',
        () async {
          final refusal = await failureOf(
            () => world.decisions.open(
              member.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Where does it open?\n## A. Here\n## B. There',
            ),
          );

          expect(
            refusal,
            agentError(
              AgentErrorKind.invalid,
              'a member opens no decisions: ask your coordinator '
              '(ruddr agent send coordinator)',
            ),
          );
        },
      );

      test(
        'when it opens a check on "shell", '
        'then it is refused as well.',
        () async {
          final refusal = await failureOf(
            () => world.decisions.open(
              member.token,
              topic: 'shell',
              kind: DecisionKind.check,
              waits: true,
              markdown: '# Look at the window',
            ),
          );

          expect(
            refusal,
            agentError(
              AgentErrorKind.invalid,
              'a member opens no decisions: ask your coordinator '
              '(ruddr agent send coordinator)',
            ),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
