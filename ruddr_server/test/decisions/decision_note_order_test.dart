import 'dart:async';

import 'package:ruddr_server/src/agents/owner_voice.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Your note's reply comes first, and what can't refuse it comes after
/// (S155), but its thread's entry is told as it's stored, so a view opened
/// after it and an agent's write after it see it in order, and summing its
/// row again later sums the row as it is then.
void main() {
  withServerpod('Your note, in order', (sessionBuilder, endpoints) {
    group(
      'Given shell/p1 at version 1, asking "Where?", viewed, and an earlier call\'s work after its reply still running,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int id;
        late List<DecisionViewEvent> viewed;
        late Completer<void> earlierWork;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          coordinator = await world.coordinatorOf('app');
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where?\nContext.\n'
                '## A. Docked {rec}\nAt the side.\n'
                '## B. Separate\nIn a window.',
          );
          id = (await world.rowsOf(coordinator)).single.id!;
          viewed = await world.viewing(id);
          final running = Completer<void>();
          earlierWork = Completer<void>();
          addTearDown(() {
            if (!earlierWork.isCompleted) earlierWork.complete();
          });
          await OwnerVoice().speak(
            sessionBuilder.build(),
            () => OwnerVoice.afterReply(() async {
              running.complete();
              await earlierWork.future;
            }),
          );
          await untilDone(running.future, 'the earlier work to start');
        });

        group(
          'when you note its question "Please clarify.", its agent patches the question to "Where now?", a view opens, and the earlier work ends last,',
          () {
            late int storedVersion;
            late Decision kept;
            late List<DecisionViewEvent> openedAfter;

            setUpAll(() async {
              await endpoints.decisions.note(
                asOwner(sessionBuilder),
                id,
                1,
                'q',
                'Please clarify.',
              );
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'q',
                '# Where now?',
              );
              storedVersion = (await world.rowsOf(
                coordinator,
              )).single.latestVersion;
              openedAfter = await world.viewing(id);
              final drained = Completer<void>();
              await OwnerVoice().speak(
                sessionBuilder.build(),
                () => OwnerVoice.afterReply(drained.complete),
              );
              earlierWork.complete();
              await untilDone(
                drained.future,
                'the work behind the earlier one',
              );
              await pumpEventQueue();
              kept = world.decisions.decisionIn(
                world.projectOf(coordinator),
                'shell/p1',
              )!;
            });

            test(
              'then the row kept is the one stored, at version 2, asking "Where now?".',
              () {
                expect(
                  (storedVersion, kept.latestVersion, kept.question),
                  (2, 2, 'Where now?'),
                );
              },
            );

            test(
              'then the view open before is told your note, then the patch.',
              () {
                expect(
                  [
                    for (final event in viewed)
                      if (event.entry case final entry?) entry.kind,
                  ],
                  [DecisionEntryKind.note, DecisionEntryKind.patch],
                );
              },
            );

            test('then the view opened after it has your note once.', () {
              expect(
                [
                  for (final event in openedAfter)
                    for (final entry in [...?event.thread, ?event.entry])
                      if (entry.kind == DecisionEntryKind.note) entry.id,
                ],
                ['n1'],
              );
            });
          },
        );
      },
    );

    group(
      'Given shell/p1, asking "Where?", and your note "Please clarify." on it stored by a call in your voice that hasn\'t replied yet,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int id;
        late Completer<void> reply;
        late Future<void> call;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          coordinator = await world.coordinatorOf('app');
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where?\nContext.\n'
                '## A. Docked {rec}\nAt the side.\n'
                '## B. Separate\nIn a window.',
          );
          id = (await world.rowsOf(coordinator)).single.id!;
          reply = Completer<void>();
          addTearDown(() {
            if (!reply.isCompleted) reply.complete();
          });
          final stored = Completer<void>();
          call = OwnerVoice().speak(sessionBuilder.build(), () async {
            await world.decisions.note(
              id,
              version: 1,
              pin: 'q',
              text: 'Please clarify.',
            );
            stored.complete();
            await reply.future;
          });
          await untilDone(stored.future, 'your note stored');
        });

        group(
          'when a view opens, its agent patches the question to "Where now?", and the call replies last,',
          () {
            late List<DecisionViewEvent> viewed;

            setUpAll(() async {
              viewed = [];
              final view = world.decisions.get(id).listen(viewed.add);
              addTearDown(view.cancel);
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'q',
                '# Where now?',
              );
              reply.complete();
              await call;
              await until(() => viewed.length >= 2, what: 'the view told');
              await pumpEventQueue();
            });

            test('then the view has your note once, in its snapshot.', () {
              expect(
                [
                  for (final event in viewed)
                    for (final entry in [...?event.thread, ?event.entry])
                      if (entry.kind == DecisionEntryKind.note) entry.id,
                ],
                ['n1'],
              );
            });

            test('then the view is told the patch, after its snapshot.', () {
              expect(
                [
                  for (final event in viewed) [event.kind, event.entry?.kind],
                ],
                [
                  [DecisionViewEventKind.snapshot, null],
                  [DecisionViewEventKind.entry, DecisionEntryKind.patch],
                ],
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
