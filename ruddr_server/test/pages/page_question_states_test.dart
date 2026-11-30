import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/saved_on_copy.dart';

/// Where Try it opens: options A and B, neither drawn on the page.
const tryIt =
    '# Where does Try it open?\n'
    '## A. An overlay with its own instance {rec}\n'
    '## B. In the App tab';

/// A page's question pinned to a state the page declares (S254;
/// decisions.md, A page is published with its decision: "A question
/// pinned with `--at` to a state its page doesn't have is refused, and the
/// refusal names the states it has"): a page declares its states on its
/// sections, `data-states`, each at `#<section>-<state>`, and `--at` and an
/// option's `{#…}` name one of them, as the version the owner reads the
/// question on declares them: the page's latest for `decision open`, the
/// one `page publish` writes of its file.
void main() {
  withServerpod(
    'A page\'s question pinned to its states',
    (sessionBuilder, _) {
      group(
        'Given the page on "needs-you" at v1, its section list declaring the states now, a and e,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String repository;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'needs-you/index.html',
              '<section id="list" data-states="now a e"><p>Drawn</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/needs-you/index.html',
              topic: 'needs-you',
            );
          });

          test(
            'when its agent opens "Where does Try it open?" at "#list-e", '
            'then it opens, at "#list-e".',
            () async {
              final line = await world.decisions.open(
                coordinator.token,
                topic: 'needs-you',
                kind: DecisionKind.one,
                waits: true,
                markdown: tryIt,
                pageAt: '#list-e',
              );

              expect(
                (line, (await world.rowsOf(coordinator)).single.pageAt),
                ('needs-you/p1 · waiting · v1', '#list-e'),
              );
            },
          );

          test(
            'when its agent opens "Where does Try it open?" at "list-e", its state named without its #, '
            'then it opens, at "#list-e".',
            () async {
              final line = await world.decisions.open(
                coordinator.token,
                topic: 'needs-you',
                kind: DecisionKind.one,
                waits: true,
                markdown: tryIt,
                pageAt: 'list-e',
              );

              expect(
                (line, (await world.rowsOf(coordinator)).single.pageAt),
                ('needs-you/p1 · waiting · v1', '#list-e'),
              );
            },
          );

          test(
            'when its agent opens "Where does Try it open?" at "#list-x", '
            'then it is refused, naming the page\'s states, and opens nothing.',
            () async {
              final refusal = await world.decisions
                  .open(
                    coordinator.token,
                    topic: 'needs-you',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown: tryIt,
                    pageAt: '#list-x',
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (
                  (refusal as AgentException?)?.message,
                  (await world.rowsOf(coordinator)).length,
                ),
                (
                  'needs-you has no #list-x; its states: #list-now, #list-a, '
                      '#list-e',
                  0,
                ),
              );
            },
          );

          test(
            'when its agent opens "Where does Try it open?" at "#list-a", its option B drawn at "#list-e", '
            'then it opens, B at "#list-e".',
            () async {
              final line = await world.decisions.open(
                coordinator.token,
                topic: 'needs-you',
                kind: DecisionKind.one,
                waits: true,
                markdown:
                    '# Where does Try it open?\n'
                    '## A. An overlay with its own instance {rec}\n'
                    '## B. In the App tab {#list-e}',
                pageAt: '#list-a',
              );
              final row = (await world.rowsOf(coordinator)).single;
              final blocks = (await world.viewing(
                row.id!,
              )).first.version!.blocks;

              expect(
                (line, blocks[2].address, blocks[3].address),
                ('needs-you/p1 · waiting · v1', null, '#list-e'),
              );
            },
          );

          test(
            'when its agent opens "Where does Try it open?" at "#list-a", its option B drawn at "#list-x", '
            'then it is refused, naming the page\'s states, and opens nothing.',
            () async {
              final refusal = await world.decisions
                  .open(
                    coordinator.token,
                    topic: 'needs-you',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown:
                        '# Where does Try it open?\n'
                        '## A. An overlay with its own instance {rec}\n'
                        '## B. In the App tab {#list-x}',
                    pageAt: '#list-a',
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (
                  (refusal as AgentException?)?.message,
                  (await world.rowsOf(coordinator)).length,
                ),
                (
                  'needs-you has no #list-x for option B; its states: '
                      '#list-now, #list-a, #list-e',
                  0,
                ),
              );
            },
          );

          test(
            'when a save drops the state e from its file while its agent publishes v2 with "Where does Try it open?" at "#list-e", '
            'then it is refused, naming the states the save left, and the page stays at v1 with no question.',
            () async {
              final refusal =
                  await savedOnCopy(
                    '$repository/needs-you/index.html',
                    '<section id="list" data-states="now a"><p>Drawn</p></section>',
                    () => world.pages.publish(
                      coordinator.token,
                      topic: 'needs-you',
                      decision: tryIt,
                      pageAt: '#list-e',
                    ),
                  ).then<Object?>(
                    (_) => null,
                    onError: (Object error) => error,
                  );

              expect(
                (
                  (refusal as AgentException?)?.message,
                  (await world.pageRowsOf(coordinator)).single.latestVersion,
                  (await world.rowsOf(coordinator)).length,
                ),
                (
                  'needs-you has no #list-e; its states: #list-now, #list-a',
                  1,
                  0,
                ),
              );
            },
          );

          group('and its file since saved declaring the state x too,', () {
            setUp(() async {
              await writeIn(
                repository,
                'needs-you/index.html',
                '<section id="list" data-states="now a e x"><p>Drawn</p></section>',
              );
            });

            test(
              'when its agent opens "Where does Try it open?" at "#list-x", '
              'then it is refused, naming v1\'s states: the page you read.',
              () async {
                final refusal = await world.decisions
                    .open(
                      coordinator.token,
                      topic: 'needs-you',
                      kind: DecisionKind.one,
                      waits: true,
                      markdown: tryIt,
                      pageAt: '#list-x',
                    )
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );

                expect(
                  (refusal as AgentException?)?.message,
                  'needs-you has no #list-x; its states: #list-now, #list-a, '
                  '#list-e',
                );
              },
            );

            test(
              'when its agent publishes v2 with "Where does Try it open?" at "#list-x", '
              'then v2 is published with it, at "#list-x".',
              () async {
                final line = await world.pages.publish(
                  coordinator.token,
                  topic: 'needs-you',
                  decision: tryIt,
                  pageAt: '#list-x',
                );

                expect(
                  (line, (await world.rowsOf(coordinator)).single.pageAt),
                  ('needs-you · v2 · opened p1', '#list-x'),
                );
              },
            );
          });

          group('and its file since saved declaring the states now and a alone,', () {
            setUp(() async {
              await writeIn(
                repository,
                'needs-you/index.html',
                '<section id="list" data-states="now a"><p>Drawn</p></section>',
              );
            });

            test(
              'when its agent publishes v2 with "Where does Try it open?" at "#list-e", '
              'then it is refused, naming the file\'s states, and the page stays at v1 with no question.',
              () async {
                final refusal = await world.pages
                    .publish(
                      coordinator.token,
                      topic: 'needs-you',
                      decision: tryIt,
                      pageAt: '#list-e',
                    )
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );

                expect(
                  (
                    (refusal as AgentException?)?.message,
                    (await world.pageRowsOf(coordinator)).single.latestVersion,
                    (await world.rowsOf(coordinator)).length,
                  ),
                  (
                    'needs-you has no #list-e; its states: #list-now, #list-a',
                    1,
                    0,
                  ),
                );
              },
            );

            test(
              'when its agent publishes v2 with "Where does Try it open?" at "#list-a", its option B drawn at "#list-e", '
              'then it is refused, naming the file\'s states, and the page stays at v1 with no question.',
              () async {
                final refusal = await world.pages
                    .publish(
                      coordinator.token,
                      topic: 'needs-you',
                      decision:
                          '# Where does Try it open?\n'
                          '## A. An overlay with its own instance {rec}\n'
                          '## B. In the App tab {#list-e}',
                      pageAt: '#list-a',
                    )
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );

                expect(
                  (
                    (refusal as AgentException?)?.message,
                    (await world.pageRowsOf(coordinator)).single.latestVersion,
                    (await world.rowsOf(coordinator)).length,
                  ),
                  (
                    'needs-you has no #list-e for option B; its states: '
                        '#list-now, #list-a',
                    1,
                    0,
                  ),
                );
              },
            );

            group(
              'and its agent\'s publish of v2 with "Where does Try it open?" at "#list-e" refused,',
              () {
                late Object? refusal;

                setUp(() async {
                  refusal = await world.pages
                      .publish(
                        coordinator.token,
                        topic: 'needs-you',
                        decision: tryIt,
                        pageAt: '#list-e',
                      )
                      .then<Object?>(
                        (_) => null,
                        onError: (Object error) => error,
                      );
                });

                test(
                  'when its agent publishes the file with no question, '
                  'then it is published as v2: the refused one took no number.',
                  () async {
                    final line = await world.pages.publish(
                      coordinator.token,
                      topic: 'needs-you',
                    );

                    expect(
                      (refusal is AgentException, line),
                      (
                        true,
                        'needs-you · v2',
                      ),
                    );
                  },
                );
              },
            );
          });
        },
      );

      group('Given the page on "design" at v1, which declares no states,', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            '<ol id="rules"><li>Drawn</li></ol>',
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
        });

        test(
          'when its agent opens "Where does Try it open?" at "#d-card", '
          'then it is refused, saying to pin it with --on instead.',
          () async {
            final refusal = await world.decisions
                .open(
                  coordinator.token,
                  topic: 'design',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown: tryIt,
                  pageAt: '#d-card',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              'design\'s page declares no states (data-states on an element '
              'with an id), so it has no #d-card: pin its question with --on '
              'instead',
            );
          },
        );

        test(
          'when its agent opens "Where does Try it open?" on "#rules", '
          'then it opens, on "#rules".',
          () async {
            final line = await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: tryIt,
              pageOn: '#rules',
            );

            expect(
              (line, (await world.rowsOf(coordinator)).single.pageOn),
              ('design/p1 · waiting · v1', '#rules'),
            );
          },
        );

        test(
          'when its agent opens "Where does Try it open?" on "#rules", its option B drawn at "#d-card", '
          'then it is refused, saying to leave B\'s state out.',
          () async {
            final refusal = await world.decisions
                .open(
                  coordinator.token,
                  topic: 'design',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown:
                      '# Where does Try it open?\n'
                      '## A. An overlay with its own instance {rec}\n'
                      '## B. In the App tab {#d-card}',
                  pageOn: '#rules',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              'design\'s page declares no states (data-states on an element '
              'with an id), so it has no #d-card for option B: leave its '
              '{#d-card} out',
            );
          },
        );
      });

      group(
        'Given the page on "design" at v1, its section list declaring the state live, and a textarea showing a section that declares the state demo,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'design/index.html',
              '<section id="list" data-states="live"><p>Drawn</p></section>'
                  '<textarea><section id="example" data-states="demo">'
                  '</section></textarea>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
          });

          test(
            'when its agent opens "Where does Try it open?" at "#example-demo", '
            'then it is refused, naming "#list-live" alone: a textarea\'s text is no section.',
            () async {
              final refusal = await world.decisions
                  .open(
                    coordinator.token,
                    topic: 'design',
                    kind: DecisionKind.one,
                    waits: true,
                    markdown: tryIt,
                    pageAt: '#example-demo',
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (refusal as AgentException?)?.message,
                'design has no #example-demo; its states: #list-live',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
