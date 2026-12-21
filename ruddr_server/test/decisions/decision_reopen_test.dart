import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// A check whose one answer is Approve.
const merge =
    '# Can I merge the picker branch into main?\n'
    'Its tests pass, and the picker opens from the composer.';

/// A check whose one answer is Done, as A383's own case, toolchain/c2.
const firewall =
    '# Remove the firewall rules for qemu\n'
    'Run the command in your own terminal, then answer Done.';

/// Your note on a closed decision reopens it (A383; the owner, 2026-12-21:
/// "I should be able to send a message to a decision that was closed to
/// reopen it"): a settled, built or withdrawn one, a check's included,
/// waits on its agent again, as after a note on an open one, and its agent
/// gets the note as it gets any. Its answer, its thread and the commits
/// linked to it stay, and its agent closes it again as it closes any open
/// one. A note that waits with its page's notes reopens it once they're
/// sent; a restart between your note and its row's write reopens it too,
/// and no note from before notes reopened reopens one.
void main() {
  withServerpod(
    'A note that reopens a closed decision',
    (sessionBuilder, _) {
      /// Decision [decisionId]'s row as an app watching [world]'s decisions
      /// gets it now, in its snapshot.
      Future<Decision> watchedRow(DecisionWorld world, int decisionId) async {
        final snapshot = await untilDone(
          world.decisions.watch().first,
          'the decisions\' snapshot',
        );
        return snapshot.decisions!.singleWhere((row) => row.id == decisionId);
      }

      /// Where [row] stands: its state, whom it waits on, your answer it
      /// has, and the options it was settled on and when.
      List<Object?> standingOf(Decision row) => [
        row.state,
        row.waitsOn,
        row.answered,
        row.chosen,
        row.settledAt,
      ];

      /// Open, waiting on its agent with your note, as after a note on an
      /// open one: no answer of yours pending, none settled.
      const reopened = [
        DecisionState.waiting,
        DecisionWaitsOn.agent,
        null,
        <TitledOption>[],
        null,
      ];

      group(
        'Given shell/p1 "Where does the live app\'s window go?", answered A by you and settled on A by its coordinator, its agent ready,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.answer(
              decisionId,
              version: 1,
              options: ['A'],
            );
            await world.nextWatch(coordinator);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
          });

          group(
            'when you note "The rules are still there" on its question,',
            () {
              late String typed;

              setUp(() async {
                await world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'The rules are still there',
                );
                typed = await world.nextWatch(coordinator);
              });

              test(
                'then it is open again, waiting on its agent with your note.',
                () async {
                  expect(
                    standingOf(await watchedRow(world, decisionId)),
                    reopened,
                  );
                },
              );

              test(
                'then its agent is typed its line, as for a note on an open decision.',
                () {
                  expect(
                    typed,
                    'shell/p1 note n2 on the question · '
                    '“The rules are still there”',
                  );
                },
              );

              test(
                'then `decision show` prints it waiting, on its agent.',
                () async {
                  final shown = await world.decisions.show(
                    coordinator.token,
                    'shell/p1',
                  );

                  expect(
                    shown.split('\n').first,
                    'shell/p1 · waiting · on you · v1',
                  );
                },
              );

              test(
                'then `decision list --open` lists it waiting, as any open one.',
                () async {
                  expect(
                    await world.decisions.listOpen(coordinator.token),
                    "shell/p1 · waiting · Where does the live app's window go?",
                  );
                },
              );

              test(
                'then its thread keeps your answer and the settle before your note.',
                () async {
                  final thread = (await world.viewing(
                    decisionId,
                  )).first.thread!;

                  expect(
                    [for (final entry in thread) entry.kind],
                    [
                      DecisionEntryKind.answer,
                      DecisionEntryKind.settle,
                      DecisionEntryKind.note,
                    ],
                  );
                },
              );
            },
          );

          group(
            'when you note "The rules are still there" on its question and its coordinator settles it on A again,',
            () {
              late String line;

              setUp(() async {
                await world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'The rules are still there',
                );
                line = await world.decisions.settle(
                  coordinator.token,
                  'shell/p1',
                  ['A'],
                );
              });

              test('then it prints that it settled on A.', () {
                expect(
                  line,
                  'shell/p1 · settled on A · 0 captures kept, 0 deleted',
                );
              });

              test('then it is settled on A, waiting on no one.', () async {
                final row = await watchedRow(world, decisionId);

                expect(
                  [
                    row.state,
                    row.waitsOn,
                    row.chosen?.map((option) => option.id),
                  ],
                  [
                    DecisionState.settled,
                    null,
                    ['A'],
                  ],
                );
              });
            },
          );

          test(
            'when you note "The rules are still there" on its question and its coordinator replies "Removed them now.", '
            'then the reply calls you, as on any decision waiting for you.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'The rules are still there',
              );

              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                'n2',
                'Removed them now.',
              );

              expect(
                world.threadOf(coordinator, 'shell', 'p1').last,
                containsPair('calls', true),
              );
            },
          );

          test(
            'when you note "The rules are still there" on its question and the server starts again, '
            'then it is still open, waiting on its agent.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'The rules are still there',
              );

              await world.restart();

              expect(
                standingOf(await watchedRow(world, decisionId)),
                reopened,
              );
            },
          );

          test(
            'when you note "The rules are still there" on its question, the server stops before its row is written open, and it starts again, '
            'then it is open, waiting on its agent.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'The rules are still there',
              );
              // Its row as a stop before its write leaves it: settled.
              final row = (await world.rowsOf(coordinator)).single;
              await Decision.db.updateRow(
                sessionBuilder.build(),
                row.copyWith(state: DecisionState.settled),
                columns: (t) => [t.state],
              );

              await world.restart();

              expect(
                standingOf(await watchedRow(world, decisionId)),
                reopened,
              );
            },
          );

          test(
            'when its thread holds a note of yours "Old words" written before notes reopened, unmarked, and the server starts again, '
            'then it stays settled on A.',
            () async {
              final thread = File(
                '${world.folderOf(coordinator, 'shell', 'p1')}/thread.jsonl',
              );
              await thread.writeAsString(
                '${jsonEncode({'kind': 'note', 'id': 'n2', 'pin': 'q', 'version': 1, 'text': 'Old words', 'at': '2026-12-01T09:00:00.000Z'})}\n',
                mode: FileMode.append,
              );

              await world.restart();

              final row = await watchedRow(world, decisionId);
              expect(
                [row.state, row.chosen?.map((option) => option.id)],
                [
                  DecisionState.settled,
                  ['A'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A and built by a commit "Dock the window" linked to it, on main,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;
          late String docked;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await landIn(repository, 'dock');
            await world.decisions.link(coordinator.token, 'shell/p1', [docked]);
          });

          group('when you note "Snap it instead?" on A,', () {
            setUp(() async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Snap it instead?',
              );
            });

            test(
              'then it is open again, waiting on its agent with your note.',
              () async {
                expect(
                  standingOf(await watchedRow(world, decisionId)),
                  reopened,
                );
              },
            );

            test('then it keeps its commit "Dock the window".', () async {
              final commits = (await world.viewing(
                decisionId,
              )).first.version!.commits!;

              expect([for (final commit in commits) commit.sha], [docked]);
            });
          });

          test(
            'when you note "Snap it instead?" on A and its coordinator settles it on A again, '
            'then it is built again, by its commit on main.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Snap it instead?',
              );

              await world.decisions.settle(coordinator.token, 'shell/p1', [
                'A',
              ]);

              expect(
                (await watchedRow(world, decisionId)).state,
                DecisionState.built,
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" withdrawn by its coordinator, "Opened twice",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.withdraw(
              coordinator.token,
              'shell/p1',
              'Opened twice',
            );
          });

          test(
            'when you note "It isn\'t twice" on its question, '
            'then it is open again, waiting on its agent with your note, withdrawn no more.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: "It isn't twice",
              );

              final row = await watchedRow(world, decisionId);
              expect(
                [...standingOf(row), row.withdrawnAt, row.withdrawnReason],
                [...reopened, null, null],
              );
            },
          );

          test(
            'when you note "It isn\'t twice" on its question and the server starts again, '
            'then it is still open, waiting on its agent.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: "It isn't twice",
              );

              await world.restart();

              expect(
                standingOf(await watchedRow(world, decisionId)),
                reopened,
              );
            },
          );
        },
      );

      group(
        'Given merge/c1 "Can I merge the picker branch into main?", a check whose answer is Approve, approved by you and settled by its coordinator,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'merge',
              kind: DecisionKind.check,
              waits: true,
              markdown: merge,
              checkAnswer: 'Approve',
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.answer(
              decisionId,
              version: 1,
              options: const [],
            );
            await world.decisions.settle(coordinator.token, 'merge/c1', []);
          });

          test(
            'when you note "Wait for the picker\'s fix" on its question, '
            'then it is open again, waiting on its agent with your note.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: "Wait for the picker's fix",
              );

              expect(
                standingOf(await watchedRow(world, decisionId)),
                reopened,
              );
            },
          );

          test(
            'when you note "Wait for the picker\'s fix" on its question and its coordinator settles it again, '
            'then it prints it approved, on your answer.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: "Wait for the picker's fix",
              );

              final line = await world.decisions.settle(
                coordinator.token,
                'merge/c1',
                [],
              );

              expect(line, 'merge/c1 · approved');
            },
          );
        },
      );

      group(
        'Given toolchain/c1 "Remove the firewall rules for qemu", a check whose answer is Done, done by you and settled by its coordinator,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'toolchain',
              kind: DecisionKind.check,
              waits: true,
              markdown: firewall,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.answer(
              decisionId,
              version: 1,
              options: const [],
            );
            await world.decisions.settle(coordinator.token, 'toolchain/c1', []);
          });

          test(
            'when you note "I ran it, the rules are gone" on its question, '
            'then it is open again, waiting on its agent with your note.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'I ran it, the rules are gone',
              );

              expect(
                standingOf(await watchedRow(world, decisionId)),
                reopened,
              );
            },
          );

          test(
            'when you note "I ran it, the rules are gone" on its question and its coordinator settles it again, '
            'then it prints it done, on your answer, and it is settled.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'I ran it, the rules are gone',
              );

              final line = await world.decisions.settle(
                coordinator.token,
                'toolchain/c1',
                [],
              );

              final row = await watchedRow(world, decisionId);
              expect(
                [line, row.state],
                ['toolchain/c1 · done', DecisionState.settled],
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card settled on A,',
        () {
          late DecisionWorld world;
          late int pageId;
          late int questionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await writeIn(
              repository,
              'design/index.html',
              '<section id="d" data-states="card"><p>Drawn</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.settle(coordinator.token, 'design/p1', [
              'A',
            ]);
          });

          test(
            'when you note "Overlay?" on its question, '
            'then it stays settled, your note kept in its thread and waiting with the page\'s.',
            () async {
              final note = await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );

              final row = await watchedRow(world, questionId);
              final thread = (await world.viewing(questionId)).first.thread!;
              final number = int.parse(note.id!.substring(1));
              expect(
                [
                  row.state,
                  row.waitsOn,
                  [for (final entry in thread) (entry.id, entry.text)],
                  row.sentUpTo < number && row.watchedUpTo < number,
                ],
                [
                  DecisionState.settled,
                  null,
                  contains((note.id, 'Overlay?')),
                  true,
                ],
              );
            },
          );

          test(
            'when you note "Overlay?" on its question and send the page\'s notes, '
            'then it is open again, waiting on its agent with your note.',
            () async {
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );

              await world.pages.sendNotes(pageId);

              expect(
                standingOf(await watchedRow(world, questionId)),
                reopened,
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
