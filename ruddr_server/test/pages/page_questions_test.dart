import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// Where Try it opens: options A and B.
const tryIt =
    '# Where does Try it open?\n'
    '## A. An overlay with its own instance {rec}\n'
    '## B. In the App tab';

/// A page's questions (decisions.md, A page's questions live in the app,
/// pinned to the page; S52): decisions of its topic, pinned to the state
/// and the element they decide, and with `--from` started from one of the
/// page's notes, copied in as already given to the agent.
void main() {
  withServerpod('A page\'s questions', (sessionBuilder, _) {
    group(
      'Given the page on "design", its notes at once, with your note n1 "Can\'t this be too hard for real projects?", given to its agent,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            '<section id="d" data-states="card"><p>Drawn</p></section>',
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          final pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.pages.setNotes(pageId, PageNotes.atOnce);
          await world.pages.note(
            pageId,
            version: 1,
            path: '#rules > li:nth-of-type(7)',
            element: 'Rule 7',
            text: 'Can\'t this be too hard for real projects?',
          );
          await world.nextWatch(coordinator);
        });

        group(
          'when its agent opens "Where does Try it open?" on design, waited for, at "#d-card" on "#rules > li:nth-of-type(7)", from n1, '
          'and you note its question "Why both?",',
          () {
            late String line;
            late Decision row;
            late List<DecisionEntry> thread;
            late String watched;
            late List<String> chat;

            setUp(() async {
              line = await world.decisions.open(
                coordinator.token,
                topic: 'design',
                kind: DecisionKind.one,
                waits: true,
                markdown: tryIt,
                pageAt: '#d-card',
                pageOn: '#rules > li:nth-of-type(7)',
                fromNote: 'n1',
              );
              row = (await world.rowsOf(coordinator)).single;
              thread = (await world.viewing(row.id!)).first.thread!;
              await world.decisions.note(
                row.id!,
                version: 1,
                pin: 'q',
                text: 'Why both?',
              );
              watched = await world.nextWatch(coordinator);
              chat = [
                for (final item in (await world.chats.streams.page(
                  coordinator.chatId,
                )).items)
                  item.id,
              ];
            });

            test('then it prints design/p1, waiting, at v1.', () {
              expect(line, 'design/p1 · waiting · v1');
            });

            test(
              'then the decision keeps the state, the element and the note it came from.',
              () {
                expect(
                  (row.pageAt, row.pageOn, row.fromNote),
                  ('#d-card', '#rules > li:nth-of-type(7)', 'n1'),
                );
              },
            );

            test(
              'then its thread starts with n1\'s words, as your note on its question.',
              () {
                expect(
                  [
                    for (final entry in thread)
                      (entry.id, entry.kind, entry.pin, entry.text),
                  ],
                  [
                    (
                      'n1',
                      DecisionEntryKind.note,
                      'q',
                      'Can\'t this be too hard for real projects?',
                    ),
                  ],
                );
              },
            );

            test(
              'then what is typed into its agent next is that note alone: its agent had n1.',
              () {
                expect(
                  watched,
                  'design/p1 note n2 on the question · “Why both?”',
                );
              },
            );

            test(
              'then the chat holds the decision\'s card and no line for the copied note.',
              () {
                expect(
                  (
                    chat.contains('decision:${row.id}'),
                    chat.contains('decision:${row.id}:n1'),
                  ),
                  (true, false),
                );
              },
            );
          },
        );

        test(
          'when its agent opens a question from n9, '
          'then it is refused, as no note of the page\'s.',
          () async {
            final refusal = await world.decisions
                .open(
                  coordinator.token,
                  topic: 'design',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown: tryIt,
                  fromNote: 'n9',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              'design has no note n9',
            );
          },
        );
      },
    );

    group('Given a coordinator with no page on "design",', () {
      late DecisionWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await DecisionWorld.start(sessionBuilder);
        coordinator = await world.coordinatorInRepository(
          await gitRepository(name: 'app'),
        );
      });

      test(
        'when it opens a question on design at "#d-card", '
        'then it is refused, as no page on the topic.',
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
            'no page on design in your project',
          );
        },
      );
    });

    group(
      'Given the page on "design" at v1, its section list declaring the state a, with no question on it,',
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
            'design/index.html',
            '<section id="list" data-states="a"><p>Drawn</p></section>',
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
        });

        test(
          'when its agent opens "Where does Try it open?" at "list-a", its state named without its #, '
          'then the decision keeps the state as "#list-a".',
          () async {
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: tryIt,
              pageAt: 'list-a',
            );

            expect((await world.rowsOf(coordinator)).single.pageAt, '#list-a');
          },
        );

        test(
          'when its agent opens "Where does Try it open?" at "#list-a", '
          'then the decision keeps the state as "#list-a".',
          () async {
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: tryIt,
              pageAt: '#list-a',
            );

            expect((await world.rowsOf(coordinator)).single.pageAt, '#list-a');
          },
        );

        test(
          'when its agent publishes v2 with "Where does Try it open?" at "list-a", its state named without its #, '
          'then the question keeps the state as "#list-a".',
          () async {
            await writeIn(
              repository,
              'design/index.html',
              '<section id="list" data-states="a"><p>Drawn again</p></section>',
            );
            await world.pages.publish(
              coordinator.token,
              topic: 'design',
              decision: tryIt,
              pageAt: 'list-a',
            );

            expect((await world.rowsOf(coordinator)).single.pageAt, '#list-a');
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
