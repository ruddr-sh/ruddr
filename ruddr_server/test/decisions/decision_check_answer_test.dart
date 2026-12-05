import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// A check that asks leave to merge.
const merge = '# Can I merge the picker branch into main?';

/// A check that asks you to look.
const look = "# Is the rail's resize smooth on Windows?";

/// A check says what its answer does (S86; the owner, 2026-11-12:
/// "Done" makes it seem like I would have to do and inform you that is
/// done): `--answer Approve` for a go its agent acts on, Done by default
/// for something you do or look at; the word its answer says in the thread,
/// the watch line, `decision show` and the settled state. A check opened
/// before it reads Done.
void main() {
  withServerpod(
    'A check says what its answer does',
    (sessionBuilder, _) {
      /// Decision [id]'s row, as `<topic>/<code>`, in [caller]'s project.
      Decision rowOf(DecisionWorld world, Teammate caller, String id) =>
          world.decisions.decisionIn(world.projectOf(caller), id)!;

      /// The refusal's words [call] fails with; null when it doesn't fail.
      Future<String?> refusalOf(Future<Object?> call) => call.then(
        (_) => null,
        onError: (Object error) => (error as AgentException).message,
      );

      group('Given a coordinator in the project "app",', () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          coordinator = await world.coordinatorOf('app');
        });

        group(
          'when it opens "Can I merge the picker branch into main?" on merge, a check waited for, with --answer Approve,',
          () {
            late String line;

            setUp(() async {
              line = await world.decisions.open(
                coordinator.token,
                topic: 'merge',
                kind: DecisionKind.check,
                waits: true,
                markdown: merge,
                checkAnswer: 'Approve',
              );
            });

            test('then it prints "merge/c1 · waiting".', () {
              expect(line, 'merge/c1 · waiting');
            });

            test('then the app reads its answer as Approve.', () {
              expect(
                rowOf(world, coordinator, 'merge/c1').checkAnswer,
                CheckAnswer.approve,
              );
            });
          },
        );

        test(
          'when it opens a check with --answer approve, in lower case, '
          'then the app reads its answer as Approve.',
          () async {
            await world.decisions.open(
              coordinator.token,
              topic: 'merge',
              kind: DecisionKind.check,
              waits: true,
              markdown: merge,
              checkAnswer: 'approve',
            );

            expect(
              rowOf(world, coordinator, 'merge/c1').checkAnswer,
              CheckAnswer.approve,
            );
          },
        );

        test(
          'when it opens a check with no --answer, '
          'then the app reads its answer as Done.',
          () async {
            await world.decisions.open(
              coordinator.token,
              topic: 'look',
              kind: DecisionKind.check,
              waits: true,
              markdown: look,
            );

            expect(
              rowOf(world, coordinator, 'look/c1').checkAnswer,
              CheckAnswer.done,
            );
          },
        );

        test(
          'when it opens a check with --answer Merge, '
          'then it is refused, as no answer a check has.',
          () async {
            final refusal = await refusalOf(
              world.decisions.open(
                coordinator.token,
                topic: 'merge',
                kind: DecisionKind.check,
                waits: true,
                markdown: merge,
                checkAnswer: 'Merge',
              ),
            );

            expect(
              refusal,
              'a check\'s answer is Done or Approve, not "Merge"',
            );
          },
        );

        test(
          'when it opens a check with --answer Approve and an option, "## A. Merge now", '
          'then it is refused, naming Approve as its one answer.',
          () async {
            final refusal = await refusalOf(
              world.decisions.open(
                coordinator.token,
                topic: 'merge',
                kind: DecisionKind.check,
                waits: true,
                markdown: '$merge\n## A. Merge now',
                checkAnswer: 'Approve',
              ),
            );

            expect(
              refusal,
              'a check has no options: its one answer is Approve',
            );
          },
        );

        test(
          'when it opens a decision of options with --answer Approve, '
          'then it is refused, as a decision\'s answer is its options.',
          () async {
            final refusal = await refusalOf(
              world.decisions.open(
                coordinator.token,
                topic: 'merge',
                kind: DecisionKind.one,
                waits: true,
                markdown: '$merge\n## A. Now {rec}\n## B. After the review',
                checkAnswer: 'Approve',
              ),
            );

            expect(
              refusal,
              '--answer is a check\'s: a decision\'s answer is its options',
            );
          },
        );
      });

      group(
        'Given merge/c1 "Can I merge the picker branch into main?", a check waited for whose answer is Approve,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int checkId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'merge',
              kind: DecisionKind.check,
              waits: true,
              markdown: merge,
              checkAnswer: 'Approve',
            );
            checkId = rowOf(world, coordinator, 'merge/c1').id!;
          });

          test(
            'when its agent shows it, '
            'then it prints "merge/c1 · waiting · on the owner · answer Approve · v1".',
            () async {
              final shown = await world.decisions.show(
                coordinator.token,
                'merge/c1',
              );

              expect(
                shown.split('\n').first,
                'merge/c1 · waiting · on the owner · answer Approve · v1',
              );
            },
          );

          test(
            'when you answer it with option A, '
            'then it is refused, naming Approve as its one answer.',
            () async {
              final refusal = await refusalOf(
                world.decisions.answer(checkId, version: 1, options: ['A']),
              );

              expect(
                refusal,
                'a check is answered with no option: its one answer is Approve',
              );
            },
          );

          test(
            'when its agent settles it on A, '
            'then it is refused, naming Approve as its one answer.',
            () async {
              final refusal = await refusalOf(
                world.decisions.settle(coordinator.token, 'merge/c1', ['A']),
              );

              expect(
                refusal,
                'a check settles on no option: its one answer is Approve',
              );
            },
          );

          group('when you answer it,', () {
            late String watched;
            late DecisionEntry answer;

            setUp(() async {
              await world.decisions.answer(
                checkId,
                version: 1,
                options: const [],
              );
              watched = await world.nextWatch(coordinator);
              answer = (await world.viewing(checkId)).first.thread!.last;
            });

            test(
              'then its agent is typed "merge/c1 answer n1: Approve · ruddr decision settle merge/c1".',
              () {
                expect(
                  watched,
                  'merge/c1 answer n1: Approve · '
                  'ruddr decision settle merge/c1',
                );
              },
            );

            test('then the thread\'s answer says Approve.', () {
              expect(
                (answer.kind, answer.checkAnswer),
                (DecisionEntryKind.answer, CheckAnswer.approve),
              );
            });
          });

          group('when you answer it, and its agent settles it,', () {
            late String settled;
            late String shown;

            setUp(() async {
              await world.decisions.answer(
                checkId,
                version: 1,
                options: const [],
              );
              settled = await world.decisions.settle(
                coordinator.token,
                'merge/c1',
                const [],
              );
              shown = await world.decisions.show(coordinator.token, 'merge/c1');
            });

            test('then the settle prints "merge/c1 · approved".', () {
              expect(settled, 'merge/c1 · approved');
            });

            test('then `decision show` prints "merge/c1 · approved · v1".', () {
              expect(shown.split('\n').first, 'merge/c1 · approved · v1');
            });
          });
        },
      );

      group(
        'Given look/c1 "Is the rail\'s resize smooth on Windows?", a check waited for with no --answer,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int checkId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'look',
              kind: DecisionKind.check,
              waits: true,
              markdown: look,
            );
            checkId = rowOf(world, coordinator, 'look/c1').id!;
          });

          test(
            'when its agent shows it, '
            'then it prints "look/c1 · waiting · on the owner · answer Done · v1".',
            () async {
              final shown = await world.decisions.show(
                coordinator.token,
                'look/c1',
              );

              expect(
                shown.split('\n').first,
                'look/c1 · waiting · on the owner · answer Done · v1',
              );
            },
          );

          group('when you answer it,', () {
            late String watched;
            late DecisionEntry answer;

            setUp(() async {
              await world.decisions.answer(
                checkId,
                version: 1,
                options: const [],
              );
              watched = await world.nextWatch(coordinator);
              answer = (await world.viewing(checkId)).first.thread!.last;
            });

            test(
              'then its agent is typed "look/c1 answer n1: Done · ruddr decision settle look/c1".',
              () {
                expect(
                  watched,
                  'look/c1 answer n1: Done · ruddr decision settle look/c1',
                );
              },
            );

            test('then the thread\'s answer says Done.', () {
              expect(
                (answer.kind, answer.checkAnswer),
                (DecisionEntryKind.answer, CheckAnswer.done),
              );
            });
          });

          group('when you answer it, and its agent settles it,', () {
            late String settled;
            late String shown;

            setUp(() async {
              await world.decisions.answer(
                checkId,
                version: 1,
                options: const [],
              );
              settled = await world.decisions.settle(
                coordinator.token,
                'look/c1',
                const [],
              );
              shown = await world.decisions.show(coordinator.token, 'look/c1');
            });

            test('then the settle prints "look/c1 · done".', () {
              expect(settled, 'look/c1 · done');
            });

            test('then `decision show` prints "look/c1 · done · v1".', () {
              expect(shown.split('\n').first, 'look/c1 · done · v1');
            });
          });
        },
      );

      group(
        'Given look/c1, a check waited for, opened before a check kept its answer\'s word,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int checkId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'look',
              kind: DecisionKind.check,
              waits: true,
              markdown: look,
            );
            final row = (await world.rowsOf(coordinator)).single;
            checkId = row.id!;
            await Decision.db.updateRow(
              sessionBuilder.build(),
              row.copyWith(checkAnswer: null),
              columns: (t) => [t.checkAnswer],
            );
            await world.restart();
          });

          group('when you answer it, its agent watches, and settles it,', () {
            late String watched;
            late String settled;

            setUp(() async {
              await world.decisions.answer(
                checkId,
                version: 1,
                options: const [],
              );
              watched = await world.nextWatch(coordinator);
              settled = await world.decisions.settle(
                coordinator.token,
                'look/c1',
                const [],
              );
            });

            test(
              'then its agent is typed "look/c1 answer n1: Done · ruddr decision settle look/c1".',
              () {
                expect(
                  watched,
                  'look/c1 answer n1: Done · ruddr decision settle look/c1',
                );
              },
            );

            test('then the settle prints "look/c1 · done".', () {
              expect(settled, 'look/c1 · done');
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
