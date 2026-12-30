import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../chats/support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../contract/support/kit.dart';
import '../grok/support/grok_kit.dart' show grokNode;
import '../grok/support/grok_mirrors.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A session you bring in has nothing new to read: what its agent said
/// before it was in, you read there, so nothing calls and its row has no
/// event for you; what it says once it's in calls you as any chat's does.
/// The same for a chat of yours a terminal took up while it was stopped.
void main() {
  withServerpod('Calls for a session brought in', (sessionBuilder, _) {
    late OutsideHomes homes;
    late CallWorld world;
    var sessions = 0;

    /// A session id of its own for each scenario: the database is shared.
    String newSession() =>
        '73700000-0000-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

    /// The sessions [homes] hold, of each agent.
    OutsideSessions outside() => OutsideSessions(
      homes: {
        AgentKind.claude: homes.claude,
        AgentKind.codex: homes.codex,
        AgentKind.grok: homes.grok,
        AgentKind.antigravity: homes.antigravity,
      },
    );

    setUp(() async {
      await noEarlierChats(sessionBuilder);
      homes = await OutsideHomes.create();
      world = await CallWorld.start(sessionBuilder, outside: outside());
    });

    /// Claude's session [id] in [folder], where you asked [prompt] and its
    /// answer ended its turn at [end], all outside Ruddr; its transcript.
    Future<File> claudeAnswered(
      String id, {
      required String folder,
      required String prompt,
      required DateTime end,
    }) async {
      final transcript = File(await homes.claudeSession(id, cwd: folder));
      await _append(transcript, _claudeTurn('$id-there', prompt, end: end));
      return transcript;
    }

    /// Brings in [kind]'s session [id], run in [folder], at rest (S944); its
    /// chat.
    Future<int> comesIn(
      AgentKind kind,
      String id, {
      required String folder,
    }) async => (await world.chats.agents.bringIn(
      LaunchRequest(kind: kind, cwd: folder, session: id),
    )).agent.chatId;

    /// Brings in [kind]'s session [id], run in [folder], and starts its agent
    /// here, which it gives.
    Future<AgentView> bringsIn(
      AgentKind kind,
      String id, {
      required String folder,
    }) async => world.chats.agents.resume(
      await comesIn(kind, id, folder: folder),
    );

    /// Waits until chat [chatId]'s row read its turn's end at [end], and
    /// gives the calls made by then.
    Future<List<Call>> madeOnceRead(int chatId, DateTime end) async {
      await rowRead(
        world.chats.list,
        chatId,
        (row) => row.lastTurnEndedAt == end,
      );
      return world.made();
    }

    /// [agent]'s hook names session [id] and its [transcript], as on a
    /// resume.
    Future<void> names(AgentView agent, String id, File transcript) =>
        world.chats.labelSession(
          agent.id,
          sessionId: id,
          path: transcript.path,
          source: 'resume',
        );

    /// When chat [chatId]'s row says something for you came.
    DateTime? forYouAt(int chatId) => world.chats.list.rowOf(chatId)!.forYouAt;

    group(
      'Given a Claude session that runs nowhere, which answered your "Count the files" outside Ruddr,',
      () {
        late String folder;
        late File transcript;
        late DateTime answered;
        late String session;

        setUp(() async {
          session = newSession();
          folder = await homes.folder('s737-at-rest');
          answered = _now();
          transcript = await claudeAnswered(
            session,
            folder: folder,
            prompt: 'Count the files',
            end: answered,
          );
        });

        group('when you bring it in,', () {
          late int chatId;
          late List<Call> made;

          setUp(() async {
            chatId = await comesIn(AgentKind.claude, session, folder: folder);
            made = await madeOnceRead(chatId, answered);
          });

          test('then nothing calls you.', () {
            expect(made, isEmpty);
          });

          test('then its row has no event for you.', () {
            expect(forYouAt(chatId), isNull);
          });
        });

        group(
          'when you bring it in and it answers your "And the folders?",',
          () {
            late int chatId;
            late DateTime next;
            late List<Call> made;

            setUp(() async {
              final agent = await bringsIn(
                AgentKind.claude,
                session,
                folder: folder,
              );
              chatId = agent.chatId;
              await names(agent, session, transcript);
              await madeOnceRead(chatId, answered);
              next = answered.add(const Duration(minutes: 1));
              await world.write(
                agent,
                transcript,
                _claudeTurn('$session-here', 'And the folders?', end: next),
                end: next,
              );
              made = await world.made();
            });

            test('then that answer alone calls you.', () {
              expect(_told(made), [(CallType.finished, chatId)]);
            });

            test('then its row\'s event for you is that answer.', () {
              expect(forYouAt(chatId), next);
            });
          },
        );

        test(
          'when you bring it in and the server starts again, '
          'then nothing calls you.',
          () async {
            final chatId = await comesIn(
              AgentKind.claude,
              session,
              folder: folder,
            );
            await madeOnceRead(chatId, answered);

            await world.restart();
            final made = await world.made();

            expect(made, isEmpty);
          },
        );

        group(
          'when you bring it in, pause it, resume it, and it answers your "And the folders?",',
          () {
            late int chatId;
            late List<Call> madeOnceBack;
            late List<Call> made;

            setUp(() async {
              final first = await bringsIn(
                AgentKind.claude,
                session,
                folder: folder,
              );
              chatId = first.chatId;
              await names(first, session, transcript);
              await madeOnceRead(chatId, answered);
              await world.statusOf(first, 'idle');
              await world.chats.pause(chatId, session: session);
              final back = await world.chats.agents.resume(chatId);
              await names(back, session, transcript);
              await world.restart();
              madeOnceBack = await world.made();
              final next = _now().add(const Duration(minutes: 1));
              await world.write(
                back,
                transcript,
                _claudeTurn('$session-here', 'And the folders?', end: next),
                end: next,
              );
              made = await world.made();
            });

            test('then nothing had called you before that answer.', () {
              expect(madeOnceBack, isEmpty);
            });

            test('then that answer alone calls you.', () {
              expect(_told(made), [(CallType.finished, chatId)]);
            });
          },
        );
      },
    );

    group(
      'Given a Claude session that runs in a terminal, at rest on its answer to your "Count the files",',
      () {
        late String session;
        late String folder;
        late File transcript;
        late DateTime answered;

        setUp(() async {
          session = newSession();
          folder = await homes.folder('s737-running');
          answered = _now();
          transcript = await claudeAnswered(
            session,
            folder: folder,
            prompt: 'Count the files',
            end: answered,
          );
          final there = await OutsideProcess.start();
          await homes.record(
            there.pid,
            sessionId: session,
            procStart: there.procStart,
          );
        });

        group(
          'when you bring it in, stopped there and resumed here, and it answers your "And the folders?",',
          () {
            late int chatId;
            late List<Call> madeOnceIn;
            late DateTime? forYouOnceIn;
            late List<Call> made;

            setUp(() async {
              final started = await world.chats.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              );
              chatId = started.chatId;
              madeOnceIn = await madeOnceRead(chatId, answered);
              forYouOnceIn = forYouAt(chatId);
              // Its history is read as it waits, before its agent is here.
              await until(
                () => world.chats.agents.agentOf(chatId) != null,
                what: 'its agent here',
              );
              final agent = world.chats.agents.agentOf(chatId)!;
              await names(agent, session, transcript);
              final next = answered.add(const Duration(minutes: 1));
              await world.write(
                agent,
                transcript,
                _claudeTurn('$session-here', 'And the folders?', end: next),
                end: next,
              );
              made = await world.made();
            });

            test('then nothing had called you as it came in.', () {
              expect(madeOnceIn, isEmpty);
            });

            test('then its row had no event for you as it came in.', () {
              expect(forYouOnceIn, isNull);
            });

            test('then that answer alone calls you.', () {
              expect(_told(made), [(CallType.finished, chatId)]);
            });
          },
        );
      },
    );

    group(
      'Given a chat of yours stopped here at rest and taken up again in a terminal, where it answered your "And the folders?",',
      () {
        late String session;
        late File transcript;
        late int chatId;
        late DateTime answered;

        setUp(() async {
          session = newSession();
          final folder = await homes.folder('s737-taken-up');
          transcript = File(await homes.claudeSession(session, cwd: folder));
          final agent = await world.chats.launch(cwd: folder);
          chatId = agent.chatId;
          await world.chats.labelSession(
            agent.id,
            sessionId: session,
            path: transcript.path,
          );
          await world.statusOf(agent, 'idle');
          await world.chats.pause(chatId, session: session);
          answered = _now().add(const Duration(milliseconds: 1));
          await _append(
            transcript,
            _claudeTurn('$session-there', 'And the folders?', end: answered),
          );
        });

        test(
          'when you resume it here, '
          'then nothing calls you.',
          () async {
            await world.chats.agents.resume(chatId);
            final made = await madeOnceRead(chatId, answered);

            expect(made, isEmpty);
          },
        );

        test(
          'when you resume it here and it answers your "And the tests?", '
          'then that answer alone calls you.',
          () async {
            final agent = await world.chats.agents.resume(chatId);
            await names(agent, session, transcript);
            await madeOnceRead(chatId, answered);
            final next = answered.add(const Duration(minutes: 1));
            await world.write(
              agent,
              transcript,
              _claudeTurn('$session-here', 'And the tests?', end: next),
              end: next,
            );
            final made = await world.made();

            expect(_told(made), [(CallType.finished, chatId)]);
          },
        );

        test(
          'when you resume it here, pause it, resume it again, and the server starts again, nothing said here meanwhile, '
          'then nothing calls you.',
          () async {
            final first = await world.chats.agents.resume(chatId);
            await names(first, session, transcript);
            await madeOnceRead(chatId, answered);
            await world.statusOf(first, 'idle');
            await world.chats.pause(chatId, session: session);
            final back = await world.chats.agents.resume(chatId);
            await names(back, session, transcript);

            await world.restart();
            final made = await world.made();

            expect(made, isEmpty);
          },
        );

        test(
          'when you resume it here, it answers your "And the tests?" as the calls are down, you pause it and resume it, and the calls are back, '
          'then that answer alone calls you.',
          () async {
            final first = await world.chats.agents.resume(chatId);
            await names(first, session, transcript);
            await madeOnceRead(chatId, answered);
            await world.statusOf(first, 'idle');
            await world.stop();
            final next = _now();
            await world.write(
              first,
              transcript,
              _claudeTurn('$session-here', 'And the tests?', end: next),
              end: next,
            );
            await world.chats.pause(chatId, session: session);
            final back = await world.chats.agents.resume(chatId);
            await names(back, session, transcript);

            await world.restart();
            final made = await world.made();

            expect(_told(made), [(CallType.finished, chatId)]);
          },
        );

        test(
          'when you resume it here, hc restarts in the middle of its next turn, you resume it, and the server starts again, '
          'then nothing calls you.',
          () async {
            final first = await world.chats.agents.resume(chatId);
            await names(first, session, transcript);
            await madeOnceRead(chatId, answered);
            await world.statusOf(first, 'idle');
            await world.statusOf(first, 'working');
            await _append(transcript, [
              claudePrompt('$session-cut', 'And the tests?', _now()),
            ]);
            await until(
              () =>
                  world.chats.agents
                      .recordOf(chatId)
                      ?.terminalAt(first.id)
                      ?.begunAt
                      ?.isAfter(answered) ??
                  false,
              what: 'its next turn begun',
            );
            world.chats.terminals.stoppedByRestart(first.id);
            await until(
              () => world.chats.agents.recordOf(chatId)?.liveTerminal == null,
              what: 'its terminal gone',
            );
            final back = await world.chats.agents.resume(chatId);
            await names(back, session, transcript);

            await world.restart();
            final made = await world.made();

            expect(made, isEmpty);
          },
        );

        test(
          'when the server starts again, '
          'then nothing calls you.',
          () async {
            await world.stop();
            await world.chats.close();
            final after = await CallWorld.start(
              sessionBuilder,
              core: world.chats.core,
              outside: outside(),
            );
            await rowRead(
              after.chats.list,
              chatId,
              (row) => row.lastTurnEndedAt == answered,
            );
            final made = await after.made();

            expect(made, isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat of yours paused here after it answered your "And the folders?" as the calls were down,',
      () {
        late int chatId;

        setUp(() async {
          final session = newSession();
          final folder = await homes.folder('s737-its-own');
          final transcript = File(
            await homes.claudeSession(session, cwd: folder),
          );
          final agent = await world.chats.launch(cwd: folder);
          chatId = agent.chatId;
          await world.chats.labelSession(
            agent.id,
            sessionId: session,
            path: transcript.path,
          );
          await world.statusOf(agent, 'idle');
          await world.stop();
          final answered = _now();
          await world.write(
            agent,
            transcript,
            _claudeTurn('$session-here', 'And the folders?', end: answered),
            end: answered,
          );
          await world.chats.pause(chatId, session: session);
        });

        test(
          'when you resume it and the calls are back, '
          'then that answer calls you.',
          () async {
            await world.chats.agents.resume(chatId);
            await world.restart();
            final made = await world.made();

            expect(_told(made), [(CallType.finished, chatId)]);
          },
        );
      },
    );

    group(
      'Given a coordinator, and a Claude session outside Ruddr which answered your "Count the files",',
      () {
        late Teammate coordinator;
        late DateTime answered;
        late String session;

        setUp(() async {
          session = newSession();
          final folder = await homes.folder('s737-member');
          coordinator = await coordinatorIn(world.chats, cwd: folder);
          answered = _now();
          await claudeAnswered(
            session,
            folder: folder,
            prompt: 'Count the files',
            end: answered,
          );
        });

        group('when it comes in as the coordinator\'s member,', () {
          late int chatId;
          late List<Call> made;

          setUp(() async {
            final came = await world.chats.team.bringInMember(
              coordinator.token,
              role: 'implementer',
              name: 'counter',
              session: session,
              kind: AgentKind.claude,
            );
            chatId = came.chatId;
            made = await madeOnceRead(chatId, answered);
          });

          test('then nothing calls you.', () {
            expect(made, isEmpty);
          });

          test('then its row has no event for you.', () {
            expect(forYouAt(chatId), isNull);
          });
        });
      },
    );

    group(
      'Given three Claude sessions outside Ruddr, each at rest on an answer to you,',
      () {
        late List<({String session, String folder, File transcript})> three;
        late DateTime answered;

        setUp(() async {
          answered = _now();
          Future<({String session, String folder, File transcript})> at(
            String name, {
            required String prompt,
          }) async {
            final session = newSession();
            final folder = await homes.folder(name);
            return (
              session: session,
              folder: folder,
              transcript: await claudeAnswered(
                session,
                folder: folder,
                prompt: prompt,
                end: answered,
              ),
            );
          }

          three = [
            await at('s737-several-1', prompt: 'Count the files'),
            await at('s737-several-2', prompt: 'Fix the parser'),
            await at('s737-several-3', prompt: 'Check the build'),
          ];
        });

        group(
          'when you bring them in at once, and the second answers your "And the lexer?",',
          () {
            late List<int> chats;
            late List<Call> madeOnceIn;
            late List<DateTime?> forYouOnceIn;
            late List<Call> made;

            setUp(() async {
              final started = await Future.wait([
                for (final each in three)
                  world.chats.agents.beginBringIn(
                    LaunchRequest(
                      kind: AgentKind.claude,
                      cwd: each.folder,
                      session: each.session,
                    ),
                  ),
              ]);
              chats = [for (final each in started) each.chatId];
              for (final chatId in chats) {
                await madeOnceRead(chatId, answered);
              }
              madeOnceIn = await world.made();
              forYouOnceIn = chats.map(forYouAt).toList();
              final agent = await world.chats.agents.resume(chats[1]);
              await names(agent, three[1].session, three[1].transcript);
              final next = answered.add(const Duration(minutes: 1));
              await world.write(
                agent,
                three[1].transcript,
                _claudeTurn(
                  '${three[1].session}-here',
                  'And the lexer?',
                  end: next,
                ),
                end: next,
              );
              made = await world.made();
            });

            test('then nothing had called you as they came in.', () {
              expect(madeOnceIn, isEmpty);
            });

            test('then none of their rows had an event for you then.', () {
              expect(forYouOnceIn, [null, null, null]);
            });

            test('then the second\'s answer alone calls you.', () {
              expect(_told(made), [(CallType.finished, chats[1])]);
            });
          },
        );
      },
    );

    group(
      'Given a Codex session outside Ruddr which answered your "Count the files",',
      () {
        late String folder;
        late File transcript;
        late DateTime answered;
        late String session;

        setUp(() async {
          session = newSession();
          folder = await homes.folder('s737-codex');
          answered = _now();
          transcript = File(await homes.codexRollout(session, cwd: folder));
          await _append(
            transcript,
            _codexTurn('$session-there', 'Count the files', end: answered),
          );
        });

        group(
          'when you bring it in and it answers your "And the folders?",',
          () {
            late int chatId;
            late List<Call> madeOnceIn;
            late DateTime? forYouOnceIn;
            late List<Call> made;

            setUp(() async {
              final agent = await bringsIn(
                AgentKind.codex,
                session,
                folder: folder,
              );
              chatId = agent.chatId;
              await names(agent, session, transcript);
              madeOnceIn = await madeOnceRead(chatId, answered);
              forYouOnceIn = forYouAt(chatId);
              final next = answered.add(const Duration(minutes: 1));
              await world.write(
                agent,
                transcript,
                _codexTurn('$session-here', 'And the folders?', end: next),
                end: next,
              );
              made = await world.made();
            });

            test('then nothing had called you as it came in.', () {
              expect(madeOnceIn, isEmpty);
            });

            test('then its row had no event for you as it came in.', () {
              expect(forYouOnceIn, isNull);
            });

            test('then that answer alone calls you.', () {
              expect(_told(made), [(CallType.finished, chatId)]);
            });
          },
        );
      },
    );

    group(
      'Given an Antigravity conversation outside Ruddr which answered your "Count the files",',
      () {
        late String folder;
        late File transcript;
        late DateTime answered;
        late String session;

        setUp(() async {
          session = newSession();
          folder = await homes.folder('s737-antigravity');
          // As agy dates its steps, to the second; none before the server's
          // first start, which would call nothing for its date alone.
          answered = _wholeSecond(_now().add(const Duration(seconds: 1)));
          transcript = File(
            await homes.antigravityConversation(
              session,
              cwd: folder,
              firstMessage: 'Count the files',
              at: answered,
            ),
          );
          await _append(transcript, [_antigravityReply(1, answered)]);
        });

        group(
          'when you bring it in and it answers your "And the folders?",',
          () {
            late int chatId;
            late List<Call> madeOnceIn;
            late DateTime? forYouOnceIn;
            late List<Call> made;

            setUp(() async {
              final agent = await bringsIn(
                AgentKind.antigravity,
                session,
                folder: folder,
              );
              chatId = agent.chatId;
              await names(agent, session, transcript);
              madeOnceIn = await madeOnceRead(chatId, answered);
              forYouOnceIn = forYouAt(chatId);
              final next = answered.add(const Duration(minutes: 1));
              await world.write(agent, transcript, [
                antigravityStep(
                  2,
                  'USER_INPUT',
                  next,
                  content: 'And the folders?',
                ),
                _antigravityReply(3, next),
              ], end: next);
              made = await world.made();
            });

            test('then nothing had called you as it came in.', () {
              expect(madeOnceIn, isEmpty);
            });

            test('then its row had no event for you as it came in.', () {
              expect(forYouOnceIn, isNull);
            });

            test('then that answer alone calls you.', () {
              expect(_told(made), [(CallType.finished, chatId)]);
            });
          },
        );
      },
    );

    group(
      'Given a Grok session, its first turn answered outside Ruddr as Grok\'s kit recorded it, and the server writing Grok\'s transcripts, as `run` has it,',
      () {
        late String session;
        late String folder;
        late DateTime answered;
        late TranscriptMirrors mirrors;

        /// Has Grok keep the session's store as its kit recorded one at
        /// [phase], and end its turns at [ends], in order.
        Future<void> keeps(String phase, List<DateTime> ends) async {
          await File(
            '${grokSessionFolder(homes.grok, session)}/session.sqlite',
          ).writeAsBytes(
            Kit.named(
              'grok',
            ).bytes('history/$phase/$grokRecordedSession/session.sqlite'),
          );
          await grokKeeps(
            homes.grok,
            session,
            'usage.json',
            grokUsage([
              for (final (index, ended) in ends.indexed)
                (
                  number: index + 1,
                  ended: ended,
                  model: 'grok-4.7',
                  calls: 1,
                  tokens: 12000,
                ),
            ]),
          );
        }

        setUp(() async {
          session = newSession();
          folder = await homes.folder('s737-grok');
          answered = _now();
          await Link(
            '${homes.grok}/runtime/test/node/bin/node',
          ).create(grokNode(), recursive: true);
          await homes.grokSession(session, cwd: folder);
          await keeps('turn', [answered]);
          final agents = world.chats.agents;
          mirrors = TranscriptMirrors(
            gateway: agents.gateway,
            folder: await homes.folder('mirrors'),
            homes: {AgentKind.grok: homes.grok},
            log: printOnFailure,
          )..start();
          addTearDown(mirrors.close);
          agents
            ..readMirror = mirrors.readNow
            ..mirrorCaughtUp = mirrors.caughtUp
            ..mirrorComingIn = mirrors.comingIn;
          world.chats.list.catchUp = mirrors.catchUp;
        });

        group('when you bring it in and it answers your next message,', () {
          late int chatId;
          late List<Call> madeOnceIn;
          late DateTime? forYouOnceIn;
          late List<Call> made;

          setUp(() async {
            final agent = await bringsIn(
              AgentKind.grok,
              session,
              folder: folder,
            );
            chatId = agent.chatId;
            await names(agent, session, File(mirrors.fileOf(session)));
            await world.statusOf(agent, 'idle');
            madeOnceIn = await madeOnceRead(chatId, answered);
            forYouOnceIn = forYouAt(chatId);
            // That rest read before the kit's next message is kept, which it
            // dates before it.
            await mirrors.settled;
            await world.statusOf(agent, 'working');
            final next = _now();
            await keeps('image', [answered, next]);
            await world.statusOf(agent, 'idle');
            made = await madeOnceRead(chatId, next);
          });

          test('then nothing had called you as it came in.', () {
            expect(madeOnceIn, isEmpty);
          });

          test('then its row had no event for you as it came in.', () {
            expect(forYouOnceIn, isNull);
          });

          test('then that answer alone calls you.', () {
            expect(_told(made), [(CallType.finished, chatId)]);
          });
        });

        group(
          'when you bring it in, pause it, take it up in a terminal, where it answers your next message, and resume it here,',
          () {
            late int chatId;
            late List<Call> made;

            setUp(() async {
              final agent = await bringsIn(
                AgentKind.grok,
                session,
                folder: folder,
              );
              chatId = agent.chatId;
              await names(agent, session, File(mirrors.fileOf(session)));
              await world.statusOf(agent, 'idle');
              await madeOnceRead(chatId, answered);
              await world.chats.pause(chatId, session: session);
              await mirrors.settled;
              final there = _now();
              await keeps('image', [answered, there]);

              final back = await world.chats.agents.resume(chatId);
              await names(back, session, File(mirrors.fileOf(session)));
              await world.statusOf(back, 'idle');
              made = await madeOnceRead(chatId, there);
            });

            test('then nothing calls you.', () {
              expect(made, isEmpty);
            });

            test('then its row has no event for you.', () {
              expect(forYouAt(chatId), isNull);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Each of [calls], what it's for and its chat.
List<(CallType, int?)> _told(List<Call> calls) => [
  for (final call in calls) (call.type, call.chatId),
];

/// The time now in UTC, to the millisecond, as a transcript dates its lines.
DateTime _now() => DateTime.fromMillisecondsSinceEpoch(
  DateTime.now().millisecondsSinceEpoch,
  isUtc: true,
);

/// [at] to the second, as agy dates its steps.
DateTime _wholeSecond(DateTime at) => DateTime.fromMillisecondsSinceEpoch(
  at.millisecondsSinceEpoch ~/ 1000 * 1000,
  isUtc: true,
);

/// Writes [lines] at the end of [transcript], as an agent does.
Future<void> _append(File transcript, List<String> lines) =>
    transcript.writeAsString(
      lines.map((line) => '$line\n').join(),
      mode: FileMode.append,
    );

/// A turn of Claude's as its transcript has it, its lines' ids after [id]:
/// your [prompt], its answer, and its end at [end].
List<String> _claudeTurn(String id, String prompt, {required DateTime end}) => [
  claudePrompt('$id-u', prompt, end.subtract(const Duration(seconds: 2))),
  claudeReply(
    '$id-r',
    'Twelve.',
    end.subtract(const Duration(seconds: 1)),
    tokens: 3000,
  ),
  claudeTurnEnd('$id-e', end),
];

/// A turn of Codex's as its transcript has it, as [_claudeTurn].
List<String> _codexTurn(String id, String prompt, {required DateTime end}) => [
  codexPrompt('$id-u', prompt, end.subtract(const Duration(seconds: 2))),
  codexReply('$id-r', 'Twelve.', end.subtract(const Duration(seconds: 1))),
  codexTurnEnd(end),
];

/// Antigravity's answer to you as its step [index], which ends its turn at
/// [at].
String _antigravityReply(int index, DateTime at) => antigravityStep(
  index,
  'PLANNER_RESPONSE',
  at,
  content: 'Twelve.',
  model: 'gemini-3.5-flash-high',
);
