import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/session_starts.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../support/hook_run.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// A session's start reaches the server as its hook read it (S268; SPEC
/// §9.1; platform.md, What every machine needs): the SessionStart hook,
/// run under a PATH with neither GNU's `date` nor jq, as a Mac's, labels
/// its terminal with its input as it came, under the session's own label,
/// and the server parses it, stamps it with its own time, and labels the
/// terminal as the hook did before, so the chat follows the session's
/// transcript as before. One told while the server was away is stamped at
/// the snapshot that brings it; of two, the one the hook told last, as hc
/// kept its `ruddr.started`, becomes the terminal's own, however hc lists
/// their labels.
void main() {
  withServerpod(
    'Sessions told as they came',
    (sessionBuilder, _) {
      /// A chat row of Claude's, whose agent runs in hc terminal t8.
      Future<Chat> chatInT8() => Chat.db.insertRow(
        sessionBuilder.build(),
        Chat(
          agentKind: AgentKind.claude,
          cwd: '/work',
          createdAt: DateTime.utc(2026, 11, 30, 6),
        ),
      );

      /// hc's record of [chat]'s terminal t8, labelled [labels] besides the
      /// launch's own.
      Map<String, Object?> t8Of(Chat chat, Map<String, String> labels) =>
          terminalRecord(
            't8',
            labels: {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '${chat.id}',
              ...labels,
            },
          );

      /// The server's session starts and transcripts following [core], with
      /// [chat] its one chat, its clock reading [now]: its gateway and its
      /// transcripts (mechanics only).
      Future<(HcGateway, TranscriptService)> followed(
        FakeHcCore core,
        Chat chat, {
        required DateTime now,
      }) async {
        final gateway = HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        );
        final starts = SessionStarts(gateway: gateway, now: () => now)..start();
        final transcripts = TranscriptService(
          gateway: gateway,
          withSession: <T>(action) => action(sessionBuilder.build()),
          chatOf: (id) => id == chat.id ? chat : null,
          addressOf: (id) => id == chat.id ? 't8' : null,
        )..start();
        gateway.start();
        addTearDown(() async {
          await starts.close();
          await transcripts.close();
          await gateway.stop();
        });
        await until(() => gateway.connected);
        return (gateway, transcripts);
      }

      /// Runs the SessionStart hook in t8, under a Mac's PATH, on [input];
      /// returns the labels it set, as hc takes them (mechanics only).
      Future<List<List<String>>> hookRunsOnAMac(
        Map<String, Object?> input,
      ) async {
        final hooks = await HookRun.create(asOnAMac: true);
        await hooks.run(
          'on-session-start.sh',
          environment: {'RUDDR_AGENT': '1', 'HC_TERMINAL_ID': 't8'},
          input: input,
        );
        return hooks.calls();
      }

      /// Sets on [terminals]' t8 the labels of each of [calls], as hc takes
      /// an `hc label` (mechanics only).
      void hcTakes(FakeTerminals terminals, List<List<String>> calls) {
        for (final call in calls) {
          if (call case ['hc', 'label', final terminal, ...final pairs]) {
            terminals.label(terminal, {
              for (final pair in pairs)
                pair.substring(0, pair.indexOf('=')): pair.substring(
                  pair.indexOf('=') + 1,
                ),
            });
          }
        }
      }

      /// The labels [calls] set, each `hc label` in turn, an empty value
      /// removing one, listed by key, as hc's snapshot lists them
      /// (mechanics only).
      Map<String, String> labelledByKey(List<List<String>> calls) {
        final labels = <String, String>{};
        for (final call in calls) {
          if (call case ['hc', 'label', _, ...final pairs]) {
            for (final pair in pairs) {
              final (key, value) = (
                pair.substring(0, pair.indexOf('=')),
                pair.substring(pair.indexOf('=') + 1),
              );
              value.isEmpty ? labels.remove(key) : labels[key] = value;
            }
          }
        }
        return {
          for (final key in labels.keys.toList()..sort()) key: labels[key]!,
        };
      }

      /// t8's labels as hc keeps them.
      Map<String, String> t8Labels(FakeTerminals terminals) =>
          (terminals.records['t8']!['labels'] as Map).cast<String, String>();

      List<(String, String, String)> rowsOf(List<ChatTranscript> rows) => [
        for (final row in rows) (row.sessionId, row.path, row.source),
      ];

      group(
        'Given a chat\'s Claude in hc terminal t8, followed by the server, its clock reading 1795827990941,',
        () {
          final input = {
            'session_id': 's268-own',
            'transcript_path': '/work/s268-own.jsonl',
            'cwd': '/work',
            'hook_event_name': 'SessionStart',
            'source': 'startup',
          };
          late Chat chat;
          late FakeTerminals terminals;
          late HcGateway gateway;
          late TranscriptService transcripts;
          late List<List<String>> calls;

          setUpAll(() async {
            final core = await FakeHcCore.start();
            addTearDown(core.stop);
            terminals = FakeTerminals(core);
            chat = await chatInT8();
            terminals.records['t8'] = t8Of(chat, const {});
            core.terminals = terminals.records.values.toList();
            (gateway, transcripts) = await followed(
              core,
              chat,
              now: DateTime.fromMillisecondsSinceEpoch(1795827990941),
            );
          });

          group(
            'when its SessionStart hook runs under a PATH with neither GNU date nor jq, as on a Mac, for session "s268-own", its transcript /work/s268-own.jsonl, at its startup, and hc takes the labels it sets,',
            () {
              setUpAll(() async {
                calls = await hookRunsOnAMac(input);
                hcTakes(terminals, calls);
                await hcHolds(
                  gateway,
                  address: 't8',
                  shows: (t8) =>
                      t8.labels['ruddr.transcript'] == '/work/s268-own.jsonl',
                  what: 't8 labelled with its transcript',
                );
              });

              test(
                'then the hook labels t8 with its input as it came, under the session\'s own label, and names it the session started last.',
                () {
                  expect(calls, [
                    [
                      'hc',
                      'label',
                      't8',
                      'ruddr.s.s268-own=${jsonEncode(input)}',
                      'ruddr.started=s268-own',
                    ],
                  ]);
                },
              );

              test(
                'then the server labels t8 with that session, its transcript and its source, and the session\'s own label with them at its time, as the hook labelled them before.',
                () {
                  expect(t8Labels(terminals), {
                    'app': 'ruddr',
                    'ruddr.agent': 'claude',
                    'ruddr.chat': '${chat.id}',
                    'ruddr.session': 's268-own',
                    'ruddr.transcript': '/work/s268-own.jsonl',
                    'ruddr.source': 'startup',
                    'ruddr.s.s268-own':
                        '{"path":"/work/s268-own.jsonl","source":"startup","at":1795827990941}',
                    'ruddr.started': 's268-own',
                  });
                },
              );

              test('then the chat\'s transcript is that session\'s.', () async {
                expect(rowsOf(await transcripts.transcriptsOf(chat.id!)), [
                  ('s268-own', '/work/s268-own.jsonl', 'startup'),
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a chat\'s agent in hc terminal t8, followed by the server,',
        () {
          late Chat chat;
          late FakeTerminals terminals;

          setUpAll(() async {
            final core = await FakeHcCore.start();
            addTearDown(core.stop);
            terminals = FakeTerminals(core);
            chat = await chatInT8();
            terminals.records['t8'] = t8Of(chat, const {});
            core.terminals = terminals.records.values.toList();
            await followed(core, chat, now: DateTime.now().toUtc());
          });

          test(
            'when a label tells session "s225-memory" as a hook\'s input came, with no transcript, as Codex\'s memory agent\'s has none, and hc takes it, '
            'then the server takes that label away, and labels t8 with no session.',
            () async {
              terminals.label('t8', {
                'ruddr.s.s225-memory': jsonEncode({
                  'session_id': 's225-memory',
                  'transcript_path': null,
                  'cwd': '/work',
                  'hook_event_name': 'SessionStart',
                  'model': 'gpt-6-luna',
                  'source': 'startup',
                }),
              });
              await until(
                () => !t8Labels(terminals).containsKey('ruddr.s.s225-memory'),
                what: 'the label taken away',
              );

              expect(t8Labels(terminals), {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${chat.id}',
              });
            },
          );
        },
      );

      test(
        'Given a chat\'s Claude in hc terminal t8, '
        'when its SessionStart hook tells session "s848-timed" with a time of its own at "at", '
        'then the server labels t8 with that session as its own.',
        () async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          final terminals = FakeTerminals(core);
          final chat = await chatInT8();
          terminals.records['t8'] = t8Of(chat, const {});
          core.terminals = terminals.records.values.toList();
          final (gateway, _) = await followed(
            core,
            chat,
            now: DateTime.now().toUtc(),
          );

          hcTakes(
            terminals,
            await hookRunsOnAMac({
              'session_id': 's848-timed',
              'transcript_path': '/work/s848-timed.jsonl',
              'source': 'startup',
              'at': 1798448400000,
            }),
          );
          await hcHolds(
            gateway,
            address: 't8',
            shows: (t8) => t8.labels.containsKey('ruddr.session'),
            what: 't8 labelled with its session',
          );

          expect(t8Labels(terminals)['ruddr.session'], 's848-timed');
        },
      );

      group(
        'Given a chat\'s Claude in hc terminal t8, whose SessionStart hook told session "s268-away", its transcript /work/s268-away.jsonl, resumed, as it came, naming it the session started last, while the server was away,',
        () {
          late Chat chat;
          late FakeTerminals terminals;
          late FakeHcCore core;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            terminals = FakeTerminals(core);
            chat = await chatInT8();
            terminals.records['t8'] = t8Of(chat, {
              'ruddr.s.s268-away': jsonEncode({
                'session_id': 's268-away',
                'transcript_path': '/work/s268-away.jsonl',
                'cwd': '/work',
                'hook_event_name': 'SessionStart',
                'source': 'resume',
              }),
              'ruddr.started': 's268-away',
            });
            core.terminals = terminals.records.values.toList();
          });

          group('when the server starts, its clock reading 1795827990941,', () {
            late TranscriptService transcripts;

            setUpAll(() async {
              final HcGateway gateway;
              (gateway, transcripts) = await followed(
                core,
                chat,
                now: DateTime.fromMillisecondsSinceEpoch(1795827990941),
              );
              await hcHolds(
                gateway,
                address: 't8',
                shows: (t8) =>
                    t8.labels['ruddr.transcript'] == '/work/s268-away.jsonl',
                what: 't8 labelled with its transcript',
              );
            });

            test(
              'then the server labels t8 with that session, resumed, its own label stamped with the time it took it.',
              () {
                expect(
                  [
                    t8Labels(terminals)['ruddr.session'],
                    t8Labels(terminals)['ruddr.source'],
                    t8Labels(terminals)['ruddr.s.s268-away'],
                  ],
                  [
                    's268-away',
                    'resume',
                    '{"path":"/work/s268-away.jsonl","source":"resume","at":1795827990941}',
                  ],
                );
              },
            );

            test('then the chat\'s transcript is that session\'s.', () async {
              expect(rowsOf(await transcripts.transcriptsOf(chat.id!)), [
                ('s268-away', '/work/s268-away.jsonl', 'resume'),
              ]);
            });
          });
        },
      );

      group(
        'Given a chat\'s Claude in hc terminal t8, whose SessionStart hook, under a Mac\'s PATH, told session "z-first", then session "a-second" after a /clear, while the server was away, and hc, which lists their labels by key, "a-second"\'s first,',
        () {
          late Chat chat;
          late FakeHcCore core;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            final terminals = FakeTerminals(core);
            chat = await chatInT8();
            final first = await hookRunsOnAMac({
              'session_id': 'z-first',
              'transcript_path': '/work/z-first.jsonl',
              'cwd': '/work',
              'hook_event_name': 'SessionStart',
              'source': 'startup',
            });
            final second = await hookRunsOnAMac({
              'session_id': 'a-second',
              'transcript_path': '/work/a-second.jsonl',
              'cwd': '/work',
              'hook_event_name': 'SessionStart',
              'source': 'clear',
            });
            terminals.records['t8'] = t8Of(
              chat,
              labelledByKey([...first, ...second]),
            );
            core.terminals = terminals.records.values.toList();
          });

          group('when the server starts, its clock reading 1795827990941,', () {
            late HcGateway gateway;
            late TranscriptService transcripts;

            setUpAll(() async {
              (gateway, transcripts) = await followed(
                core,
                chat,
                now: DateTime.fromMillisecondsSinceEpoch(1795827990941),
              );
              await hcHolds(
                gateway,
                address: 't8',
                shows: (t8) =>
                    t8.labels['ruddr.transcript'] != null &&
                    !t8.labels['ruddr.s.z-first']!.contains('session_id'),
                what: 't8 labelled with its sessions',
              );
            });

            test(
              'then the server labels t8 with "a-second", the session started last, as its own.',
              () {
                final t8 = gateway.terminals['t8']!.labels;

                expect(
                  [
                    t8['ruddr.session'],
                    t8['ruddr.transcript'],
                    t8['ruddr.source'],
                  ],
                  ['a-second', '/work/a-second.jsonl', 'clear'],
                );
              },
            );

            test(
              'then the chat\'s transcripts are "z-first"\'s, then "a-second"\'s.',
              () async {
                expect(rowsOf(await transcripts.transcriptsOf(chat.id!)), [
                  ('z-first', '/work/z-first.jsonl', 'startup'),
                  ('a-second', '/work/a-second.jsonl', 'clear'),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a chat\'s Claude in hc terminal t8, whose terminal holds session "s268-old", its transcript /work/s268-old.jsonl, at 1795827000000, as hooks labelled one before S268, followed by the server, its clock reading 1795827990941,',
        () {
          late Chat chat;
          late FakeTerminals terminals;
          late HcGateway gateway;
          late TranscriptService transcripts;

          setUpAll(() async {
            final core = await FakeHcCore.start();
            addTearDown(core.stop);
            terminals = FakeTerminals(core);
            chat = await chatInT8();
            terminals.records['t8'] = t8Of(chat, {
              'ruddr.session': 's268-old',
              'ruddr.transcript': '/work/s268-old.jsonl',
              'ruddr.source': 'startup',
              'ruddr.s.s268-old':
                  '{"path":"/work/s268-old.jsonl","source":"startup","at":1795827000000}',
            });
            core.terminals = terminals.records.values.toList();
            (gateway, transcripts) = await followed(
              core,
              chat,
              now: DateTime.fromMillisecondsSinceEpoch(1795827990941),
            );
          });

          group(
            'when its SessionStart hook runs under a Mac\'s PATH for session "s268-new", its transcript /work/s268-new.jsonl, after a /clear, and hc takes the labels it sets,',
            () {
              setUpAll(() async {
                hcTakes(
                  terminals,
                  await hookRunsOnAMac({
                    'session_id': 's268-new',
                    'transcript_path': '/work/s268-new.jsonl',
                    'cwd': '/work',
                    'hook_event_name': 'SessionStart',
                    'source': 'clear',
                  }),
                );
                await hcHolds(
                  gateway,
                  address: 't8',
                  shows: (t8) =>
                      t8.labels['ruddr.transcript'] == '/work/s268-new.jsonl',
                  what: 't8 labelled with the new transcript',
                );
              });

              test(
                'then the server labels t8 with the new session as its own.',
                () {
                  expect(
                    [
                      t8Labels(terminals)['ruddr.session'],
                      t8Labels(terminals)['ruddr.source'],
                    ],
                    ['s268-new', 'clear'],
                  );
                },
              );

              test(
                'then the chat\'s transcripts are the old session\'s, then the new one\'s.',
                () async {
                  expect(rowsOf(await transcripts.transcriptsOf(chat.id!)), [
                    ('s268-old', '/work/s268-old.jsonl', 'startup'),
                    ('s268-new', '/work/s268-new.jsonl', 'clear'),
                  ]);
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
