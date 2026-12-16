import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Your words the app sends with its id for them are taken once (S491), as
/// a chat's send is (S301): a send of an id taken before, as the app sends
/// one whose answer it lost, writes nothing and is answered with the entry
/// that one took, which carries its id. A note on a page, a write in its
/// thread, a note on a decision, an answer to it, and Done on the server's
/// own check, which settles it.
void main() {
  withServerpod('Your words sent once', (sessionBuilder, endpoints) {
    /// Each entry of [thread], as its kind, its id and its send id.
    List<String> entriesOf(List<Object?> thread) => [
      for (final entry in thread.cast<Map<String, Object?>>())
        '${entry['kind']} ${entry['id']} ${entry['sendId']}',
    ];

    group(
      'Given the coordinator in the git repository "app" with its page plan at v1,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int planId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'plan.html', '<p>Plan</p>');
          await world.pages.open(
            coordinator.token,
            file: '$repository/plan.html',
            topic: 'plan',
          );
          planId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        group(
          'when you note "Bigger" on it with the send id "s1", '
          'and send it again with that id,',
          () {
            late PageEntry first;
            late PageEntry again;

            setUp(() async {
              first = await endpoints.pages.note(
                asOwner(sessionBuilder),
                planId,
                1,
                'p',
                'Plan',
                null,
                'Bigger',
                sendId: 's1',
              );
              again = await endpoints.pages.note(
                asOwner(sessionBuilder),
                planId,
                1,
                'p',
                'Plan',
                null,
                'Bigger',
                sendId: 's1',
              );
            });

            test('then the second is answered with the first\'s entry.', () {
              expect(
                jsonEncode(again.toJson()),
                jsonEncode(first.toJson()),
              );
            });

            test('then the first\'s entry carries its send id.', () {
              expect(first.sendId, 's1');
            });

            test('then plan\'s thread holds one note.', () {
              expect(entriesOf(world.pageThreadOf(coordinator, 'plan')), [
                'note n1 s1',
              ]);
            });
          },
        );

        test(
          'when you note "Bigger" on it with the send id "s1", '
          'and "Smaller" with "s2", '
          'then plan\'s thread holds both notes.',
          () async {
            await endpoints.pages.note(
              asOwner(sessionBuilder),
              planId,
              1,
              'p',
              'Plan',
              null,
              'Bigger',
              sendId: 's1',
            );
            await endpoints.pages.note(
              asOwner(sessionBuilder),
              planId,
              1,
              'p',
              'Plan',
              null,
              'Smaller',
              sendId: 's2',
            );

            expect(entriesOf(world.pageThreadOf(coordinator, 'plan')), [
              'note n1 s1',
              'note n2 s2',
            ]);
          },
        );

        group(
          'when you note "Bigger" on it, '
          'and write "Much bigger" in its thread with the send id "s3", '
          'and send that again with that id,',
          () {
            late PageEntry first;
            late PageEntry again;

            setUp(() async {
              await world.pages.note(
                planId,
                version: 1,
                path: 'p',
                element: 'Plan',
                text: 'Bigger',
              );
              first = await endpoints.pages.write(
                asOwner(sessionBuilder),
                planId,
                'n1',
                'Much bigger',
                sendId: 's3',
              );
              again = await endpoints.pages.write(
                asOwner(sessionBuilder),
                planId,
                'n1',
                'Much bigger',
                sendId: 's3',
              );
            });

            test('then the second is answered with the first\'s entry.', () {
              expect(
                jsonEncode(again.toJson()),
                jsonEncode(first.toJson()),
              );
            });

            test('then the first\'s entry carries its send id.', () {
              expect(first.sendId, 's3');
            });

            test('then plan\'s thread holds the note and one write.', () {
              expect(entriesOf(world.pageThreadOf(coordinator, 'plan')), [
                'note n1 null',
                'write n2 s3',
              ]);
            });
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting on you,',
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
        });

        group(
          'when you note "Too small" on A with the send id "s4", '
          'and send it again with that id,',
          () {
            late DecisionEntry first;
            late DecisionEntry again;

            setUp(() async {
              first = await endpoints.decisions.note(
                asOwner(sessionBuilder),
                decisionId,
                1,
                'A',
                'Too small',
                sendId: 's4',
              );
              again = await endpoints.decisions.note(
                asOwner(sessionBuilder),
                decisionId,
                1,
                'A',
                'Too small',
                sendId: 's4',
              );
            });

            test('then the second is answered with the first\'s entry.', () {
              expect(
                jsonEncode(again.toJson()),
                jsonEncode(first.toJson()),
              );
            });

            test('then the first\'s entry carries its send id.', () {
              expect(first.sendId, 's4');
            });

            test('then its thread holds one note, with its send id.', () {
              expect(
                entriesOf(world.threadOf(coordinator, 'shell', 'p1')).where(
                  (entry) => entry.startsWith('note '),
                ),
                ['note n1 s4'],
              );
            });
          },
        );

        group(
          'when you answer A with the send id "s5", '
          'and send it again with that id,',
          () {
            late DecisionEntry first;
            late DecisionEntry again;

            setUp(() async {
              first = await endpoints.decisions.answer(
                asOwner(sessionBuilder),
                decisionId,
                1,
                ['A'],
                null,
                sendId: 's5',
              );
              again = await endpoints.decisions.answer(
                asOwner(sessionBuilder),
                decisionId,
                1,
                ['A'],
                null,
                sendId: 's5',
              );
            });

            test(
              'then the second is answered with the first\'s entry, '
              'and not refused as answered.',
              () {
                expect(
                  jsonEncode(again.toJson()),
                  jsonEncode(first.toJson()),
                );
              },
            );

            test('then the first\'s entry carries its send id.', () {
              expect(first.sendId, 's5');
            });

            test('then its thread holds one answer, with its send id.', () {
              expect(
                entriesOf(world.threadOf(coordinator, 'shell', 'p1')).where(
                  (entry) => entry.startsWith('answer '),
                ),
                ['answer n1 s5'],
              );
            });
          },
        );
      },
    );

    group(
      'Given the server\'s own check "Log Claude in" waiting on you in the coordinator\'s chat,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int checkId;

        setUp(() async {
          // The server opens its checks in a chat its agents hold.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          coordinator = await world.coordinatorOf('app');
          checkId = await world.decisions.openServerCheck(
            coordinator.chatId,
            topic: 'login',
            markdown: '# Log Claude in',
          );
        });

        group(
          'when you answer it Done with the send id "s6", which settles it, '
          'and send that again with that id,',
          () {
            late DecisionEntry first;
            late DecisionEntry again;

            setUp(() async {
              first = await endpoints.decisions.answer(
                asOwner(sessionBuilder),
                checkId,
                1,
                [],
                null,
                sendId: 's6',
              );
              await until(
                () =>
                    world.decisions.rowOf(checkId)?.state ==
                    DecisionState.settled,
                what: 'its Done settling it',
              );
              again = await endpoints.decisions.answer(
                asOwner(sessionBuilder),
                checkId,
                1,
                [],
                null,
                sendId: 's6',
              );
            });

            test(
              'then the second is answered with the first\'s entry, '
              'and not refused as settled.',
              () {
                expect(jsonEncode(again.toJson()), jsonEncode(first.toJson()));
              },
            );

            test('then the first\'s entry carries its send id.', () {
              expect(first.sendId, 's6');
            });

            test('then its thread holds one answer, with its send id.', () {
              expect(
                entriesOf(world.threadOf(coordinator, 'login', 'c1')).where(
                  (entry) => entry.startsWith('answer '),
                ),
                ['answer n1 s6'],
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
