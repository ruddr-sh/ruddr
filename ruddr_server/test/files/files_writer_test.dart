import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_records.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Whose a note on a file is (S792; review.md, *Files reads the
/// repository*): the chat that last wrote that file, whoever else wrote
/// since in its folder; as it was written in another worktree, or under
/// another name; none archived or deleted.
void main() {
  withServerpod('A file\'s writer', (sessionBuilder, _) {
    late FilesWorld world;
    late String app;

    setUp(() async {
      world = await FilesWorld.start(sessionBuilder);
      app = await gitRepository(name: 'app');
      await commitChanges(
        app,
        'feat: Lay the sled out',
        branch: 'main',
        at: '2026-11-20T08:00:00Z',
        files: {
          'lib/sled.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
          'lib/ice.sled': 'fn grip(speed) {\n  return 1\n}\n',
          'docs/notes.md': '# Notes\n\nThe sled brakes on ice.\n',
        },
      );
    });

    /// A chat started in [cwd], whose agent wrote each of [files], by its
    /// full path, at its hour of 20 November.
    Future<Teammate> chatThatWrote(
      Map<String, int> files, {
      required String cwd,
      required String session,
    }) async {
      final chat = await world.chatIn(cwd);
      await world.chats.recordFor(chat.agent, [
        for (final MapEntry(key: file, value: hour) in files.entries)
          claudeWrite(file, cwd: cwd, at: DateTime.utc(2026, 11, 20, hour)),
      ], session: session);
      return chat;
    }

    /// Archives [chat], as your Archive does.
    Future<void> archive(Teammate chat) async {
      await world.chats.agents.ask(chat.chatId, const m.Archive());
      await until(
        () => world.chats.agents.recordOf(chat.chatId)?.archived ?? false,
        what: 'the chat archived',
      );
    }

    /// Those of [chats] owed a line of what you saved.
    Future<List<int>> owedOf(List<Teammate> chats) async => [
      for (final line in await SaveLine.db.find(
        sessionBuilder.build(),
        where: (t) => t.chatId.inSet({for (final chat in chats) chat.chatId}),
      ))
        line.chatId,
    ];

    /// The chat of your note on line 1 of [path] of [worktree], naming none.
    Future<int> notedTo(
      Teammate inProject,
      String worktree,
      String path,
    ) async => (await world.files.note(
      world.projectOf(inProject),
      worktree,
      path,
      1,
      1,
      'Why here?',
    )).chatId;

    group(
      'Given two chats in app, one that wrote lib/sled.sled at 9, and one that wrote lib/ice.sled there at 10,',
      () {
        late Teammate sled;
        late Teammate ice;

        setUp(() async {
          sled = await chatThatWrote(
            {'$app/lib/sled.sled': 9},
            cwd: app,
            session: 'sled-session',
          );
          ice = await chatThatWrote(
            {'$app/lib/ice.sled': 10},
            cwd: app,
            session: 'ice-session',
          );
        });

        test(
          'when you note each file, naming no chat, '
          'then each note goes to the chat that wrote its file.',
          () async {
            final onSled = await notedTo(sled, app, 'lib/sled.sled');
            final onIce = await notedTo(sled, app, 'lib/ice.sled');

            expect([onSled, onIce], [sled.chatId, ice.chatId]);
          },
        );

        test(
          'when you note docs/notes.md, which no chat wrote, naming none, '
          'then the note is refused, so you name the one that answers.',
          () async {
            expect(
              await failureOf(() => notedTo(sled, app, 'docs/notes.md')),
              agentError(
                AgentErrorKind.invalid,
                'no chat wrote docs/notes.md in $app: name the chat that '
                'answers your note',
              ),
            );
          },
        );

        test(
          'when an app from before S792 notes lib/sled.sled, naming the chat the worktree\'s row says, '
          'then the note goes to that one, the last that wrote in app.',
          () async {
            final projectId = world.projectOf(sled);
            final row = (await world.files.worktrees(projectId)).single;
            final thread = await world.files.note(
              projectId,
              app,
              'lib/sled.sled',
              1,
              1,
              'Why here?',
              chatId: row.answers,
            );

            expect(thread.chatId, ice.chatId);
          },
        );

        test(
          'when you save docs/notes.md, which no chat wrote, '
          'then the last that wrote in app is told what changed.',
          () async {
            await world.files.save(
              world.projectOf(sled),
              app,
              'docs/notes.md',
              '# Notes\n\nThe sled brakes on ice.\n',
              [
                MarkdownChange(
                  from: 3,
                  to: 3,
                  lines: ['The sled brakes on snow.'],
                ),
              ],
            );

            expect(await owedOf([sled, ice]), [ice.chatId]);
          },
        );
      },
    );

    group(
      'Given two chats in app, one that wrote docs/notes.md at 9, and one that wrote lib/ice.sled there at 10,',
      () {
        late Teammate notes;
        late Teammate ice;

        setUp(() async {
          notes = await chatThatWrote(
            {'$app/docs/notes.md': 9},
            cwd: app,
            session: 'notes-session',
          );
          ice = await chatThatWrote(
            {'$app/lib/ice.sled': 10},
            cwd: app,
            session: 'ice-session',
          );
        });

        test(
          'when you save docs/notes.md, '
          'then the chat that wrote it is told what changed.',
          () async {
            await world.files.save(
              world.projectOf(notes),
              app,
              'docs/notes.md',
              '# Notes\n\nThe sled brakes on ice.\n',
              [
                MarkdownChange(
                  from: 3,
                  to: 3,
                  lines: ['The sled brakes on snow.'],
                ),
              ],
            );

            expect(await owedOf([notes, ice]), [notes.chatId]);
          },
        );
      },
    );

    group(
      'Given lib/sled.sled of app written by one chat at 9, by a second at 10, and by the first again at 11,',
      () {
        late Teammate first;
        late Teammate second;

        setUp(() async {
          first = await chatThatWrote(
            {'$app/lib/sled.sled': 11},
            cwd: app,
            session: 'first-session',
          );
          second = await chatThatWrote(
            {'$app/lib/sled.sled': 10},
            cwd: app,
            session: 'second-session',
          );
        });

        test(
          'when you note it, naming no chat, '
          'then the note goes to the first, which wrote it last.',
          () async {
            expect(await notedTo(first, app, 'lib/sled.sled'), first.chatId);
          },
        );

        test(
          'when the first is archived and you note it, naming no chat, '
          'then the note goes to the second, which wrote it before.',
          () async {
            await archive(first);

            expect(await notedTo(second, app, 'lib/sled.sled'), second.chatId);
          },
        );

        test(
          'when the first is deleted and you note it, naming no chat, '
          'then the note goes to the second, which wrote it before.',
          () async {
            await world.chats.agents.forget([first.chatId]);

            expect(await notedTo(second, app, 'lib/sled.sled'), second.chatId);
          },
        );
      },
    );

    group(
      'Given lib/sled.sled of app written at 9 by one chat alone,',
      () {
        late Teammate writer;
        late int projectId;

        setUp(() async {
          writer = await chatThatWrote(
            {'$app/lib/sled.sled': 9},
            cwd: app,
            session: 'writer-session',
          );
          projectId = world.projectOf(writer);
        });

        test(
          'when that chat is archived and the app asks whose the file is, '
          'then it\'s nobody\'s.',
          () async {
            await archive(writer);

            expect(
              await world.files.writer(projectId, app, 'lib/sled.sled'),
              isNull,
            );
          },
        );

        test(
          'when git moves it to lib/brake.sled, not committed yet, and you note it there, naming no chat, '
          'then the note goes to that chat.',
          () async {
            await gitIn(app, ['mv', 'lib/sled.sled', 'lib/brake.sled']);

            expect(await notedTo(writer, app, 'lib/brake.sled'), writer.chatId);
          },
        );

        test(
          'when a commit moves it to lib/brake.sled, and the app asks whose that is, '
          'then it\'s that chat\'s.',
          () async {
            await commitChanges(
              app,
              'refactor: Name the brake',
              branch: 'main',
              at: '2026-11-20T10:00:00Z',
              moves: {'lib/sled.sled': 'lib/brake.sled'},
            );

            expect(
              await world.files.writer(projectId, app, 'lib/brake.sled'),
              writer.chatId,
            );
          },
        );

        test(
          'when it\'s moved to lib/brake.sled, which a second chat writes since, and the app asks whose that is, '
          'then it\'s the second\'s.',
          () async {
            await commitChanges(
              app,
              'refactor: Name the brake',
              branch: 'main',
              at: '2026-11-20T10:00:00Z',
              moves: {'lib/sled.sled': 'lib/brake.sled'},
            );
            final second = await chatThatWrote(
              {'$app/lib/brake.sled': 11},
              cwd: app,
              session: 'second-session',
            );

            expect(
              await world.files.writer(projectId, app, 'lib/brake.sled'),
              second.chatId,
            );
          },
        );

        test(
          'when it\'s moved to lib/brake.sled, another file takes its name, and the app asks whose lib/brake.sled is, '
          'then it\'s nobody\'s, as what was written by that name may be the other\'s.',
          () async {
            await commitChanges(
              app,
              'refactor: Name the brake',
              branch: 'main',
              at: '2026-11-20T10:00:00Z',
              moves: {'lib/sled.sled': 'lib/brake.sled'},
            );
            await File('$app/lib/sled.sled').writeAsString('fn sled() {}\n');

            expect(
              await world.files.writer(projectId, app, 'lib/brake.sled'),
              isNull,
            );
          },
        );
      },
    );

    group(
      'Given app-wax, a worktree of app beside it, where one chat wrote lib/ice.sled at 9, and a chat in app that wrote lib/sled.sled there at 10,',
      () {
        late String wax;
        late Teammate inApp;
        late Teammate inWax;

        setUp(() async {
          wax = '${Directory(app).parent.path}/app-wax';
          await gitIn(app, ['worktree', 'add', '-q', '-b', 'wax', wax]);
          inApp = await chatThatWrote(
            {'$app/lib/sled.sled': 10},
            cwd: app,
            session: 'app-session',
          );
          inWax = await chatThatWrote(
            {'$wax/lib/ice.sled': 9},
            cwd: wax,
            session: 'wax-session',
          );
        });

        test(
          'when you note app\'s lib/ice.sled, which no chat wrote in app, naming none, '
          'then the note goes to the chat that wrote it in app-wax.',
          () async {
            expect(await notedTo(inApp, app, 'lib/ice.sled'), inWax.chatId);
          },
        );

        test(
          'when the chat in app-wax writes lib/sled.sled there at 11, and the app asks whose app\'s is, '
          'then it\'s the chat\'s that wrote it in app.',
          () async {
            await world.chats.recordFor(inWax.agent, [
              claudeWrite(
                '$wax/lib/sled.sled',
                cwd: wax,
                at: DateTime.utc(2026, 11, 20, 11),
              ),
            ], session: 'wax-session-2');

            expect(
              await world.files.writer(
                world.projectOf(inApp),
                app,
                'lib/sled.sled',
              ),
              inApp.chatId,
            );
          },
        );

        test(
          'when app-wax is removed, as once its work landed, and you note app\'s lib/ice.sled, naming no chat, '
          'then the note goes to the chat that wrote it there.',
          () async {
            await gitIn(app, ['worktree', 'remove', '--force', wax]);

            expect(await notedTo(inApp, app, 'lib/ice.sled'), inWax.chatId);
          },
        );
      },
    );

    group(
      'Given a chat in app that wrote docs/notes.md in kite, a folder beside it that it never worked in,',
      () {
        late Directory kite;
        late Teammate chat;

        setUp(() async {
          kite = await Directory(
            '${Directory(app).parent.path}/kite',
          ).create();
          chat = await chatThatWrote(
            {'${kite.path}/docs/notes.md': 9},
            cwd: app,
            session: 'kite-session',
          );
        });

        test(
          'when the app asks whose app\'s docs/notes.md is, '
          'then it\'s nobody\'s.',
          () async {
            expect(
              await world.files.writer(
                world.projectOf(chat),
                app,
                'docs/notes.md',
              ),
              isNull,
            );
          },
        );

        test(
          'when kite is removed and the app asks whose app\'s docs/notes.md is, '
          'then it\'s nobody\'s still.',
          () async {
            await kite.delete(recursive: true);

            expect(
              await world.files.writer(
                world.projectOf(chat),
                app,
                'docs/notes.md',
              ),
              isNull,
            );
          },
        );
      },
    );

    group(
      'Given a chat in app that worked in kite, a folder beside it that\'s no worktree of app, and wrote docs/notes.md there,',
      () {
        late Teammate chat;

        setUp(() async {
          final kite = await Directory(
            '${Directory(app).parent.path}/kite',
          ).create();
          chat = await world.chatIn(app);
          await world.chats.recordFor(chat.agent, [
            claudeWrite(
              '${kite.path}/docs/notes.md',
              cwd: kite.path,
              at: DateTime.utc(2026, 11, 20, 9),
            ),
          ], session: 'kite-session');
        });

        test(
          'when the app asks whose app\'s docs/notes.md is, '
          'then it\'s nobody\'s, as kite stands.',
          () async {
            expect(
              await world.files.writer(
                world.projectOf(chat),
                app,
                'docs/notes.md',
              ),
              isNull,
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
