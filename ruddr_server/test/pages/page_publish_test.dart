import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// `ruddr page publish` and `ruddr note resolve` (decisions.md, The agent
/// resolves a note with the version that answers it; S52): a round ends
/// with one version, from the file as it is then, and the notes it
/// answers closed, as far as their words had reached the agent; writing
/// in a closed note opens it again.
void main() {
  withServerpod('A page\'s round', (sessionBuilder, _) {
    /// [caller]'s page on "design", its file design/index.html "v1",
    /// taking your notes as [notes] says when given, with your note n1 "Too
    /// hard?" on #rules; returns the page's row's id.
    Future<int> openWithNote(
      DecisionWorld world,
      String repository,
      Teammate caller, {
      PageNotes? notes,
    }) async {
      await writeIn(repository, 'design/index.html', 'v1');
      await world.pages.open(
        caller.token,
        file: '$repository/design/index.html',
        topic: 'design',
      );
      final pageId = (await world.pageRowsOf(caller)).single.id!;
      if (notes != null) await world.pages.setNotes(pageId, notes);
      await world.pages.note(
        pageId,
        version: 1,
        path: '#rules',
        element: 'Rules',
        text: 'Too hard?',
      );
      return pageId;
    }

    /// The text of [path] in version [version] of page [pageId].
    Future<String> fileIn(
      DecisionWorld world,
      int pageId,
      int version,
      String path,
    ) async => utf8.decode(
      (await world.pages.file(pageId, version, path)).buffer.asUint8List(),
    );

    group(
      'Given the page on "design", its notes at once, with your note n1 its agent was given, the question p1 opened on it since, and your later write n2 in n1\'s thread it wasn\'t, going into its agent with hc\'s answer held,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;
        late List<PageViewEvent> events;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          pageId = await openWithNote(
            world,
            repository,
            coordinator,
            notes: PageNotes.atOnce,
          );
          await world.nextWatch(coordinator);
          await world.decisions.open(
            coordinator.token,
            topic: 'design',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
            pageOn: '#rules',
          );
          world.holdTypingInto(coordinator);
          await world.pages.write(pageId, 'n1', 'And the App tab?');
          await until(() => world.typedInto(coordinator.agent.id).length > 1);
          events = await world.pageViewing(pageId);
        });

        group(
          'when its file changes to "v2" and its agent publishes, answering n1,',
          () {
            late String line;
            late String first;
            late String second;
            late PageEntry entry;

            setUpAll(() async {
              await writeIn(repository, 'design/index.html', 'v2');
              line = await world.pages.publish(
                coordinator.token,
                topic: 'design',
                answers: ['n1'],
              );
              first = await fileIn(world, pageId, 1, 'design/index.html');
              second = await fileIn(world, pageId, 2, 'design/index.html');
              entry = events
                  .where((event) => event.kind == PageViewEventKind.entry)
                  .last
                  .entry!;
            });

            test(
              'then it prints v2, with n1 still open by words its agent hasn\'t had, and p1 opened.',
              () {
                expect(
                  line,
                  'design · v2 · still open, with words you haven\'t had: n1 '
                  '· opened p1',
                );
              },
            );

            test('then v2 is the file as it is now, and v1 as it was.', () {
              expect((first, second), ('v1', 'v2'));
            });

            test('then the app\'s stream gets v2.', () {
              expect(
                [
                  for (final event in events)
                    if (event.kind == PageViewEventKind.version)
                      event.version!.version,
                ],
                [2],
              );
            });

            test(
              'then its thread\'s entry names v2, the note it answers, what its agent had been given, and p1.',
              () {
                expect(
                  [
                    entry.kind,
                    entry.version,
                    entry.answers,
                    entry.upTo,
                    entry.questions,
                  ],
                  [
                    PageEntryKind.version,
                    2,
                    ['n1'],
                    1,
                    ['p1'],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the page on "design", its notes at once, with your note n1 and your write n2 in its thread, both given to its agent,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          final pageId = await openWithNote(
            world,
            repository,
            coordinator,
            notes: PageNotes.atOnce,
          );
          await world.pages.write(pageId, 'n1', 'And the App tab?');
          await world.nextWatchLines(coordinator, 2);
        });

        test(
          'when its agent publishes, answering design/n2, '
          'then it prints v2 with n1, n2\'s note, resolved.',
          () async {
            expect(
              await world.pages.publish(
                coordinator.token,
                topic: 'design',
                answers: ['design/n2'],
              ),
              'design · v2 · resolved n1',
            );
          },
        );
      },
    );

    group(
      'Given the page on "design", its notes at once, with your note n1 resolved, and a later write n2 in its thread, going into its agent with hc\'s answer held,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late Completer<void> release;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          final pageId = await openWithNote(
            world,
            repository,
            coordinator,
            notes: PageNotes.atOnce,
          );
          await world.nextWatch(coordinator);
          await world.pages.resolve(coordinator.token, 'design/n1');
          release = world.holdTypingInto(coordinator);
          await world.pages.write(pageId, 'n1', 'Not yet');
          await until(() => world.typedInto(coordinator.agent.id).length > 1);
        });

        test(
          'when its agent resolves n1 before hc takes n2, '
          'then it says n1 is still open, with words it hasn\'t had.',
          () async {
            expect(
              await world.pages.resolve(coordinator.token, 'design/n1'),
              'design/n1 · still open, with words you haven\'t had',
            );
          },
        );

        test(
          'when hc takes n2, and its agent resolves n1, '
          'then it says n1 is resolved.',
          () async {
            release.complete();
            await world.nextWatch(coordinator);

            expect(
              await world.pages.resolve(coordinator.token, 'design/n1'),
              'design/n1 · resolved',
            );
          },
        );
      },
    );

    group(
      'Given the page on "design", its clock moving a microsecond each time it\'s read, all of it within one millisecond, '
      'and the question p1 asked on it in the millisecond it opened,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUp(() async {
          var now = DateTime.utc(2026, 12, 23, 12);
          world = await DecisionWorld.start(
            sessionBuilder,
            now: () => now = now.add(const Duration(microseconds: 1)),
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', 'v1');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          await world.decisions.open(
            coordinator.token,
            topic: 'design',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
            pageOn: '#rules',
          );
        });

        test(
          'when its agent publishes v2, '
          'then it prints v2 with p1 opened (S666).',
          () async {
            await writeIn(repository, 'design/index.html', 'v2');

            expect(
              await world.pages.publish(coordinator.token, topic: 'design'),
              'design · v2 · opened p1',
            );
          },
        );

        test(
          'when its agent publishes v2, asks p2 on it in v2\'s millisecond, and publishes v3, '
          'then v3 prints p2 opened, and not p1 again (S666).',
          () async {
            await writeIn(repository, 'design/index.html', 'v2');
            await world.pages.publish(coordinator.token, topic: 'design');
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# How wide?\n## A. Narrow\n## B. Wide',
              pageOn: '#rules',
            );
            await writeIn(repository, 'design/index.html', 'v3');

            expect(
              await world.pages.publish(coordinator.token, topic: 'design'),
              'design · v3 · opened p2',
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" open by its coordinator, and a second coordinator in its project,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late Teammate second;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await openWithNote(world, repository, coordinator);
          second = await world.coordinatorBeside(coordinator);
        });

        test(
          'when the second publishes "design", '
          'then it is refused, as another chat\'s page.',
          () async {
            final refusal = await world.pages
                .publish(second.token, topic: 'design')
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              'design\'s page is another chat\'s: `ruddr page open` it to '
              'take it',
            );
          },
        );

        test(
          'when its coordinator publishes, answering n9, '
          'then it is refused, as no note of the page\'s.',
          () async {
            final refusal = await world.pages
                .publish(coordinator.token, topic: 'design', answers: ['n9'])
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              'design has no note n9',
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
