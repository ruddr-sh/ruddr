import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/claude/claude_sessions.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

/// Bringing a session from outside the app in (SPEC §8.5): it resumes under
/// the app's launch, in a new chat, and a Claude session that runs stops
/// there first when asked.
void main() {
  withServerpod('Bringing a session in', (sessionBuilder, endpoints) {
    var sessions = 0;

    /// A session id of its own for each scenario: the database is shared.
    String newSession() =>
        '0b0e5d9c-7777-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

    /// The services on a new fake core, reading scratch homes; [beforeWrite]
    /// runs before each of the service's database calls, and can hold it,
    /// [log] gets what the service logs, and [loadWait] is how long a
    /// session's agent has to load it. It returns once the rail's rows are
    /// ready, as a rail watched before then gets them all in its first
    /// snapshot, a chat brought in meanwhile among them, and no change of
    /// them (S427).
    Future<_World> start({
      Duration stopWait = const Duration(seconds: 10),
      Duration sessionPoll = const Duration(milliseconds: 20),
      Duration loadWait = const Duration(seconds: 60),
      DateTime Function()? now,
      Future<void> Function()? beforeWrite,
      void Function(String message)? log,
    }) async {
      final homes = await OutsideHomes.create();
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final terminals = FakeTerminals(core, outside: homes.sessions);
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: beforeWrite == null
            ? <T>(action) => action(sessionBuilder.build())
            : <T>(action) async {
                await beforeWrite();
                return action(sessionBuilder.build());
              },
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
        sessionPoll: sessionPoll,
        stopWait: stopWait,
        loadWait: loadWait,
        log: log,
        now: now,
      );
      final transcripts = TranscriptService(
        gateway: agents.gateway,
        withSession: <T>(action) => action(sessionBuilder.build()),
        chatOf: agents.chat,
        addressOf: agents.addressOf,
      )..start();
      await agents.start();
      final list = ChatList(agents: agents, transcripts: transcripts)..start();
      addTearDown(() async {
        await list.close();
        await transcripts.close();
        await agents.close();
      });
      await until(() => agents.gateway.connected);
      await untilDone(list.ready, 'the rail\'s rows to be ready');
      return _World(
        homes,
        core,
        terminals,
        agents,
        transcripts,
        ChatStreams(agents: agents, transcripts: transcripts),
        list,
      );
    }

    /// What [call] threw, or null.
    Future<Object?> failureOf(Future<Object?> Function() call) async {
      try {
        await call();
      } catch (error) {
        return error;
      }
      return null;
    }

    group('Given a Claude session of a folder that runs nowhere,', () {
      late _World world;
      late String folder;
      late String session;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('quiet');
        session = newSession();
        await world.homes.claudeSession(
          session,
          cwd: folder,
          firstMessage: 'Tidy the release notes',
        );
      });

      group('when it is brought in with haiku and low effort,', () {
        late AgentView agent;
        late Map<String, Object?> run;
        late List<AgentSession> listedAfter;

        setUpAll(() async {
          agent = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              model: 'haiku',
              effort: 'low',
            ),
          );
          run = world.core.calls
              .firstWhere((call) => call.$1 == 'terminal.run')
              .$2;
          await until(
            () => world.list.rows.any((row) => row.chatId == agent.chatId),
          );
          listedAfter = await world.agents.sessions(AgentKind.claude, folder);
        });

        test(
          'then hc runs Claude\'s recipe resuming it, with the model and effort, in its folder.',
          () {
            expect((run['argv'] as List).skip(3), [
              'claude',
              '--settings',
              '/srv/ruddr/hooks/claude-settings.json',
              '--plugin-dir',
              '/srv/ruddr/hooks/plugin',
              '--plugin-dir',
              '/srv/ruddr/hooks/quiet',
              '--model',
              'haiku',
              '--effort',
              'low',
              '--resume',
              session,
            ]);
            expect(run['cwd'], folder);
          },
        );

        test('then the chat is named after the session\'s first message.', () {
          expect(
            world.list.rows
                .firstWhere((row) => row.chatId == agent.chatId)
                .name,
            'Tidy the release notes',
          );
        });

        test('then the chat and its list row keep the newly drawn avatar.', () {
          final chat = world.agents.chat(agent.chatId)!;
          final row = world.list.rows.firstWhere(
            (row) => row.chatId == agent.chatId,
          );

          expect(chat.avatarSeed, matches(RegExp(r'^a[0-9a-z]{3}$')));
          expect(row.avatarSeed, chat.avatarSeed);
        });

        test('then nothing is typed into it.', () {
          expect(
            world.core.calls.where((call) => call.$1 == 'terminal.send'),
            isEmpty,
          );
        });

        test('then the folder\'s sessions no longer list it.', () {
          expect(
            listedAfter.map((listed) => listed.id),
            isNot(contains(session)),
          );
        });
      });
    });

    group('Given a Codex rollout of a folder,', () {
      late _World world;
      late String folder;
      late String thread;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('codex');
        thread = newSession();
        await world.homes.codexRollout(thread, cwd: folder);
      });

      test(
        'when it is brought in with high effort, '
        'then hc runs Codex\'s recipe resuming the thread in its folder with that effort.',
        () async {
          await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: folder,
              session: thread,
              effort: 'high',
            ),
          );
          final run = world.core.calls
              .firstWhere((call) => call.$1 == 'terminal.run')
              .$2;

          expect((run['argv'] as List).skip(3), [
            'codex',
            '--no-daemon',
            '-c',
            'check_for_update_on_startup=false',
            '-c',
            'model_reasoning_effort=high',
            '-C',
            folder,
            'resume',
            thread,
          ]);
        },
      );
    });

    group('Given a folder and a new chat\'s launch,', () {
      late _World world;
      late String folder;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('new');
      });

      test(
        'when it is launched with an effort, '
        'then hc runs the agent with that effort.',
        () async {
          await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder, effort: 'max'),
          );
          final argv =
              world.core.calls
                      .firstWhere((call) => call.$1 == 'terminal.run')
                      .$2['argv']
                  as List;

          expect(argv.skip(argv.length - 2), ['--effort', 'max']);
        },
      );
    });

    group('Given a Claude session of a folder, and a running server,', () {
      late _World world;
      late String folder;
      late String session;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('refusals');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
      });

      Future<AgentException> refusal(LaunchRequest request) async =>
          (await failureOf(() => world.agents.launch(request)))!
              as AgentException;

      test(
        'when it is brought in with a first message, '
        'then it is refused as invalid.',
        () async {
          final error = await refusal(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              task: 'And then this',
            ),
          );

          expect(
            (error.kind, error.message),
            (
              AgentErrorKind.invalid,
              'a session comes in without a first message',
            ),
          );
        },
      );

      test(
        'when a path is brought in as its id, '
        'then it is refused as invalid.',
        () async {
          final error = await refusal(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: '../$session',
            ),
          );

          expect(
            (error.kind, error.message),
            (AgentErrorKind.invalid, 'not a session id: ../$session'),
          );
        },
      );

      test(
        'when it is brought in to another folder, '
        'then it is refused as not found there.',
        () async {
          final other = await world.homes.folder('refusals-other');
          final error = await refusal(
            LaunchRequest(kind: AgentKind.claude, cwd: other, session: session),
          );

          expect(
            (error.kind, error.message),
            (AgentErrorKind.notFound, 'no session $session in $other'),
          );
        },
      );

      test(
        'when it is brought in as a Codex thread with stop, '
        'then it is refused as invalid.',
        () async {
          final error = await refusal(
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: folder,
              session: session,
              stop: true,
            ),
          );

          expect(error.kind, AgentErrorKind.invalid);
        },
      );

      test(
        'when a launch asks for stop without a session, '
        'then it is refused as invalid.',
        () async {
          final error = await refusal(
            LaunchRequest(kind: AgentKind.claude, cwd: folder, stop: true),
          );

          expect(error.kind, AgentErrorKind.invalid);
        },
      );
    });

    group('Given a Claude session a chat holds by its transcript row,', () {
      late _World world;
      late String folder;
      late String session;
      late Chat holder;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('held-row');
        session = newSession();
        final path = await world.homes.claudeSession(session, cwd: folder);
        holder = await Chat.db.insertRow(
          sessionBuilder.build(),
          withState(
            Chat(
              agentKind: AgentKind.claude,
              cwd: folder,
              createdAt: DateTime.utc(2026, 11, 7, 9),
            ),
            AgentColumns(
              endedAt: DateTime.utc(2026, 11, 7, 10),
            ),
          ),
        );
        await ChatTranscript.db.insertRow(
          sessionBuilder.build(),
          ChatTranscript(
            chatId: holder.id!,
            sessionId: session,
            path: path,
            source: 'startup',
            at: DateTime.utc(2026, 11, 7, 9),
          ),
        );
      });

      test(
        'when it is brought in, '
        'then it is refused, naming the chat.',
        () async {
          final error =
              (await failureOf(
                    () => world.agents.launch(
                      LaunchRequest(
                        kind: AgentKind.claude,
                        cwd: folder,
                        session: session,
                      ),
                    ),
                  ))!
                  as AgentException;

          expect(
            (error.kind, error.message),
            (
              AgentErrorKind.invalid,
              'session $session is chat ${holder.id}\'s',
            ),
          );
        },
      );

      test(
        'when the folder\'s sessions are listed, '
        'then it is left out.',
        () async {
          final listed = await world.agents.sessions(AgentKind.claude, folder);

          expect(listed, isEmpty);
        },
      );
    });

    group(
      'Given a Claude session whose label a running terminal of the app carries,',
      () {
        late _World world;
        late String folder;
        late String session;
        late AgentView agent;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('held-label');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          agent = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          world.terminals.label(agent.id, {
            'ruddr.s.$session':
                '{"path":"/scratch/$session.jsonl","source":"resume","at":1}',
          });
          await hcHolds(
            world.agents.gateway,
            address: agent.id,
            shows: (terminal) => terminal.labels.containsKey(
              'ruddr.s.$session',
            ),
          );
        });

        group('when it is brought in,', () {
          late BringInResult result;
          late bool newChat;
          late bool ran;

          setUpAll(() async {
            final chats = world.agents.chats.length;
            int runs() =>
                world.core.calls.where((c) => c.$1 == 'terminal.run').length;
            final runsBefore = runs();
            result = await world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            );
            newChat = world.agents.chats.length != chats;
            ran = runs() != runsBefore;
          });

          test('then it is already in, with that chat\'s agent.', () {
            expect(
              (result.outcome, result.agent.id, result.agent.chatId),
              (BringInOutcome.alreadyIn, agent.id, agent.chatId),
            );
          });

          test('then nothing else is done: no chat, no launch.', () {
            expect((newChat, ran), (false, false));
          });
        });
      },
    );

    group(
      'Given a Claude session whose label a terminal of another server\'s chat carries,',
      () {
        late _World world;
        late String folder;
        late String session;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('held-stranger');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          final record = terminalRecord(
            't90',
            labels: {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '999999',
              'ruddr.s.$session':
                  '{"path":"/scratch/$session.jsonl","source":"resume","at":1}',
            },
          );
          world.terminals.records['t90'] = record;
          world.core.terminals = world.terminals.records.values.toList();
          world.terminals.push('t90', 'created', record);
          await hcHolds(world.agents.gateway, address: 't90');
        });

        test(
          'when it is brought in, '
          'then it is refused, naming the terminal that runs it.',
          () async {
            final error =
                (await failureOf(
                      () => world.agents.launch(
                        LaunchRequest(
                          kind: AgentKind.claude,
                          cwd: folder,
                          session: session,
                        ),
                      ),
                    ))!
                    as AgentException;

            expect(
              (error.kind, error.message),
              (
                AgentErrorKind.invalid,
                'session $session is running in the app\'s terminal t90',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a Claude session of a folder that runs nowhere, asked for twice,',
      () {
        late _World world;
        late String folder;
        late String session;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('at-once');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
        });

        test(
          'when both requests bring it in at once, '
          'then one comes in and the other is refused.',
          () async {
            LaunchRequest request() => LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            );
            final outcomes = await Future.wait([
              failureOf(() => world.agents.launch(request())),
              failureOf(() => world.agents.launch(request())),
            ]);

            expect(
              [
                for (final outcome in outcomes)
                  switch (outcome) {
                    null => 'in',
                    AgentException(:final message) => message,
                    _ => '$outcome',
                  },
              ]..sort(),
              ['in', 'session $session is coming in already'],
            );
          },
        );
      },
    );

    group('Given a Claude session that runs idle outside the app,', () {
      late _World world;
      late String folder;
      late String session;
      late OutsideProcess outside;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('running');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        outside = await OutsideProcess.start();
        await world.homes.record(
          outside.pid,
          sessionId: session,
          procStart: outside.procStart,
        );
      });

      group('when it is brought in without stop,', () {
        late AgentException error;
        late int chatsBefore;
        late int chatsAfter;

        setUpAll(() async {
          chatsBefore = world.agents.chats.length;
          error =
              (await failureOf(
                    () => world.agents.launch(
                      LaunchRequest(
                        kind: AgentKind.claude,
                        cwd: folder,
                        session: session,
                      ),
                    ),
                  ))!
                  as AgentException;
          chatsAfter = world.agents.chats.length;
        });

        test('then it is refused as running, naming its process.', () {
          expect(
            (error.kind, error.message),
            (
              AgentErrorKind.running,
              'session $session runs in process ${outside.pid}, idle: stop '
                  'it there, or bring it in with stop',
            ),
          );
        });

        test('then no chat is made.', () {
          expect(chatsAfter, chatsBefore);
        });

        test('then its process runs on.', () {
          expect(outside.running, isTrue);
        });
      });

      test(
        'when the folder\'s sessions are listed, '
        'then it is listed as running idle.',
        () async {
          final listed = await world.agents.sessions(AgentKind.claude, folder);

          expect(listed.single.state, SessionState.runningIdle);
        },
      );
    });

    group(
      'Given a Claude session, and records the server may not read,',
      () {
        late _World world;
        late String folder;
        late String session;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('unknown');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          final records = await Directory(
            '${world.homes.claude}/sessions',
          ).create();
          await Process.run('chmod', ['000', records.path]);
          addTearDown(() => Process.run('chmod', ['700', records.path]));
        });

        test(
          'when it is brought in, '
          'then it is refused as running, saying the server can\'t tell.',
          () async {
            final error =
                (await failureOf(
                      () => world.agents.launch(
                        LaunchRequest(
                          kind: AgentKind.claude,
                          cwd: folder,
                          session: session,
                          stop: true,
                        ),
                      ),
                    ))!
                    as AgentException;

            expect(error.kind, AgentErrorKind.running);
            expect(
              error.message,
              startsWith('can\'t tell whether session $session runs: '),
            );
          },
        );
      },
    );

    group(
      'Given a Claude session running busy outside, brought in with stop,',
      () {
        late _World world;
        late String session;
        late OutsideProcess outside;
        late Future<Object?> launching;
        late Chat waiting;
        late List<ChatListEvent> rail;
        late TimerGate poll;

        setUpAll(() async {
          poll = TimerGate(const Duration(hours: 1));
          world = await start(sessionPoll: poll.delay);
          rail = [];
          final watchingRail = world.list.watchList().listen(rail.add);
          addTearDown(watchingRail.cancel);
          final folder = await world.homes.folder('busy');
          session = newSession();
          await world.homes.claudeSession(
            session,
            cwd: folder,
            firstMessage: 'Port the parser',
          );
          outside = await OutsideProcess.start();
          await world.homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
            status: 'busy',
          );
          final before = world.agents.chats.keys.toSet();
          launching = poll.run(
            () => failureOf(
              () => world.agents.launch(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                  stop: true,
                ),
              ),
            ),
          );
          await until(() => world.agents.chats.length > before.length);
          waiting = world.agents.chats.values.firstWhere(
            (chat) => !before.contains(chat.id),
          );
          addTearDown(() => launching);
        });

        group('when a few looks at its record pass,', () {
          late List<ChatEvent> events;
          late List<ChatListEvent> railThen;
          late bool runningThen;
          late bool ranThen;

          setUpAll(() async {
            events = [];
            final watch = world.streams.watch(waiting.id!).listen(events.add);
            addTearDown(watch.cancel);
            await until(() => events.isNotEmpty);
            await until(() => poll.pending);
            poll.fire();
            await until(() => poll.pending);
            poll.fire();
            await until(() => poll.pending);
            railThen = List.of(rail);
            runningThen = outside.running;
            ranThen = world.core.calls.any(
              (call) => call.$1 == 'terminal.run',
            );
            // Let it come in, so the launch ends with the test.
            await world.homes.record(
              outside.pid,
              sessionId: session,
              procStart: outside.procStart,
            );
            poll.fire();
            await launching;
            await watch.cancel();
            events = List.of(events);
          });

          test(
            'then its chat\'s stream shows it waiting, in a line only the live tail brings.',
            () {
              final line = events.first.items!.single;

              expect(
                (events.first.kind, line.kind, line.text),
                (
                  ChatEventKind.resync,
                  ChatItemKind.notice,
                  'This session runs outside the app: it comes in here once '
                      'its turn there ends',
                ),
              );
              expect(line.id, startsWith('live:'));
            },
          );

          test('then the rail adds the chat, named after the session.', () {
            expect(
              railThen
                  .where(
                    (event) =>
                        event.kind == ChatListEventKind.added &&
                        event.row?.chatId == waiting.id,
                  )
                  .single
                  .row
                  ?.name,
              'Port the parser',
            );
          });

          test('then its process runs on, not signalled.', () {
            expect(runningThen, isTrue);
          });

          test('then hc runs nothing yet.', () {
            expect(ranThen, isFalse);
          });
        });
      },
    );

    group(
      'Given a Claude session running busy outside, brought in with stop and watched while it waits,',
      () {
        late _World world;
        late String session;
        late OutsideProcess outside;
        late Future<AgentView> launching;
        late Chat waiting;
        late Completer<void> streamEnded;
        late List<ChatEvent> waitingEvents;
        late List<Object> streamErrors;
        bool? runningAtRun;

        setUpAll(() async {
          world = await start();
          final folder = await world.homes.folder('busy-then-idle');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          outside = await OutsideProcess.start();
          await world.homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
            status: 'busy',
          );
          world.terminals.onRun = (_) => runningAtRun ??= outside.running;
          final before = world.agents.chats.keys.toSet();
          launching = world.agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          );
          await until(() => world.agents.chats.length > before.length);
          waiting = world.agents.chats.values.firstWhere(
            (chat) => !before.contains(chat.id),
          );
          streamEnded = Completer<void>();
          waitingEvents = [];
          streamErrors = [];
          final watch = world.streams
              .watch(waiting.id!)
              .listen(
                waitingEvents.add,
                onError: (Object error) => streamErrors.add(error),
                onDone: streamEnded.complete,
              );
          addTearDown(watch.cancel);
          await until(() => waitingEvents.isNotEmpty);
        });

        group('when its record then says it\'s idle,', () {
          late AgentView agent;
          late List<ChatEvent> reopenedEvents;

          setUpAll(() async {
            await world.homes.record(
              outside.pid,
              sessionId: session,
              procStart: outside.procStart,
            );
            agent = await launching.timeout(hangAfter);
            await streamEnded.future.timeout(hangAfter);
            world.terminals.status(agent.id, 'idle', turn: 1);
            await until(
              () =>
                  world.agents.agentOf(agent.chatId)?.status?.state ==
                  AgentState.idle,
            );
            reopenedEvents = [];
            final reopened = world.streams
                .watch(waiting.id!)
                .listen(
                  reopenedEvents.add,
                  onError: (Object error) => streamErrors.add(error),
                );
            addTearDown(reopened.cancel);
            await until(() => reopenedEvents.isNotEmpty);
            world.terminals.status(agent.id, 'working');
            await until(
              () => reopenedEvents.any(
                (event) => event.status?.state == AgentState.working,
              ),
            );
            await reopened.cancel();
          });

          test('then its process ends on SIGTERM.', () {
            expect(outside.exitCode, -ProcessSignal.sigterm.signalNumber);
          });

          test('then hc runs the resume only once that process is gone.', () {
            expect(runningAtRun, isFalse);
          });

          test('then the launch gives the waiting chat its agent.', () {
            expect(agent.chatId, waiting.id);
          });

          test(
            'then the stream watched while it waited ends, for the app to watch it with its agent.',
            () {
              expect(streamEnded.isCompleted, isTrue);
              expect(streamErrors, isEmpty);
              expect(waitingEvents.map((event) => event.kind), [
                ChatEventKind.resync,
              ]);
            },
          );

          test('then watching again follows the arrived agent.', () {
            expect(
              [
                for (final event in reopenedEvents)
                  (event.kind, event.status?.state),
              ],
              [
                (ChatEventKind.resync, AgentState.idle),
                (ChatEventKind.status, AgentState.working),
              ],
            );
          });
        });
      },
    );

    group(
      'Given a Claude session coming in with stop, waiting while it runs busy outside,',
      () {
        late _World world;
        late String folder;
        late String session;
        late Future<Object?> first;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('twice');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          final outside = await OutsideProcess.start();
          await world.homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
            status: 'busy',
          );
          final before = world.agents.chats.length;
          first = failureOf(
            () => world.agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            ),
          );
          await until(() => world.agents.chats.length > before);
          addTearDown(() async {
            Process.killPid(outside.pid, ProcessSignal.sigterm);
            await until(() => !outside.running);
            await world.homes.removeRecord(outside.pid);
            await first;
          });
        });

        test(
          'when it is brought in again, '
          'then the second is refused as invalid.',
          () async {
            final error =
                (await failureOf(
                      () => world.agents.launch(
                        LaunchRequest(
                          kind: AgentKind.claude,
                          cwd: folder,
                          session: session,
                          stop: true,
                        ),
                      ),
                    ))!
                    as AgentException;

            expect(
              (error.kind, error.message),
              (
                AgentErrorKind.invalid,
                'session $session is coming in already',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a Claude session waiting for its busy turn to finish and hc refusing the later launch,',
      () {
        late _World world;
        late OutsideProcess outside;
        late String session;
        late String folder;
        late Chat waiting;
        late Future<Object?> launching;
        late List<ChatEvent> events;
        // The write of the chat's end, held from the moment the server logs
        // that its session didn't come in until the scenario lets it go.
        var holdEnd = false;
        int? waitingId;
        final endHeld = Completer<void>();
        final releaseEnd = Completer<void>();

        setUpAll(() async {
          world = await start(
            beforeWrite: () async {
              if (!holdEnd) return;
              holdEnd = false;
              endHeld.complete();
              await releaseEnd.future;
            },
            // Logged right before the end's write, with nothing between.
            log: (message) {
              if (message.startsWith(
                'chat $waitingId\'s session didn\'t come in',
              )) {
                holdEnd = true;
              }
            },
          );
          addTearDown(() {
            if (!releaseEnd.isCompleted) releaseEnd.complete();
          });
          folder = await world.homes.folder('refused-after-stop');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          outside = await OutsideProcess.start();
          await world.homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
            status: 'busy',
          );
          world.terminals.refuseRun = 'spawn_failed';
          final before = world.agents.chats.keys.toSet();
          launching = failureOf(
            () => world.agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            ),
          );
          await until(() => world.agents.chats.length > before.length);
          waiting = world.agents.chats.values.firstWhere(
            (chat) => !before.contains(chat.id),
          );
          waitingId = waiting.id;
          events = [];
          final watch = world.streams.watch(waiting.id!).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
        });

        group('when the outside turn ends and the resume is refused, '
            'the write of the chat\'s end slow,', () {
          late AgentException error;
          late Chat? persisted;
          late List<AgentSession> listed;
          late List<String?> lines;
          late List<String?> linesWhileWriting;
          late List<String?> reopenedWhileWriting;
          late Chat? rowWhileWriting;

          setUpAll(() async {
            // The row as it is when the failure comes, read at once.
            final failing = launching.then((failure) async {
              persisted = await Chat.db.findById(
                sessionBuilder.build(),
                waiting.id!,
              );
              return failure;
            });
            await world.homes.record(
              outside.pid,
              sessionId: session,
              procStart: outside.procStart,
            );
            await endHeld.future;
            await pumpEventQueue();
            linesWhileWriting = [
              for (final event in events)
                for (final item in event.items ?? <ChatItem>[]) item.text,
            ];
            final reopenedEvents = <ChatEvent>[];
            final reopened = world.streams
                .watch(waiting.id!)
                .listen(
                  reopenedEvents.add,
                );
            addTearDown(reopened.cancel);
            await until(() => reopenedEvents.isNotEmpty);
            reopenedWhileWriting = [
              for (final event in reopenedEvents)
                for (final item in event.items ?? <ChatItem>[]) item.text,
            ];
            rowWhileWriting = await Chat.db.findById(
              sessionBuilder.build(),
              waiting.id!,
            );
            releaseEnd.complete();
            error = (await failing)! as AgentException;
            await until(
              () => events.any((event) => event.kind == ChatEventKind.items),
            );
            listed = await world.agents.sessions(AgentKind.claude, folder);
            lines = [
              for (final event in events)
                for (final item in event.items ?? <ChatItem>[]) item.text,
            ];
          });

          test('then the shown chat is kept and ended in the database.', () {
            expect(persisted?.id, waiting.id);
            expect(persisted?.agentState.endedAt, isNotNull);
            expect(persisted?.agentState.hcAddress, isNull);
          });

          test('then the stream tells why the session did not come in.', () {
            expect(lines.last, 'The session didn\'t come in: ${error.message}');
          });

          test('then it tells it only once the chat\'s end is written.', () {
            expect(
              linesWhileWriting,
              isNot(contains(startsWith('The session didn\'t come in'))),
            );
          });

          test(
            'then a reopened chat also waits to report the ended bring-in.',
            () {
              expect(rowWhileWriting?.id, waiting.id);
              expect(rowWhileWriting?.agentState.endedAt, isNull);
              expect(
                reopenedWhileWriting,
                isNot(
                  contains(
                    startsWith('Bringing this session in didn\'t finish'),
                  ),
                ),
              );
            },
          );

          test('then the stopped session is available to bring in again.', () {
            expect(outside.running, isFalse);
            expect(listed.map((session) => session.id), [session]);
          });
        });
      },
    );

    group(
      'Given a Claude session running idle outside in a process that ignores SIGTERM,',
      () {
        late _World world;
        late String folder;
        late String session;
        late OutsideProcess outside;
        // Its 10 s, which no other timer waits for exactly.
        final wait = TimerGate(const Duration(seconds: 10, microseconds: 1));

        setUpAll(() async {
          world = await start(stopWait: wait.delay);
          folder = await world.homes.folder('stubborn');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          outside = await OutsideProcess.start(ignoringTerm: true);
          await world.homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
          );
        });

        group('when it is brought in with stop and watched,', () {
          late AgentException error;
          late List<ChatEvent> events;
          late AgentColumns chat;
          late List<AgentSession> listedAfter;
          late bool settledBeforeDeadline;

          setUpAll(() async {
            final before = world.agents.chats.keys.toSet();
            final poll = TimerGate(const Duration(milliseconds: 50));
            var settled = false;
            final launching = wait.run(
              () => poll.run(
                () => failureOf(
                  () => world.agents.launch(
                    LaunchRequest(
                      kind: AgentKind.claude,
                      cwd: folder,
                      session: session,
                      stop: true,
                    ),
                  ),
                ),
              ),
            );
            unawaited(launching.then((_) => settled = true));
            await until(() => world.agents.chats.length > before.length);
            final chatId = world.agents.chats.keys.firstWhere(
              (id) => !before.contains(id),
            );
            events = [];
            final watch = world.streams.watch(chatId).listen(events.add);
            addTearDown(watch.cancel);
            await until(
              () => events.isNotEmpty && poll.pending && wait.pending,
              what: 'the stop, waiting on its session',
            );
            poll.fire();
            await until(() => poll.pending || settled);
            settledBeforeDeadline = settled;
            wait.fire();
            if (poll.pending) poll.fire();
            error = (await launching)! as AgentException;
            await until(
              () => events.any(
                (event) =>
                    event.items?.any(
                      (item) =>
                          item.text?.startsWith(
                            'The session didn\'t come in',
                          ) ??
                          false,
                    ) ??
                    false,
              ),
              what: 'its stream saying why',
            );
            chat = world.agents.rowOf(chatId)!;
            listedAfter = await world.agents.sessions(AgentKind.claude, folder);
          });

          test('then the launch fails as running, naming the process.', () {
            expect(
              (error.kind, error.message),
              (
                AgentErrorKind.running,
                'process ${outside.pid}, which runs session $session, '
                    'didn\'t end within 10 s',
              ),
            );
          });

          test('then the full ten-second allowance precedes that failure.', () {
            expect(settledBeforeDeadline, isFalse);
          });

          test('then its chat ends, and its stream says why.', () {
            expect(chat.endedAt, isNotNull);
            expect(
              [
                for (final event in events)
                  for (final item in event.items ?? <ChatItem>[]) item.text,
              ].last,
              'The session didn\'t come in: ${error.message}',
            );
          });

          test('then hc runs nothing.', () {
            expect(
              world.core.calls.where((call) => call.$1 == 'terminal.run'),
              isEmpty,
            );
          });

          test('then its process gets no other signal, and runs on.', () {
            expect(outside.running, isTrue);
          });

          test('then the session can be brought in again.', () {
            expect(listedAfter.map((listed) => listed.id), [session]);
          });
        });
      },
    );

    group(
      'Given a Codex rollout of a folder whose thread another process holds, as Codex Desktop\'s daemon holds one it opened,',
      () {
        late _World world;
        late String folder;
        late String thread;
        late OutsideProcess holder;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('held-codex');
          thread = newSession();
          await world.homes.codexRollout(thread, cwd: folder);
          holder = await OutsideProcess.start(
            holding: '${world.homes.codex}/thread-writer-locks/$thread.lock',
          );
        });

        group('when it is brought in,', () {
          late Object? failure;

          setUpAll(() async {
            failure = await failureOf(
              () => world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: thread,
                ),
              ),
            );
          });

          test('then it is refused as running: it\'s open elsewhere.', () {
            expect(
              failure,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.running)
                  .having(
                    (error) => error.message,
                    'message',
                    'it\'s open elsewhere: close it there first',
                  ),
            );
          });

          test('then no chat is made.', () {
            expect(
              world.agents.chats.values.where(
                (chat) => chat.sessionId == thread,
              ),
              isEmpty,
            );
          });

          test('then hc runs nothing.', () {
            expect(
              world.core.calls.where((call) => call.$1 == 'terminal.run'),
              isEmpty,
            );
          });

          test('then the process that holds it runs on.', () {
            expect(holder.running, isTrue);
          });
        });
      },
    );

    group(
      'Given a Claude session of a folder whose resume fails, Claude ending with its words on the screen,',
      () {
        late _World world;
        late String folder;
        late String session;
        String? ran;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('failed-claude');
          session = newSession();
          await world.homes.claudeSession(
            session,
            cwd: folder,
            firstMessage: 'Rename the flags',
          );
          world.terminals
            ..nextLoads = false
            ..onRun = (terminal) {
              ran = terminal;
              world.terminals.screens[terminal] =
                  'No conversation found with session ID: $session\n\n';
              world.terminals.exit(terminal);
            };
        });

        group('when it is brought in,', () {
          late Object? failure;
          late List<ChatListEvent> rail;
          late List<Chat> rows;
          late List<AgentSession> listedAfter;

          setUpAll(() async {
            rail = [];
            final watching = world.list.watchList().listen(rail.add);
            addTearDown(watching.cancel);
            failure = await failureOf(
              () => world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              ),
            );
            rows = await Chat.db.find(
              sessionBuilder.build(),
              where: (t) => t.sessionId.equals(session),
            );
            listedAfter = await world.agents.sessions(AgentKind.claude, folder);
          });

          test('then it is refused as failed, with Claude\'s words.', () {
            expect(
              failure,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.failed)
                  .having(
                    (error) => error.message,
                    'message',
                    'Claude ended before it loaded session $session: '
                        'No conversation found with session ID: $session',
                  ),
            );
          });

          test('then the chat it made is gone.', () {
            expect(rows, isEmpty);
            expect(
              world.agents.chats.values.where(
                (chat) => chat.sessionId == session,
              ),
              isEmpty,
            );
          });

          test('then the terminal it started, that one alone, leaves hc.', () {
            expect(
              [
                for (final call in world.core.calls)
                  if (call.$1 == 'terminal.rm') call.$2['terminal'],
              ],
              [ran],
            );
          });

          test('then the rail never lists it.', () {
            expect(
              rail.where((event) => event.kind == ChatListEventKind.added),
              isEmpty,
            );
          });

          test('then the session can be brought in again.', () {
            expect(listedAfter.map((listed) => listed.id), [session]);
          });
        });
      },
    );

    group(
      'Given a Codex rollout of a folder whose agent runs on without loading it, a sign-in on its screen, and a second\'s wait for it,',
      () {
        late _World world;
        late String folder;
        late String thread;
        String? ran;

        setUpAll(() async {
          world = await start(loadWait: const Duration(seconds: 1));
          folder = await world.homes.folder('stalled-codex');
          thread = newSession();
          await world.homes.codexRollout(thread, cwd: folder);
          world.terminals
            ..nextLoads = false
            ..onRun = (terminal) {
              ran = terminal;
              world.terminals.screens[terminal] =
                  '  Sign in with ChatGPT to use Codex\n';
            };
        });

        group('when it is brought in,', () {
          late Object? failure;

          setUpAll(() async {
            failure = await failureOf(
              () => world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: thread,
                ),
              ),
            );
          });

          test(
            'then it is refused as failed, saying Codex didn\'t load it, with its screen\'s last words.',
            () {
              expect(
                failure,
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.failed,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      'Codex didn\'t load session $thread within 1 s: '
                          'Sign in with ChatGPT to use Codex',
                    ),
              );
            },
          );

          test('then the terminal it started is stopped and removed.', () {
            expect(
              [
                for (final call in world.core.calls)
                  if (call.$1 == 'terminal.kill' || call.$1 == 'terminal.rm')
                    (call.$1, call.$2['terminal']),
              ],
              [('terminal.kill', ran), ('terminal.rm', ran)],
            );
          });

          test('then no chat is left.', () {
            expect(
              world.agents.chats.values.where(
                (chat) => chat.sessionId == thread,
              ),
              isEmpty,
            );
          });
        });
      },
    );

    group(
      'Given a Codex rollout of a folder that another process takes as its agent starts, after the check,',
      () {
        late _World world;
        late String folder;
        late String thread;
        String? ran;
        RandomAccessFile? held;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('taken-codex');
          thread = newSession();
          await world.homes.codexRollout(thread, cwd: folder);
          world.terminals.nextLoads = false;
          final normal = world.core.onCall;
          // This test's process stands for Codex Desktop's daemon, taking
          // the thread's writer lock before hc answers the run.
          world.core.onCall = (method, params) {
            final answer = normal(method, params);
            if (method == 'terminal.run') {
              ran = (answer! as Map)['address'] as String;
              held = (File(
                '${world.homes.codex}/thread-writer-locks/$thread.lock',
              )..createSync(recursive: true)).openSync(mode: FileMode.append);
            }
            return answer;
          };
          addTearDown(() => held?.closeSync());
        });

        group('when it is brought in,', () {
          late Object? failure;

          setUpAll(() async {
            failure = await failureOf(
              () => world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: thread,
                ),
              ),
            );
          });

          test('then it is refused as running: it\'s open elsewhere.', () {
            expect(
              failure,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.running)
                  .having(
                    (error) => error.message,
                    'message',
                    'it\'s open elsewhere: close it there first',
                  ),
            );
          });

          test('then the terminal it started is stopped and removed.', () {
            expect(
              [
                for (final call in world.core.calls)
                  if (call.$1 == 'terminal.kill' || call.$1 == 'terminal.rm')
                    (call.$1, call.$2['terminal']),
              ],
              [('terminal.kill', ran), ('terminal.rm', ran)],
            );
          });

          test('then no chat is left.', () {
            expect(
              world.agents.chats.values.where(
                (chat) => chat.sessionId == thread,
              ),
              isEmpty,
            );
          });
        });
      },
    );

    group(
      'Given a Claude session of a folder whose agent loads it a moment after hc runs it,',
      () {
        late _World world;
        late String folder;
        late String session;
        String? ran;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('slow-claude');
          session = newSession();
          await world.homes.claudeSession(
            session,
            cwd: folder,
            firstMessage: 'Sort the imports',
          );
          world.terminals
            ..nextLoads = false
            ..onRun = (terminal) => ran = terminal;
        });

        group(
          'when it is brought in, its SessionStart hook labelling the terminal with the session once hc ran it,',
          () {
            late List<ChatListEvent> rail;
            late List<ChatListEvent> railBeforeLoad;
            late BringInResult result;

            setUpAll(() async {
              rail = [];
              final watching = world.list.watchList().listen(rail.add);
              addTearDown(watching.cancel);
              final bringing = world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              );
              await hcHolds(
                world.agents.gateway,
                shows: (terminal) => terminal.address == ran,
              );
              await pumpEventQueue();
              railBeforeLoad = List.of(rail);
              world.terminals.label(ran!, {
                'ruddr.s.$session': jsonEncode({
                  'path':
                      '${world.homes.claude}/projects/'
                      '${ClaudeSessions.projectOf(folder)}/'
                      '$session.jsonl',
                  'source': 'resume',
                  'at': DateTime.now().millisecondsSinceEpoch,
                }),
              });
              result = await bringing;
              await until(
                () => rail.any(
                  (event) =>
                      event.kind == ChatListEventKind.added &&
                      event.row?.chatId == result.agent.chatId,
                ),
              );
            });

            test('then it is brought in, with the agent hc ran.', () {
              expect(
                (result.outcome, result.agent.id),
                (BringInOutcome.broughtIn, ran),
              );
            });

            test(
              'then the rail lists no chat before its agent loaded the session.',
              () {
                expect(
                  railBeforeLoad.where(
                    (event) => event.kind == ChatListEventKind.added,
                  ),
                  isEmpty,
                );
              },
            );

            test(
              'then the rail lists the chat once loaded, named after the session.',
              () {
                expect(
                  rail
                      .where(
                        (event) =>
                            event.kind == ChatListEventKind.added &&
                            event.row?.chatId == result.agent.chatId,
                      )
                      .single
                      .row
                      ?.name,
                  'Sort the imports',
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex rollout of a folder whose agent, this test\'s process, loads it a moment after hc runs it,',
      () {
        late _World world;
        late String folder;
        late String thread;
        String? ran;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('slow-codex');
          thread = newSession();
          await world.homes.codexRollout(
            thread,
            cwd: folder,
            firstMessage: 'Trim the logs',
          );
          world.terminals
            ..nextLoads = false
            ..nextPid = pid
            ..onRun = (terminal) => ran = terminal;
        });

        group(
          'when it is brought in, its process taking the thread\'s writer lock once hc ran it,',
          () {
            late List<ChatListEvent> rail;
            late List<ChatListEvent> railBeforeLoad;
            late BringInResult result;

            setUpAll(() async {
              rail = [];
              final watching = world.list.watchList().listen(rail.add);
              addTearDown(watching.cancel);
              final bringing = world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: thread,
                ),
              );
              await hcHolds(
                world.agents.gateway,
                shows: (terminal) => terminal.address == ran,
              );
              await pumpEventQueue();
              railBeforeLoad = List.of(rail);
              final lock = File(
                '${world.homes.codex}/thread-writer-locks/$thread.lock',
              )..createSync(recursive: true);
              final held = lock.openSync(mode: FileMode.append);
              addTearDown(held.closeSync);
              result = await bringing;
              await until(
                () => rail.any(
                  (event) =>
                      event.kind == ChatListEventKind.added &&
                      event.row?.chatId == result.agent.chatId,
                ),
              );
            });

            test('then it is brought in, with the agent hc ran.', () {
              expect(
                (result.outcome, result.agent.id),
                (BringInOutcome.broughtIn, ran),
              );
            });

            test(
              'then the rail lists no chat before its agent loaded the thread.',
              () {
                expect(
                  railBeforeLoad.where(
                    (event) => event.kind == ChatListEventKind.added,
                  ),
                  isEmpty,
                );
              },
            );

            test(
              'then the rail lists the chat once loaded, named after the thread.',
              () {
                expect(
                  rail
                      .where(
                        (event) =>
                            event.kind == ChatListEventKind.added &&
                            event.row?.chatId == result.agent.chatId,
                      )
                      .single
                      .row
                      ?.name,
                  'Trim the logs',
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

final class _World {
  _World(
    this.homes,
    this.core,
    this.terminals,
    this.agents,
    this.transcripts,
    this.streams,
    this.list,
  );

  final OutsideHomes homes;
  final FakeHcCore core;
  final FakeTerminals terminals;
  final AgentService agents;
  final TranscriptService transcripts;
  final ChatStreams streams;
  final ChatList list;
}
