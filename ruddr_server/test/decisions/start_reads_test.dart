import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// What a server's start reads of the decisions' and pages' folders (S723):
/// each decision and page reads as it did before the stop, whatever its
/// folder is like, and what's written while the start reads stands over
/// what it read.
void main() {
  /// A second server's decisions on [world]'s rows and folders, whose start
  /// reads its rows only once [rowsRead] is done, the folders' own read of
  /// them ([DecisionService.readAhead]) aside (mechanics only).
  DecisionService startingBeside(
    DecisionWorld world,
    TestSessionBuilder sessionBuilder,
    Completer<void> rowsRead,
  ) {
    var reads = 0;
    final starting = DecisionService(
      directory: world.directory,
      team: world.chats.team,
      withSession: <T>(action) async {
        if (reads++ == 1) await untilDone(rowsRead.future, 'its rows let go');
        return action(sessionBuilder.build());
      },
    );
    addTearDown(starting.close);
    addTearDown(() {
      if (!rowsRead.isCompleted) rowsRead.complete();
    });
    return starting;
  }

  withServerpod(
    'The decisions\' and pages\' folders at a start',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in the git repository "app" whose editor/p1 is at v2, answered A with "Ship it", editor/p2 is withdrawn, and whose page plan is at v2 with your note on it, and page old is dropped,',
        () {
          late DecisionWorld world;
          late Teammate chat;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            for (final question in ['Which preview opens?', 'Which way?']) {
              await world.decisions.open(
                chat.token,
                topic: 'editor',
                kind: DecisionKind.one,
                waits: true,
                markdown:
                    '# $question\n'
                    '## A. The latest version {rec}\n'
                    '## B. The one you left',
              );
            }
            await world.decisions.patch(
              chat.token,
              'editor/p1',
              'A',
              '## A. The newest version {rec}\n\nAs its agent last wrote it.',
            );
            final [first, _] = await world.rowsOf(chat);
            await world.decisions.answer(
              first.id!,
              version: 2,
              options: ['A'],
              note: 'Ship it',
            );
            await world.decisions.withdraw(
              chat.token,
              'editor/p2',
              'The view is gone.',
            );
            for (final topic in ['plan', 'old']) {
              await writeIn(
                repository,
                '$topic.html',
                '<title>The $topic</title><p id="first">First</p>',
              );
              await world.pages.open(
                chat.token,
                file: '$repository/$topic.html',
                topic: topic,
              );
            }
            await writeIn(
              repository,
              'plan.html',
              '<title>The plan, again</title><p id="first">First</p>',
            );
            await world.pages.publish(chat.token, topic: 'plan');
            final plan = (await world.pageRowsOf(
              chat,
            )).firstWhere((page) => page.topic == 'plan');
            await world.pages.note(
              plan.id!,
              version: 2,
              path: 'plan.html',
              element: '#first',
              text: 'Say why',
            );
            await world.pages.drop(chat.token, topic: 'old');
          });

          group('when the server starts again,', () {
            late (List<Object?>, List<Object?>) before;
            late (List<Object?>, List<Object?>) after;
            late List<DecisionEntry> thread;

            setUpAll(() async {
              Future<(List<Object?>, List<Object?>)> shown() async {
                final decisions = await untilDone(
                  world.decisions.watch().first,
                  'the decisions read',
                );
                final pages = await untilDone(
                  world.pages.watch().first,
                  'the pages read',
                );
                return (
                  [for (final row in decisions.decisions!) row.toJson()],
                  [for (final row in pages.pages!) row.toJson()],
                );
              }

              before = await shown();
              await world.restart();
              after = await shown();
              final first = (await world.rowsOf(chat)).first;
              final read = await untilDone(
                world.decisions.get(first.id!).first,
                'editor/p1 read',
              );
              thread = read.thread!;
            });

            test('then each decision reads as before.', () {
              expect(after.$1, before.$1);
            });

            test('then each page reads as before.', () {
              expect(after.$2, before.$2);
            });

            test('then editor/p1 holds your answer, "Ship it".', () {
              expect(
                [
                  for (final entry in thread)
                    if (entry.kind == DecisionEntryKind.answer)
                      (entry.options!.single, entry.text),
                ],
                [('A', 'Ship it')],
              );
            });
          });
        },
      );

      test(
        'Given a coordinator whose editor/p1 is at v2, its v2 only half written as the server stopped, its Markdown not there, '
        'when the server starts again, '
        'then editor/p1 is there still, waiting on you with no words of its own.',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          final chat = await world.coordinatorOf('app');
          await world.decisions.open(
            chat.token,
            topic: 'editor',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which way?\n## A. Left\n## B. Right',
          );
          await world.decisions.patch(
            chat.token,
            'editor/p1',
            'A',
            '## A. Left, by the river',
          );
          final row = (await world.rowsOf(chat)).single;
          await File('${world.directory}/${row.folder}/v2.md').delete();

          await world.restart();
          final all = await untilDone(
            world.decisions.watch().first,
            'the decisions read',
          );
          final read = all.decisions!.firstWhere(
            (decision) => decision.id == row.id,
          );

          expect(
            (read.state, read.latestVersion, read.question),
            (DecisionState.waiting, 2, null),
          );
        },
      );

      group(
        'Given a coordinator\'s editor/p1 "Which way?" at v1, and a server whose start has read its folder,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late Decision kept;
          late DecisionService starting;
          late Completer<void> rowsRead;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            chat = await world.coordinatorOf('app');
            await world.decisions.open(
              chat.token,
              topic: 'editor',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left\n## B. Right',
            );
            kept = (await world.rowsOf(chat)).single;
            rowsRead = Completer<void>();
            starting = startingBeside(world, sessionBuilder, rowsRead);
            await untilDone(starting.readAhead(), 'its folders read');
          });

          test(
            'when you answer it A while that start still reads its rows, '
            'then it holds your answer once the start ends.',
            () async {
              final started = starting.start();
              final answered = starting.answer(
                kept.id!,
                version: 1,
                options: ['A'],
                note: 'Go left',
              );
              rowsRead.complete();
              await untilDone(started, 'its start');
              await untilDone(answered, 'your answer');
              final read = await untilDone(
                starting.get(kept.id!).first,
                'the decision read',
              );

              expect(
                [
                  for (final entry in read.thread!)
                    if (entry.kind == DecisionEntryKind.answer) entry.text,
                ],
                ['Go left'],
              );
            },
          );

          test(
            'when you answer it A before that start reads its rows, '
            'then it holds your answer.',
            () async {
              await world.decisions.answer(
                kept.id!,
                version: 1,
                options: ['A'],
                note: 'Go left',
              );

              rowsRead.complete();
              await untilDone(starting.start(), 'its start');
              final read = await untilDone(
                starting.get(kept.id!).first,
                'the decision read',
              );

              expect(
                [
                  for (final entry in read.thread!)
                    if (entry.kind == DecisionEntryKind.answer) entry.text,
                ],
                ['Go left'],
              );
            },
          );

          test(
            'when it gets its v2, "Which way now?", before that start reads its rows, '
            'then it reads v2, by its question.',
            () async {
              await world.decisions.patch(
                chat.token,
                'editor/p1',
                'q',
                '# Which way now?',
              );

              rowsRead.complete();
              await untilDone(starting.start(), 'its start');
              final shown = await untilDone(
                starting.watch().first,
                'the decisions read',
              );

              expect(
                [
                  for (final row in shown.decisions!)
                    if (row.id == kept.id) (row.latestVersion, row.question),
                ],
                [(2, 'Which way now?')],
              );
            },
          );
        },
      );

      test(
        'Given a coordinator\'s page plan at v1, titled "The plan", and a server whose start has read its folder, '
        'when plan gets its v2, "The plan, again", before that start reads its rows, '
        'then it reads v2, by its title.',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final chat = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'plan.html',
            '<title>The plan</title><p id="first">First</p>',
          );
          await world.pages.open(
            chat.token,
            file: '$repository/plan.html',
            topic: 'plan',
          );
          final plan = (await world.pageRowsOf(chat)).single;
          final rowsRead = Completer<void>();
          final starting = startingBeside(world, sessionBuilder, rowsRead);
          await untilDone(starting.readAhead(), 'its folders read');

          await writeIn(
            repository,
            'plan.html',
            '<title>The plan, again</title><p id="first">First</p>',
          );
          await world.pages.publish(chat.token, topic: 'plan');

          rowsRead.complete();
          await untilDone(starting.start(), 'its start');
          final shown = await untilDone(
            starting.pages.watch().first,
            'the pages read',
          );

          expect(
            [
              for (final page in shown.pages!)
                if (page.id == plan.id) (page.latestVersion, page.title),
            ],
            [(2, 'The plan, again')],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
