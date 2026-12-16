import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/held_folders.dart';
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

/// What the inbox's badge counts: options A, the recommendation, and B.
const badge =
    "# What does the inbox's badge count?\n"
    "## A. What's new and needs your move {rec}\n"
    '## B. Every unread notification';

/// The writes that read a chat's or a project's decisions and pages read
/// only the rows they need (S491): what goes into a chat's agent reads the
/// threads of the decisions and pages that owe it something, and what
/// follows a project's main reads those of the decisions with commits
/// linked. A chat of hundreds of them, read one after another in the one
/// write, held every other write, as your note on a GitHub thread, for
/// 30 s. Each of these holds a read of a row that owes nothing, which no
/// such write may wait for.
void main() {
  withServerpod(
    'What a write reads of a chat\'s rows',
    (sessionBuilder, _) {
      /// Opens [markdown] in [topic] for [caller], waited for, and returns
      /// its row.
      Future<Decision> openIn(
        DecisionWorld world,
        Teammate caller,
        String topic,
        String markdown,
      ) async {
        final line = await world.decisions.open(
          caller.token,
          topic: topic,
          kind: DecisionKind.one,
          waits: true,
          markdown: markdown,
        );
        final code = line.split(' ').first.split('/').last;
        return (await world.rowsOf(
          caller,
        )).singleWhere((row) => row.topic == topic && row.code == code);
      }

      group(
        'Given the coordinator of "app" ready, with shell/p1 and shell/p2 waiting, '
        'and your note "Too small" on shell/p2\'s A typed into its agent, '
        'and the reads of shell/p2\'s thread held,',
        () {
          late DecisionWorld world;
          late Teammate agent;
          late Decision p1;
          late HeldFiles held;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            agent = await world.coordinatorOf('app');
            p1 = await openIn(world, agent, 'shell', window);
            final p2 = await openIn(world, agent, 'shell', badge);
            await world.decisions.note(
              p2.id!,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(
              () => world.decisions.rowOf(p2.id!)?.watchedUpTo == 1,
              what: 'shell/p2\'s note given',
            );
            held = HeldFiles(
              (path) => path.endsWith('/${p2.folder}/thread.jsonl'),
            );
            addTearDown(held.open);
          });

          group('when you note "Docked" on shell/p1\'s A,', () {
            setUp(() async {
              await held.run(
                () => world.decisions.note(
                  p1.id!,
                  version: 1,
                  pin: 'A',
                  text: 'Docked',
                ),
              );
              await until(
                () => world.typedInto(agent.agent.id).length == 2,
                what: 'shell/p1\'s note typed in',
              );
            });

            test('then its agent is typed its line.', () {
              expect(
                world.typedInto(agent.agent.id).last,
                '<ruddr-watch>\n'
                'shell/p1 note n1 on A · “Docked”\n'
                '</ruddr-watch>',
              );
            });

            test('then shell/p2\'s thread is never read.', () {
              expect(held.waited, 0);
            });
          });
        },
      );

      group(
        'Given the coordinator in the git repository "app" ready, '
        'and shell/p1 waiting, '
        'and its page plan at v1, its notes going at once, '
        'and your note "Bigger" on plan typed into its agent, '
        'and the reads of plan\'s thread held,',
        () {
          late DecisionWorld world;
          late Teammate agent;
          late Decision p1;
          late HeldFiles held;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'app');
            agent = await world.coordinatorInRepository(repository);
            p1 = await openIn(world, agent, 'shell', window);
            await writeIn(repository, 'plan.html', '<p>Plan</p>');
            await world.pages.open(
              agent.token,
              file: '$repository/plan.html',
              topic: 'plan',
            );
            final plan = (await world.pageRowsOf(agent)).single;
            await world.pages.setNotes(plan.id!, PageNotes.atOnce);
            await world.pages.note(
              plan.id!,
              version: 1,
              path: 'p',
              element: 'Plan',
              text: 'Bigger',
            );
            await until(
              () => world.pages.rowOf(plan.id!)?.watchedUpTo == 1,
              what: 'plan\'s note given',
            );
            held = HeldFiles(
              (path) => path.endsWith('/${plan.folder}/thread.jsonl'),
            );
            addTearDown(held.open);
          });

          group('when you note "Docked" on shell/p1\'s A,', () {
            setUp(() async {
              await held.run(
                () => world.decisions.note(
                  p1.id!,
                  version: 1,
                  pin: 'A',
                  text: 'Docked',
                ),
              );
              await until(
                () => world.typedInto(agent.agent.id).length == 2,
                what: 'shell/p1\'s note typed in',
              );
            });

            test('then its agent is typed its line.', () {
              expect(
                world.typedInto(agent.agent.id).last,
                '<ruddr-watch>\n'
                'shell/p1 note n1 on A · “Docked”\n'
                '</ruddr-watch>',
              );
            });

            test('then plan\'s thread is never read.', () {
              expect(held.waited, 0);
            });
          });
        },
      );

      group(
        'Given shell/p1 "What does the inbox\'s badge count?" in the git repository "app", settled on A with no commit linked, '
        'and shell/p2 "Where does the live app\'s window go?" settled on A, linked to a commit "Dock the window" on the branch "dock", not on main, '
        'and main followed as the reads of shell/p1\'s thread are held,',
        () {
          late DecisionWorld world;
          late String repository;
          late Decision p2;
          late HeldFiles held;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(repository);
            final p1 = await openIn(world, coordinator, 'shell', badge);
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
            p2 = await openIn(world, coordinator, 'shell', window);
            await world.decisions.settle(coordinator.token, 'shell/p2', ['A']);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            held = HeldFiles(
              (path) => path.endsWith('/${p1.folder}/thread.jsonl'),
            );
            addTearDown(held.open);
            await held.run(
              () => world.decisions.link(coordinator.token, 'shell/p2', [
                docked,
              ]),
            );
          });

          group('when "dock" lands on main,', () {
            setUp(() async {
              await landIn(repository, 'dock');
              await until(
                () =>
                    world.decisions.rowOf(p2.id!)?.state == DecisionState.built,
                what: 'shell/p2 built',
              );
            });

            test('then shell/p2 is built.', () {
              expect(
                world.decisions.rowOf(p2.id!)?.state,
                DecisionState.built,
              );
            });

            test('then shell/p1\'s thread is never read.', () {
              expect(held.waited, 0);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
