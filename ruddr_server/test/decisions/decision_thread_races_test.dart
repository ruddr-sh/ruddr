import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

void main() {
  withServerpod('A decision thread across writes', (sessionBuilder, _) {
    group(
      'Given a note on preview/p1 at v1 and its patch to v2 waiting for its row write,',
      () {
        late DecisionWorld world;
        late int decisionId;
        late Future<String> patching;
        late Completer<void> release;

        setUpAll(() async {
          final writing = Completer<void>();
          release = Completer<void>();
          var holdWrite = false;
          world = await DecisionWorld.start(
            sessionBuilder,
            decisionSessions: <T>(action) async {
              if (holdWrite) {
                holdWrite = false;
                writing.complete();
                await release.future;
              }
              return action(sessionBuilder.build());
            },
          );
          final caller = await world.coordinatorOf('preview');
          await world.decisions.open(
            caller.token,
            topic: 'preview',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which preview?\n## A. Beside the chat\n## B. A window',
          );
          decisionId = (await world.rowsOf(caller)).single.id!;
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Keep the chat visible.',
          );
          holdWrite = true;
          patching = world.decisions.patch(
            caller.token,
            'preview/p1',
            'A',
            '## A. Beside the chat, with Expand',
          );
          addTearDown(() async {
            if (!release.isCompleted) release.complete();
            await patching;
          });
          await untilDone(writing.future, 'the patch\'s write begun');
        });

        group(
          'when the app opens its stream and writes a note and an answer before the patch finishes,',
          () {
            late List<DecisionViewEvent> events;
            late DecisionEntry note;
            late DecisionEntry answer;

            setUpAll(() async {
              final received = <DecisionViewEvent>[];
              final subscription = world.decisions
                  .get(decisionId)
                  .listen(received.add);
              addTearDown(subscription.cancel);
              final noting = world.decisions.note(
                decisionId,
                version: 1,
                pin: 'B',
                text: 'The other window can wait.',
              );
              final answering = world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
                note: 'Use the side panel.',
              );
              release.complete();
              await patching;
              note = await noting;
              answer = await answering;
              await until(() => received.length >= 3);
              events = List.of(received);
            });

            test(
              'then the snapshot contains v2 and the earlier note and patch exactly once.',
              () {
                expect(events.first.kind, DecisionViewEventKind.snapshot);
                expect(events.first.version!.version, 2);
                expect(
                  events.first.thread!.map(
                    (entry) => [entry.kind, entry.id, entry.version],
                  ),
                  [
                    [DecisionEntryKind.note, 'n1', 1],
                    [DecisionEntryKind.patch, null, 2],
                  ],
                );
              },
            );

            test(
              'then the later note and answer arrive once in receipt order with the version you saw.',
              () {
                expect(
                  events
                      .skip(1)
                      .map(
                        (event) => [
                          event.kind,
                          event.entry!.id,
                          event.entry!.kind,
                          event.entry!.version,
                        ],
                      ),
                  [
                    [
                      DecisionViewEventKind.entry,
                      'n2',
                      DecisionEntryKind.note,
                      1,
                    ],
                    [
                      DecisionViewEventKind.entry,
                      'n3',
                      DecisionEntryKind.answer,
                      1,
                    ],
                  ],
                );
                expect([note.id, answer.id], ['n2', 'n3']);
              },
            );
          },
        );
      },
    );

    group(
      'Given a note n1 and an answer n2 given to its agent, and an unseen reply n3, on a waiting decision,',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          caller = await world.coordinatorOf('preview');
          await world.decisions.open(
            caller.token,
            topic: 'preview',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which preview?\n## A. Beside the chat\n## B. A window',
          );
          decisionId = (await world.rowsOf(caller)).single.id!;
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Keep the chat.',
          );
          await world.nextWatch(caller);
          await world.decisions.answer(
            decisionId,
            version: 1,
            options: ['A'],
            note: 'Use this.',
          );
          await world.nextWatch(caller);
          await world.decisions.reply(
            caller.token,
            'preview/p1',
            'n1',
            'The chat stays.',
          );
        });

        group(
          'when the server restarts, and you add a note,',
          () {
            late DecisionViewEvent snapshot;
            late String watched;
            late Decision row;
            late DecisionEntry added;

            setUpAll(() async {
              await world.restart();
              snapshot = await untilDone(
                world.decisions.get(decisionId).first,
                'a read of its decision',
              );
              row = (await world.rowsOf(caller)).single;
              added = await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'One more detail.',
              );
              watched = await world.nextWatch(caller);
            });

            test(
              'then the app gets the full ordered thread and the unseen reply mark.',
              () {
                expect(
                  snapshot.thread!.map(
                    (entry) => [
                      entry.id,
                      entry.kind,
                      entry.text,
                      entry.replyTo,
                    ],
                  ),
                  [
                    ['n1', DecisionEntryKind.note, 'Keep the chat.', null],
                    ['n2', DecisionEntryKind.answer, 'Use this.', null],
                    ['n3', DecisionEntryKind.reply, 'The chat stays.', 'n1'],
                  ],
                );
                expect(row.replyUnseen, isTrue);
              },
            );

            test(
              'then what is typed into the agent after it is the new note alone: what it had stays given.',
              () {
                expect(
                  watched,
                  'preview/p1 note n4 on the question · “One more detail.”',
                );
              },
            );

            test('then the new note takes the next identity.', () {
              expect(added.id, 'n4');
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
