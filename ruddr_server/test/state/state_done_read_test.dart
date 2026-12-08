import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// A done item goes once read, in a chat with no team (S367; state-r3/p1
/// A; state.md, One list, for a chat with no team: a row leaves once it's
/// done and you've read it): a read of its done version, by ✓, a rest, a
/// click or Mark all read, clears it as Clear all did, told as gone. A
/// team's items, which Ruddr writes from its units, stay.
void main() {
  withServerpod(
    'A done item goes once read',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator working alone, its feature retry in progress at 12:00 and done with "Retries hold" at 12:05, v2, '
        'and the app watching its state,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'retry',
              kind: StateItemKind.feature,
              title: 'Retries',
              markdown: 'Retrying on a timeout',
            );
            world.clock = DateTime(2026, 12, 7, 12, 5);
            await world.state.done(coordinator.token, 'retry', 'Retries hold');
            events = await world.watching(coordinator.chatId);
          });

          test(
            'when you read retry up to v2, its done version, '
            'then the app is told it went (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 2);
              await until(() => events.length > 1, what: 'a change told');

              expect(
                [
                  for (final event in events.skip(1)) (event.kind, event.gone),
                ],
                [(StateEventKind.gone, 'retry')],
              );
            },
          );

          test(
            'when you mark all read at 12:05, v2\'s time, '
            'then the app is told it went, after the mark (state-r3/p1 A).',
            () async {
              await world.state.seen(
                coordinator.chatId,
                DateTime(2026, 12, 7, 12, 5).toUtc(),
              );
              await until(
                () => events.any((event) => event.kind == StateEventKind.gone),
                what: 'retry gone',
              );

              expect(
                [
                  for (final event in events.skip(1))
                    if (event.kind != StateEventKind.changed)
                      (event.kind, event.gone),
                ],
                [(StateEventKind.seen, null), (StateEventKind.gone, 'retry')],
              );
            },
          );

          test(
            'when you tap retry, which reads it up to v2, and the app then asks for its history, '
            'then its history holds both its lines, the newest first (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 2);

              final history = await world.state.blockOf(
                coordinator.chatId,
                'retry',
              );

              expect(
                [for (final line in history!.lines) line.text],
                [
                  'Retries hold',
                  'Retrying on a timeout',
                ],
              );
            },
          );

          test(
            'when you read retry up to v2, then a new watch starts, '
            'then its snapshot holds no item (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 2);

              final watched = await world.watching(coordinator.chatId);

              expect(watched.first.blocks, isEmpty);
            },
          );

          test(
            'when you mark all read at 12:05, v2\'s time, then a new watch starts, '
            'then its snapshot holds no item (state-r3/p1 A).',
            () async {
              await world.state.seen(
                coordinator.chatId,
                DateTime(2026, 12, 7, 12, 5).toUtc(),
              );

              final watched = await world.watching(coordinator.chatId);

              expect(watched.first.blocks, isEmpty);
            },
          );

          test(
            'when you read retry up to v2, then the chat\'s model is read, '
            'then it holds no item (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 2);

              final (state: model, told: _) = await world.state.stateOf(
                coordinator.chatId,
              );

              expect(model.blocks, isEmpty);
            },
          );

          test(
            'when you read retry up to v2, then its agent shows its state, '
            'then it holds no item (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 2);

              final shown = await world.state.show(coordinator.token);

              expect(shown, 'no state');
            },
          );

          test(
            'when you read retry up to v2 on the desktop, then again on the phone, as both showed it, '
            'then neither read is refused (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 2);
              final failure = await failureOf(
                () => world.state.read(coordinator.chatId, 'retry', 2),
              );

              expect(failure, isNull);
            },
          );

          test(
            'when you read retry up to v1, its line before it was done, '
            'then it stays, done, new since v1 (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 1);

              final view = await world.viewOf(coordinator, 'retry');
              expect(
                [view.droppedAt != null, view.news?.readVersion],
                [true, 1],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator working alone, its feature release with your question q1 typed to its agent, done at v2 and read up to v2, so gone from its list, '
        'and the app watching its state,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'release',
              kind: StateItemKind.feature,
              title: 'First release',
              markdown: 'Package the first release',
            );
            await world.state.ask(
              coordinator.chatId,
              'release',
              'Which checks ran?',
            );
            await world.typedUpTo(coordinator, 'release', 1);
            await world.state.done(
              coordinator.token,
              'release',
              'First release shipped',
            );
            await world.state.read(coordinator.chatId, 'release', 2);
            events = await world.watching(coordinator.chatId);
          });

          /// Sets the headline as [line] and waits for the watch to be told
          /// it, after all told before it (mechanics only).
          Future<void> fenced(String line) async {
            await world.state.set(coordinator.token, 'now', markdown: line);
            await until(
              () => events.any((event) => event.block?.block == 'now'),
              what: 'the headline told',
            );
          }

          test(
            'when its agent answers q1, '
            'then its history holds the answer after your question (state-r3/p1 A).',
            () async {
              await world.state.reply(
                coordinator.token,
                'release',
                'q1',
                'The packaging checks passed.',
              );

              final history = await world.state.blockOf(
                coordinator.chatId,
                'release',
              );

              expect(
                [for (final entry in history!.thread) entry.text],
                [
                  'Which checks ran?',
                  'The packaging checks passed.',
                ],
              );
            },
          );

          test(
            'when its agent answers q1, then sets its headline, '
            'then the watch is told no change of release (state-r3/p1 A).',
            () async {
              await world.state.reply(
                coordinator.token,
                'release',
                'q1',
                'The packaging checks passed.',
              );
              await fenced('Answered the release question');

              expect(
                [
                  for (final event in events)
                    if (event.block?.block == 'release') event.kind,
                ],
                isEmpty,
              );
            },
          );

          test(
            'when its agent finishes release again, '
            'then the done is refused as no such item, and its history keeps both its lines (state-r3/p1 A).',
            () async {
              final failure = await failureOf(
                () => world.state.done(
                  coordinator.token,
                  'release',
                  'First release shipped',
                ),
              );
              final history = await world.state.blockOf(
                coordinator.chatId,
                'release',
              );

              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              );
              expect(
                [for (final line in history!.lines) line.text],
                [
                  'First release shipped',
                  'Package the first release',
                ],
              );
            },
          );

          test(
            'when its agent starts its first teammate, server-implementer, then a new watch starts, '
            'then its snapshot lists no item, release still gone (state-r3/p1 A).',
            () async {
              await world.memberOf(
                coordinator,
                'implementer',
                name: 'server-implementer',
              );

              final watched = await world.watching(coordinator.chatId);

              expect([
                for (final view in watched.first.blocks!) view.block,
              ], isEmpty);
            },
          );

          test(
            'when its agent makes release anew as the feature "Second release", then a new watch starts, '
            'then its snapshot lists release as Second release at v3, its history holding its line over the gone item\'s (state-r3/p1 A).',
            () async {
              await world.state.item(
                coordinator.token,
                'release',
                kind: StateItemKind.feature,
                title: 'Second release',
                markdown: 'Package the second release',
              );

              final watched = await world.watching(coordinator.chatId);
              final history = await world.state.blockOf(
                coordinator.chatId,
                'release',
              );

              expect(
                [
                  for (final view in watched.first.blocks!)
                    (view.block, view.title, view.version),
                ],
                [('release', 'Second release', 3)],
              );
              expect(
                [for (final line in history!.lines) line.text],
                [
                  'Package the second release',
                  'First release shipped',
                  'Package the first release',
                ],
              );
            },
          );

          test(
            'when its agent makes release anew and finishes it at v4, and the phone\'s read of v2, sent before, then comes, '
            'then a new watch still lists release (state-r3/p1 A).',
            () async {
              await world.state.item(
                coordinator.token,
                'release',
                kind: StateItemKind.feature,
                title: 'Second release',
                markdown: 'Package the second release',
              );
              await world.state.done(
                coordinator.token,
                'release',
                'Second release shipped',
              );
              await world.state.read(coordinator.chatId, 'release', 2);

              final watched = await world.watching(coordinator.chatId);

              expect(
                [
                  for (final view in watched.first.blocks!)
                    (view.block, view.version),
                ],
                [('release', 4)],
              );
            },
          );

          test(
            'when its agent makes release anew and you ask it a question, '
            'then the question is q2 (state-r3/p1 A).',
            () async {
              await world.state.item(
                coordinator.token,
                'release',
                kind: StateItemKind.feature,
                title: 'Second release',
                markdown: 'Package the second release',
              );

              final asked = await world.state.ask(
                coordinator.chatId,
                'release',
                'Is it signed?',
              );

              expect(asked.id, 'q2');
            },
          );

          test(
            'when its agent makes release anew, then answers your q1 on the gone item, then sets its headline, '
            'then the watch is told release made anew alone, no change for the answer (state-r3/p1 A).',
            () async {
              await world.state.item(
                coordinator.token,
                'release',
                kind: StateItemKind.feature,
                title: 'Second release',
                markdown: 'Package the second release',
              );
              await world.state.reply(
                coordinator.token,
                'release',
                'q1',
                'The packaging checks passed.',
              );
              await fenced('Answered the release question');

              expect(
                [
                  for (final event in events)
                    if (event.block?.block == 'release')
                      (event.kind, event.block?.version),
                ],
                [(StateEventKind.changed, 3)],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator with a member, server-implementer, its feature retry, written before the member came, done at v2,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'retry',
              kind: StateItemKind.feature,
              title: 'Retries',
              markdown: 'Retrying on a timeout',
            );
            await world.state.done(coordinator.token, 'retry', 'Retries hold');
            await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
          });

          test(
            'when you read retry up to v2, then the chat\'s model is read, '
            'then it still holds retry (state-r3/p1 A).',
            () async {
              await world.state.read(coordinator.chatId, 'retry', 2);

              final (state: model, told: _) = await world.state.stateOf(
                coordinator.chatId,
              );

              expect([for (final view in model.blocks) view.block], ['retry']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
