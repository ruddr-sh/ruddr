import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/claude/claude_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/status_lines.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart' show TailItems;
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show appendLines, scratchFolder;
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// A chat's Claude, the file its session is kept in, and the one its hook
/// names as it resumes: one of its chat's own folder, where none is.
typedef _Agent = ({String agentId, int chatId, String kept, String told});

/// A chat whose Claude keeps its session in another folder than the chat's
/// (S778), as one resumed from there does, is read in the file it's in: on
/// chat 101's evening its limit switched it to Main, where it worked and
/// answered, while Ruddr read a file that wasn't there. Its card said the
/// limit stopped it from then on, its compaction stayed owed, and its next
/// unit never came.
void main() {
  final limitAt = DateTime.utc(2026, 11, 25, 17);
  final mainReset = DateTime.utc(2026, 11, 27, 9);

  withServerpod(
    'A session kept in another folder than its chat\'s',
    (builder, _) {
      /// The chats' world on Main and Second, whose week has room, its
      /// agents' sessions in [home], as `run` finds them; with none, a
      /// server's from before S778, which read each where its hook named it.
      Future<ResumeWorld> worldOn(String? home) async {
        final clock = FakeClock(limitAt);
        final subscriptions = await keptSubscriptions(builder);
        await subscriptions.add('Second', 'sk-ant-oat01-second-made-up');
        final machine = await MachineWorld.start(
          now: clock.now,
          subscriptions: subscriptions,
          accounts: GivenAccounts(
            claude: [weekWindow(used: 100, resetsAt: mainReset)],
            at: () => limitAt,
          ),
        );
        await machine.machine.readProviders();
        return ResumeWorld.start(
          builder,
          questionWithin: const Duration(seconds: 1),
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          subscriptions: subscriptions,
          credentials: '${(await scratchFolder()).path}/credentials',
          rooms: machine.machine,
          outside: _sessionsIn(home),
        );
      }

      /// Has [terminal]'s SessionStart hook tell [session], its transcript
      /// at [path], started as [source] says, and waits for [world]'s labels
      /// of it: a server's from before S778 name the file as it was told
      /// (mechanics only).
      Future<void> hookTells(
        ResumeWorld world,
        String terminal, {
        required String session,
        required String path,
        required String source,
      }) async {
        if (world.chats.starts == null) {
          return world.chats.labelSession(
            terminal,
            sessionId: session,
            path: path,
            source: source,
          );
        }
        world.chats.terminals.label(terminal, {
          'ruddr.s.$session': jsonEncode({
            'session_id': session,
            'transcript_path': path,
            'source': source,
          }),
          'ruddr.started': session,
        });
        await hcHolds(
          world.chats.agents.gateway,
          address: terminal,
          shows: (it) => it.labels['ruddr.source'] == source,
        );
      }

      /// [world]'s Claude chat of [session], kept in [home] under a
      /// scratchpad's folder, in its turn on your "Check the parser.".
      Future<_Agent> atWork(
        ResumeWorld world,
        String session, {
        required String home,
      }) async {
        final kept = '$home/projects/-scratchpad/$session.jsonl';
        await File(kept).create(recursive: true);
        final view = await world.chats.launch();
        await hookTells(
          world,
          view.id,
          session: session,
          path: kept,
          source: 'startup',
        );
        await world.chats.holdsTranscript(view.chatId, kept);
        await world.status(view.id, 'idle');
        await until(
          () => world.chats.list.follows(view.chatId),
          what: 'its tail on its transcript',
        );
        await appendLines(kept, [
          claudePrompt('ask', 'Check the parser.', limitAt),
        ]);
        await world.status(view.id, 'working');
        await world.chats.list.readToEnd(view.chatId);
        final cwd = world.chats.agents.chat(view.chatId)!.cwd;
        return (
          agentId: view.id,
          chatId: view.chatId,
          kept: kept,
          told:
              '$home/projects/${ClaudeSessions.projectOf(cwd)}/$session.jsonl',
        );
      }

      /// [world]'s Claude chat that resumed [session], its hook naming a file
      /// of [home] where none is, as none is anywhere, at work on your
      /// [message].
      Future<AgentView> resumedNowhere(
        ResumeWorld world,
        String session, {
        required String home,
        required String message,
      }) async {
        final agent = await world.chats.launch();
        await hookTells(
          world,
          agent.id,
          session: session,
          path: '$home/projects/-work/$session.jsonl',
          source: 'resume',
        );
        await world.status(agent.id, 'idle');
        await until(
          () => world.chats.list.follows(agent.chatId),
          what: 'its tail on its transcript',
        );
        await world.chats.agents.sendToChat(agent.chatId, message);
        await world.status(agent.id, 'working');
        return agent;
      }

      /// The terminal [world]'s hc made last for chat [chatId].
      String latestTerminalOf(ResumeWorld world, int chatId) => world
          .chats
          .terminals
          .records
          .entries
          .lastWhere(
            (entry) =>
                (entry.value['labels'] as Map)['ruddr.chat'] == '$chatId',
          )
          .key;

      /// Has [agent]'s turn stop on Main's week, and its new process
      /// come in on Second, its hook naming the file its folder would hold;
      /// "Continue where you stopped." goes in, and it works on it. Returns
      /// its terminal (mechanics only).
      Future<String> goesOnWithSecond(
        ResumeWorld world,
        _Agent agent, {
        required String session,
      }) async {
        await appendLines(agent.kept, [
          claudeApiError(
            'limit',
            'You\'ve hit your limit · resets ${mainReset.toIso8601String()}',
            limitAt,
            error: 'rate_limit',
            apiError: 'usage_limit_reached',
            resetsAt: mainReset,
          ),
        ]);
        await world.status(agent.agentId, 'error');
        await until(
          () => world.chats.runsOf(agent.chatId).length == 2,
          what: 'its process on Second',
        );
        final back = latestTerminalOf(world, agent.chatId);
        await hookTells(
          world,
          back,
          session: session,
          path: agent.told,
          source: 'resume',
        );
        await world.status(back, 'idle');
        await until(
          () => world.typedInto(back).contains(resumeNote),
          what: 'its note',
        );
        await world.status(back, 'working');
        return back;
      }

      /// Has [agent]'s status line name [path] as the file of [session], as
      /// Claude's does at each line it draws (mechanics only).
      Future<void> statusLineNames(
        ResumeWorld world,
        _Agent agent,
        String session,
        String path,
      ) =>
          StatusLines(
            labelsOf: (terminal) =>
                world.chats.agents.gateway.terminals[terminal]?.labels,
            label: world.chats.agents.gateway.label,
            named: world.chats.starts!.named,
          ).take(
            agent.agentId,
            jsonEncode({'session_id': session, 'transcript_path': path}),
          );

      /// Writes in [kept] what Claude writes as it takes Ruddr's note and
      /// answers "Parsed.", its turn ended (mechanics only).
      Future<void> answersIn(String kept) => appendLines(kept, [
        claudePrompt(
          'note',
          resumeNote,
          limitAt.add(const Duration(seconds: 2)),
        ),
        claudeReply(
          'answer',
          'Parsed.',
          limitAt.add(const Duration(seconds: 3)),
          tokens: 20000,
        ),
        claudeTurnEnd('end', limitAt.add(const Duration(seconds: 4))),
      ]);

      /// Waits until chat [chatId]'s agent rests, nothing typed into it
      /// still open.
      Future<void> rests(ResumeWorld world, int chatId) =>
          world.chats.agents.until(
            chatId,
            (record) => record.settled,
            timeout: hangAfter,
          );

      /// The text of each message chat [chatId]'s page shows, in order.
      Future<List<String?>> saidIn(ResumeWorld world, int chatId) async => [
        for (final item in (await world.chats.transcripts.page(chatId)).items)
          if (item.kind == ChatItemKind.userText ||
              item.kind == ChatItemKind.assistantText)
            item.text,
      ];

      group(
        'Given a Claude chat at work on Main, its session kept under a scratchpad\'s folder, '
        'and its coordinator\'s compaction owed,',
        () {
          const session = '11111111-7781-4111-8111-111111111111';
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            world = await worldOn(home);
            agent = await atWork(world, session, home: home);
            await world.compactMember(agent.chatId);
          });

          group(
            'when Main\'s limit stops it, it goes on with Second, its hook naming a file of its chat\'s folder where none is, and it answers "Parsed." and rests,',
            () {
              late String back;
              late List<String?> said;

              setUpAll(() async {
                back = await goesOnWithSecond(world, agent, session: session);
                await answersIn(agent.kept);
                await world.status(back, 'idle');
                await until(
                  () => world
                      .typedInto(back)
                      .any(
                        (text) => text.startsWith('/compact'),
                      ),
                  what: 'its compaction',
                );
                said = await saidIn(world, agent.chatId);
              });

              test(
                'then its terminal names the file its session is in.',
                () {
                  expect(
                    world
                        .chats
                        .agents
                        .gateway
                        .terminals[back]!
                        .labels['ruddr.transcript'],
                    agent.kept,
                  );
                },
              );

              test('then its limit no longer stands.', () {
                expect(world.interruptionOf(agent.chatId), isNull);
              });

              test('then its card says no stop of its.', () {
                expect(
                  world.chats.list.rowOf(agent.chatId)?.stopped,
                  isNull,
                );
              });

              test('then its chat shows its answer.', () {
                expect(said, contains('Parsed.'));
              });

              test('then the compaction it owed goes in, once.', () {
                expect(
                  world
                      .typedInto(back)
                      .where((text) => text.startsWith('/compact')),
                  hasLength(1),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat that went on with Second past Main\'s limit on a server from before S778, which read a file of its chat\'s folder where none is, and answered "Parsed." and rested there,',
        () {
          const session = '11111111-7782-4111-8111-111111111111';
          late String home;
          late ResumeWorld before;
          late _Agent agent;
          late String back;

          setUpAll(() async {
            home = (await scratchFolder()).path;
            before = await worldOn(null);
            agent = await atWork(before, session, home: home);
            back = await goesOnWithSecond(before, agent, session: session);
            await answersIn(agent.kept);
            await before.status(back, 'idle');
            await before.close();
          });

          group(
            'when the server starts again,',
            () {
              late ResumeWorld world;
              late List<String?> said;

              setUpAll(() async {
                world = await ResumeWorld.start(
                  builder,
                  clock: before.clock,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                  outside: _sessionsIn(home),
                );
                await rests(world, agent.chatId);
                said = await saidIn(world, agent.chatId);
              });

              test('then it rests, with no limit over it.', () {
                expect(world.interruptionOf(agent.chatId), isNull);
              });

              test('then its chat shows its answer.', () {
                expect(said, contains('Parsed.'));
              });

              test('then nothing is typed into it again.', () {
                expect(
                  world.typedInto(back).where((text) => text == resumeNote),
                  hasLength(1),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat at work past Main\'s limit on a server from before S778, which read a file of its chat\'s folder where none is, its turn on Ruddr\'s note open,',
        () {
          const session = '11111111-7783-4111-8111-111111111111';
          late String home;
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            home = (await scratchFolder()).path;
            before = await worldOn(null);
            agent = await atWork(before, session, home: home);
            await goesOnWithSecond(before, agent, session: session);
            await appendLines(agent.kept, [
              claudePrompt(
                'note',
                resumeNote,
                limitAt.add(const Duration(seconds: 2)),
              ),
            ]);
            await before.close();
          });

          test(
            'when the PC restarts, '
            'then its agent goes on by itself, resuming that session.',
            () async {
              before.chats.terminals.restartedPc();
              final runs = before.chats.runsOf(agent.chatId).length;
              final world = await ResumeWorld.start(
                builder,
                clock: before.clock,
                core: before.chats.core,
                terminals: before.chats.terminals,
                outside: _sessionsIn(home),
              );
              await until(
                () => world.chats.runsOf(agent.chatId).length > runs,
                what: 'its resume',
              );
              final argv = world.chats.runsOf(agent.chatId).last;

              expect(argv[argv.indexOf('--resume') + 1], session);
            },
          );
        },
      );

      group(
        'Given a Claude chat in its turn on your "Check the parser.",',
        () {
          const session = '11111111-7784-4111-8111-111111111111';
          late String home;
          late ResumeWorld world;
          late _Agent agent;
          late List<String?> told;

          setUpAll(() async {
            home = (await scratchFolder()).path;
            world = await worldOn(home);
            agent = await atWork(world, session, home: home);
            told = [];
            final tail = await world.chats.transcripts.tailOf(agent.chatId);
            final heard = tail!.events.listen((event) {
              if (event case TailItems(:final items)) {
                told.addAll([for (final item in items) item.text]);
              }
            });
            addTearDown(heard.cancel);
          });

          group(
            'when it enters a worktree, Claude taking its transcript to that folder\'s, and answers "Parsed." there before its status line names it,',
            () {
              late String moved;
              late List<String?> said;

              setUpAll(() async {
                moved = '$home/projects/-work-worktree/$session.jsonl';
                await Directory(File(moved).parent.path).create();
                await File(agent.kept).rename(moved);
                await appendLines(moved, [
                  claudeReply(
                    'answer',
                    'Parsed.',
                    limitAt.add(const Duration(seconds: 3)),
                    tokens: 20000,
                  ),
                  claudeTurnEnd(
                    'end',
                    limitAt.add(const Duration(seconds: 4)),
                  ),
                ]);
                await statusLineNames(world, agent, session, moved);
                await world.status(agent.agentId, 'idle');
                await rests(world, agent.chatId);
                said = await saidIn(world, agent.chatId);
              });

              test('then its live chat tells its answer, once.', () {
                expect(
                  told.where((text) => text == 'Parsed.'),
                  hasLength(1),
                );
              });

              test(
                'then its chat shows your message and its answer, once each.',
                () {
                  expect(said, ['Check the parser.', 'Parsed.']);
                },
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat at work on your "Check the parser.", your "And the docs?" typed into it and not taken yet, '
        'when it enters a worktree, Claude taking its transcript to that folder\'s, and its status line names it there, '
        'then your message is looked for there, past what was read before it was typed.',
        () async {
          const session = '11111111-7788-4111-8111-111111111111';
          final home = (await scratchFolder()).path;
          final world = await worldOn(home);
          final agent = await atWork(world, session, home: home);
          await world.chats.agents.sendToChat(agent.chatId, 'And the docs?');
          final before = world.chats.agents.proofFrom(agent.chatId)!;
          final moved = '$home/projects/-work-worktree/$session.jsonl';
          await Directory(File(moved).parent.path).create();
          await File(agent.kept).rename(moved);
          await statusLineNames(world, agent, session, moved);
          await until(
            () =>
                world.chats.agents.proofFrom(agent.chatId)?.path != before.path,
            what: 'its record on the file there',
          );

          expect(
            world.chats.agents.proofFrom(agent.chatId),
            TranscriptPlace(moved, before.offset),
          );
        },
      );

      group(
        'Given a new Claude chat, its hook naming a file of its chat\'s folder that isn\'t there yet, at work on your "Check the parser.",',
        () {
          const session = '11111111-7787-4111-8111-111111111111';
          late String home;
          late ResumeWorld world;
          late AgentView agent;
          late List<String?> told;

          setUpAll(() async {
            home = (await scratchFolder()).path;
            world = await worldOn(home);
            agent = await world.chats.launch();
            final project = ClaudeSessions.projectOf(
              world.chats.agents.chat(agent.chatId)!.cwd,
            );
            await hookTells(
              world,
              agent.id,
              session: session,
              path: '$home/projects/$project/$session.jsonl',
              source: 'startup',
            );
            await world.status(agent.id, 'idle');
            await until(
              () => world.chats.list.follows(agent.chatId),
              what: 'its tail on its transcript',
            );
            await world.chats.agents.sendToChat(
              agent.chatId,
              'Check the parser.',
            );
            await world.status(agent.id, 'working');
            told = [];
            final tail = await world.chats.transcripts.tailOf(agent.chatId);
            final heard = tail!.events.listen((event) {
              if (event case TailItems(:final items)) {
                told.addAll([for (final item in items) item.text]);
              }
            });
            addTearDown(heard.cancel);
          });

          group(
            'when its file appears in another folder, with your message and its answer "Parsed.", and it rests,',
            () {
              late List<String?> said;

              setUpAll(() async {
                final kept = '$home/projects/-scratchpad/$session.jsonl';
                await File(kept).create(recursive: true);
                await appendLines(kept, [
                  claudePrompt('ask', 'Check the parser.', limitAt),
                  claudeReply(
                    'answer',
                    'Parsed.',
                    limitAt.add(const Duration(seconds: 3)),
                    tokens: 20000,
                  ),
                  claudeTurnEnd(
                    'end',
                    limitAt.add(const Duration(seconds: 4)),
                  ),
                ]);
                await world.status(agent.id, 'idle');
                await rests(world, agent.chatId);
                said = await saidIn(world, agent.chatId);
              });

              test('then its live chat tells its answer, once.', () {
                expect(
                  told.where((text) => text == 'Parsed.'),
                  hasLength(1),
                );
              });

              test(
                'then its chat shows your message and its answer, once each.',
                () {
                  expect(said, ['Check the parser.', 'Parsed.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat that resumed a session whose file is nowhere, at work on your "And the docs?",',
        () {
          const session = '11111111-7789-4111-8111-111111111111';
          late String home;
          late ResumeWorld world;
          late AgentView agent;

          setUpAll(() async {
            home = (await scratchFolder()).path;
            world = await worldOn(home);
            agent = await resumedNowhere(
              world,
              session,
              home: home,
              message: 'And the docs?',
            );
          });

          group(
            'when its file appears in another folder, with an earlier turn, your message and its answer "Those too.", and it rests,',
            () {
              late List<String?> said;

              setUpAll(() async {
                final kept = '$home/projects/-scratchpad/$session.jsonl';
                await File(kept).create(recursive: true);
                await appendLines(kept, [
                  claudePrompt('ask', 'Check the parser.', limitAt),
                  claudeTurnEnd(
                    'end',
                    limitAt.add(const Duration(seconds: 1)),
                  ),
                  claudePrompt(
                    'ask-2',
                    'And the docs?',
                    limitAt.add(const Duration(seconds: 2)),
                  ),
                  claudeReply(
                    'answer-2',
                    'Those too.',
                    limitAt.add(const Duration(seconds: 3)),
                    tokens: 20000,
                  ),
                  claudeTurnEnd(
                    'end-2',
                    limitAt.add(const Duration(seconds: 4)),
                  ),
                ]);
                await world.status(agent.id, 'idle');
                await rests(world, agent.chatId);
                said = await saidIn(world, agent.chatId);
              });

              test(
                'then its chat shows your messages and its answer, once each.',
                () {
                  expect(said, [
                    'Check the parser.',
                    'And the docs?',
                    'Those too.',
                  ]);
                },
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat that resumed a session whose file is nowhere, at work on your "And the docs?", '
        'when its file appears in another folder, your message taken there, and it asks you something, '
        'then your message is no longer one it has yet to take.',
        () async {
          const session = '11111111-7790-4111-8111-111111111111';
          final home = (await scratchFolder()).path;
          final world = await worldOn(home);
          final agent = await resumedNowhere(
            world,
            session,
            home: home,
            message: 'And the docs?',
          );
          final waited = world.chats.agents.proofFrom(agent.chatId);
          final kept = '$home/projects/-scratchpad/$session.jsonl';
          await File(kept).create(recursive: true);
          await appendLines(kept, [
            claudePrompt('ask', 'Check the parser.', limitAt),
            claudeTurnEnd('end', limitAt.add(const Duration(seconds: 1))),
            claudePrompt(
              'ask-2',
              'And the docs?',
              limitAt.add(const Duration(seconds: 2)),
            ),
          ]);
          await world.status(agent.id, 'blocked');
          await until(
            () => world.chats.agents.proofFrom(agent.chatId) == null,
            what: 'your message taken',
          );

          expect(
            [waited, world.chats.agents.proofFrom(agent.chatId)],
            [isNotNull, isNull],
          );
        },
      );

      group(
        'Given a Claude chat past Main\'s limit, at work on Second, its session\'s file gone, '
        'and its coordinator\'s compaction owed,',
        () {
          const session = '11111111-7785-4111-8111-111111111111';
          late ResumeWorld world;
          late _Agent agent;
          late String back;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            world = await worldOn(home);
            agent = await atWork(world, session, home: home);
            await world.compactMember(agent.chatId);
            back = await goesOnWithSecond(world, agent, session: session);
            await File(agent.kept).delete();
          });

          group('when hc says it rests,', () {
            setUpAll(() async {
              await world.status(back, 'idle');
              await until(
                () => world
                    .typedInto(back)
                    .any(
                      (text) => text.startsWith('/compact'),
                    ),
                what: 'its compaction',
              );
            });

            test('then its limit no longer stands.', () {
              expect(world.interruptionOf(agent.chatId), isNull);
            });

            test('then the compaction it owed goes in, once.', () {
              expect(
                world
                    .typedInto(back)
                    .where((text) => text.startsWith('/compact')),
                hasLength(1),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Claude's sessions in [home], as `run` finds them; none without it.
OutsideSessions? _sessionsIn(String? home) =>
    home == null ? null : OutsideSessions(homes: {AgentKind.claude: home});
