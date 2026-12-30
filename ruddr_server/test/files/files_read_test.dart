import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../grok/support/grok_mirrors.dart' show grokRecordedSession;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_records.dart';
import '../support/scratch_files.dart' show takeAway;
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Files reads a repository as it stands (S132; review.md, Round 3,
/// Files): its worktrees in the picker, Ruddr's own and the members'
/// checks folded, each with who works there; a folder's files at a time;
/// a file's text, its language and its tokens, a hover and a definition,
/// from its language's server, which stops once quiet; and Find, a file by
/// its name or words in every file. Here the language is sled, served by
/// the tests' fake server.
void main() {
  withServerpod('Files', (sessionBuilder, _) {
    /// lib/sled.sled: "brake" calls "slow", which returns 1.
    const sled =
        'fn brake(speed) {\n'
        '  return slow(speed)\n'
        '}\n'
        'fn slow(grip) {\n'
        '  return 1\n'
        '}\n';

    group(
      'Given app, a repository on main, with its worktree app-sled beside it on sled, Ruddr\'s own .ruddr/review-s1 in it, detached, '
      'and a member\'s check .checks/s1 in it on s1-check, .checks/ ignored by its .gitignore; '
      'and a chat started in app-sled whose agent wrote app-sled/lib/sled.sled there,',
      () {
        late FilesWorld world;
        late String app;
        late int chatId;
        late List<FilesWorktree> listed;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Ignore the checks',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'.gitignore': '.checks/\n'},
          );
          final beside = '${Directory(app).parent.path}/app-sled';
          await gitIn(app, ['worktree', 'add', '-q', '-b', 'sled', beside]);
          await gitIn(app, [
            'worktree',
            'add',
            '-q',
            '--detach',
            '$app/.ruddr/review-s1',
          ]);
          await gitIn(app, [
            'worktree',
            'add',
            '-q',
            '-b',
            's1-check',
            '$app/.checks/s1',
          ]);
          final chat = await world.chatIn(beside);
          chatId = chat.chatId;
          await world.chats.recordFor(chat.agent, [
            claudeWrite(
              '$beside/lib/sled.sled',
              cwd: beside,
              at: DateTime.utc(2026, 11, 20, 9),
            ),
          ], session: 'sled-session');
        });

        group('when the app lists its project\'s worktrees,', () {
          setUpAll(() async {
            listed = await world.files.worktrees(
              world.chats.agents.chat(chatId)!.projectId!,
            );
          });

          test(
            'then app comes first, the main one, then app-sled, the repository\'s, then .checks/s1, a check, and .ruddr/review-s1, Ruddr\'s own, both folded under app.',
            () {
              expect(
                [
                  for (final each in listed)
                    (each.name, each.branch, each.kind, each.within, each.main),
                ],
                [
                  ('app', 'main', FilesWorktreeKind.worktree, null, true),
                  ('app-sled', 'sled', FilesWorktreeKind.worktree, null, false),
                  ('s1', 's1-check', FilesWorktreeKind.check, app, false),
                  ('review-s1', null, FilesWorktreeKind.ruddr, app, false),
                ],
              );
            },
          );

          test(
            'then app-sled\'s chat is the one that wrote there, and a note on its lines goes to it; app has none.',
            () {
              expect(
                [
                  for (final each in listed)
                    [each.name, each.chats, each.answers],
                ].take(2),
                [
                  ['app', <int>[], null],
                  [
                    'app-sled',
                    [chatId],
                    chatId,
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given app, a repository on main, a Grok chat started in it at 06:00 on Dec 17, then a Claude chat started in it at 06:05, neither of which wrote a file, '
      'and the Grok chat\'s transcript its recorded first turn on Grok 4.7, whose shell call ran `ls` at 06:06:42.985 and named no folder (S505\'s recording),',
      () {
        late FilesWorld world;
        late int grok;
        late int claude;

        setUpAll(() async {
          var now = DateTime.utc(2026, 12, 17, 6);
          world = await FilesWorld.start(sessionBuilder, now: () => now);
          final app = await gitRepository(name: 'app');
          final agent = await world.chats.launch(
            kind: AgentKind.grok,
            cwd: app,
          );
          grok = agent.chatId;
          now = DateTime.utc(2026, 12, 17, 6, 5);
          claude = (await world.chats.launch(
            kind: AgentKind.claude,
            cwd: app,
          )).chatId;
          await world.chats.recordFor(
            agent,
            Kit.named('grok').lines('transcripts/turn.jsonl'),
            session: grokRecordedSession,
          );
        });

        group('when the app lists its project\'s worktrees,', () {
          late List<FilesWorktree> listed;

          setUpAll(() async {
            listed = await world.files.worktrees(
              world.chats.agents.chat(grok)!.projectId!,
            );
          });

          test(
            'then app\'s chats are the Grok chat first, which worked there last, at its shell call, then the Claude chat (S507).',
            () {
              expect(
                [
                  for (final each in listed) [each.name, each.chats],
                ],
                [
                  [
                    'app',
                    [grok, claude],
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given app, its commit on main holding README.md, "Sled", "It slows down.", lib/sled.sled, lib/my_sled.sled, lib/brakes/pads.txt, '
      'docs/sledding.md, bin/sled and .gitignore ignoring build/; then lib/sled_test.sled, which git doesn\'t track, '
      'and build/sled.log, "slow", which it ignores; sled served by the fake server,',
      () {
        late Directory scratch;
        late FilesWorld world;
        late String app;
        late int projectId;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => takeAway(scratch));
          world = await FilesWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'README.md': 'Sled\nIt slows down.\n',
              'lib/sled.sled': sled,
              'lib/my_sled.sled': 'fn mine {\n}\n',
              'lib/brakes/pads.txt': 'pads\n',
              'docs/sledding.md': '# Sledding\n',
              'bin/sled': '#!/bin/sh\n',
              '.gitignore': 'build/\n',
            },
          );
          await File('$app/lib/sled_test.sled').writeAsString('fn test {\n}\n');
          await Directory('$app/build').create();
          await File('$app/build/sled.log').writeAsString('slow\n');
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when the app reads app\'s top, '
          'then it holds its folders bin, docs and lib, then .gitignore and README.md: build, which git ignores, stays out.',
          () async {
            final entries = await world.files.tree(projectId, app, '');

            expect(
              [for (final entry in entries) (entry.path, entry.folder)],
              [
                ('bin', true),
                ('docs', true),
                ('lib', true),
                ('.gitignore', false),
                ('README.md', false),
              ],
            );
          },
        );

        test(
          'when the app reads lib, '
          'then it holds its folder brakes, then my_sled.sled, sled.sled and sled_test.sled, the one git doesn\'t track among them.',
          () async {
            final entries = await world.files.tree(projectId, app, 'lib');

            expect(
              [for (final entry in entries) (entry.path, entry.folder)],
              [
                ('lib/brakes', true),
                ('lib/my_sled.sled', false),
                ('lib/sled.sled', false),
                ('lib/sled_test.sled', false),
              ],
            );
          },
        );

        test(
          'when you find files named "sled", '
          'then bin/sled comes first, its name the words, then those starting with them, the shortest path first, then lib/my_sled.sled, which holds them.',
          () async {
            final found = await world.files.findByName(projectId, app, 'sled');

            expect(
              [found.paths, found.more],
              [
                [
                  'bin/sled',
                  'lib/sled.sled',
                  'docs/sledding.md',
                  'lib/sled_test.sled',
                  'lib/my_sled.sled',
                ],
                false,
              ],
            );
          },
        );

        test(
          'when you find the words "SLOW", '
          'then README.md\'s line 2 holds them, then lib/sled.sled\'s lines 2 and 4, case aside: build/sled.log, which git ignores, stays out.',
          () async {
            final found = await world.files.findWords(projectId, app, 'SLOW');

            expect(
              [
                [
                  for (final match in found.matches)
                    (match.path, match.line, match.text),
                ],
                found.more,
              ],
              [
                [
                  ('README.md', 2, 'It slows down.'),
                  ('lib/sled.sled', 2, '  return slow(speed)'),
                  ('lib/sled.sled', 4, 'fn slow(grip) {'),
                ],
                false,
              ],
            );
          },
        );

        test(
          'when the app reads build/sled.log, which git ignores, '
          'then the read is refused: Files reads what git doesn\'t ignore.',
          () async {
            expect(
              await failureOf(
                () => world.files.file(projectId, app, 'build/sled.log'),
              ),
              agentError(
                AgentErrorKind.invalid,
                'build/sled.log is a file git ignores in $app: Files reads '
                'those it doesn\'t',
              ),
            );
          },
        );

        group(
          'when the app reads lib/sled.sled and asks its code by its hash,',
          () {
            late FilesFile file;
            late List<ReviewToken> tokens;

            setUpAll(() async {
              file = await world.files.file(projectId, app, 'lib/sled.sled');
              tokens = (await world.files.code(
                projectId,
                app,
                'lib/sled.sled',
                file.hash!,
              ))!.tokens;
            });

            test(
              'then it\'s sled, its text the file\'s, with its full path for Open in VS Code.',
              () {
                expect(
                  [file.language, file.text, file.full],
                  ['sled', sled, '$app/lib/sled.sled'],
                );
              },
            );

            test(
              'then its tokens are its server\'s, every line\'s, as the app\'s highlight kinds: line 5\'s keyword "return", then the number 1.',
              () {
                expect(
                  [
                    {for (final token in tokens) token.line},
                    [
                      for (final token in tokens)
                        if (token.line == 5)
                          (token.start, token.length, token.kind),
                    ],
                  ],
                  [
                    {1, 2, 4, 5},
                    [
                      (2, 6, ReviewTokenKind.keyword),
                      (9, 1, ReviewTokenKind.number),
                    ],
                  ],
                );
              },
            );
          },
        );

        test(
          'when you hover "slow" on line 2 of lib/sled.sled, '
          'then its server says what it is: "fn slow".',
          () async {
            expect(
              await world.files.hover(projectId, app, 'lib/sled.sled', 2, 10),
              '```sled\nfn slow\n```',
            );
          },
        );

        test(
          'when you open the definition of "slow" on line 2 of lib/sled.sled, '
          'then it\'s line 4 of that file, where "slow" is named.',
          () async {
            final places = await world.files.definition(
              projectId,
              app,
              'lib/sled.sled',
              2,
              10,
            );

            expect(
              [
                for (final place in places)
                  (
                    place.path,
                    place.line,
                    place.start,
                    place.length,
                    place.text,
                  ),
              ],
              [('lib/sled.sled', 4, 3, 4, 'fn slow(grip) {')],
            );
          },
        );
      },
    );

    group(
      'Given app, its lib/sled.sled read once with its tokens, which started its sled server for app, the fake one,',
      () {
        late Directory scratch;
        late FilesWorld world;
        late String log;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => takeAway(scratch));
          log = '${scratch.path}/server.log';
          world = await FilesWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log)]),
          );
          final app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/sled.sled': sled},
          );
          final projectId = world.projectOf(await world.chatIn(app));
          final read = await world.files.file(projectId, app, 'lib/sled.sled');
          await world.files.code(
            projectId,
            app,
            'lib/sled.sled',
            read.hash!,
          );
        });

        group('when Files is quiet for app a while,', () {
          setUpAll(() async {
            world.timers.fire();
            world.serverTimers.fire();
            await until(
              () => serverLines(log).any((line) => line.startsWith('exit ')),
            );
          });

          test(
            'then its server, started at that first read, is shut down and exits.',
            () {
              expect(
                [for (final line in serverLines(log)) line.split(' ').first],
                ['start', 'open', 'shutdown', 'exit'],
              );
            },
          );
        });
      },
    );

    group(
      'Given app, its lib/sled.sled read once with its tokens, which started its sled server for app, the fake one, its quiet timer running, '
      'and lib/held.sled, whose tokens that server holds, its text holding HOLD, until the gate is there,',
      () {
        late Directory scratch;
        late FilesWorld world;
        late String log;
        late String gate;
        late String app;
        late int projectId;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => takeAway(scratch));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          world = await FilesWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(log, tokensHeld: (text: 'HOLD', gate: gate)),
            ]),
          );
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {
              'lib/sled.sled': sled,
              'lib/held.sled': 'fn held {\n  let grip = HOLD\n}\n',
            },
          );
          projectId = world.projectOf(await world.chatIn(app));
          final read = await world.files.file(projectId, app, 'lib/sled.sled');
          await world.files.code(
            projectId,
            app,
            'lib/sled.sled',
            read.hash!,
          );
        });

        group(
          'when the app reads lib/held.sled and asks its code, every quiet timer running fires as they wait, and the gate opens,',
          () {
            late List<ReviewToken> tokens;
            late List<Duration> running;

            setUpAll(() async {
              final read = await world.files.file(
                projectId,
                app,
                'lib/held.sled',
              );
              final reading = world.files.code(
                projectId,
                app,
                'lib/held.sled',
                read.hash!,
              );
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held tokens ')),
              );
              world.timers.fireAll();
              await File(gate).writeAsString('');
              tokens = (await reading)!.tokens;
              running = world.timers.running;
            });

            test(
              'then its tokens come, its server never stopped under the read.',
              () {
                expect(
                  [
                    tokens.isNotEmpty,
                    serverLines(
                      log,
                    ).any((line) => line.startsWith('shutdown ')),
                  ],
                  [true, false],
                );
              },
            );

            test('then the worktree\'s quiet runs again, once.', () {
              expect(running, hasLength(1));
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
