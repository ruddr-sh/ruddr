import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    '## A. Docked, with Pop out {rec}\n'
    '## B. Always its own window';

/// The order of the commits linked to a decision (L611): that of their
/// repository's main, the newest last, whatever order they were linked in.
/// The app's head names the last, and its Commits list begins with it.
void main() {
  withServerpod(
    'The order of a decision\'s commits',
    (sessionBuilder, _) {
      late DecisionWorld world;
      late String repository;
      late Teammate coordinator;

      setUp(() async {
        world = await DecisionWorld.start(sessionBuilder);
        repository = await gitRepository(name: 'app');
        coordinator = await world.coordinatorInRepository(repository);
      });

      /// Each of [commits], by its subject, else its sha (mechanics only).
      List<String> namesOf(List<DecisionCommit> commits) => [
        for (final commit in commits) commit.subject ?? commit.sha,
      ];

      /// The id of the coordinator's only decision (mechanics only).
      Future<int> onlyDecision() async =>
          (await world.rowsOf(coordinator)).single.id!;

      /// The commits of the coordinator's only decision as the app opening it
      /// gets them, by name (mechanics only).
      Future<List<String>> commitsGot() async => namesOf(
        (await world.viewing(await onlyDecision())).first.version!.commits!,
      );

      /// The commits [events] told after the snapshot, each time, by name
      /// (mechanics only).
      List<List<String>> commitsToldIn(List<DecisionViewEvent> events) => [
        for (final event in events)
          if (event.kind == DecisionViewEventKind.commits)
            namesOf(event.commits!),
      ];

      test(
        'Given shell/p1 in the git repository "app", whose main branch is "master", settled on A, and "Dock it" and "Snap it" committed on it in that order, '
        'when its coordinator links them newest first, '
        'then the app gets "Snap it" as the newest (S894).',
        () async {
          await gitIn(repository, ['branch', '-m', 'main', 'master']);
          await world.settledOnA(coordinator, 'shell', window);
          final docked = await commitIn(
            repository,
            'Dock it',
            branch: 'master',
          );
          final snapped = await commitIn(
            repository,
            'Snap it',
            branch: 'master',
          );
          await world.decisions.link(coordinator.token, 'shell/p1', [
            snapped,
            docked,
          ]);

          expect(await commitsGot(), ['Dock it', 'Snap it']);
        },
      );

      group(
        'Given shell/p1 in the git repository "app", settled on A, and "Dock it", "Float it" and "Snap it" committed on main in that order,',
        () {
          late String docked;
          late String floated;
          late String snapped;

          setUp(() async {
            await world.settledOnA(coordinator, 'shell', window);
            docked = await commitIn(repository, 'Dock it', branch: 'main');
            floated = await commitIn(repository, 'Float it', branch: 'main');
            snapped = await commitIn(repository, 'Snap it', branch: 'main');
          });

          test(
            'when its coordinator links them newest first, as git log lists them, '
            'then the app gets "Snap it" as the newest, after "Float it", after "Dock it".',
            () async {
              await world.decisions.link(coordinator.token, 'shell/p1', [
                snapped,
                floated,
                docked,
              ]);

              expect(await commitsGot(), ['Dock it', 'Float it', 'Snap it']);
            },
          );

          test(
            'when its coordinator links them oldest first, '
            'then the app gets "Snap it" as the newest, after "Float it", after "Dock it".',
            () async {
              await world.decisions.link(coordinator.token, 'shell/p1', [
                docked,
                floated,
                snapped,
              ]);

              expect(await commitsGot(), ['Dock it', 'Float it', 'Snap it']);
            },
          );

          test(
            'when its coordinator links "Snap it" and "Dock it", and "Float it" by a later link, '
            'then the app gets "Float it" between them.',
            () async {
              await world.decisions.link(coordinator.token, 'shell/p1', [
                snapped,
                docked,
              ]);
              await world.decisions.link(coordinator.token, 'shell/p1', [
                floated,
              ]);

              expect(await commitsGot(), ['Dock it', 'Float it', 'Snap it']);
            },
          );
        },
      );

      test(
        'Given shell/p1 in the git repository "app", settled on A, and "Dock it" then "Snap it" committed on main in the same second, '
        'when its coordinator links them newest first, '
        'then the app gets "Snap it" as the newest.',
        () async {
          await world.settledOnA(coordinator, 'shell', window);
          final docked = await commitIn(
            repository,
            'Dock it',
            branch: 'main',
            writtenAt: '2026-12-24T10:00:00Z',
            committedAt: '2026-12-24T10:00:00Z',
          );
          final snapped = await commitIn(
            repository,
            'Snap it',
            branch: 'main',
            writtenAt: '2026-12-24T10:00:00Z',
            committedAt: '2026-12-24T10:00:00Z',
          );

          await world.decisions.link(coordinator.token, 'shell/p1', [
            snapped,
            docked,
          ]);

          expect(await commitsGot(), ['Dock it', 'Snap it']);
        },
      );

      test(
        'Given shell/p1 in the git repository "app", settled on A, and "Dock it" dated 10:00 with "Snap it" committed on it by a clock that said 09:00, '
        'when its coordinator links them newest first, '
        'then the app gets "Snap it" as the newest.',
        () async {
          await world.settledOnA(coordinator, 'shell', window);
          final docked = await commitIn(
            repository,
            'Dock it',
            branch: 'main',
            writtenAt: '2026-12-24T10:00:00Z',
            committedAt: '2026-12-24T10:00:00Z',
          );
          final snapped = await commitIn(
            repository,
            'Snap it',
            branch: 'main',
            writtenAt: '2026-12-24T09:00:00Z',
            committedAt: '2026-12-24T09:00:00Z',
          );

          await world.decisions.link(coordinator.token, 'shell/p1', [
            snapped,
            docked,
          ]);

          expect(await commitsGot(), ['Dock it', 'Snap it']);
        },
      );

      test(
        'Given shell/p1 in the git repository "app", settled on A and linked to "Snap it", "Dock it" and then two commits the repository no longer holds, '
        'when the server starts again, '
        'then the app gets those two before the others, as they were linked, and "Snap it" as the newest.',
        () async {
          await world.settledOnA(coordinator, 'shell', window);
          final docked = await commitIn(repository, 'Dock it', branch: 'main');
          final snapped = await commitIn(repository, 'Snap it', branch: 'main');
          final floated = await commitIn(repository, 'Float it', branch: 'old');
          final hidden = await commitIn(repository, 'Hide it', branch: 'old');
          await world.decisions.link(coordinator.token, 'shell/p1', [
            snapped,
            docked,
            hidden,
            floated,
          ]);
          await forgetIn(repository, 'old');

          await world.restart();

          expect(await commitsGot(), [hidden, floated, 'Dock it', 'Snap it']);
        },
      );

      group(
        'Given shell/p1 in the git repository "app", settled on A and linked newest first to "Snap it" and "Dock it" on the branch "dock", not on main, and the app viewing it,',
        () {
          late List<DecisionViewEvent> events;

          setUp(() async {
            await world.settledOnA(coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock it',
              branch: 'dock',
            );
            final snapped = await commitIn(
              repository,
              'Snap it',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              snapped,
              docked,
            ]);
            events = await world.viewing(await onlyDecision());
          });

          test(
            'when "dock" lands on main, '
            'then the app is told "Snap it" as the newest.',
            () async {
              await landIn(repository, 'dock');
              await until(
                () => commitsToldIn(events).isNotEmpty,
                what: 'the commits told as "dock" landed',
              );

              expect(commitsToldIn(events), [
                ['Dock it', 'Snap it'],
              ]);
            },
          );
        },
      );

      test(
        'Given shell/p1 in the git repository "app", waiting on you, linked newest first to "Snap it" and "Dock it" on the branch "dock", which landed on main since, and the app viewing it, '
        'when its coordinator settles it on A, '
        'then the app is told "Snap it" as the newest.',
        () async {
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          final docked = await commitIn(repository, 'Dock it', branch: 'dock');
          final snapped = await commitIn(repository, 'Snap it', branch: 'dock');
          await world.decisions.link(coordinator.token, 'shell/p1', [
            snapped,
            docked,
          ]);
          final events = await world.viewing(await onlyDecision());
          await landIn(repository, 'dock');

          await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
          await until(
            () => commitsToldIn(events).isNotEmpty,
            what: 'the commits told as it settled',
          );

          expect(commitsToldIn(events), [
            ['Dock it', 'Snap it'],
          ]);
        },
      );

      test(
        'Given shell/p1 in the git repository "app", built by "Dock it" on main, and linked to "Snap it" on the branch "snap" before "Float it" on main, '
        'when "snap" lands on main, and the app opens it, '
        'then the app gets "Snap it" as the newest.',
        () async {
          await world.settledOnA(coordinator, 'shell', window);
          final docked = await commitIn(repository, 'Dock it', branch: 'main');
          final floated = await commitIn(
            repository,
            'Float it',
            branch: 'main',
          );
          final snapped = await commitIn(repository, 'Snap it', branch: 'snap');
          await world.decisions.link(coordinator.token, 'shell/p1', [docked]);
          await world.decisions.link(coordinator.token, 'shell/p1', [
            snapped,
            floated,
          ]);

          await landIn(repository, 'snap');

          expect(await commitsGot(), ['Dock it', 'Float it', 'Snap it']);
        },
      );

      test(
        'Given shell/p1 in the git repository "app", settled on A, "Dock it" then "Snap it" on its main, and "Say it" then "Show it" on the main of the repository "site", '
        'when its coordinator links "Snap it", "Show it", "Dock it" and "Say it", '
        'then the app gets each repository\'s in its main\'s order, at the turns that repository\'s were linked.',
        () async {
          await world.settledOnA(coordinator, 'shell', window);
          final docked = await commitIn(repository, 'Dock it', branch: 'main');
          final snapped = await commitIn(repository, 'Snap it', branch: 'main');
          final site = await gitRepository(name: 'site');
          final said = await commitIn(site, 'Say it', branch: 'main');
          final shown = await commitIn(site, 'Show it', branch: 'main');

          await world.decisions.link(
            coordinator.token,
            'shell/p1',
            [snapped, shown, docked, said],
            folder: site,
          );

          expect(await commitsGot(), [
            'Dock it',
            'Say it',
            'Snap it',
            'Show it',
          ]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
