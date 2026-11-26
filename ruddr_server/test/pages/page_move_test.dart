import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// Where Try it opens: options A and B.
const tryIt =
    '# Where does Try it open?\n'
    '## A. An overlay with its own instance {rec}\n'
    '## B. In the App tab';

/// A page opened again from another chat of its project (S52's rule
/// review): the same file is the same page, with every version and note,
/// and moves to that chat with its questions, open and settled; a note
/// goes once, to the chat that holds the page when its delivery starts,
/// so a move waits for what goes in.
void main() {
  withServerpod('A page moved', (sessionBuilder, _) {
    group(
      'Given the page on "design" opened by the coordinator "first" at 9:00, its notes at once, its question p1 on it, your note n1 not yet given, the first\'s agent paused, and a second coordinator in its repository,',
      () {
        late DateTime clock;
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late Teammate second;

        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 10, 9);
          world = await DecisionWorld.start(
            sessionBuilder,
            now: () => clock,
            typesNotes: true,
          );
          repository = await gitRepository(name: 'app');
          first = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            first.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          await world.pages.setNotes(
            (await world.pageRowsOf(first)).single.id!,
            PageNotes.atOnce,
          );
          await world.decisions.open(
            first.token,
            topic: 'design',
            kind: DecisionKind.one,
            waits: true,
            markdown: tryIt,
            pageOn: '#rules',
          );
          await world.pause(
            first,
            session: '5d0c7a21-0000-4000-8000-000000000157',
          );
          await world.pages.note(
            (await world.pageRowsOf(first)).single.id!,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Too hard?',
          );
          second = await world.coordinatorBeside(first);
        });

        group(
          'when the second opens design/index.html on "design" at 10:00, the first is back and ready, '
          'and you note A "Docked." on its layout/p1, a decision off the page,',
          () {
            late String line;
            late Page page;
            late Decision question;
            late String secondWatched;
            late String firstWatched;
            late List<ChatItem> secondChat;
            late List<ChatItem> firstChat;

            setUpAll(() async {
              clock = DateTime.utc(2026, 11, 10, 10);
              line = await world.pages.open(
                second.token,
                file: '$repository/design/index.html',
                topic: 'design',
              );
              page = (await world.pageRowsOf(first)).single;
              question = (await world.rowsOf(first)).single;
              secondWatched = await world.nextWatch(second);
              await world.chats.agents.resume(first.chatId);
              final back = await world.readyBack(first.chatId);
              await world.noteOffPage(first, topic: 'layout', text: 'Docked.');
              firstWatched = await world.nextWatch((
                agent: back,
                chatId: first.chatId,
                token: first.token,
              ));
              Future<List<ChatItem>> chatOf(Teammate caller) async =>
                  (await world.chats.streams.page(caller.chatId)).items;
              secondChat = await chatOf(second);
              firstChat = await chatOf(first);
            });

            test(
              'then it prints v1, moved to its chat, and that it links no kit (S208).',
              () {
                expect(
                  line,
                  'design · page · v1 · moved here · links no kit: '
                  '`ruddr page new` starts one with it',
                );
              },
            );

            test('then the page and p1 are the second\'s.', () {
              expect(
                (page.chatId, question.chatId),
                (
                  second.chatId,
                  second.chatId,
                ),
              );
            });

            test('then the second\'s agent is typed n1.', () {
              expect(
                secondWatched,
                'design page note n1 on #rules “Rules” · “Too hard?”',
              );
            });

            test(
              'then what is typed into the first\'s agent is that note alone.',
              () {
                expect(firstWatched, 'layout/p1 note n1 on A · “Docked.”');
              },
            );

            test(
              'then the page\'s card is in the second\'s chat, and no longer in the first\'s.',
              () {
                expect(
                  (
                    secondChat.any((item) => item.id == 'page:${page.id}'),
                    firstChat.any((item) => item.id == 'page:${page.id}'),
                  ),
                  (true, false),
                );
              },
            );

            test(
              'then the page\'s card stands in the second\'s chat at 10:00, when it moved there.',
              () {
                expect(
                  secondChat
                      .where((item) => item.id == 'page:${page.id}')
                      .map((item) => item.at.toUtc())
                      .toList(),
                  [DateTime.utc(2026, 11, 10, 10)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" held by the coordinator "first", its notes at once, your note n1 going into its agent typed, hc\'s answer held, and a second coordinator in its repository,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late Teammate second;
        late Completer<void> release;
        late List<PageEvent> pages;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          repository = await gitRepository(name: 'app');
          first = await world.coordinatorInRepository(repository);
          second = await world.coordinatorBeside(first);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            first.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          await world.pages.setNotes(
            (await world.pageRowsOf(first)).single.id!,
            PageNotes.atOnce,
          );
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final normal = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) =>
              method == 'terminal.send' && params['terminal'] == first.agent.id
              ? release.future.then((_) => normal(method, params))
              : normal(method, params);
          pages = [];
          final watching = world.pages.watch().listen(pages.add);
          addTearDown(watching.cancel);
          await world.pages.note(
            (await world.pageRowsOf(first)).single.id!,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Too hard?',
          );
          await until(() => world.typedInto(first.agent.id).isNotEmpty);
        });

        group(
          'when the second opens the page while n1 goes in, hc then takes n1, '
          'and you note A "Docked." on its layout/p1, a decision off the page,',
          () {
            late String watched;
            late List<String> intoFirst;
            late List<String> intoSecond;
            late Page page;

            setUpAll(() async {
              final opening = world.pages.open(
                second.token,
                file: '$repository/design/index.html',
                topic: 'design',
              );
              // The open waits for n1 to go in, or, moving at once, moved.
              await until(
                () =>
                    world.logLines.any((line) => line.contains('moves to')) ||
                    pages.any((event) => event.page?.chatId == second.chatId),
              );
              release.complete();
              await opening;
              intoFirst = world.typedInto(first.agent.id);
              intoSecond = world.typedInto(second.agent.id);
              page = (await world.pageRowsOf(first)).single;
              await world.noteOffPage(second, topic: 'layout', text: 'Docked.');
              watched = await world.nextWatch(second);
            });

            test(
              'then what is typed into the second\'s agent is that note alone.',
              () {
                expect(watched, 'layout/p1 note n1 on A · “Docked.”');
              },
            );

            test('then n1 went into the first\'s agent alone, once.', () {
              expect((intoFirst.length, intoSecond.length), (1, 0));
            });

            test('then the page is the second\'s once n1 went in.', () {
              expect(page.chatId, second.chatId);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
