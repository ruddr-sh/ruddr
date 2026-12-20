import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart'
    show commitIn, forgetIn, writeIn;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';
import 'support/noting_git.dart';

/// The commits linked to the decisions the chats' models hold are read
/// once for the server's life (S527; chat-open/p2 A, 2026-12-19): as each
/// is first linked, or as the server starts, and never by a model's read,
/// one the repository no longer holds as it starts too, by its sha alone.
/// It replaces S352's run of git's log for each model, a model built
/// while a read of a decision was under way waiting for it. The page, the
/// questions and the commits are made up.
void main() {
  /// The runs of [git]'s log noted that read [sha].
  List<String> logsOf(NotingGit git, String sha) => [
    for (final call in git.noted)
      if (call.contains(' log ') && call.contains(sha)) call,
  ];

  withServerpod(
    'A decision\'s commits for the chats\' models',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose page design asks "Which way?" and "Which color?", each settled and linked to the commit "Paint it", '
        'and its decisions running a git that notes each call,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late String paint;

          setUpAll(() async {
            git = await NotingGit.make();
            world = await ModelWorld.start(sessionBuilder, git: git.path);
            final repository = await gitRepository(name: 'app');
            chat = await world.chatWith(
              'app',
              [
                claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 12, 6, 9)),
                claudeReply(
                  'r1',
                  'Drawn.',
                  DateTime.utc(2026, 12, 6, 9, 1),
                  tokens: 1000,
                ),
              ],
              last: 'Drawn.',
              repository: repository,
            );
            await writeIn(repository, 'design.html', '<p>design</p>');
            final decisions = world.world.decisions;
            await decisions.pages.open(
              chat.token,
              file: '$repository/design.html',
              topic: 'design',
            );
            for (final markdown in [
              '# Which way?\n## A. Left {rec}\n## B. Right',
              '# Which color?\n## A. Blue {rec}\n## B. Green',
            ]) {
              await decisions.open(
                chat.token,
                topic: 'design',
                kind: DecisionKind.one,
                waits: true,
                markdown: markdown,
                pageOn: '#rules',
              );
            }
            await decisions.settle(chat.token, 'design/p1', ['A']);
            await decisions.settle(chat.token, 'design/p2', ['A']);
            paint = await commitIn(repository, 'Paint it', branch: 'main');
            await decisions.link(chat.token, 'design/p1', [paint]);
            await decisions.link(chat.token, 'design/p2', [paint]);
          });

          group(
            'when a first device opens its stream, and then a second (chat-open/p2 A),',
            () {
              late List<String> logs;
              late ChatModel model;

              setUpAll(() async {
                await world.watch().modelOf(chat.chatId);
                model = await world.watch().modelOf(chat.chatId);
                logs = logsOf(git, paint);
              });

              test(
                'then git read "Paint it" in one run of its log, as it was first linked.',
                () {
                  expect(logs, hasLength(1));
                },
              );

              test(
                'then the second model holds "Which way?" and "Which color?", each with "Paint it".',
                () {
                  expect(
                    {
                      for (final held in model.decisions)
                        held.decision.question: [
                          for (final commit in held.version.commits!)
                            commit.subject,
                        ],
                    },
                    {
                      'Which way?': ['Paint it'],
                      'Which color?': ['Paint it'],
                    },
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose page design asks "Which way?", settled and linked to "Paint it" and "Float it", a commit the repository no longer holds, '
        'and its decisions running a git that notes each call, and the server started again,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late String floated;

          setUpAll(() async {
            git = await NotingGit.make();
            final first = await ModelWorld.start(sessionBuilder, git: git.path);
            final repository = await gitRepository(name: 'app');
            chat = await first.chatWith(
              'app',
              [
                claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 12, 6, 9)),
                claudeReply(
                  'r1',
                  'Drawn.',
                  DateTime.utc(2026, 12, 6, 9, 1),
                  tokens: 1000,
                ),
              ],
              last: 'Drawn.',
              repository: repository,
            );
            await writeIn(repository, 'design.html', '<p>design</p>');
            final decisions = first.world.decisions;
            await decisions.pages.open(
              chat.token,
              file: '$repository/design.html',
              topic: 'design',
            );
            await decisions.open(
              chat.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
              pageOn: '#rules',
            );
            await decisions.settle(chat.token, 'design/p1', ['A']);
            final paint = await commitIn(
              repository,
              'Paint it',
              branch: 'main',
            );
            floated = await commitIn(repository, 'Float it', branch: 'float');
            await decisions.link(chat.token, 'design/p1', [paint, floated]);
            await forgetIn(repository, 'float');
            await git.calls.writeAsString('');
            await first.close();
            world = await ModelWorld.start(
              sessionBuilder,
              after: first,
              git: git.path,
            );
          });

          group(
            'when a first device opens its stream, and then a second (chat-open/p2 A),',
            () {
              late List<String> logs;
              late ChatModel model;

              setUpAll(() async {
                await world.watch().modelOf(chat.chatId);
                model = await world.watch().modelOf(chat.chatId);
                logs = logsOf(git, floated);
              });

              test(
                'then git read "Float it" in one run of its log, as the server started.',
                () {
                  expect(logs, hasLength(1));
                },
              );

              test(
                'then the second model holds "Which way?" with "Paint it" by its subject, and "Float it" by its sha alone.',
                () {
                  expect(
                    [
                      for (final commit
                          in model.decisions.single.version.commits!)
                        commit.subject ?? commit.sha,
                    ],
                    ['Paint it', floated],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
