import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart'
    show commitIn, forgetIn, writeIn;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';
import 'support/noting_git.dart';

/// A coordinator's model holds what its first screen and its panels draw
/// (S154, S166, S193), read in its own time (S352): its pages with their
/// threads and the questions asked on them, each whole, the commits linked
/// to them read by one run of git for them all, a commit the repository no
/// longer holds taking none of the others down; and its state's items, a
/// dropped flag left out, each saying whether it changed since you read
/// it, with none of its lines since. The pages, the questions, the commits
/// and the items are made up.
void main() {
  withServerpod(
    'A coordinator\'s model\'s records',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in the git repository "app", its decisions running a git that notes each call, '
        'and its page "design", holding your note "Fewer?", answered "Fewer now.", '
        'and asking "Which way?", waiting, "Which color?", settled on A and linked to "Paint it blue", "Paint it green" and "Paint it red", a commit the repository no longer holds, and "Which font?", settled on B and linked to "Use Inter", '
        'and its state, all marked read at 10:00, then its feature parser moved twice, its fix crash finished, its flag ci raised and its flag old dropped,',
        () {
          late ModelWorld world;
          late Teammate chat;
          late File calls;
          var stateNow = DateTime.utc(2026, 11, 20, 9);

          setUpAll(() async {
            final git = await NotingGit.make();
            calls = git.calls;
            world = await ModelWorld.start(
              sessionBuilder,
              stateNow: () => stateNow,
              git: git.path,
            );
            final repository = await gitRepository(name: 'app');
            chat = await world.chatWith(
              'app',
              [
                claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 11, 20, 9)),
                claudeReply(
                  'r1',
                  'Drawn.',
                  DateTime.utc(2026, 11, 20, 9, 1),
                  tokens: 1000,
                ),
              ],
              last: 'Drawn.',
              repository: repository,
            );
            final decisions = world.world.decisions;
            final pages = world.world.pages;
            await writeIn(repository, 'design/index.html', '<p>design</p>');
            await pages.open(
              chat.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            final design = (await world.world.pageRowsOf(chat)).single.id!;
            await pages.note(
              design,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
            await pages.reply(chat.token, 'design/n1', 'Fewer now.');
            for (final markdown in [
              '# Which way?\n## A. Left {rec}\n## B. Right',
              '# Which color?\n## A. Blue {rec}\n## B. Green',
              '# Which font?\n## A. Mono\n## B. Inter {rec}',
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
            await decisions.settle(chat.token, 'design/p2', ['A']);
            await decisions.settle(chat.token, 'design/p3', ['B']);
            final blue = await commitIn(
              repository,
              'Paint it blue',
              branch: 'main',
            );
            final green = await commitIn(
              repository,
              'Paint it green',
              branch: 'main',
            );
            final inter = await commitIn(
              repository,
              'Use Inter',
              branch: 'main',
            );
            final red = await commitIn(
              repository,
              'Paint it red',
              branch: 'red',
            );
            await decisions.link(chat.token, 'design/p2', [blue, green, red]);
            await decisions.link(chat.token, 'design/p3', [inter]);
            await forgetIn(repository, 'red');
            final state = world.state;
            await state.seen(chat.chatId, DateTime.utc(2026, 11, 20, 10));
            stateNow = DateTime.utc(2026, 11, 20, 10, 5);
            await state.item(
              chat.token,
              'parser',
              kind: StateItemKind.feature,
              title: 'Parser',
              markdown: 'Designed',
            );
            await state.item(
              chat.token,
              'crash',
              kind: StateItemKind.fix,
              title: 'Crash on an empty table',
              markdown: 'Guarding it',
            );
            await state.flag(chat.token, 'old', 'Old runner', 'Slow');
            stateNow = DateTime.utc(2026, 11, 20, 10, 10);
            await state.item(chat.token, 'parser', markdown: 'Built');
            await state.done(chat.token, 'crash', 'Guarded');
            await state.flag(chat.token, 'ci', 'CI is slow', 'Since Monday');
            await state.drop(chat.token, 'old', null);
          });

          group('when a device opens its stream,', () {
            late ChatModel model;
            late List<String> gitCalls;

            setUpAll(() async {
              await calls.writeAsString('');
              model = await world.watch().modelOf(chat.chatId);
              gitCalls = await calls.readAsLines();
            });

            /// The question of [model] asking [question].
            ChatDecision questionOf(String question) => model.decisions
                .singleWhere((held) => held.decision.question == question);

            test(
              'then its model holds design with "Fewer?" and "Fewer now.", asking "Which way?", "Which color?" and "Which font?".',
              () {
                final design = model.pages.single;

                expect(
                  [
                    [for (final entry in design.thread) ?entry.text],
                    [
                      for (final id in design.questions)
                        model.decisions
                            .singleWhere((held) => held.decision.id == id)
                            .decision
                            .question,
                    ],
                  ],
                  [
                    ['Fewer?', 'Fewer now.'],
                    ['Which way?', 'Which color?', 'Which font?'],
                  ],
                );
              },
            );

            test(
              'then it holds "Which way?" waiting, with its options A and B.',
              () {
                final way = questionOf('Which way?');

                expect(
                  [
                    way.decision.state,
                    [
                      for (final block in way.version.blocks)
                        if (block.id == 'A' || block.id == 'B') block.title,
                    ],
                  ],
                  [
                    DecisionState.waiting,
                    ['Left', 'Right'],
                  ],
                );
              },
            );

            test(
              'then it holds "Which color?" with "Paint it blue" and "Paint it green" by their subjects, and the commit gone by its sha alone.',
              () {
                expect(
                  [
                    for (final commit in questionOf(
                      'Which color?',
                    ).version.commits!)
                      commit.subject,
                  ],
                  ['Paint it blue', 'Paint it green', null],
                );
              },
            );

            test('then it holds "Which font?" with "Use Inter".', () {
              expect(
                [
                  for (final commit in questionOf(
                    'Which font?',
                  ).version.commits!)
                    commit.subject,
                ],
                ['Use Inter'],
              );
            });

            test(
              'then its records ran git\'s log once for the commits of both.',
              () {
                expect(
                  gitCalls.where((call) => call.contains(' log ')),
                  hasLength(1),
                );
              },
            );

            test(
              'then its state holds parser, crash and ci at their newest lines, and not old, dropped.',
              () {
                expect(
                  {
                    for (final block in model.state.blocks)
                      block.block: [for (final line in block.lines) line.text],
                  },
                  {
                    'parser': ['Built'],
                    'crash': ['Guarded'],
                    'ci': ['Since Monday'],
                  },
                );
              },
            );

            test(
              'then parser, crash and ci each say they changed since you read them, with none of their lines, crash finished.',
              () {
                expect(
                  {
                    for (final block in model.state.blocks)
                      block.block: (
                        block.news?.finished,
                        block.news?.lines.length,
                      ),
                  },
                  {
                    'parser': (false, 0),
                    'crash': (true, 0),
                    'ci': (false, 0),
                  },
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
