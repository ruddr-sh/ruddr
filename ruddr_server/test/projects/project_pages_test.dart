import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../support/sessions.dart';

/// A project's kept list carries its pages (S173): every page of its
/// chats that its agent hasn't dropped, an archived chat's too, each as a
/// chat's model holds it, its thread whole, and the questions asked on
/// them, through `projects.watchArtifacts`, at once and then as each
/// moves: a note on a page, a question opened on one before the page that
/// lists it, a note on a question, a page opened, and a page dropped. So
/// the fold of a project's others and Projects' count read one stream,
/// with no page's own view read. The pages and their words are made up.
void main() {
  withServerpod('A project\'s kept pages', (sessionBuilder, endpoints) {
    /// A question to ask on a page, its answers A and B.
    const which =
        '# Which way?\n'
        '## A. Left {rec}\n'
        '## B. Right';

    /// Opens [topic]/index.html in [repository] as [chat]'s page on
    /// [topic], and returns its row's id (mechanics only).
    Future<int> openPage(
      DecisionWorld world,
      Teammate chat,
      String repository,
      String topic,
    ) async {
      await writeIn(repository, '$topic/index.html', '<p>$topic</p>');
      await world.pages.open(
        chat.token,
        file: '$repository/$topic/index.html',
        topic: topic,
      );
      return (await world.pageRowsOf(
        chat,
      )).singleWhere((row) => row.topic == topic).id!;
    }

    /// Your note [text] on page [pageId]'s rules (mechanics only).
    Future<void> noteOn(DecisionWorld world, int pageId, String text) =>
        world.pages.note(
          pageId,
          version: 1,
          path: '#rules',
          element: 'Rules',
          text: text,
        );

    /// Project [projectId]'s kept list as `projects.watchArtifacts`
    /// streams it from [world], watched as a device does until the test or
    /// group ends, its snapshot waited for: what it's told, in order.
    Future<List<ArtifactsEvent>> watching(
      DecisionWorld world,
      int projectId,
    ) async {
      RuddrServices.chatList = world.chats.list;
      addTearDown(() => RuddrServices.chatList = null);
      final told = <ArtifactsEvent>[];
      final watch = endpoints.projects
          .watchArtifacts(asOwner(sessionBuilder), projectId)
          .listen(told.add);
      addTearDown(watch.cancel);
      await until(() => told.isNotEmpty, what: 'the kept list\'s snapshot');
      return told;
    }

    /// The pages [told] tells after its snapshot, in order: each one's
    /// topic, whether its row says it's dropped, and its thread's texts.
    List<({String topic, bool dropped, List<String?> texts})> pagesTold(
      List<ArtifactsEvent> told,
    ) => [
      for (final event in told.skip(1))
        if (event.page case final page?)
          (
            topic: page.page.topic,
            dropped: page.page.droppedAt != null,
            texts: [for (final entry in page.thread) entry.text],
          ),
    ];

    group(
      'Given project app\'s chat "app", holding page "design", with your note "Fewer?" its agent answered "Fewer now." and its question "Which way?", page "docs", and page "gone", which its agent dropped, '
      'and app\'s chat "old", archived, holding page "plans" with your note "Later?", and another project\'s chat holding page "elsewhere",',
      () {
        late DecisionWorld world;
        late int projectId;
        late int questionId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final app = await world.coordinatorInRepository(repository);
          final old = await world.coordinatorInRepository(repository);
          projectId = world.projectOf(app);
          final design = await openPage(world, app, repository, 'design');
          await noteOn(world, design, 'Fewer?');
          await world.pages.reply(app.token, 'design/n1', 'Fewer now.');
          await world.decisions.open(
            app.token,
            topic: 'design',
            kind: DecisionKind.one,
            waits: true,
            markdown: which,
            pageOn: '#rules',
          );
          questionId = (await world.rowsOf(app)).single.id!;
          await openPage(world, app, repository, 'docs');
          await openPage(world, app, repository, 'gone');
          await world.pages.drop(app.token, topic: 'gone');
          final plans = await openPage(world, old, repository, 'plans');
          await noteOn(world, plans, 'Later?');
          // Archived as Archive archives it, its record's mark (S168).
          await world.chats.agents.ask(old.chatId, const m.Archive());
          final other = await gitRepository(name: 'elsewhere');
          await openPage(
            world,
            await world.coordinatorInRepository(other),
            other,
            'elsewhere',
          );
        });

        group('when a device watches app\'s kept list,', () {
          late ArtifactsEvent snapshot;

          setUpAll(() async {
            snapshot = (await watching(world, projectId)).first;
          });

          test(
            'then its snapshot\'s pages are design, docs and plans, in the order they were opened.',
            () {
              expect(
                [for (final page in snapshot.pages!) page.page.topic],
                ['design', 'docs', 'plans'],
              );
            },
          );

          test(
            'then design\'s thread holds your note and its agent\'s answer, which you haven\'t read, and lists its question.',
            () {
              final design = snapshot.pages!.singleWhere(
                (page) => page.page.topic == 'design',
              );
              expect(
                [
                  [for (final entry in design.thread) entry.text],
                  design.unread,
                  design.questions,
                ],
                [
                  ['Fewer?', 'Fewer now.'],
                  ['n1'],
                  [questionId],
                ],
              );
            },
          );

          test(
            'then plans, the archived chat\'s page, holds your note "Later?".',
            () {
              final plans = snapshot.pages!.singleWhere(
                (page) => page.page.topic == 'plans',
              );
              expect(
                [for (final entry in plans.thread) entry.text],
                [
                  'Later?',
                ],
              );
            },
          );

          test('then its snapshot\'s questions are "Which way?" alone.', () {
            expect(
              [
                for (final question in snapshot.questions!)
                  question.decision.id,
              ],
              [questionId],
            );
          });
        });
      },
    );

    group(
      'Given project app\'s chat "app", holding page "docs", and app\'s chat "old", archived, holding page "plans", and another project\'s chat holding page "elsewhere", '
      'and a device watching app\'s kept list,',
      () {
        late DecisionWorld world;
        late Teammate app;
        late String repository;
        late int plans;
        late int elsewhere;
        late List<ArtifactsEvent> told;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          app = await world.coordinatorInRepository(repository);
          final old = await world.coordinatorInRepository(repository);
          await openPage(world, app, repository, 'docs');
          plans = await openPage(world, old, repository, 'plans');
          // Archived as Archive archives it, its record's mark (S168).
          await world.chats.agents.ask(old.chatId, const m.Archive());
          final other = await gitRepository(name: 'elsewhere');
          elsewhere = await openPage(
            world,
            await world.coordinatorInRepository(other),
            other,
            'elsewhere',
          );
          told = await watching(world, world.projectOf(app));
        });

        test(
          'when you write a note "Away?" on elsewhere, then "Later?" on plans, the archived chat\'s page, '
          'then the watch is told plans alone, holding "Later?".',
          () async {
            await noteOn(world, elsewhere, 'Away?');
            await noteOn(world, plans, 'Later?');
            await until(
              () =>
                  pagesTold(told).any((page) => page.texts.contains('Later?')),
              what: 'plans holding "Later?"',
            );

            final pages = pagesTold(told);
            expect(
              [
                {for (final page in pages) (page.topic, page.dropped)},
                pages.last.texts,
              ],
              [
                {('plans', false)},
                ['Later?'],
              ],
            );
          },
        );

        test(
          'when its agent asks "Which way?" on docs, '
          'then the watch is told the question before docs listing it.',
          () async {
            await world.decisions.open(
              app.token,
              topic: 'docs',
              kind: DecisionKind.one,
              waits: true,
              markdown: which,
              pageOn: '#rules',
            );
            final questionId = (await world.rowsOf(app)).single.id!;
            List<String> order() => [
              for (final event in told.skip(1))
                if (event.question?.decision.id == questionId)
                  'question'
                else if (event.page?.questions.contains(questionId) ?? false)
                  'docs listing it',
            ];
            await until(
              () => order().contains('docs listing it'),
              what: 'docs listing its question',
            );

            expect(order().first, 'question');
          },
        );

        test(
          'when its agent opens page "notes", '
          'then the watch is told notes alone.',
          () async {
            await openPage(world, app, repository, 'notes');
            await until(
              () => pagesTold(told).isNotEmpty,
              what: 'a page after it',
            );

            expect(
              {
                for (final page in pagesTold(told)) (page.topic, page.dropped),
              },
              {('notes', false)},
            );
          },
        );

        test(
          'when its agent drops docs, '
          'then the watch is told docs alone once more, its row dropped.',
          () async {
            await world.pages.drop(app.token, topic: 'docs');
            await until(
              () => pagesTold(told).isNotEmpty,
              what: 'a page after it',
            );

            expect(
              [
                for (final page in pagesTold(told)) (page.topic, page.dropped),
              ],
              [('docs', true)],
            );
          },
        );
      },
    );

    group(
      'Given project app\'s chat "app", holding page "docs" with its question "Which way?", and a device watching app\'s kept list,',
      () {
        late DecisionWorld world;
        late int questionId;
        late List<ArtifactsEvent> told;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final app = await world.coordinatorInRepository(repository);
          await openPage(world, app, repository, 'docs');
          await world.decisions.open(
            app.token,
            topic: 'docs',
            kind: DecisionKind.one,
            waits: true,
            markdown: which,
            pageOn: '#rules',
          );
          questionId = (await world.rowsOf(app)).single.id!;
          told = await watching(world, world.projectOf(app));
        });

        group('when you write a note "Why left?" on the question,', () {
          setUpAll(() async {
            await world.decisions.note(
              questionId,
              version: 1,
              pin: 'q',
              text: 'Why left?',
            );
            await until(
              () => told.any(
                (event) =>
                    event.question?.thread.any(
                      (entry) => entry.text == 'Why left?',
                    ) ??
                    false,
              ),
              what: 'the question holding "Why left?"',
            );
          });

          test('then the watch is told the question, holding "Why left?".', () {
            final questions = [
              for (final event in told.skip(1)) ?event.question,
            ];
            expect(
              [
                questions.last.decision.id,
                [for (final entry in questions.last.thread) entry.text],
              ],
              [
                questionId,
                ['Why left?'],
              ],
            );
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
