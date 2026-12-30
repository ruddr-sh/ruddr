import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/decisions/held_page.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../state/support/held_folders.dart';
import '../team/support/team_support.dart';
import '../units/support/unit_world.dart';
import 'support/decision_world.dart';

/// Your answer and your note wait for their own records alone (S600;
/// docs/probes/s597-slow-calls.md): never for a page's files being copied,
/// for git, for the lines of code and the pictures an agent hands in, or
/// for a write of the units under way (L589).
/// What is made or read beside the writes meanwhile is kept whole: two
/// publishes of a page, two patches of a decision, a settle and a link.
/// The pages and questions are made up.
void main() {
  /// How long a when waits for what a held copy, read or git would hold
  /// back: less than a test's bound, so what waits for one fails in it.
  const whileHeld = Duration(seconds: 30);

  const way = '# Which way?\n## A. Left {rec}\n## B. Right';

  withServerpod(
    'What an answer waits for',
    (sessionBuilder, _) {
      /// Opens [markdown], waiting for you, as [chat]'s next decision on
      /// "shell"; returns its row.
      Future<Decision> asked(
        DecisionWorld world,
        Teammate chat,
        String markdown,
      ) async {
        await world.decisions.open(
          chat.token,
          topic: 'shell',
          kind: DecisionKind.one,
          waits: true,
          markdown: markdown,
        );
        return (await world.rowsOf(chat)).last;
      }

      group(
        'Given a chat holding page plan at v1, its picture slow to copy, and "Which way?" waiting for you, '
        'and its agent publishing plan,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late Page plan;
          late Decision question;
          late HeldFiles held;
          late Future<String> publishing;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'plan.html',
              '<title>Plan</title><img src="picture.png">',
            );
            await writeIn(repository, 'picture.png', 'drawn');
            await world.pages.open(
              chat.token,
              file: '$repository/plan.html',
              topic: 'plan',
            );
            plan = (await world.pageRowsOf(chat)).single;
            question = await asked(world, chat, way);
            held = HeldFiles((path) => path == '$repository/picture.png');
            addTearDown(held.open);
            publishing = held.run(
              () => world.pages.publish(chat.token, topic: 'plan'),
            );
            await untilDone(held.reached, 'plan\'s picture being copied');
          });

          group(
            'when you answer "Which way?" with A and note "Shorter" on plan, and plan is read for its chat, before the copy ends,',
            () {
              late DecisionEntry answer;
              late PageEntry note;
              late HeldPage? standing;
              late String published;

              setUpAll(() async {
                answer = await untilDone(
                  world.decisions.answer(
                    question.id!,
                    version: 1,
                    options: ['A'],
                  ),
                  'your answer',
                  within: whileHeld,
                );
                note = await untilDone(
                  world.pages.note(
                    plan.id!,
                    version: 1,
                    path: 'img',
                    element: 'The picture',
                    text: 'Shorter',
                  ),
                  'your note',
                  within: whileHeld,
                );
                standing = await untilDone(
                  world.pages.standing(plan.id!),
                  'plan\'s standing',
                  within: whileHeld,
                );
                held.open();
                published = await untilDone(publishing, 'plan published');
              });

              test('then your answer and your note are taken.', () {
                expect(
                  [answer.options, note.text],
                  [
                    ['A'],
                    'Shorter',
                  ],
                );
              });

              test('then its chat reads plan at v1, with your note.', () {
                expect(
                  [
                    standing?.whole?.version?.version,
                    [for (final entry in standing!.whole!.thread) entry.text],
                  ],
                  [
                    1,
                    ['Shorter'],
                  ],
                );
              });

              test('then plan is published at v2 once the copy ends.', () {
                expect(published, 'plan · v2');
              });
            },
          );
        },
      );

      group('Given a chat holding page plan at v1,', () {
        late DecisionWorld world;
        late Teammate chat;
        late String repository;

        /// The versions plan's folder holds.
        List<String> versions() => [
          for (final entry in Directory(
            world.pageFolderOf(chat, 'plan'),
          ).listSync())
            if (entry is Directory) entry.path.split('/').last,
        ]..sort();

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          chat = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'plan.md',
            '# Plan\n\n![Drawn](picture.png)\n',
          );
          await writeIn(repository, 'picture.png', 'drawn');
          await world.pages.open(
            chat.token,
            file: '$repository/plan.md',
            topic: 'plan',
          );
        });

        test(
          'when its agent publishes it twice at once, '
          'then one publish is v2 and the other v3, whichever comes first, each in the page\'s thread in order.',
          () async {
            final lines = await Future.wait([
              world.pages.publish(chat.token, topic: 'plan'),
              world.pages.publish(chat.token, topic: 'plan'),
            ]);

            expect(
              [
                lines,
                [
                  for (final entry in world.pageThreadOf(chat, 'plan'))
                    entry['version'],
                ],
                versions(),
              ],
              [
                // Neither call comes before the other (S668).
                unorderedEquals(['plan · v2', 'plan · v3']),
                [2, 3],
                ['v1', 'v2', 'v3'],
              ],
            );
          },
        );

        test(
          'when you save its first line as "# The plan" while its agent publishes it, '
          'then its agent\'s version is v2, and yours v3, with your line.',
          () async {
            final held = HeldFiles((path) => path == '$repository/picture.png');
            addTearDown(held.open);
            final publishing = held.run(
              () => world.pages.publish(chat.token, topic: 'plan'),
            );
            await untilDone(held.reached, 'plan being copied');
            final saving = world.pages.save(
              (await world.pageRowsOf(chat)).single.id!,
              version: 1,
              changes: [
                MarkdownChange(from: 1, to: 1, lines: ['# The plan']),
              ],
            );
            held.open();
            final published = await publishing;
            final saved = await saving;

            expect(
              [
                published,
                saved.version,
                await File(
                  '${world.pageFolderOf(chat, 'plan')}/v3/files/plan.md',
                ).readAsString(),
              ],
              [
                'plan · v2',
                3,
                '# The plan\n\n![Drawn](picture.png)\n',
              ],
            );
          },
        );

        test(
          'when its agent publishes it with a question at a state it doesn\'t draw, and publishes it again without, '
          'then the first leaves no version, and the second is v2.',
          () async {
            final refused = await world.pages
                .publish(
                  chat.token,
                  topic: 'plan',
                  decision: way,
                  pageAt: '#nowhere',
                )
                .then<Object?>((line) => line, onError: (Object e) => e);
            final left = versions();
            final published = await world.pages.publish(
              chat.token,
              topic: 'plan',
            );

            expect(
              [refused, left, published],
              [
                isA<AgentException>(),
                ['v1'],
                'plan · v2',
              ],
            );
          },
        );
      });

      group(
        'Given shell/p1 settled on A and linked to a commit not on main, "Which way?" waiting for you, '
        'and git slow to say what is on main,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late Decision question;
          late HeldGit git;

          setUpAll(() async {
            git = await HeldGit.make();
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
              follows: false,
            );
            final repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await asked(world, chat, '# Which side?\n## A. Left\n## B. Right');
            await world.decisions.settle(chat.token, 'shell/p1', ['A']);
            await world.decisions.link(chat.token, 'shell/p1', [
              await commitIn(repository, 'Go left', branch: 'left'),
            ]);
            question = await asked(world, chat, way);
            // Every ask of main, the show's and one the follow of main has
            // under way as its link left it (S668).
            await git.holdEach('refs/heads/main');
          });

          group(
            'when its agent shows shell/p1, and you answer "Which way?" with B before git says,',
            () {
              late DecisionEntry answer;
              late bool shownFirst;
              late String shown;

              setUpAll(() async {
                shownFirst = false;
                final showing = world.decisions.show(chat.token, 'shell/p1');
                unawaited(showing.then((_) => shownFirst = true));
                await until(() => git.held, what: 'git asked what is on main');
                answer = await untilDone(
                  world.decisions.answer(
                    question.id!,
                    version: 1,
                    options: ['B'],
                  ),
                  'your answer',
                  within: whileHeld,
                );
                final before = shownFirst;
                await git.release();
                shown = await untilDone(showing, 'shell/p1 shown');
                shownFirst = before;
              });

              test('then your answer is taken while git is still asked.', () {
                expect(
                  [answer.options, shownFirst],
                  [
                    ['B'],
                    false,
                  ],
                );
              });

              test('then shell/p1 shows as settled on A.', () {
                expect(
                  shown.split('\n').first,
                  'shell/p1 · settled on A · v1',
                );
              });
            },
          );
        },
      );

      group(
        'Given "Which way?" waiting for you, linked to a commit not on main, '
        'and git slow to say what is on main,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late String repository;
          late HeldGit git;

          setUp(() async {
            git = await HeldGit.make();
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
              follows: false,
            );
            repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await asked(world, chat, way);
            await world.decisions.link(chat.token, 'shell/p1', [
              await commitIn(repository, 'Go left', branch: 'left'),
            ]);
            await git.holdLast('refs/heads/main');
          });

          test(
            'when its agent settles it on A, and links it to a commit on main before git says, '
            'then it is built as it settles.',
            () async {
              final settling = world.decisions.settle(chat.token, 'shell/p1', [
                'A',
              ]);
              await until(() => git.held, what: 'git asked what is on main');
              final onMain = await commitIn(repository, 'Turn', branch: 'turn');
              await landIn(repository, 'turn');
              await untilDone(
                world.decisions.link(chat.token, 'shell/p1', [onMain]),
                'the link',
                within: whileHeld,
              );
              await git.release();
              await settling;

              expect(
                (await world.rowsOf(chat)).single.state,
                DecisionState.built,
              );
            },
          );
        },
      );

      group('Given "Which way?" waiting for you at v1,', () {
        late DecisionWorld world;
        late Teammate chat;
        late String repository;
        late Decision question;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          chat = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'lib/window.dart', 'open();\n');
          question = await asked(world, chat, way);
        });

        test(
          'when its agent patches A to name lib/window.dart, slow to read, and B before it\'s read, '
          'then v2 holds B\'s patch, and v3 both.',
          () async {
            final held = HeldFiles(
              (path) => path.endsWith('/lib/window.dart'),
            );
            addTearDown(held.open);
            final first = held.run(
              () => world.decisions.patch(
                chat.token,
                'shell/p1',
                'A',
                '## A. Left, by the window {rec}\n[[lib/window.dart:1]]',
              ),
            );
            await untilDone(held.reached, 'lib/window.dart read');
            final second = await untilDone(
              world.decisions.patch(
                chat.token,
                'shell/p1',
                'B',
                '## B. Right, by the door',
              ),
              'B patched',
              within: whileHeld,
            );
            held.open();
            final third = await first;

            final standing = await world.decisions.standing(question.id!);
            expect(
              [
                second,
                third,
                [
                  for (final block in standing!.version.blocks.skip(2))
                    block.title,
                ],
              ],
              [
                'shell/p1 · v2 · block B',
                'shell/p1 · v3 · block A',
                ['Left, by the window', 'Right, by the door'],
              ],
            );
          },
        );

        test(
          'when its agent hands in a capture of A slow to copy, and you answer A before it\'s copied, '
          'then your answer is taken, and the capture is there after.',
          () async {
            final capture = await pngNamed('a.window.800.light.png');
            final held = HeldFiles((path) => path == capture);
            addTearDown(held.open);
            final capturing = held.run(
              () => world.decisions.addCaptures(chat.token, 'shell/p1', [
                capture,
              ]),
            );
            await untilDone(held.reached, 'the capture being copied');
            final answer = await untilDone(
              world.decisions.answer(
                question.id!,
                version: 1,
                options: ['A'],
              ),
              'your answer',
              within: whileHeld,
            );
            held.open();
            await capturing;

            final standing = await world.decisions.standing(question.id!);
            expect(
              [answer.options, standing!.version.captures],
              [
                ['A'],
                ['a.window.800.light.png'],
              ],
            );
          },
        );

        test(
          'when you note "How wide?" on it and answer A at once, '
          'then its thread holds your note, then your answer, and it waits on its agent.',
          () async {
            await Future.wait([
              world.decisions.note(
                question.id!,
                version: 1,
                pin: 'q',
                text: 'How wide?',
              ),
              world.decisions.answer(question.id!, version: 1, options: ['A']),
            ]);

            final standing = await world.decisions.standing(question.id!);
            expect(
              [
                [for (final entry in standing!.thread) (entry.id, entry.kind)],
                standing.decision.waitsOn,
              ],
              [
                [
                  ('n1', DecisionEntryKind.note),
                  ('n2', DecisionEntryKind.answer),
                ],
                DecisionWaitsOn.agent,
              ],
            );
          },
        );
      });

      group(
        'Given the review of the branch picker, git slow to read lib/picker.dart, and "Which way?" waiting for you,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late String head;
          late int reviewId;
          late Decision question;
          late HeldGit git;

          setUpAll(() async {
            git = await HeldGit.make();
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
            );
            final repository = await gitRepository(name: 'app');
            head = await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-20T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(6)},
            );
            chat = await world.coordinatorInRepository(repository);
            reviewId = (await world.reviews.openForChat(chat.chatId)).id!;
            await world.reviewViewing(reviewId);
            question = await asked(world, chat, way);
            await git.hold(head, 'lib/picker.dart');
          });

          group(
            'when you note "Why two lines?" on its lines 2 to 3, and answer "Which way?" with A before git reads them,',
            () {
              late DecisionEntry answer;
              late PageEntry note;

              setUpAll(() async {
                final noting = world.pages.note(
                  reviewId,
                  version: 0,
                  path: 'lib/picker.dart:2-3',
                  element: '',
                  address: head,
                  text: 'Why two lines?',
                );
                await until(() => git.held, what: 'git asked for its lines');
                answer = await untilDone(
                  world.decisions.answer(
                    question.id!,
                    version: 1,
                    options: ['A'],
                  ),
                  'your answer',
                  within: whileHeld,
                );
                await git.release();
                note = await untilDone(noting, 'your note');
              });

              test('then your answer is taken.', () {
                expect(answer.options, ['A']);
              });

              test('then your note stands on those lines once read.', () {
                expect(
                  (note.path, note.element),
                  ('lib/picker.dart:2-3', 'line 2\nline 3'),
                );
              });
            },
          );
        },
      );

      group(
        'Given a coordinator\'s "Which way?" waiting for you, '
        'and your note "Shorter" on it and its wake for its member first\'s rest both refused by hc, its agent blocked and the server yet to hear it, '
        'and a write of the units under way,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Decision question;
          late int refused;
          final unitsWrite = Completer<void>();

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final first = await world.member(
              coordinator,
              'implementer',
              name: 'first',
            );
            await world.status(first, 'working');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: way,
            );
            final project = world.chats.agents.chat(coordinator.chatId)!;
            question = world.decisions.decisionIn(
              project.projectId!,
              'shell/p1',
            )!;
            await world.wakes.rest(coordinator.token, 'first');
            // What it asks is hc's to know still: once the server hears it,
            // nothing is typed till you answer (S916).
            await world.status(coordinator, 'idle');
            await world.status(coordinator, 'working');
            world.chats.terminals.refuseSend = 'blocked';
            await world.status(first, 'idle');
            await world.endTurn(first);
            await world.watchWith(coordinator, 'wake w');
            await until(
              () => !world.decisions.typingInto(coordinator.chatId),
              what: 'hc\'s refusal of the wake kept',
            );
            await world.decisions.note(
              question.id!,
              version: 1,
              pin: 'A',
              text: 'Shorter',
            );
            await world.watchWith(coordinator, 'shell/p1 note n1');
            await until(
              () => !world.decisions.typingInto(coordinator.chatId),
              what: 'hc\'s refusal of your note kept',
            );
            refused = world.watchesOf(coordinator).length;
            unawaited(world.units.locked(() => unitsWrite.future));
            addTearDown(() {
              if (!unitsWrite.isCompleted) unitsWrite.complete();
            });
          });

          group(
            'when its agent is ready and hc takes them, you answer with A before the units\' write ends, and it ends,',
            () {
              late DecisionEntry answer;
              late List<String> typed;

              setUpAll(() async {
                world.chats.terminals.refuseSend = null;
                await world.status(coordinator, 'idle');
                await until(
                  () => world.decisions.rowOf(question.id!)?.watchedUpTo == 1,
                  what: 'your note given',
                );
                answer = await untilDone(
                  world.decisions.answer(
                    question.id!,
                    version: 1,
                    options: ['A'],
                  ),
                  'your answer',
                  within: whileHeld,
                );
                unitsWrite.complete();
                await world.watchWith(coordinator, 'shell/p1 answer');
                typed = [
                  for (final lines
                      in world.watchesOf(coordinator).skip(refused))
                    ...lines,
                ];
              });

              test('then your answer is taken.', () {
                expect(answer.options, ['A']);
              });

              test('then its agent is typed the wake once.', () {
                expect(
                  typed.where((line) => line.startsWith('wake w')),
                  hasLength(1),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
