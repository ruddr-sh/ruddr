import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/decisions/held_page.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../state/support/held_folders.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// A decision or a page as a chat's model holds it is held by its service
/// (S527; chat-open/p2 A, 2026-12-19): read as the server starts, and
/// changed by each write of it, so that its standing reads none of its
/// files, and a write waits for no read. Only its latest version is held:
/// an older one is read from its file. It replaces S352's read in its own
/// time, which the next write waited for. The pages and questions are made
/// up.
void main() {
  /// How long a when waits for what a held look would hold back: less than
  /// a test's bound, so what waits for one fails in it.
  const whileHeld = Duration(seconds: 30);

  withServerpod(
    'A decision\'s or a page\'s standing, held',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in the git repository "app" whose page plan is at v1, '
        'and each look at plan\'s thread\'s file held from its standing\'s read,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late String repository;
          late Page plan;
          late HeldFiles held;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'plan.html', '<p>Plan</p>');
            await world.decisions.pages.open(
              chat.token,
              file: '$repository/plan.html',
              topic: 'plan',
            );
            plan = (await world.pageRowsOf(chat)).single;
            held = HeldFiles(
              (path) => path.endsWith('/${plan.folder}/thread.jsonl'),
            );
            addTearDown(held.open);
          });

          group(
            'when plan\'s standing is read, its agent publishes plan\'s v2, and plan\'s standing is read again (chat-open/p2 A),',
            () {
              late HeldPage? before;
              late String published;
              late HeldPage? after;

              setUpAll(() async {
                before = await untilDone(
                  held.run(() => world.decisions.pages.standing(plan.id!)),
                  'plan\'s standing at v1',
                  within: whileHeld,
                );
                await writeIn(repository, 'plan.html', '<p>Plan, v2</p>');
                published = await untilDone(
                  world.decisions.pages.publish(chat.token, topic: 'plan'),
                  'plan published',
                  within: whileHeld,
                );
                after = await untilDone(
                  held.run(() => world.decisions.pages.standing(plan.id!)),
                  'plan\'s standing at v2',
                  within: whileHeld,
                );
              });

              test(
                'then the first read held plan at v1, no look at its thread\'s file waiting.',
                () {
                  expect(
                    (
                      version: before?.whole?.version?.version,
                      waited: held.waited,
                    ),
                    (version: 1, waited: 0),
                  );
                },
              );

              test('then the publish went on at once, at v2.', () {
                expect(published, 'plan · v2');
              });

              test(
                'then the second read holds plan at v2, its version\'s entry in its thread.',
                () {
                  expect(
                    {
                      'version': after?.whole?.version?.version,
                      'thread': [
                        for (final entry in after!.whole!.thread)
                          '${entry.kind.name} ${entry.version}',
                      ],
                    },
                    {
                      'version': 2,
                      'thread': ['version 2'],
                    },
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the git repository "app" whose page plan holds your note n1 "Fewer?" and its agent\'s question plan/p1, waiting on you,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late int plan;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'plan.html', '<p>Plan</p>');
            await world.pages.open(
              chat.token,
              file: '$repository/plan.html',
              topic: 'plan',
            );
            plan = (await world.pageRowsOf(chat)).single.id!;
            await world.pages.note(
              plan,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
            await world.decisions.open(
              chat.token,
              topic: 'plan',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
              pageOn: '#rules',
            );
          });

          test(
            'when plan\'s standing is read twice, as for two streams of its chat (S1007), '
            'then the second holds the card made for the first.',
            () async {
              final first = await world.pages.standing(plan);
              final second = await world.pages.standing(plan);

              expect(second!.card, same(first!.card));
            },
          );

          test(
            'when plan\'s standing is read, its agent answers n1, and plan\'s standing is read again (S1007), '
            'then the second\'s card holds the answer.',
            () async {
              await world.pages.standing(plan);
              await world.pages.reply(chat.token, 'plan/n1', 'Fewer now.');
              final after = await world.pages.standing(plan);

              expect(
                [for (final entry in after!.card.thread) entry.kind],
                [PageEntryKind.note, PageEntryKind.reply],
              );
            },
          );

          test(
            'when plan\'s standing is read, plan/p1 settles, and plan\'s standing is read again (S1007), '
            'then plan/p1 comes with the second no more.',
            () async {
              await world.pages.standing(plan);
              await world.decisions.settle(chat.token, 'plan/p1', ['A']);
              final after = await world.pages.standing(plan);

              expect(after!.questionsFor(cards: true), isEmpty);
            },
          );
        },
      );

      group(
        'Given a coordinator whose question "Which way?" is at v1, its option B "Right", '
        'and each look at its version\'s file held from its standing\'s read,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late Decision way;
          late HeldFiles held;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            chat = await world.coordinatorOf('app');
            await world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
            );
            way = (await world.rowsOf(chat)).single;
            held = HeldFiles(
              (path) =>
                  path.startsWith('${world.directory}/${way.folder}/v') &&
                  path.endsWith('.md'),
            );
            addTearDown(held.open);
          });

          group(
            'when its agent patches its option B as "Right, by the river", and its standing is read (chat-open/p2 A),',
            () {
              late String patched;
              late ChatDecision? standing;

              setUpAll(() async {
                patched = await untilDone(
                  world.decisions.patch(
                    chat.token,
                    'shell/p1',
                    'B',
                    '## B. Right, by the river',
                  ),
                  'shell/p1 patched',
                  within: whileHeld,
                );
                standing = await untilDone(
                  held.run(() => world.decisions.standing(way.id!)),
                  'its standing',
                  within: whileHeld,
                );
              });

              test('then the patch went on at once, at v2.', () {
                expect(patched, 'shell/p1 · v2 · block B');
              });

              test(
                'then its standing holds v2, B\'s title "Right, by the river", no look at a version\'s file waiting.',
                () {
                  expect(
                    (
                      version: standing?.version.version,
                      title: standing?.version.blocks.last.title,
                      waited: held.waited,
                    ),
                    (version: 2, title: 'Right, by the river', waited: 0),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose question "Which way?" names [[lib/window.dart:1]] in its option B "Right", '
        'and its agent patching it from v1 to v2, and its v1 changed by hand since, B "Right, by the hill", naming no code,',
        () {
          late DecisionWorld world;
          late Decision way;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final folder = await scratchFolder('app');
            await writeIn(folder, 'lib/window.dart', 'final width = 1200;\n');
            final chat = await coordinatorIn(world.chats, cwd: folder);
            await world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Which way?\n'
                  '## A. Left {rec}\n'
                  '## B. Right\n'
                  '[[lib/window.dart:1]]',
            );
            way = (await world.rowsOf(chat)).single;
            await world.decisions.patch(
              chat.token,
              'shell/p1',
              'A',
              '## A. Left, by the sea',
            );
            final v1 = '${world.directory}/${way.folder}/v1';
            await File('$v1.md').writeAsString(
              '# Which way?\n## A. Left {rec}\n## B. Right, by the hill',
            );
            await File('$v1.code.json').delete();
          });

          group('when the app gets v1 (S527),', () {
            late DecisionVersion version;

            setUpAll(() async {
              version = (await world.viewing(
                way.id!,
                version: 1,
              )).first.version!;
            });

            test(
              'then it reads B as v1\'s file holds it now, "Right, by the hill".',
              () {
                expect(version.blocks.last.title, 'Right, by the hill');
              },
            );

            test('then it carries no code, as v1\'s file keeps none now.', () {
              expect(version.code, isNull);
            });
          });
        },
      );

      group(
        'Given a coordinator in the git repository "app" whose page plan was published from v1 to v2, '
        'and its v1\'s files changed by hand since, naming notes.html missing,',
        () {
          late DecisionWorld world;
          late Page plan;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            final chat = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'plan.html', '<p>Plan</p>');
            await world.decisions.pages.open(
              chat.token,
              file: '$repository/plan.html',
              topic: 'plan',
            );
            await writeIn(repository, 'plan.html', '<p>Plan, v2</p>');
            await world.decisions.pages.publish(chat.token, topic: 'plan');
            plan = (await world.pageRowsOf(chat)).single;
            await File(
              '${world.directory}/${plan.folder}/v1/version.json',
            ).writeAsString(
              jsonEncode({
                'files': ['plan.html'],
                'missing': ['notes.html'],
              }),
            );
          });

          test(
            'when the app gets plan\'s v1 (S527), '
            'then it names notes.html missing, as v1\'s file holds it now.',
            () async {
              final version = (await world.pageViewing(
                plan.id!,
                version: 1,
              )).first.version!;

              expect(version.missing, ['notes.html']);
            },
          );
        },
      );

      group(
        'Given a coordinator whose question "Which way?" was just opened, '
        'and each look at its captures\' folder held,',
        () {
          late DecisionWorld world;
          late Decision way;
          late HeldFolders held;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final chat = await world.coordinatorOf('app');
            await world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
            );
            way = (await world.rowsOf(chat)).single;
            held = HeldFolders(
              (path) => path == '${world.directory}/${way.folder}/captures',
            );
            addTearDown(held.open);
          });

          test(
            'when its standing is first read (S527), '
            'then it holds no captures, with no look at its captures\' folder.',
            () async {
              final standing = await untilDone(
                held.run(() => world.decisions.standing(way.id!)),
                'its standing',
                within: whileHeld,
              );

              expect(standing?.version.captures, isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
