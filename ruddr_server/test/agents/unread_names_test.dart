import 'dart:convert';

import 'package:ruddr_server/src/agents/unread_names.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/session_starts.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart';
import '../approvals/support/approval_world.dart';
import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart';
import '../contract/support/kit.dart';
import '../grok/support/grok_lines.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/hook_run.dart';
import '../transcripts/support/fixtures.dart' show appendLines;

/// What an agent's new version writes that no reader of Ruddr's knows is told
/// by its name in the server's log, once, then by its count, never what it
/// holds (S848): of its transcript's lines, its hooks' input and its own
/// dialogs; status_lines_unread_test.dart has its status line's. Its kits'
/// recordings, replayed whole, tell nothing (contract.dart).
void main() {
  withServerpod(
    'New names',
    (sessionBuilder, _) {
      final worlds = <ChatWorld>[];

      /// A chat of [kind]'s, its program at 9.9.1, whose transcript holds
      /// [lines]; what it tells of new names; and what adds lines to its
      /// transcript and waits until they're read (mechanics only).
      Future<
        ({
          int chatId,
          List<String> told,
          Future<void> Function(List<String> lines) writes,
          Future<List<String?>> Function() words,
        })
      >
      chatOf(AgentKind kind, List<String> lines) async {
        final world = await ChatWorld.start(sessionBuilder);
        worlds.add(world);
        final told = <String>[];
        world.agents
          ..installedVersion = ((_) => '9.9.1')
          ..unreadNames = UnreadNames(log: told.add);
        world.transcripts.onUnread = world.agents.metUnread;
        final agent = await world.launch(kind: kind);
        final path = await world.recordFor(agent, lines, session: 's-1');
        await world.readThrough(agent.chatId, path);
        return (
          chatId: agent.chatId,
          told: told,
          writes: (List<String> lines) async {
            await appendLines(path, lines);
            await world.readThrough(agent.chatId, path);
          },
          words: () async => [
            for (final item in (await world.streams.page(agent.chatId)).items)
              item.text,
          ],
        );
      }

      /// The commands chat [chatId]'s newest page draws.
      Future<List<String?>> commandsOf(int chatId) async => [
        for (final item in (await worlds.last.streams.page(chatId)).items)
          if (item.kind == ChatItemKind.toolCall) item.toolSummary,
      ];

      group('Given a Claude chat that said "First.",', () {
        late int chatId;
        late List<String> told;
        late Future<void> Function(List<String> lines) writes;
        late Future<List<String?>> Function() words;

        setUp(() async {
          (:chatId, :told, :writes, :words) = await chatOf(AgentKind.claude, [
            claudeReply(
              'r1',
              'First.',
              DateTime.utc(2026, 12, 28, 9),
              tokens: 1000,
            ),
          ]);
        });

        test(
          'when it writes two lines of the new type "side-note", then says "Second.", '
          'then the log names the type once, and both replies are read.',
          () async {
            await writes([
              jsonEncode({'type': 'side-note', 'text': 'Between us.'}),
              jsonEncode({'type': 'side-note', 'text': 'And again.'}),
              claudeReply(
                'r2',
                'Second.',
                DateTime.utc(2026, 12, 28, 9, 1),
                tokens: 1000,
              ),
            ]);
            final read = await words();

            expect(
              [told, read],
              [
                [
                  'claude 9.9.1: line side-note is new to Ruddr, first in chat $chatId',
                ],
                ['First.', 'Second.'],
              ],
            );
          },
        );

        test(
          'when it writes a line it is known to, "file-history-snapshot", '
          'then the log names nothing.',
          () async {
            await writes([
              jsonEncode({'type': 'file-history-snapshot'}),
            ]);

            expect(told, isEmpty);
          },
        );

        test(
          'when it writes a line whose type is a path of yours, '
          'then the log says a name that isn\'t one, and none of the path.',
          () async {
            await writes([
              jsonEncode({'type': '/work/atlas/private.json'}),
            ]);

            expect(told, [
              'claude 9.9.1: line (a name that isn\'t one) is new to Ruddr, first in chat $chatId',
            ]);
          },
        );

        test(
          'when a message of yours comes with a block of the new kind "sketch" beside its words, '
          'then the log names the kind, and the words are read.',
          () async {
            await writes([
              jsonEncode({
                'type': 'user',
                'uuid': 'p1',
                'timestamp': '2026-12-28T09:01:00.000Z',
                'message': {
                  'role': 'user',
                  'content': [
                    {'type': 'text', 'text': 'Look at this.'},
                    {'type': 'sketch', 'data': 'Between us.'},
                  ],
                },
              }),
            ]);
            final read = await words();

            expect(
              [told, read],
              [
                [
                  'claude 9.9.1: user block sketch is new to Ruddr, first in chat $chatId',
                ],
                ['First.', 'Look at this.'],
              ],
            );
          },
        );

        test(
          'when it writes a reply whose message is under the new name "body", '
          'then the log says the line lacks its message.',
          () async {
            await writes([
              jsonEncode({
                'type': 'assistant',
                'uuid': 'r2',
                'timestamp': '2026-12-28T09:01:00.000Z',
                'body': {'content': 'Second.'},
              }),
            ]);

            expect(told, [
              'claude 9.9.1: line without message is new to Ruddr, first in chat $chatId',
            ]);
          },
        );

        test(
          'when it writes a line whose type is a sentence of yours, '
          'then the log says a name that isn\'t one, and none of its words.',
          () async {
            await writes([
              jsonEncode({'type': 'Call the bank on Monday.'}),
            ]);

            expect(told, [
              'claude 9.9.1: line (a name that isn\'t one) is new to Ruddr, first in chat $chatId',
            ]);
          },
        );
      });

      test(
        'Given a Codex chat that said "First.", '
        'when it writes two events of the new type "side_note", then says "Second.", '
        'then the log names the type once, and both replies are read.',
        () async {
          final (:chatId, :told, :writes, :words) = await chatOf(
            AgentKind.codex,
            [codexReply('r1', 'First.', DateTime.utc(2026, 12, 28, 9))],
          );

          final event = jsonEncode({
            'timestamp': '2026-12-28T09:00:30.000Z',
            'type': 'event_msg',
            'payload': {'type': 'side_note', 'text': 'Between us.'},
          });
          await writes([
            event,
            event,
            codexReply('r2', 'Second.', DateTime.utc(2026, 12, 28, 9, 1)),
          ]);
          final read = await words();

          expect(
            [told, read],
            [
              [
                'codex 9.9.1: event side_note is new to Ruddr, first in chat $chatId',
              ],
              ['First.', 'Second.'],
            ],
          );
        },
      );

      test(
        'Given a Codex chat that said "First.", '
        'when it writes a line of the new type "side_note", its words straight in it and no payload, '
        'then the log names the type.',
        () async {
          final (:chatId, :told, :writes, words: _) = await chatOf(
            AgentKind.codex,
            [codexReply('r1', 'First.', DateTime.utc(2026, 12, 28, 9))],
          );

          await writes([
            jsonEncode({
              'timestamp': '2026-12-28T09:00:30.000Z',
              'type': 'side_note',
              'text': 'Between us.',
            }),
          ]);

          expect(told, [
            'codex 9.9.1: line side_note is new to Ruddr, first in chat $chatId',
          ]);
        },
      );

      test(
        'Given an Antigravity chat that ran `ls` and has its result, '
        'when it writes two steps of the new type "SIDE_NOTE", then runs `pwd`, '
        'then the log names the type once, and both commands are read.',
        () async {
          final (:chatId, :told, :writes, words: _) = await chatOf(
            AgentKind.antigravity,
            [
              antigravityRuns(0, 'ls', DateTime.utc(2026, 12, 28, 9)),
              antigravityResult(1, DateTime.utc(2026, 12, 28, 9, 0, 1)),
            ],
          );

          String note(int step) => jsonEncode({
            'step_index': step,
            'type': 'SIDE_NOTE',
            'status': 'DONE',
            'created_at': '2026-12-28T09:00:0${step}Z',
            'content': 'Between us.',
          });
          await writes([
            note(2),
            note(3),
            antigravityRuns(4, 'pwd', DateTime.utc(2026, 12, 28, 9, 0, 4)),
          ]);
          final commands = await commandsOf(chatId);

          expect(
            [told, commands],
            [
              [
                'antigravity 9.9.1: step SIDE_NOTE is new to Ruddr, first in chat $chatId',
              ],
              ['ls', 'pwd'],
            ],
          );
        },
      );

      test(
        'Given a Grok chat that said "First.", '
        'when its reader writes two lines of a step of the new kind "sideNote", then its words "Second.", '
        'then the log names the kind once, and both replies are read.',
        () async {
          final (:chatId, :told, :writes, :words) = await chatOf(
            AgentKind.grok,
            [grokReply('s-1', 0, 'First.', DateTime.utc(2026, 12, 28, 9))],
          );

          String step(int item) => jsonEncode({
            'type': 'unread',
            'id': 's-1:$item',
            'reader': 'turn step',
            'name': 'sideNote',
          });
          await writes([
            step(1),
            step(2),
            grokReply('s-1', 3, 'Second.', DateTime.utc(2026, 12, 28, 9, 1)),
          ]);
          final read = await words();

          expect(
            [told, read],
            [
              [
                'grok 9.9.1: turn step sideNote is new to Ruddr, first in chat $chatId',
              ],
              ['First.', 'Second.'],
            ],
          );
        },
      );

      group('Given a Claude agent at work on turn 1,', () {
        late ApprovalWorld world;
        late AgentView agent;
        late List<String> told;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          told = [];
          world.agents
            ..installedVersion = ((_) => '9.9.1')
            ..unreadNames = UnreadNames(log: told.add);
          agent = await world.launch();
          world.terminals.status(agent.id, 'working', turn: 1);
        });

        /// Has hc report [agent] blocked on a permission at turn 2, its screen
        /// [screen], until its card shows and that screen was read (mechanics
        /// only).
        Future<void> asksOn(String screen) async {
          world.terminals.screens[agent.id] = screen;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'approve Bash: ls',
            turn: 2,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
            what: 'its dialog\'s card',
          );
          await until(
            () => world.core.calls.any(
              (call) => call.$1 == 'terminal.read',
            ),
            what: 'its screen read',
          );
        }

        test(
          'when hc says it waits on a permission, its screen a dialog no reader knows, '
          'then the log says so once, with none of the dialog\'s words.',
          () async {
            await asksOn('Shall I? Press y for sure, n for never.');
            await until(() => told.isNotEmpty, what: 'the dialog told');
            // hc's word on it again, as its message changes.
            world.terminals.status(
              agent.id,
              'blocked',
              kind: 'permission',
              msg: 'approve Bash: ls -a',
              turn: 2,
            );
            await hcHolds(
              world.agents.gateway,
              address: agent.id,
              shows: (terminal) =>
                  terminal.status?.msg == 'approve Bash: ls -a',
            );

            expect(told, [
              'claude 9.9.1: a dialog it doesn\'t know is new to Ruddr, first in chat ${agent.chatId}',
            ]);
          },
        );

        test(
          'when hc says it waits on a permission, its screen its folder\'s trust as its kit has it, '
          'then the log says nothing.',
          () async {
            await asksOn(
              Kit.named('claude').json('screens/trust.json')['text']! as String,
            );
            // What a later word brings is told after what the dialog's would be.
            world.terminals.label(agent.id, {
              'ruddr.ask.a1798448400p7': jsonEncode({'tool_name': 'Bash'}),
            });
            await until(() => told.isNotEmpty, what: 'the later word told');

            expect(told, [
              'claude 9.9.1: permission hook without tool_input is new to Ruddr, first in chat ${agent.chatId}',
            ]);
          },
        );

        test(
          'when its permission hook asks with no `tool_input`, '
          'then the log names that field.',
          () async {
            world.terminals.label(agent.id, {
              'ruddr.ask.a1798448400p7': jsonEncode({'tool_name': 'Bash'}),
            });
            await until(() => told.isNotEmpty, what: 'the ask told');

            expect(told, [
              'claude 9.9.1: permission hook without tool_input is new to Ruddr, first in chat ${agent.chatId}',
            ]);
          },
        );
      });

      group('Given a Grok agent at work on turn 1,', () {
        late ApprovalWorld world;
        late AgentView agent;
        late List<String> told;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          told = [];
          world.agents
            ..installedVersion = ((_) => '9.9.1')
            ..unreadNames = UnreadNames(log: told.add);
          agent = await world.launch(kind: AgentKind.grok);
          world.terminals.status(agent.id, 'working', turn: 1);
        });

        /// Has hc report [agent] blocked on a permission at turn 2, its screen
        /// [screen], until its card shows; returns how many times that screen
        /// was read by then (mechanics only).
        Future<int> readsOn(String screen) async {
          world.terminals.screens[agent.id] = screen;
          final before = world.core.calls.length;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'approve',
            turn: 2,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
            what: 'its dialog\'s card',
          );
          return [
            for (final (method, _) in world.core.calls.skip(before))
              if (method == 'terminal.read') method,
          ].length;
        }

        test(
          'when hc says it waits on a permission, its screen a command\'s dialog as its kit has it, '
          'then that screen is read once, its card names the command\'s tool, and the log says nothing.',
          () async {
            final reads = await readsOn(
              Kit.named('grok').json('screens/command.json')['text']! as String,
            );
            final card = world.agents.agents[agent.id]!.pendingApprovals.single;

            expect([reads, card.tool, told], [1, 'Run', <String>[]]);
          },
        );

        test(
          'when hc says it waits on a permission, its screen a dialog no reader knows, '
          'then that screen is read once, and the log says so.',
          () async {
            final reads = await readsOn('Shall I? Press y for sure.');

            expect(
              [reads, told],
              [
                1,
                [
                  'grok 9.9.1: a dialog it doesn\'t know is new to Ruddr, first in chat ${agent.chatId}',
                ],
              ],
            );
          },
        );
      });

      group('Given a Claude agent in its terminal,', () {
        late ApprovalWorld world;
        late AgentView agent;
        late List<String> told;
        late int heard;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          told = [];
          heard = 0;
          world.agents
            ..installedVersion = ((_) => '9.9.1')
            ..unreadNames = UnreadNames(log: told.add);
          final starts = SessionStarts(gateway: world.agents.gateway)
            ..lacks = (terminal, field) {
              world.agents.startLacks(terminal, field);
              heard++;
            }
            ..start();
          addTearDown(starts.close);
          agent = await world.launch();
        });

        /// Has a session start there whose hook gives [input], hc taking what
        /// the hook labels, until the server heard what [nth] starts lack
        /// (mechanics only).
        Future<void> startsOn(
          Map<String, Object?> input, {
          required int nth,
        }) async {
          final hooks = await HookRun.create(asOnAMac: true);
          await hooks.run(
            'on-session-start.sh',
            environment: {'RUDDR_AGENT': '1', 'HC_TERMINAL_ID': 't8'},
            input: input,
          );
          for (final call in await hooks.calls()) {
            if (call case ['hc', 'label', _, ...final pairs]) {
              world.terminals.label(agent.id, {
                for (final pair in pairs)
                  pair.substring(0, pair.indexOf('=')): pair.substring(
                    pair.indexOf('=') + 1,
                  ),
              });
            }
          }
          await until(() => heard == nth, what: 'what start $nth lacks');
        }

        test(
          'when a session starts with its id as "sessionId", and "session_id" as its event\'s name, '
          'then the log says its hook lacks `session_id`.',
          () async {
            await startsOn({
              'sessionId': 's-1',
              'event': 'session_id',
              'transcript_path': '/work/s-1.jsonl',
            }, nth: 1);

            expect(told, [
              'claude 9.9.1: SessionStart hook without session_id is new to Ruddr, first in chat ${agent.chatId}',
            ]);
          },
        );

        test(
          'when a session starts with its id and transcript inside "source", and a "path" and a time "at" beside it, '
          'then the log says its hook lacks `session_id`.',
          () async {
            await startsOn({
              'source': {
                'session_id': 's-1',
                'transcript_path': '/work/s-1.jsonl',
              },
              'path': '/work',
              'at': 1798448400000,
            }, nth: 1);

            expect(told, [
              'claude 9.9.1: SessionStart hook without session_id is new to Ruddr, first in chat ${agent.chatId}',
            ]);
          },
        );

        test(
          'when a session starts with no id, and then another with no transcript, '
          'then the log says its hook lacks the one, then the other.',
          () async {
            await startsOn({'transcript_path': '/work/s-1.jsonl'}, nth: 1);
            await startsOn({'session_id': 's-2'}, nth: 2);

            expect(told, [
              'claude 9.9.1: SessionStart hook without session_id is new to Ruddr, first in chat ${agent.chatId}',
              'claude 9.9.1: SessionStart hook without transcript_path is new to Ruddr, first in chat ${agent.chatId}',
            ]);
          },
        );

        test(
          'when two sessions start with no id, and the server stops, '
          'then the log says it once, and that it came twice.',
          () async {
            await startsOn({'transcript_path': '/work/s-1.jsonl'}, nth: 1);
            await startsOn({'transcript_path': '/work/s-2.jsonl'}, nth: 2);
            world.agents.unreadNames!.close();

            expect(told, [
              'claude 9.9.1: SessionStart hook without session_id is new to Ruddr, first in chat ${agent.chatId}',
              'claude 9.9.1: SessionStart hook without session_id came 2 times since the server started',
            ]);
          },
        );

        test(
          'when session "s-1" is resumed twice with its transcript inside "session", and the server stops, '
          'then the log says it once, and that it came twice.',
          () async {
            for (final nth in [1, 2]) {
              await startsOn({
                'session_id': 's-1',
                'session': {'transcript_path': '/work/s-1.jsonl'},
                'source': 'resume',
              }, nth: nth);
            }
            world.agents.unreadNames!.close();

            expect(told, [
              'claude 9.9.1: SessionStart hook without transcript_path is new to Ruddr, first in chat ${agent.chatId}',
              'claude 9.9.1: SessionStart hook without transcript_path came 2 times since the server started',
            ]);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  group('Given an agent the server launched,', () {
    late HookRun hooks;

    setUp(() async {
      hooks = await HookRun.create(asOnAMac: true);
    });

    /// Runs its SessionStart hook on [input]: the calls of hc it made
    /// (mechanics only).
    Future<List<List<String>>> startsOn(Map<String, Object?> input) async {
      await hooks.run(
        'on-session-start.sh',
        environment: {'RUDDR_AGENT': '1', 'HC_TERMINAL_ID': 't8'},
        input: input,
      );
      return hooks.calls();
    }

    test(
      'when its session starts with an input that names its session "sessionId", '
      'then its hook labels its terminal with the missing field\'s name under a key of that start\'s own, and nothing else of the input.',
      () async {
        final calls = await startsOn({
          'sessionId': 's-1',
          'transcript_path': '/work/s-1.jsonl',
        });

        expect(calls, [
          [
            'hc',
            'label',
            't8',
            matches(r'^ruddr\.missing\.a\d+p\d+=session_id$'),
          ],
        ]);
      },
    );

    test(
      'when its session starts with a `transcript_path` of null, as Codex\'s memory agent\'s does, '
      'then its hook labels nothing.',
      () async {
        final calls = await startsOn({
          'session_id': 's-1',
          'transcript_path': null,
        });

        expect(calls, isEmpty);
      },
    );

    test(
      'when its session starts with a `transcript_path` of null inside "session" alone, '
      'then its hook labels its terminal with that field\'s name.',
      () async {
        final calls = await startsOn({
          'session_id': 's-1',
          'session': {'transcript_path': null},
        });

        expect(calls, [
          [
            'hc',
            'label',
            't8',
            matches(r'^ruddr\.missing\.a\d+p\d+=transcript_path$'),
          ],
        ]);
      },
    );
  });

  group(
    'Given a log told of a Codex event "side_note", met three times, and of a step "SIDE_NOTE" of Antigravity\'s, met once,',
    () {
      late List<String> told;
      late UnreadNames names;

      setUp(() {
        told = [];
        names = UnreadNames(log: told.add);
        for (var time = 0; time < 3; time++) {
          names.met(
            AgentKind.codex,
            UnreadIn.event,
            'side_note',
            version: '9.9.1',
          );
        }
        names.met(
          AgentKind.antigravity,
          UnreadIn.step,
          'SIDE_NOTE',
          version: '9.9.1',
        );
        told.clear();
      });

      test(
        'when the server stops, '
        'then the log says how many times the event came, and nothing of the step.',
        () {
          names.close();

          expect(told, [
            'codex 9.9.1: event side_note came 3 times since the server started',
          ]);
        },
      );

      test(
        'when an hour passes after its counts were told, the event met no more, '
        'then the log says nothing.',
        () {
          names.tellCounts();
          told.clear();
          names.tellCounts();

          expect(told, isEmpty);
        },
      );

      test(
        'when Codex moves to a new version, which writes the event too, '
        'then the log names it again, under that version.',
        () {
          names.met(
            AgentKind.codex,
            UnreadIn.event,
            'side_note',
            version: '9.9.2',
          );

          expect(told, ['codex 9.9.2: event side_note is new to Ruddr']);
        },
      );

      test(
        'when Codex gives words of its own where its version goes, and writes the event, '
        'then the log says its version is unknown, and none of the words.',
        () {
          names.met(
            AgentKind.codex,
            UnreadIn.event,
            'side_note',
            version: '9-atlas-private',
          );

          expect(told, [
            'codex (version unknown): event side_note is new to Ruddr',
          ]);
        },
      );
    },
  );

  group(
    'Given a log told of as many names of Codex 9.9.1\'s as it tells of one version,',
    () {
      late List<String> told;
      late UnreadNames names;

      setUp(() {
        told = [];
        names = UnreadNames(log: told.add);
        for (var name = 0; name < UnreadNames.most; name++) {
          names.met(
            AgentKind.codex,
            UnreadIn.event,
            'note$name',
            version: '9.9.1',
          );
        }
        told.clear();
      });

      test(
        'when that version writes two names more, '
        'then the log says once that no more of them are told.',
        () {
          for (final name in ['one_more', 'and_another']) {
            names.met(
              AgentKind.codex,
              UnreadIn.event,
              name,
              version: '9.9.1',
            );
          }

          expect(told, [
            'codex 9.9.1: more than ${UnreadNames.most} new names, and no more of them are told',
          ]);
        },
      );

      test(
        'when Codex moves to 9.9.2, which writes a new name, '
        'then the log names it.',
        () {
          names.met(
            AgentKind.codex,
            UnreadIn.event,
            'one_more',
            version: '9.9.2',
          );

          expect(told, ['codex 9.9.2: event one_more is new to Ruddr']);
        },
      );
    },
  );
}
