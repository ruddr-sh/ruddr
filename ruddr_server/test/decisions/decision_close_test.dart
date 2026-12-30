import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/held_sessions.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show HeldGit, HeldWatches;
import '../team/support/team_support.dart' show Teammate, gitRepository;
import 'decision_typed_notes_test.dart' show window;
import 'support/decision_world.dart';

/// The decisions' close waits for their writes under way (S681): each
/// writes under the server's data directory, so nothing of theirs writes
/// there once they closed. What they follow is taken out before any of it is
/// waited for (S930): a look that follows a main, or lets go of one, as the
/// close waits for another neither fails it nor leaves one followed.
void main() {
  withServerpod('The decisions\' close', (sessionBuilder, _) {
    group(
      'Given a coordinator opening a decision, the database holding as its row is written,',
      () {
        late DecisionWorld world;
        late HeldSessions sessions;

        setUp(() async {
          sessions = HeldSessions(sessionBuilder);
          world = await DecisionWorld.start(
            sessionBuilder,
            decisionSessions: sessions.call,
          );
          final caller = await world.coordinatorOf('app');
          sessions.hold();
          unawaited(
            world.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            ),
          );
          await sessions.held;
        });

        test(
          'when the decisions close, the database let go once they had their turn, '
          'then they close only once the decision is written.',
          () async {
            unawaited(pumpEventQueue().then((_) => sessions.release()));
            final writing = await world.decisions.close().then(
              (_) => sessions.running,
            );

            expect(writing, 0);
          },
        );
      },
    );

    group(
      'Given shell/p1 in the repository "app" and steer/p1 in "sled", each settled on A and linked to a commit on a branch, neither on main, both mains followed, '
      'and the server stopping, its stop at the end of app\'s watch, which holds, as a link git had under way builds steer/p1, whose main is followed no more,',
      () {
        late DecisionWorld world;
        late HeldSessions sessions;
        late HeldWatches watches;
        late Teammate first;
        late Future<Object?> stopping;

        setUp(() async {
          final git = await HeldGit.make();
          sessions = HeldSessions(sessionBuilder);
          watches = HeldWatches();
          world = await DecisionWorld.start(
            sessionBuilder,
            decisionSessions: sessions.call,
            git: git.git,
            gitEnvironment: git.environment,
            watch: watches.watch,
          );
          final app = await gitRepository(name: 'app');
          first = await world.coordinatorInRepository(app);
          await world.settledOnA(first, 'shell', window);
          await world.decisions.link(first.token, 'shell/p1', [
            await commitIn(app, 'Dock the window', branch: 'dock'),
          ]);
          final sled = await gitRepository(name: 'sled');
          final second = await world.coordinatorInRepository(sled);
          final landed = await commitIn(sled, 'Steer by hand', branch: 'main');
          await world.settledOnA(second, 'steer', window);
          await world.decisions.link(second.token, 'steer/p1', [
            await commitIn(sled, 'Steer by wire', branch: 'wire'),
          ]);
          await until(() => watches.started == 2, what: 'both mains followed');

          await git.holdLast('$landed^{commit}');
          final linking = world.decisions.link(second.token, 'steer/p1', [
            landed,
          ]);
          await until(() => git.held, what: 'the link\'s read of git held');
          watches.holdNextEnd();
          stopping = world.decisions.close().then<Object?>(
            (_) => null,
            onError: (Object error) => error,
          );
          await until(() => watches.held, what: 'the end of app\'s watch held');
          await git.release();
          await untilDone(linking, 'the link, steer/p1 built');
        });

        test(
          'when app\'s watch ends, '
          'then the stop ends with no error (S930).',
          () async {
            watches.release();

            expect(await stopping, isNull);
          },
        );

        test(
          'when app\'s watch ends, the database holding as the row of a decision being opened is written, and let go once the decisions had their turn, '
          'then the stop ends only once that decision is written (S930).',
          () async {
            sessions.hold();
            unawaited(
              world.decisions.open(
                first.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: window,
              ),
            );
            await untilDone(sessions.held, 'the row\'s write held');
            unawaited(pumpEventQueue().then((_) => sessions.release()));
            watches.release();
            final failure = await stopping;
            final kept = await Decision.db.find(
              sessionBuilder.build(),
              where: (t) => t.chatId.equals(first.chatId),
              orderBy: (t) => t.id,
            );

            expect(
              (
                failure: failure,
                kept: [
                  for (final row in kept) '${row.topic}/${row.code}',
                ].join(' '),
              ),
              (failure: null, kept: 'shell/p1 shell/p2'),
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 in the repository "app", settled on A and linked to a commit on the branch "dock", not on main, '
      'and a server started since, following no main yet, '
      'and stopping as its watch of app\'s main is made, the end of that watch holding,',
      () {
        late HeldWatches watches;
        late Future<void> stopping;

        setUp(() async {
          watches = HeldWatches();
          late final DecisionWorld world;
          Future<void>? stops;
          var stopsAtWatch = false;
          world = await DecisionWorld.start(
            sessionBuilder,
            follows: false,
            watch: (folder) {
              if (stopsAtWatch) stops ??= world.decisions.close();
              return watches.watch(folder);
            },
          );
          final app = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(app);
          await world.settledOnA(coordinator, 'shell', window);
          await world.decisions.link(coordinator.token, 'shell/p1', [
            await commitIn(app, 'Dock the window', branch: 'dock'),
          ]);
          await world.restart();
          stopsAtWatch = true;
          watches.holdNextEnd();
          unawaited(world.decisions.follow());
          await until(() => watches.held, what: 'the end of the watch held');
          stopping = stops!;
        });

        test(
          'when that watch ends, everything else of the stop having had its turns before it, '
          'then the stop ends after it, no main followed (S930).',
          () async {
            final before = await Future.any([
              stopping.then((_) => true),
              pumpEventQueue(times: 500).then((_) => false),
            ]);
            watches.release();
            await untilDone(stopping, 'the stop');

            expect(
              (endedBefore: before, left: watches.started - watches.ended),
              (endedBefore: false, left: 0),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
