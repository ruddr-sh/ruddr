import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart'
    show commitIn, forgetIn, landIn, writeIn;
import '../hc/support/waits.dart' show until, untilDone;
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
                    [floated, 'Paint it'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose page design asks "Which way?", settled and linked to the commit "Paint it", '
        'and its decisions running a git that notes each call, and the server started again, its read of "Paint it" held,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late String paint;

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
            paint = await commitIn(repository, 'Paint it', branch: 'paint');
            await decisions.link(chat.token, 'design/p1', [paint]);
            await git.calls.writeAsString('');
            // Its log's read alone, which names the commit as an object.
            await git.hold('$paint^{commit}');
            addTearDown(git.open);
            await first.close();
            world = await ModelWorld.start(
              sessionBuilder,
              after: first,
              git: git.path,
            );
          });

          group(
            'when a device that takes cards opens its stream (S545; chat-open/p2 A),',
            () {
              late ChatModel model;
              late List<String> logs;
              late List<String> letGo;

              setUpAll(() async {
                model = await world.watch(cards: true).modelOf(chat.chatId);
                logs = logsOf(git, paint);
                letGo = git.letGo;
              });

              test('then its model holds the card of "Which way?".', () {
                expect(decisionsIn(model.decisions), [
                  ['Which way?', null],
                ]);
              });

              test(
                'then git was asked the log of "Paint it" once, as the server started.',
                () {
                  expect(logs, hasLength(1));
                },
              );

              test(
                'then its card came while that read was still held.',
                () {
                  expect(letGo, isEmpty);
                },
              );
            },
          );
        },
      );
      group(
        'Given a coordinator whose page design asks "Which way?", settled and linked to the commit "Paint it",',
        () {
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            (chat, _) = await askedAndLinked(
              world,
              repository,
              question: 'Which way?',
              subject: 'Paint it',
              branch: 'paint',
            );
          });

          group(
            'when a device that takes no cards watches its project\'s artifacts (S545; chat-open/p2 A),',
            () {
              late ArtifactsEvent snapshot;

              setUpAll(() async {
                snapshot = await untilDone(
                  world.chats.list.artifacts
                      .watch(world.world.projectOf(chat))
                      .first,
                  'the project\'s artifacts',
                );
              });

              test(
                'then its question "Which way?" holds "Paint it" by its subject.',
                () {
                  expect(decisionsIn(snapshot.questions!), [
                    [
                      'Which way?',
                      ['Paint it'],
                    ],
                  ]);
                },
              );
            },
          );

          group(
            'when a device reads the chat\'s model whole, as an archived chat opens, no stream open (S545; chat-open/p2 A),',
            () {
              late ChatModel model;

              setUpAll(() async {
                model = await world.models.model(chat.chatId);
              });

              test('then "Which way?" holds "Paint it" by its subject.', () {
                expect(decisionsIn(model.decisions), [
                  [
                    'Which way?',
                    ['Paint it'],
                  ],
                ]);
              });
            },
          );

          group(
            'when a device that takes no cards opens its stream (S545; chat-open/p2 A),',
            () {
              late ChatModel model;

              setUpAll(() async {
                model = await world.watch().modelOf(chat.chatId);
              });

              test(
                'then its model holds "Which way?" with "Paint it" by its subject.',
                () {
                  expect(decisionsIn(model.decisions), [
                    [
                      'Which way?',
                      ['Paint it'],
                    ],
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose page design asks "Which way?", settled and linked to the commit "Paint it", '
        'and its decisions running a git that notes each call, and the server started again, its read of "Paint it" held,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;

          setUpAll(() async {
            git = await NotingGit.make();
            final first = await ModelWorld.start(sessionBuilder, git: git.path);
            final repository = await gitRepository(name: 'app');
            final String paint;
            (chat, paint) = await askedAndLinked(
              first,
              repository,
              question: 'Which way?',
              subject: 'Paint it',
              branch: 'paint',
            );
            await git.calls.writeAsString('');
            // Its log's read alone, which names the commit as an object.
            await git.hold('$paint^{commit}');
            addTearDown(git.open);
            await first.close();
            world = await ModelWorld.start(
              sessionBuilder,
              after: first,
              git: git.path,
            );
          });

          group(
            'when a device that takes no cards opens its stream, then one that takes cards opens its own, '
            'and the read goes on once the second has its model (S545; chat-open/p2 A),',
            () {
              late ChatModel cards;
              late List<String> letGo;
              late ChatModel whole;

              setUpAll(() async {
                final older = world.watch();
                await older.until(
                  (events) => events.any(
                    (event) => event.kind == ChatModelEventKind.listed,
                  ),
                  what: 'the first device\'s chats',
                );
                final wholeModel = older.modelOf(chat.chatId);
                cards = await world.watch(cards: true).modelOf(chat.chatId);
                letGo = git.letGo;
                await git.open();
                whole = await wholeModel;
              });

              test(
                'then the second\'s model holds the card of "Which way?".',
                () {
                  expect(decisionsIn(cards.decisions), [
                    ['Which way?', null],
                  ]);
                },
              );

              test('then that card came while the read was still held.', () {
                expect(letGo, isEmpty);
              });

              test(
                'then the first\'s model holds "Which way?" with "Paint it" by its subject.',
                () {
                  expect(decisionsIn(whole.decisions), [
                    [
                      'Which way?',
                      ['Paint it'],
                    ],
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose page design asks "Which way?", settled and linked to the commit "Paint it", which reached main while the server was stopped, '
        'and its decisions running a git that notes each call, and the server started again, not following git yet, its check of "Paint it" against main held,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late String paint;

          setUpAll(() async {
            git = await NotingGit.make();
            final first = await ModelWorld.start(sessionBuilder, git: git.path);
            final repository = await gitRepository(name: 'app');
            (chat, paint) = await askedAndLinked(
              first,
              repository,
              question: 'Which way?',
              subject: 'Paint it',
              branch: 'paint',
            );
            await first.close();
            await landIn(repository, 'paint');
            await git.hold('merge-base --is-ancestor $paint refs/heads/main');
            addTearDown(git.open);
            world = await ModelWorld.start(
              sessionBuilder,
              after: first,
              git: git.path,
              follows: false,
            );
          });

          group(
            'when the decisions follow git, as the server\'s start sets them off, and a device that takes cards opens its stream meanwhile (S545),',
            () {
              late ChatModel model;
              late List<String> letGo;
              late DecisionState? state;

              setUpAll(() async {
                final following = world.world.decisions.follow();
                await until(
                  () => checkedOnMain(git, paint),
                  what: 'the check of "Paint it" against main',
                );
                model = await world.watch(cards: true).modelOf(chat.chatId);
                letGo = git.letGo;
                await git.open();
                await following;
                state = world.world.decisions
                    .rowOf(model.decisions.single.decision.id!)
                    ?.state;
              });

              test('then its model holds the card of "Which way?".', () {
                expect(decisionsIn(model.decisions), [
                  ['Which way?', null],
                ]);
              });

              test('then that card came while the check was still held.', () {
                expect(letGo, isEmpty);
              });

              test('then "Which way?" is built once the check goes on.', () {
                expect(state, DecisionState.built);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose page design asks "Which way?", settled and linked to the commit "Paint it" on the branch paint, '
        'and its decisions running a git that notes each call, following its project\'s main, its check of "Paint it" against main held from now,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late String paint;
          late String repository;

          setUpAll(() async {
            git = await NotingGit.make();
            world = await ModelWorld.start(sessionBuilder, git: git.path);
            repository = await gitRepository(name: 'app');
            (chat, paint) = await askedAndLinked(
              world,
              repository,
              question: 'Which way?',
              subject: 'Paint it',
              branch: 'paint',
            );
            await until(
              () => checkedOnMain(git, paint),
              what: 'the first check of "Paint it" against main',
            );
            await git.calls.writeAsString('');
            await git.hold('merge-base --is-ancestor $paint refs/heads/main');
            addTearDown(git.open);
          });

          group(
            'when paint is merged into main, and once git is asked whether "Paint it" is on main, a device that takes cards opens its stream (S545),',
            () {
              late ChatModel model;
              late List<String> letGo;

              setUpAll(() async {
                await landIn(repository, 'paint');
                await until(
                  () => checkedOnMain(git, paint),
                  what: 'the check of "Paint it" against main',
                );
                model = await world.watch(cards: true).modelOf(chat.chatId);
                letGo = git.letGo;
              });

              test('then its model holds the card of "Which way?".', () {
                expect(decisionsIn(model.decisions), [
                  ['Which way?', null],
                ]);
              });

              test('then that card came while the check was still held.', () {
                expect(letGo, isEmpty);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The check [git] noted of whether [sha] is on main.
bool checkedOnMain(NotingGit git, String sha) => git.noted.any(
  (call) => call.contains('merge-base --is-ancestor $sha refs/heads/main'),
);

/// Each of [decisions]: its question, then its commits, each by its
/// subject, else its sha, or null for none told.
List<List<Object?>> decisionsIn(List<ChatDecision> decisions) => [
  for (final held in decisions)
    [
      held.decision.question,
      switch (held.version.commits) {
        final commits? => [
          for (final commit in commits) commit.subject ?? commit.sha,
        ],
        null => null,
      },
    ],
];

/// A coordinator of [world] in [repository] whose page design asks
/// [question], settled on its first option and linked to a commit
/// [subject] made on [branch]: its chat, and the commit's sha.
Future<(Teammate, String)> askedAndLinked(
  ModelWorld world,
  String repository, {
  required String question,
  required String subject,
  required String branch,
}) async {
  final chat = await world.chatWith(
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
  await decisions.open(
    chat.token,
    topic: 'design',
    kind: DecisionKind.one,
    waits: true,
    markdown: '# $question\n## A. Left {rec}\n## B. Right',
    pageOn: '#rules',
  );
  await decisions.settle(chat.token, 'design/p1', ['A']);
  final sha = await commitIn(repository, subject, branch: branch);
  await decisions.link(chat.token, 'design/p1', [sha]);
  return (chat, sha);
}
