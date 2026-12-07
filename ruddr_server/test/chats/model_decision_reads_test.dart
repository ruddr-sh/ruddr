import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show commitIn, writeIn;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/held_folders.dart';
import '../team/support/team_support.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';
import 'support/noting_git.dart';

/// A decision the chats' models hold is read one read at a time (SPEC
/// §12.5; S352): a model built while a read of it is under way, as a
/// second device's beside a first's, waits for that read and reads it
/// after, never beside it; and each model reads its decisions together,
/// those it waited for among them, the commits linked to them in one run
/// of git's log. The page, the questions, the commit and the note are made
/// up.
void main() {
  withServerpod(
    'A decision\'s reads for the chats\' models',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose page design asks "Which way?", '
        'and a device whose model holds it, '
        'and your note "Left, surely?" on it, whose read for that model waits at its version,',
        () {
          late HeldFiles held;
          var holding = false;
          String? version;
          late ModelWorld world;
          late Teammate chat;
          late Decision way;
          late Future<DecisionEntry> noting;

          setUpAll(() async {
            held = HeldFiles((path) => holding && path == version);
            world = await held.run(() => ModelWorld.start(sessionBuilder));
            addTearDown(held.open);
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
            await world.world.decisions.pages.open(
              chat.token,
              file: '$repository/design.html',
              topic: 'design',
            );
            await world.world.decisions.open(
              chat.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
              pageOn: '#rules',
            );
            way = (await world.world.rowsOf(chat)).single;
            version = '${world.world.directory}/${way.folder}/v1.md';
            await world.watch().modelOf(chat.chatId);
            holding = true;
            noting = world.world.decisions.note(
              way.id!,
              version: 1,
              pin: 'q',
              text: 'Left, surely?',
            );
            await untilDone(held.reached, 'the model\'s read of "Which way?"');
          });

          group(
            'when a second device opens its stream, '
            'and the read goes on once its model waits for it or reads "Which way?" beside it,',
            () {
              late int waited;
              late ChatModel model;

              setUpAll(() async {
                final second = held.run(world.watch);
                await until(
                  () =>
                      world.logLines.contains(
                        'decision ${way.id} waits for the read of it under way',
                      ) ||
                      held.waited > 1,
                  what: 'the second model to wait for the read or read beside',
                );
                waited = held.waited;
                held.open();
                model = await second.modelOf(chat.chatId);
                await noting;
              });

              test(
                'then no second read of "Which way?" went on beside the first.',
                () {
                  expect(waited, 1);
                },
              );

              test(
                'then the second device\'s model holds "Which way?" with your note "Left, surely?".',
                () {
                  final held = model.decisions.single;

                  expect(
                    [
                      held.decision.question,
                      [for (final entry in held.thread) ?entry.text],
                    ],
                    [
                      'Which way?',
                      ['Left, surely?'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose page design asks "Which way?" and "Which color?", each settled and linked to the commit "Paint it", '
        'and a first device whose model of them waits at git as it reads that commit,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late Teammate chat;
          late String paint;
          late List<int> questions;
          late ModelStream first;
          late int before;

          /// The runs of git's log noted since [before] that read [sha].
          List<String> logsOf(String sha) => [
            for (final call in git.noted.skip(before))
              if (call.contains(' log ') && call.contains(sha)) call,
          ];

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
            questions = [
              for (final row in await world.world.rowsOf(chat)) row.id!,
            ];
            await git.hold(paint);
            before = git.noted.length;
            first = world.watch();
            await until(
              () => logsOf(paint).isNotEmpty,
              what: 'the first model\'s read of "Paint it" held at git',
            );
          });

          group(
            'when a second device opens its stream, '
            'and git answers once its model waits for the first\'s read,',
            () {
              late List<String> logs;
              late ChatModel model;

              setUpAll(() async {
                final second = world.watch();
                await until(
                  () => world.logLines.contains(
                    'decisions ${questions.join(', ')} wait for the reads of '
                    'them under way',
                  ),
                  what: 'the second model to wait for the first\'s read',
                );
                await git.open();
                await first.modelOf(chat.chatId);
                model = await second.modelOf(chat.chatId);
                logs = logsOf(paint);
              });

              test(
                'then each model read "Paint it" in one run of git\'s log, two in all.',
                () {
                  expect(logs, hasLength(2));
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
