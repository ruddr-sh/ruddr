import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/brought_in.dart';
import '../agents/support/outside_homes.dart';
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/fake_clock.dart';
import 'support/relaunch_fixtures.dart'
    show antigravityErrorStep, antigravityStep;
import 'support/resume_world.dart';

/// A stop an earlier process of a chat's agent wrote is never its new
/// one's (S701; agents.md, Auto resume): a stop counts for a process only
/// where it stands past the end its transcript had as that one started,
/// whatever its date. A resumed agent goes on in the transcript that holds
/// the old stop, and hc's error on it reads that transcript back; one
/// started fresh has a transcript of its own, whose stops are its own. A
/// session brought in holds what its agent wrote outside Ruddr, which is
/// no process of its chat's.
/// Grok's login, whose new process may take its old one's session name with
/// no session made, is grok_login_test's.
void main() {
  withServerpod(
    'A stop from before its agent\'s process',
    (builder, _) {
      late ResumeWorld world;
      late OutsideHomes homes;
      final at = DateTime.utc(2026, 11, 20, 17);
      // hc's answer to a launch, and a lost one's wait for its terminal,
      // each timed out by a test that holds it.
      final answer = TimerGate(const Duration(hours: 1));
      final wait = TimerGate(const Duration(hours: 2));

      setUp(() async {
        homes = await OutsideHomes.create();
        world = await ResumeWorld.start(
          builder,
          clock: FakeClock(at),
          outside: homes.sessions,
          runTimeout: answer.delay,
          startLimit: wait.delay,
        );
      });

      /// A session [id] of [kind] in [folder], written outside Ruddr, whose
      /// turn ended on [stop], its lines; Claude's at rest in a process of its
      /// own (mechanics only).
      Future<String> outsideSession(
        AgentKind kind,
        String id, {
        required String folder,
        required List<String> stop,
      }) async {
        final path = kind == AgentKind.codex
            ? await homes.codexRollout(id, cwd: folder)
            : await homes.claudeSession(id, cwd: folder);
        await File(path).writeAsString(
          [for (final line in stop) '$line\n'].join(),
          mode: FileMode.append,
        );
        if (kind == AgentKind.claude) await homes.claudeRuns(id);
        return path;
      }

      /// Why [chatId]'s row stops, and the interruption it holds, once
      /// either tells.
      Future<({AgentStop? stopped, InterruptionCause? cause})> readOf(
        int chatId,
      ) async {
        await until(
          () =>
              world.chats.list.rowOf(chatId)?.stopped != null ||
              world.interruptionOf(chatId) != null,
          what: 'its stop or an interruption',
        );
        return (
          stopped: world.chats.list.rowOf(chatId)?.stopped,
          cause: world.interruptionOf(chatId)?.cause,
        );
      }

      /// Brings [request]'s session in with hc never answering its launch,
      /// nor running it, until its chat ends waiting for its terminal; the
      /// chat's id (mechanics only).
      Future<int> launchLost(LaunchRequest request) async {
        final core = world.chats.core;
        final usual = core.onCall;
        final asked = Completer<int>();
        core.onCall = (method, params) {
          if (method != 'terminal.run') return usual(method, params);
          core.onCall = usual;
          asked.complete(
            int.parse((params['labels']! as Map)['ruddr.chat']! as String),
          );
          return FakeHcCore.noReply;
        };
        final bringing = wait.run(
          () => answer.run(
            () => world.chats.agents
                .bringIn(request)
                .then<AgentErrorKind?>(
                  (_) => null,
                  onError: (Object error) => (error as AgentException).kind,
                ),
          ),
        );
        final chatId = await untilDone(asked.future, 'its launch asked of hc');
        answer.fire();
        final refused = await untilDone(bringing, 'its answer given up');
        if (refused != AgentErrorKind.unavailable) {
          throw StateError('its launch was no lost one: $refused');
        }
        await until(() => wait.pending, what: 'its terminal waited for');
        wait.fire();
        await until(
          () => world.chats.agents.rowOf(chatId)?.endedAt != null,
          what: 'its chat ended',
        );
        return chatId;
      }

      /// Takes the place its process started after out of [chatId]'s kept
      /// record, as a server from before S701 left a session brought in
      /// (mechanics only).
      Future<void> withoutStart(int chatId) async {
        final session = builder.build();
        final chat = (await Chat.db.findById(session, chatId))!;
        final record = jsonDecode(chat.agentRecord!) as Map<String, Object?>;
        for (final terminal in record['terminals']! as List) {
          (terminal as Map).remove('resumedAt');
        }
        await Chat.db.updateRow(
          session,
          chat.copyWith(agentRecord: jsonEncode(record)),
          columns: (t) => [t.agentRecord],
        );
      }

      /// Has the agent of [chatId] name the transcript at [path] it came in
      /// on, as [session]'s, and hc say its process is in error (mechanics
      /// only).
      Future<void> namedThenInError(
        int chatId, {
        required String session,
        required String path,
      }) async {
        final id = world.latestTerminalOf(chatId);
        await world.chats.labelSession(
          id,
          sessionId: session,
          path: path,
          source: 'resume',
        );
        await world.chats.holdsTranscript(chatId, path);
        await world.status(id, 'error');
      }

      /// [world]'s [kind] agent on [session], its turn ended on [stop], its
      /// lines, hc saying error, in its words [said] where it has some, then
      /// paused by you, which lets its interruption go (mechanics only).
      Future<({String agentId, int chatId, String path})> stoppedThenPaused(
        AgentKind kind, {
        required String session,
        required List<String> stop,
        String? said,
      }) async {
        final agent = await world.idleAgent(session, kind: kind);
        await world.status(agent.agentId, 'working');
        await world.writes(agent.path, stop);
        await world.readThrough(agent.chatId, agent.path);
        await world.status(agent.agentId, 'error', msg: said);
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its stop held',
        );
        await world.chats.pause(agent.chatId, session: session);
        await until(
          () => world.interruptionOf(agent.chatId) == null,
          what: 'its interruption let go by the pause',
        );
        return agent;
      }

      /// Resumes [agent] on [session], in the transcript it had, and has hc
      /// say its new process is in error; then why its row stops, and the
      /// interruption it holds, once either tells (mechanics only).
      Future<({AgentStop? stopped, InterruptionCause? cause})> resumedInError(
        ({String agentId, int chatId, String path}) agent, {
        required String session,
      }) async {
        await world.chats.agents.resume(agent.chatId);
        await until(
          () => world.runsFor(agent.chatId).length == 2,
          what: 'its resume',
        );
        final back = world.latestTerminalOf(agent.chatId);
        await world.chats.labelSession(
          back,
          sessionId: session,
          path: agent.path,
          source: 'resume',
        );
        await world.status(back, 'error');
        return readOf(agent.chatId);
      }

      test(
        'Given a Claude agent whose turn ended on a refused login, which you then paused, '
        'when you resume it and hc says its new process is in error, '
        'then its chat reads that error, and no login is asked for.',
        () async {
          final agent = await stoppedThenPaused(
            AgentKind.claude,
            session: 's701-claude-login',
            stop: [
              claudeApiError(
                'login',
                'Invalid API key · Fix external API key',
                at,
                error: 'authentication_failed',
              ),
            ],
          );

          final read = await resumedInError(
            agent,
            session: 's701-claude-login',
          );

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Claude agent whose turn ended on its five hours, which you then paused, '
        'when you resume it and hc says its new process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          final agent = await stoppedThenPaused(
            AgentKind.claude,
            session: 's701-claude-limit',
            stop: [
              claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 7pm',
                at,
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 20, 19),
                rateLimitType: 'five_hour',
              ),
            ],
          );

          final read = await resumedInError(
            agent,
            session: 's701-claude-limit',
          );

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Claude agent whose turn ended on Claude at capacity, which you then paused, '
        'when you resume it and hc says its new process is in error, '
        'then its chat reads that error, and no try is due.',
        () async {
          final agent = await stoppedThenPaused(
            AgentKind.claude,
            session: 's701-claude-full',
            stop: [
              claudeApiError(
                'full',
                'API Error: 529 Overloaded. The API is at capacity',
                at,
                error: 'server_error',
              ),
            ],
          );

          final read = await resumedInError(agent, session: 's701-claude-full');

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Codex agent whose turn ended on its usage limit, which you then paused, '
        'when you resume it and hc says its new process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          final agent = await stoppedThenPaused(
            AgentKind.codex,
            session: 's701-codex-limit',
            stop: [codexFailedEnd(at, 'usage_limit_exceeded')],
          );

          final read = await resumedInError(agent, session: 's701-codex-limit');

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given an Antigravity agent whose turn ended on its spent quota, which you then paused, '
        'when you resume it and hc says its new process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          const spent = 'You have exhausted your quota on this model.';
          final agent = await stoppedThenPaused(
            AgentKind.antigravity,
            session: 's701-antigravity-limit',
            stop: [
              antigravityStep(0, 'USER_INPUT', at, content: 'Paint the pier.'),
              antigravityErrorStep(1, spent, at),
            ],
            said: spent,
          );

          final read = await resumedInError(
            agent,
            session: 's701-antigravity-limit',
          );

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Claude agent whose turn ended on its five hours, which you then paused, '
        'when you start it fresh and its first turn there ends on a refused login, dated an hour before that limit as a clock stepped back dates it, '
        'then its chat holds that login.',
        () async {
          final agent = await stoppedThenPaused(
            AgentKind.claude,
            session: 's701-before-fresh',
            stop: [
              claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 7pm',
                at,
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 20, 19),
                rateLimitType: 'five_hour',
              ),
            ],
          );
          final fresh = await world.chats.agents.startFresh(agent.chatId);
          final path = '${(await scratchFolder()).path}/s701-fresh.jsonl';
          await world.writes(path, [
            claudeApiError(
              'login',
              'Invalid API key · Fix external API key',
              at.subtract(const Duration(hours: 1)),
              error: 'authentication_failed',
            ),
          ]);

          await world.chats.labelSession(
            fresh.id,
            sessionId: 's701-fresh',
            path: path,
          );
          await world.status(fresh.id, 'error');
          await until(
            () =>
                world.interruptionOf(agent.chatId) != null ||
                world.chats.list.rowOf(agent.chatId)?.stopped != null,
            what: 'its login held, or a stop',
          );

          expect(
            world.interruptionOf(agent.chatId)?.cause,
            InterruptionCause.login,
          );
        },
      );

      test(
        'Given a Claude session that ended on its five hours outside Ruddr, that limit dated an hour from now as a clock stepped back since dates it, '
        'when you bring it in and hc says its process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          const session = '5701b000-0000-4a1a-8a1a-000000000001';
          final folder = await homes.folder('s701-in-claude');
          final path = await outsideSession(
            AgentKind.claude,
            session,
            folder: folder,
            stop: [
              claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 7pm',
                DateTime.now().toUtc().add(const Duration(hours: 1)),
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 7, 19),
                rateLimitType: 'five_hour',
              ),
            ],
          );

          final came = await world.chats.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          );
          final agent = came.agent;
          await namedThenInError(agent.chatId, session: session, path: path);
          final read = await readOf(agent.chatId);

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Codex session that ended on its usage limit outside Ruddr, '
        'when you bring it in and hc says its process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          const session = '5701b000-0000-4a1a-8a1a-000000000002';
          final folder = await homes.folder('s701-in-codex');
          final path = await outsideSession(
            AgentKind.codex,
            session,
            folder: folder,
            stop: [
              codexFailedEnd(
                DateTime.utc(2026, 11, 7, 9),
                'usage_limit_exceeded',
              ),
            ],
          );

          final agent = await codexComesIn(
            world.chats.agents,
            homes,
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: folder,
              session: session,
            ),
          );
          await namedThenInError(agent.chatId, session: session, path: path);
          final read = await readOf(agent.chatId);

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Claude session that ended on its five hours outside Ruddr, that limit dated an hour from now as a clock stepped back since dates it, which you brought in and whose launch hc never answered nor ran, '
        'when you bring it in again and hc says its process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          const session = '5701b000-0000-4a1a-8a1a-000000000003';
          final folder = await homes.folder('s701-in-again');
          final path = await outsideSession(
            AgentKind.claude,
            session,
            folder: folder,
            stop: [
              claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 7pm',
                DateTime.now().toUtc().add(const Duration(hours: 1)),
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 7, 19),
                rateLimitType: 'five_hour',
              ),
            ],
          );
          final request = LaunchRequest(
            kind: AgentKind.claude,
            cwd: folder,
            session: session,
            stop: true,
          );
          final chatId = await launchLost(request);

          await world.chats.agents.bringIn(request);
          await namedThenInError(chatId, session: session, path: path);
          final read = await readOf(chatId);

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Claude session that ended on its five hours outside Ruddr, that limit dated an hour from now as a clock stepped back since dates it, which you brought in and whose agent ended before it loaded it (S693), '
        'when you resume it, it loads the session, and hc says its process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          const session = '5701b000-0000-4a1a-8a1a-000000000005';
          final folder = await homes.folder('s701-in-unloaded');
          final path = await outsideSession(
            AgentKind.claude,
            session,
            folder: folder,
            stop: [
              claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 7pm',
                DateTime.now().toUtc().add(const Duration(hours: 1)),
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 7, 19),
                rateLimitType: 'five_hour',
              ),
            ],
          );
          world.chats.terminals.nextLoads = false;
          final came = await world.chats.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          );
          final chatId = came.agent.chatId;
          world.chats.terminals.exit(came.agent.id);
          await until(
            () => world.chats.list.rowOf(chatId)?.stopped == AgentStop.exited,
            what: 'its agent\'s end',
          );

          await world.chats.agents.resume(chatId);
          await until(
            () => world.runsFor(chatId).length == 2,
            what: 'its resume',
          );
          await namedThenInError(chatId, session: session, path: path);
          final read = await readOf(chatId);

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Claude session that ended on its five hours outside Ruddr, brought in by a server from before S701, whose record keeps no place its process started after, '
        'when the server starts again with hc saying its process is in error, '
        'then its chat reads that error, and no limit.',
        () async {
          const session = '5701b000-0000-4a1a-8a1a-000000000004';
          final folder = await homes.folder('s701-in-before');
          final path = await outsideSession(
            AgentKind.claude,
            session,
            folder: folder,
            stop: [
              claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 7pm',
                DateTime.utc(2026, 11, 7, 9),
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 7, 19),
                rateLimitType: 'five_hour',
              ),
            ],
          );
          final came = await world.chats.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          );
          final agent = came.agent;
          await world.chats.labelSession(
            agent.id,
            sessionId: session,
            path: path,
            source: 'resume',
          );
          await world.chats.holdsTranscript(agent.chatId, path);
          await world.close();
          await withoutStart(agent.chatId);

          world.chats.terminals.status(agent.id, 'error');
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at),
            core: world.chats.core,
            terminals: world.chats.terminals,
            outside: homes.sessions,
          );
          final read = await readOf(agent.chatId);

          expect(read, (stopped: AgentStop.error, cause: null));
        },
      );

      test(
        'Given a Claude agent whose turn ended on its five hours, which you then paused and started fresh, and whose first turn there ended on a refused login while the server was down, dated an hour before that limit as a clock stepped back dates it, '
        'when the server starts again with hc saying its process is in error, '
        'then its chat holds that login.',
        () async {
          final agent = await stoppedThenPaused(
            AgentKind.claude,
            session: 's701-before-down',
            stop: [
              claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 7pm',
                at,
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 20, 19),
                rateLimitType: 'five_hour',
              ),
            ],
          );
          final fresh = await world.chats.agents.startFresh(agent.chatId);
          final path = '${(await scratchFolder()).path}/s701-fresh-down.jsonl';
          await world.writes(path, [
            claudePrompt(
              's701-fresh-down',
              'Start here.',
              at.subtract(const Duration(hours: 2)),
            ),
          ]);
          await world.chats.labelSession(
            fresh.id,
            sessionId: 's701-fresh-down',
            path: path,
          );
          await world.chats.holdsTranscript(agent.chatId, path);
          await world.close();
          await world.writes(path, [
            claudeApiError(
              'login',
              'Invalid API key · Fix external API key',
              at.subtract(const Duration(hours: 1)),
              error: 'authentication_failed',
            ),
          ]);

          world.chats.terminals.status(fresh.id, 'error');
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at),
            core: world.chats.core,
            terminals: world.chats.terminals,
            outside: homes.sessions,
          );
          final read = await readOf(agent.chatId);

          expect(read.cause, InterruptionCause.login);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
