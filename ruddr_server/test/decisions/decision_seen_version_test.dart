import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Option A, patched.
const dockedResizable =
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit, and resizable.';

/// Option B, patched.
const ownWindowRemembered =
    '## B. Always its own window\n'
    'Real size every time, where you last left it.';

/// The version you saw (s43.md; decisions-app.md, A37's answers):
/// `decisions.seen(id, version: N)` keeps on the decision's row the newest
/// version the app has shown you, never moved back, for every device, and
/// clears the reply mark; without a version, as an app built before calls
/// it, it only clears the reply mark; a version the decision doesn't have is
/// refused.
void main() {
  withServerpod(
    'The version you saw',
    (sessionBuilder, endpoints) {
      group(
        'Given shell/p1 "Where does the live app\'s window go?" patched to v3, with a reply you haven\'t seen,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await world.decisions.reply(
              coordinator.token,
              'shell/p1',
              'n1',
              'Made it resizable in v2.',
            );
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'A',
              dockedResizable,
            );
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'B',
              ownWindowRemembered,
            );
          });

          test(
            'when the app marks it seen at v2, '
            'then its row keeps v2 as the version you saw, with no reply unseen.',
            () async {
              await endpoints.decisions.seen(
                asOwner(sessionBuilder),
                decisionId,
                version: 2,
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect([row.seenVersion, row.replyUnseen], [2, false]);
            },
          );

          test(
            'when the app marks it seen at v3, and a late call from another device marks it at v2, '
            'then its row keeps v3.',
            () async {
              await endpoints.decisions.seen(
                asOwner(sessionBuilder),
                decisionId,
                version: 3,
              );
              await endpoints.decisions.seen(
                asOwner(sessionBuilder),
                decisionId,
                version: 2,
              );

              expect((await world.rowsOf(coordinator)).single.seenVersion, 3);
            },
          );

          test(
            'when the app marks it seen with no version, as an app built before does, '
            'then only its reply mark clears, its version seen staying 0.',
            () async {
              await endpoints.decisions.seen(
                asOwner(sessionBuilder),
                decisionId,
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect([row.seenVersion, row.replyUnseen], [0, false]);
            },
          );

          test(
            'when the app marks it seen at v4, a version it doesn\'t have, '
            'then it is refused as not found, and its row is unchanged.',
            () async {
              final refusal = await failureOf(
                () => endpoints.decisions.seen(
                  asOwner(sessionBuilder),
                  decisionId,
                  version: 4,
                ),
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect(
                [refusal, row.seenVersion, row.replyUnseen],
                [
                  agentError(AgentErrorKind.notFound, 'shell/p1 has no v4'),
                  0,
                  true,
                ],
              );
            },
          );

          test(
            'when the app marks it seen at v0, '
            'then it is refused as not found, and its row is unchanged.',
            () async {
              final refusal = await failureOf(
                () => endpoints.decisions.seen(
                  asOwner(sessionBuilder),
                  decisionId,
                  version: 0,
                ),
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect(
                [refusal, row.seenVersion, row.replyUnseen],
                [
                  agentError(AgentErrorKind.notFound, 'shell/p1 has no v0'),
                  0,
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" patched to v2, and the app watching the decisions on another device,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'A',
              dockedResizable,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            events = [];
            final subscription = world.decisions.watch().listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when the app marks it seen at v2,', () {
            setUpAll(() async {
              await world.decisions.seen(decisionId, version: 2);
              await until(() => events.length > 1);
            });

            test('then the watch is told its row, with v2 seen.', () {
              expect(
                [
                  for (final event in events.skip(1))
                    (
                      event.kind,
                      event.decision?.id,
                      event.decision?.seenVersion,
                    ),
                ],
                [(DecisionEventKind.changed, decisionId, 2)],
              );
            });
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" patched to v2, and seen at v1,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'A',
              dockedResizable,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.seen(decisionId, version: 1);
          });

          group('when the app opens it,', () {
            late DecisionViewEvent snapshot;

            setUpAll(() async {
              snapshot = await untilDone(
                world.decisions.get(decisionId).first,
                'the read of shell/p1',
              );
            });

            test('then the snapshot gives v1 as the version you saw.', () {
              expect(
                [
                  snapshot.kind,
                  snapshot.version?.version,
                  snapshot.seenVersion,
                ],
                [DecisionViewEventKind.snapshot, 2, 1],
              );
            });
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" patched to v2, seen at v1, on a server that stops,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'A',
              dockedResizable,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.seen(decisionId, version: 1);
          });

          group('when the server starts again,', () {
            late List<Decision> rows;
            late DecisionViewEvent snapshot;

            setUpAll(() async {
              await world.restart();
              rows = await Decision.db.find(
                sessionBuilder.build(),
                where: (t) => t.id.equals(decisionId),
              );
              snapshot = await untilDone(
                world.decisions.get(decisionId).first,
                'the read of shell/p1',
              );
            });

            test('then its row still keeps v1 as the version you saw.', () {
              expect([for (final row in rows) row.seenVersion], [1]);
            });

            test('then the snapshot after it gives v1.', () {
              expect(snapshot.seenVersion, 1);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
