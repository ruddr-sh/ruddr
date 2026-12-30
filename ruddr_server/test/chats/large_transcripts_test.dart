import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart'
    show readsWaiting;
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/large_transcripts.dart';
import 'support/pause_world.dart';

/// The server answers while it reads its chats' transcripts (S91): each
/// live chat's commands left running in the background are read from its
/// whole current transcript, which the owner's hold up to 1.3 GiB of, as
/// the server starts and as an agent resumes; meanwhile a chat's page, its
/// decisions' lines read with it, answers while that reading waits, both
/// as the server starts and as an agent resumes.
void main() {
  withServerpod(
    'Pages while the server reads large transcripts',
    (builder, _) {
      /// Opens [count] decisions of [coordinator]'s in [world], each with
      /// your note on its recommended option.
      Future<void> openDecisions(
        DecisionWorld world,
        Teammate coordinator,
        int count,
      ) async {
        for (var part = 1; part <= count; part++) {
          await world.decisions.open(
            coordinator.token,
            topic: 'plan',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does part $part go?\n'
                'It fits on either side.\n'
                '## A. On the left {rec}\nBeside the list.\n'
                '## B. On the right\nBeside the page.',
          );
        }
        for (final row in await world.rowsOf(coordinator)) {
          await world.decisions.note(
            row.id!,
            version: 1,
            pin: 'A',
            text: 'Closer to the list.',
          );
        }
      }

      group(
        'Given a live coordinator whose transcript holds 32 MiB, '
        'with 100 decisions, each with a note, '
        'two more live chats whose transcripts hold 32 MiB each, '
        'each transcript\'s first turn leaving "Follow the build" running '
        'in the background, '
        'and the server stopped,',
        () {
          late DecisionWorld before;
          late Teammate coordinator;
          late List<int> chats;

          setUpAll(() async {
            before = await DecisionWorld.start(builder);
            // Its terminals made before their transcripts' first lines, so
            // their processes wrote them (S239; mechanics only).
            before.chats.terminals.createdAt = DateTime.now().toUtc().subtract(
              const Duration(days: 2),
            );
            coordinator = await before.coordinatorOf('plan');
            await openDecisions(before, coordinator, 100);
            final agents = [
              coordinator.agent,
              await before.chats.launch(),
              await before.chats.launch(),
            ];
            chats = [for (final agent in agents) agent.chatId];
            final paths = <String>[];
            for (final (index, agent) in agents.indexed) {
              final path = '${(await scratchFolder()).path}/large-$index.jsonl';
              await writeLines(path, []);
              await before.chats.labelSession(
                agent.id,
                sessionId: 'large-$index',
                path: path,
              );
              before.chats.terminals.status(agent.id, 'idle');
              paths.add(path);
            }
            await before.decisions.close();
            await before.chats.close();
            for (final path in paths) {
              await writeLargeTranscript(
                path,
                mib: 32,
                leftRunning: 'Follow the build',
              );
            }
          });

          group(
            'when the server starts while the reads it makes apart at once are taken by reads elsewhere, '
            'and the coordinator\'s page is asked three times, '
            'and those reads end,',
            () {
              late List<String?> shownAtThirdPage;
              late List<String?> shown;

              setUpAll(() async {
                // The decisions read before the chats, as the server starts
                // them; their team answers the agents' calls, none here.
                final decisions = DecisionService(
                  directory: before.directory,
                  withSession: <T>(action) => action(builder.build()),
                  team: before.chats.team,
                );
                await decisions.start();
                addTearDown(decisions.close);
                final endReads = await holdReadsApart();
                final after = await PauseWorld.start(
                  builder,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                  recordedLines: decisions.chatLinesOf,
                );
                List<String?> running() => [
                  for (final chatId in chats)
                    after.list.rowOf(chatId)?.runningCommand,
                ];
                for (var page = 1; page <= 3; page++) {
                  await after.streams
                      .page(coordinator.chatId)
                      .timeout(hangAfter);
                }
                shownAtThirdPage = running();
                await endReads();
                await until(
                  () => running().every((shown) => shown == 'Follow the build'),
                );
                shown = running();
              });

              // Its transcripts' reading waits behind the reads elsewhere,
              // so it can't end before the page answers, which a page that
              // waited it out never would (S91). Not by the clock, which
              // the machine's load sets as the server starts beside its
              // readers (S128).
              test(
                'then the page answers three times before any chat\'s row shows "Follow the build".',
                () {
                  expect(shownAtThirdPage, [null, null, null]);
                },
              );

              test('then each chat\'s row shows "Follow the build".', () {
                expect(shown, [
                  'Follow the build',
                  'Follow the build',
                  'Follow the build',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a live coordinator whose transcript holds 32 MiB, '
        'with 100 decisions, each with a note, '
        'and a second chat, paused, whose transcript holds 64 MiB, '
        'each transcript\'s first turn leaving "Follow the build" running '
        'in the background, '
        'and the server\'s reading of both done, '
        'and 2 MiB more written to the second\'s since,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late AgentView second;
          late String secondPath;

          setUpAll(() async {
            world = await DecisionWorld.start(builder);
            // Its terminals made before their transcripts' first lines, so
            // their processes wrote them (S239; mechanics only).
            world.chats.terminals.createdAt = DateTime.now().toUtc().subtract(
              const Duration(days: 2),
            );
            coordinator = await world.coordinatorOf('plan');
            await openDecisions(world, coordinator, 100);
            second = await world.chats.launch();
            final folder = (await scratchFolder()).path;
            final coordinatorPath = '$folder/coordinator.jsonl';
            secondPath = '$folder/second.jsonl';
            await writeLargeTranscript(
              coordinatorPath,
              mib: 32,
              leftRunning: 'Follow the build',
            );
            await writeLargeTranscript(
              secondPath,
              mib: 64,
              leftRunning: 'Follow the build',
            );
            await world.chats.labelSession(
              coordinator.agent.id,
              sessionId: 'coordinator',
              path: coordinatorPath,
            );
            await world.chats.labelSession(
              second.id,
              sessionId: 'second',
              path: secondPath,
            );
            for (final agent in [coordinator.agent, second]) {
              world.chats.terminals.status(agent.id, 'idle');
            }
            String? shown(int chatId) =>
                world.chats.list.rowOf(chatId)?.runningCommand;
            // 96 MiB read behind the server's other reads (S91) outlasts
            // the 2 minutes of a usual wait at load 41 (L466).
            await until(
              () =>
                  shown(coordinator.chatId) == 'Follow the build' &&
                  shown(second.chatId) == 'Follow the build',
              within: const Duration(minutes: 6),
              what: 'both chats\' rows to show "Follow the build"',
            );
            await world.chats.pause(second.chatId, session: 'second');
            await until(() => shown(second.chatId) == null);
            // More than a read takes in by itself ([inlineBytes]), so the one
            // its resume starts goes apart, whatever its reader kept.
            await writeLargeTranscript(secondPath, mib: 2, afterMib: 64);
          });

          group(
            'when the second chat resumes while the reads the server makes apart at once are taken by reads elsewhere, '
            'and its agent labels that transcript as a resume, its read waiting, '
            'and the coordinator\'s page is asked three times, '
            'and those reads end,',
            () {
              late String? shownAtThirdPage;
              late String? shown;

              setUpAll(() async {
                await world.chats.agents.resume(second.chatId);
                final resumed = await world.readyBack(second.chatId);
                final endReads = await holdReadsApart();
                await until(
                  () => readsWaiting == 0,
                  what: 'those reads elsewhere under way',
                );
                await world.chats.labelSession(
                  resumed.id,
                  sessionId: 'second',
                  path: secondPath,
                  source: 'resume',
                );
                await until(
                  () => readsWaiting > 0,
                  what: 'the second chat\'s transcript\'s read to wait',
                );
                String? running() =>
                    world.chats.list.rowOf(second.chatId)?.runningCommand;
                for (var page = 1; page <= 3; page++) {
                  await untilDone(
                    world.streams.page(coordinator.chatId),
                    'the coordinator\'s page $page',
                  );
                }
                shownAtThirdPage = running();
                await endReads();
                await until(
                  () => running() == 'Follow the build',
                  what: 'the second chat\'s row to show "Follow the build"',
                );
                shown = running();
              });

              // As at the start above: the transcript's read, which waits by
              // then, can't end before the pages answer (S957).
              test(
                'then the page answers three times before the second chat\'s row shows "Follow the build".',
                () {
                  expect(shownAtThirdPage, isNull);
                },
              );

              test(
                'then the second chat\'s row shows "Follow the build".',
                () {
                  expect(shown, 'Follow the build');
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
