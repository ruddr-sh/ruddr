import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver;
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/session_files.dart';
import 'package:ruddr_server/src/transcripts/thread_routing.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/cut_reads.dart';
import 'support/fixtures.dart';

void main() {
  withServerpod(
    'Transcript discovery, pages and tails',
    (
      sessionBuilder,
      endpoints,
    ) {
      /// The address each chat's row names, as its record's projection
      /// gives it to the service (S170).
      final addresses = <int, String>{};

      /// A chat row whose Claude agent runs in [address].
      Future<Chat> chatIn(String address) async {
        final chat = await Chat.db.insertRow(
          sessionBuilder.build(),
          Chat(
            agentKind: AgentKind.claude,
            cwd: '/work/demo',
            createdAt: DateTime.utc(2026, 11, 7, 6),
          ),
        );
        addresses[chat.id!] = address;
        return chat;
      }

      /// The labels of [chat]'s terminal after the hook labelled [sessions],
      /// the last one current.
      Map<String, String> labelsOf(
        Chat chat,
        List<({String id, String path, String source, int at})> sessions,
      ) => {
        'app': 'ruddr',
        'ruddr.agent': 'claude',
        'ruddr.chat': '${chat.id}',
        if (sessions.isNotEmpty) ...{
          'ruddr.session': sessions.last.id,
          'ruddr.transcript': sessions.last.path,
          'ruddr.source': sessions.last.source,
        },
        for (final session in sessions)
          'ruddr.s.${session.id}': jsonEncode({
            'path': session.path,
            'source': session.source,
            'at': session.at,
          }),
      };

      /// A service following [core], with [chats] as this server's chats and
      /// [threads] as their threads; with [home], each session's file is the
      /// one Claude keeps it in there (S778).
      Future<TranscriptService> started(
        FakeHcCore core,
        List<Chat> chats, {
        TranscriptPager Function(TranscriptAdapter adapter)? pager,
        ThreadIndex? threads,
        String? home,
      }) async {
        final gateway = HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        );
        final byId = {for (final chat in chats) chat.id!: chat};
        final service = TranscriptService(
          gateway: gateway,
          withSession: <T>(action) => action(sessionBuilder.build()),
          chatOf: (id) => byId[id],
          addressOf: (id) => byId.containsKey(id) ? addresses[id] : null,
          pager: pager,
          files: home == null
              ? null
              : SessionFiles(
                  outside: OutsideSessions(homes: {AgentKind.claude: home}),
                ),
        )..threads = threads;
        service.start();
        gateway.start();
        addTearDown(() async {
          await service.close();
          await gateway.stop();
        });
        await until(() => gateway.connected);
        return service;
      }

      List<(String, String, String)> rowsOf(List<ChatTranscript> rows) => [
        for (final row in rows) (row.sessionId, row.path, row.source),
      ];

      test(
        'Given a chat\'s row that names its session\'s file in the folder "work", and its terminal, labelled with that file in a worktree\'s folder while no server ran, '
        'when a service follows hc, '
        'then the chat\'s threads are told that it moved there.',
        () async {
          const before = '/work/s-1.jsonl';
          const after = '/work-worktree/s-1.jsonl';
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          final chat = await chatIn('t1');
          await ChatTranscript.db.insertRow(
            sessionBuilder.build(),
            ChatTranscript(
              chatId: chat.id!,
              sessionId: 's-1',
              path: before,
              source: 'startup',
              at: DateTime.utc(2026, 12, 25, 14),
            ),
          );
          core.terminals = [
            terminalRecord(
              't1',
              labels: labelsOf(chat, [
                (
                  id: 's-1',
                  path: after,
                  source: 'startup',
                  at: DateTime.utc(2026, 12, 25, 14).millisecondsSinceEpoch,
                ),
              ]),
            ),
          ];
          final threads = _MovesHeard();
          final service = await started(core, [chat], threads: threads);
          await until(
            () async =>
                (await service.transcriptsOf(chat.id!)).single.path == after,
            what: 'its row on the file there',
          );

          expect(threads.moves, [
            (chatId: chat.id!, from: before, to: after),
          ]);
        },
      );

      group(
        'Given a chat\'s row of a session whose file was taken from the folder "work" to a worktree\'s since,',
        () {
          const session = '11111111-1004-4111-8111-111111111111';
          late String home;
          late FakeHcCore core;
          late Chat chat;

          setUp(() async {
            home = (await scratchFolder()).path;
            final file = File('$home/projects/-work-worktree/$session.jsonl');
            await file.create(recursive: true);
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            chat = await chatIn('t1');
            await ChatTranscript.db.insertRow(
              sessionBuilder.build(),
              ChatTranscript(
                chatId: chat.id!,
                sessionId: session,
                path: '$home/projects/-work/$session.jsonl',
                source: 'startup',
                at: DateTime.utc(2026, 12, 30, 13),
              ),
            );
          });

          group(
            'when its transcripts are read as the server stops, and by the next server,',
            () {
              late Object? ended;
              late List<ChatTranscript> next;

              setUp(() async {
                final stopping = await started(core, [chat], home: home);
                ended = await withReadsCut(
                  () => stopping
                      .transcriptsOf(chat.id!)
                      .then<Object?>(
                        (rows) => rows,
                        onError: (Object error) => error,
                      ),
                );
                final server = await started(core, [chat], home: home);
                next = await server.transcriptsOf(chat.id!);
              });

              test('then the first read ends as no more is read.', () {
                expect(ended, isA<ReadsOver>());
              });

              test('then the next names its file in the worktree\'s.', () {
                expect(rowsOf(next), [
                  (
                    session,
                    '$home/projects/-work-worktree/$session.jsonl',
                    'startup',
                  ),
                ]);
              });
            },
          );
        },
      );

      test(
        'Given a chat\'s rows of two sessions, both files taken from the folder "work" to a worktree\'s since, its agent on the second, '
        'when its page is read, '
        'then it shows what was said in both.',
        () async {
          const earlier = '11111111-7794-4111-8111-111111111111';
          const newest = '11111111-7795-4111-8111-111111111111';
          final home = (await scratchFolder()).path;
          final at = DateTime.utc(2026, 12, 25, 14);
          Future<void> said(String session, String words, String answer) async {
            final file = File('$home/projects/-work-worktree/$session.jsonl');
            await file.parent.create(recursive: true);
            await writeLines(file.path, [
              claudePrompt('$session-asked', words, at),
              claudeReply('$session-answer', answer, at, tokens: 20000),
              claudeTurnEnd('$session-end', at),
            ]);
          }

          await said(earlier, 'Shall the notes list the fixes?', 'Yes.');
          await said(newest, 'And the docs?', 'Those too.');
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          final chat = await chatIn('t1');
          for (final (index, session) in [earlier, newest].indexed) {
            await ChatTranscript.db.insertRow(
              sessionBuilder.build(),
              ChatTranscript(
                chatId: chat.id!,
                sessionId: session,
                path: '$home/projects/-work/$session.jsonl',
                source: index == 0 ? 'startup' : 'clear',
                at: at.add(Duration(hours: index)),
              ),
            );
          }
          final service = await started(core, [chat], home: home);

          final page = await service.page(chat.id!);

          expect(
            [
              for (final item in page.items)
                if (item.kind == ChatItemKind.userText ||
                    item.kind == ChatItemKind.assistantText)
                  item.text,
            ],
            [
              'Shall the notes list the fixes?',
              'Yes.',
              'And the docs?',
              'Those too.',
            ],
          );
        },
      );

      group(
        'Given a service synced with a chat whose Claude terminal labelled its startup session,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late TranscriptService service;
          final startup = (
            id: 's-1',
            path: '/home/me/.claude/projects/demo/s-1.jsonl',
            source: 'startup',
            at: 1794034700000,
          );

          setUp(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            chat = await chatIn('t1');
            core.terminals = [
              terminalRecord('t1', labels: labelsOf(chat, [startup])),
            ];
            service = await started(core, [chat]);
          });

          test(
            'when the chat transcripts are read, '
            'then the chat\'s one transcript is that session\'s.',
            () async {
              final rows = await service.transcriptsOf(chat.id!);

              expect(rowsOf(rows), [
                ('s-1', '/home/me/.claude/projects/demo/s-1.jsonl', 'startup'),
              ]);
            },
          );

          group(
            'when the agent compacts, so the hook relabels the same session, and /clear labels a new one,',
            () {
              late List<ChatTranscript> afterCompact;
              late List<ChatTranscript> afterClear;

              setUp(() async {
                await service.transcriptsOf(chat.id!);
                final compact = (
                  id: 's-1',
                  path: startup.path,
                  source: 'compact',
                  at: 1794034750000,
                );
                final labels = labelsOf(chat, [compact]);
                core.push(
                  event(++core.seq, 'labels', 't1', {'labels': labels}),
                );
                await hcHolds(
                  service.gateway,
                  address: 't1',
                  shows: (terminal) =>
                      terminal.labels['ruddr.source'] == 'compact',
                );
                afterCompact = await service.transcriptsOf(chat.id!);
                final cleared = (
                  id: 's-2',
                  path: '/home/me/.claude/projects/demo/s-2.jsonl',
                  source: 'clear',
                  at: 1794034760000,
                );
                core.push(
                  event(++core.seq, 'labels', 't1', {
                    'labels': labelsOf(chat, [compact, cleared]),
                  }),
                );
                await hcHolds(
                  service.gateway,
                  address: 't1',
                  shows: (terminal) =>
                      terminal.labels['ruddr.source'] == 'clear',
                );
                afterClear = await service.transcriptsOf(chat.id!);
              });

              test(
                'then the compaction keeps one transcript, now marked compact.',
                () {
                  expect(rowsOf(afterCompact), [
                    (
                      's-1',
                      '/home/me/.claude/projects/demo/s-1.jsonl',
                      'compact',
                    ),
                  ]);
                },
              );

              test('then /clear adds the new session after it.', () {
                expect(rowsOf(afterClear), [
                  (
                    's-1',
                    '/home/me/.claude/projects/demo/s-1.jsonl',
                    'compact',
                  ),
                  ('s-2', '/home/me/.claude/projects/demo/s-2.jsonl', 'clear'),
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a newly connected service and a chat with a recorded startup session and a /clear labelled while the server was away,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late TranscriptService service;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            chat = await chatIn('t2');
            await ChatTranscript.db.insertRow(
              sessionBuilder.build(),
              ChatTranscript(
                chatId: chat.id!,
                sessionId: 's-1',
                path: '/home/me/s-1.jsonl',
                source: 'startup',
                at: DateTime.fromMillisecondsSinceEpoch(
                  1794034700000,
                  isUtc: true,
                ),
              ),
            );
            core.terminals = [
              terminalRecord(
                't2',
                labels: labelsOf(chat, [
                  (
                    id: 's-1',
                    path: '/home/me/s-1.jsonl',
                    source: 'startup',
                    at: 1794034700000,
                  ),
                  (
                    id: 's-3',
                    path: '/home/me/s-3.jsonl',
                    source: 'clear',
                    at: 1794034800000,
                  ),
                ]),
              ),
            ];
            service = await started(core, [chat]);
          });

          test(
            'when the discovered transcripts are read, '
            'then it finds the /clear\'s transcript after the recorded one.',
            () async {
              final rows = await service.transcriptsOf(chat.id!);

              expect(rowsOf(rows), [
                ('s-1', '/home/me/s-1.jsonl', 'startup'),
                ('s-3', '/home/me/s-3.jsonl', 'clear'),
              ]);
            },
          );
        },
      );

      group(
        'Given a chat whose agent wrote the main probe transcript and later cleared into a second, and a pager of pages of at least one item,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late TranscriptService service;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            final folder = (await scratchFolder()).path;
            await File(fixture('claude/main.jsonl')).copy('$folder/s-1.jsonl');
            await File(
              fixture('claude/cleared.jsonl'),
            ).copy('$folder/s-2.jsonl');
            chat = await chatIn('t3');
            core.terminals = [
              terminalRecord(
                't3',
                labels: labelsOf(chat, [
                  (
                    id: 's-1',
                    path: '$folder/s-1.jsonl',
                    source: 'compact',
                    at: 1794034700000,
                  ),
                  (
                    id: 's-2',
                    path: '$folder/s-2.jsonl',
                    source: 'clear',
                    at: 1794034800000,
                  ),
                ]),
              ),
            ];
            service = await started(
              core,
              [chat],
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, minItems: 1),
            );
            await service.transcriptsOf(chat.id!);
          });

          group('when its newest page and the page before it are read,', () {
            late ChatPage newest;
            late ChatPage older;

            setUpAll(() async {
              newest = await service.page(chat.id!);
              older = await service.page(chat.id!, before: newest.before);
            });

            test('then the newest page holds the cleared transcript.', () {
              expect(
                [for (final item in newest.items) item.text],
                ['Reply with one word: cleared.', 'cleared.'],
              );
            });

            test(
              'then the page before it holds the main transcript, and reaches the chat\'s start.',
              () {
                expect(
                  [for (final item in older.items) item.id],
                  [
                    for (final item in itemsOf(
                      entriesOf(const ClaudeAdapter(), 'claude/main.jsonl'),
                    ))
                      item.id,
                  ],
                );
                expect(older.before, isNull);
              },
            );
          });

          test(
            'when a page is asked for with a cursor this server did not make, '
            'then it is refused as malformed.',
            () async {
              await expectLater(
                service.page(chat.id!, before: '999999:12'),
                throwsA(isA<FormatException>()),
              );
            },
          );
        },
      );

      group(
        'Given a chat whose live agent writes the main probe transcript,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late TranscriptService service;
          late String folder;
          late Map<String, String> labels;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            folder = (await scratchFolder()).path;
            final lines = fixtureLines('claude/main.jsonl');
            await writeLines(
              '$folder/s-1.jsonl',
              lines.take(lines.length ~/ 2),
            );
            chat = await chatIn('t4');
            labels = labelsOf(chat, [
              (
                id: 's-1',
                path: '$folder/s-1.jsonl',
                source: 'startup',
                at: 1794034700000,
              ),
            ]);
            core.terminals = [terminalRecord('t4', labels: labels)];
            service = await started(core, [chat]);
          });

          group(
            'when its tail is followed while the agent writes the rest, clears into a new transcript and its terminal is removed,',
            () {
              late List<TailEvent> events;
              late bool closed;
              late int turnsLeft;

              setUpAll(() async {
                final tail = (await service.follow(chat.id!))!;
                events = [];
                closed = false;
                tail.events.listen(events.add, onDone: () => closed = true);
                final rest = fixtureLines(
                  'claude/main.jsonl',
                ).skip(fixtureLines('claude/main.jsonl').length ~/ 2).toList();
                turnsLeft = [
                  for (final line in rest) const ClaudeAdapter().parse(line),
                ].whereType<TurnFinished>().length;
                await appendLines('$folder/s-1.jsonl', rest);
                await until(
                  () =>
                      events.whereType<TailTurnFinished>().length == turnsLeft,
                );
                final relabelled = next<HcChanged>(
                  service.gateway,
                  (change) => change.type == 'labels',
                );
                core.push(
                  event(++core.seq, 'labels', 't4', {
                    'labels': labelsOf(chat, [
                      (
                        id: 's-1',
                        path: '$folder/s-1.jsonl',
                        source: 'startup',
                        at: 1794034700000,
                      ),
                      (
                        id: 's-2',
                        path: '$folder/s-2.jsonl',
                        source: 'clear',
                        at: 1794034800000,
                      ),
                    ]),
                  }),
                );
                await relabelled;
                await until(() => events.whereType<TailSwitched>().isNotEmpty);
                await File(
                  fixture('claude/cleared.jsonl'),
                ).copy('$folder/s-2.jsonl');
                await until(
                  () =>
                      events.whereType<TailTurnFinished>().length ==
                      turnsLeft + 1,
                );
                core.push(event(++core.seq, 'removed', 't4'));
                await until(() => closed);
              });

              test(
                'then it tells the rest of the first transcript followed by the switch and the new one.',
                () {
                  expect(
                    [
                      for (final event in events)
                        switch (event) {
                          TailSwitched(:final key) => 'switched to $key',
                          TailTurnFinished() => 'turn',
                          _ => null,
                        },
                    ].nonNulls,
                    [
                      for (var i = 0; i < turnsLeft; i++) 'turn',
                      'switched to s-2',
                      'turn',
                    ],
                  );
                },
              );

              test('then its last item is the new transcript\'s reply.', () {
                expect(
                  [
                    for (final event in events)
                      if (event is TailItems) ...event.items,
                  ].last.text,
                  'cleared.',
                );
              });

              test('then the tail ends with the agent\'s terminal.', () {
                expect(closed, isTrue);
              });
            },
          );
        },
      );

      group(
        'Given a chat whose live agent writes the main probe transcript, and its tail,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late String folder;
          late List<TailEvent> events;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            folder = (await scratchFolder()).path;
            await File(fixture('claude/main.jsonl')).copy('$folder/s-1.jsonl');
            chat = await chatIn('t6');
            core.terminals = [
              terminalRecord(
                't6',
                labels: labelsOf(chat, [
                  (
                    id: 's-1',
                    path: '$folder/s-1.jsonl',
                    source: 'startup',
                    at: 1794034700000,
                  ),
                ]),
              ),
            ];
            final service = await started(core, [chat]);
            final tail = (await service.follow(chat.id!))!;
            events = [];
            final subscription = tail.events.listen(events.add);
            addTearDown(subscription.cancel);
          });

          test(
            'when the core restarts with the terminal labelled with a /clear made while the server was away, '
            'then the tail switches to the new transcript.',
            () async {
              await core.restart(
                seq: 0,
                terminals: [
                  terminalRecord(
                    't6',
                    labels: labelsOf(chat, [
                      (
                        id: 's-1',
                        path: '$folder/s-1.jsonl',
                        source: 'startup',
                        at: 1794034700000,
                      ),
                      (
                        id: 's-2',
                        path: '$folder/s-2.jsonl',
                        source: 'clear',
                        at: 1794034800000,
                      ),
                    ]),
                  ),
                ],
              );
              await until(() => events.whereType<TailSwitched>().isNotEmpty);

              expect(
                [
                  for (final event in events.whereType<TailSwitched>())
                    (event.key, event.path),
                ],
                [('s-2', '$folder/s-2.jsonl')],
              );
            },
          );
        },
      );

      group(
        'Given a three-transcript chat with an older-page cursor captured before a resume,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late TranscriptService service;
          late String folder;
          late ChatPage newest;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            folder = (await scratchFolder()).path;
            await writeLines('$folder/old.jsonl', [
              jsonEncode({
                'type': 'user',
                'uuid': 'old-item',
                'message': {'content': 'Older'},
              }),
            ]);
            await writeLines('$folder/middle.jsonl', [
              jsonEncode({
                'type': 'user',
                'uuid': 'middle-item',
                'message': {'content': 'Middle'},
              }),
            ]);
            await writeLines('$folder/new.jsonl', [
              jsonEncode({
                'type': 'user',
                'uuid': 'new-item',
                'message': {'content': 'Newer'},
              }),
            ]);
            chat = await chatIn('t8');
            core.terminals = [
              terminalRecord(
                't8',
                labels: labelsOf(chat, [
                  (
                    id: 'old',
                    path: '$folder/old.jsonl',
                    source: 'startup',
                    at: 1000,
                  ),
                  (
                    id: 'middle',
                    path: '$folder/middle.jsonl',
                    source: 'clear',
                    at: 2000,
                  ),
                  (
                    id: 'new',
                    path: '$folder/new.jsonl',
                    source: 'clear',
                    at: 3000,
                  ),
                ]),
              ),
            ];
            service = await started(
              core,
              [chat],
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, minItems: 1),
            );
            await service.transcriptsOf(chat.id!);
            newest = await service.page(chat.id!);
          });

          group(
            'when resuming the older transcript retimestamps its label before paging continues,',
            () {
              late List<String> ids;

              setUpAll(() async {
                core.push(
                  event(++core.seq, 'labels', 't8', {
                    'labels': labelsOf(chat, [
                      (
                        id: 'middle',
                        path: '$folder/middle.jsonl',
                        source: 'clear',
                        at: 2000,
                      ),
                      (
                        id: 'new',
                        path: '$folder/new.jsonl',
                        source: 'clear',
                        at: 3000,
                      ),
                      (
                        id: 'old',
                        path: '$folder/old.jsonl',
                        source: 'resume',
                        at: 4000,
                      ),
                    ]),
                  }),
                );
                await hcHolds(
                  service.gateway,
                  address: 't8',
                  shows: (terminal) =>
                      terminal.labels['ruddr.session'] == 'old',
                );
                await service.transcriptsOf(chat.id!);
                final pages = <ChatPage>[newest];
                while (pages.last.before != null && pages.length < 4) {
                  pages.add(
                    await service.page(chat.id!, before: pages.last.before),
                  );
                }
                ids = [
                  for (final page in pages)
                    for (final item in page.items) item.id,
                ];
              });

              test(
                'then the remaining pages retain every original item exactly once.',
                () {
                  expect(ids, ['new-item', 'middle-item', 'old-item']);
                },
              );
            },
          );
        },
      );

      test(
        'Given a chat whose agent runs in "t4", '
        'when the server stops, and its tail is asked for after it, '
        'then there is none (S930).',
        () async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          final chat = await chatIn('t4');
          core.terminals = [terminalRecord('t4', labels: labelsOf(chat, []))];
          final service = await started(core, [chat]);
          await service.close();

          expect(await service.follow(chat.id!), isNull);
        },
      );

      group('Given a chat whose agent\'s terminal is gone,', () {
        late FakeHcCore core;
        late Chat chat;
        late TranscriptService service;

        setUpAll(() async {
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          chat = await chatIn('t5');
          service = await started(core, [chat]);
        });

        test(
          'when its tail is asked for, '
          'then there is none.',
          () async {
            expect(await service.follow(chat.id!), isNull);
          },
        );
      });

      /// The items [events] brought, in order.
      List<ChatItem> itemsIn(List<TailEvent> events) => [
        for (final event in events)
          if (event is TailItems) ...event.items,
      ];

      group(
        'Given a chat whose resumed agent\'s terminal has no transcript yet, '
        'its tail, '
        'and its session\'s transcript holding its earlier runs\' turns,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late String path;
          late List<String> lines;
          late ChatTail tail;
          late List<TailEvent> events;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            path = '${(await scratchFolder()).path}/s-1.jsonl';
            lines = fixtureLines('claude/main.jsonl');
            await writeLines(
              path,
              lines.take(
                lines.lastIndexWhere((l) => l.contains('"assistant"')),
              ),
            );
            chat = await chatIn('t9');
            core.terminals = [
              terminalRecord('t9', labels: labelsOf(chat, [])),
            ];
            final service = await started(core, [chat]);
            tail = (await service.follow(chat.id!))!;
            events = [];
            final subscription = tail.events.listen(events.add);
            addTearDown(subscription.cancel);
          });

          test(
            'when its agent labels that transcript as a resume and writes a '
            'line there, '
            'then only that new line comes, after the switch.',
            () async {
              core.push(
                event(++core.seq, 'labels', 't9', {
                  'labels': labelsOf(chat, [
                    (
                      id: 's-1',
                      path: path,
                      source: 'resume',
                      at: 1794034700000,
                    ),
                  ]),
                }),
              );
              await until(
                () => events.whereType<TailSwitched>().isNotEmpty,
                what: 'the switch to that transcript',
              );
              await appendLines(path, [
                lines[lines.lastIndexWhere((l) => l.contains('"assistant"'))],
              ]);
              await until(() => itemsIn(events).isNotEmpty);

              expect(events.first, isA<TailSwitched>());
              expect(
                [for (final item in itemsIn(events)) item.text],
                [
                  'after',
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat whose new agent\'s terminal has no transcript yet, '
        'its tail, '
        'and its first session\'s transcript holding its first turn already,',
        () {
          late FakeHcCore core;
          late Chat chat;
          late String path;
          late List<TailEvent> events;

          setUpAll(() async {
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            path = '${(await scratchFolder()).path}/s-1.jsonl';
            await File(fixture('claude/cleared.jsonl')).copy(path);
            chat = await chatIn('t10');
            core.terminals = [
              terminalRecord('t10', labels: labelsOf(chat, [])),
            ];
            final service = await started(core, [chat]);
            final tail = (await service.follow(chat.id!))!;
            events = [];
            final subscription = tail.events.listen(events.add);
            addTearDown(subscription.cancel);
          });

          test(
            'when its agent labels that transcript as its startup, '
            'then that turn\'s items come, after the switch.',
            () async {
              core.push(
                event(++core.seq, 'labels', 't10', {
                  'labels': labelsOf(chat, [
                    (
                      id: 's-1',
                      path: path,
                      source: 'startup',
                      at: 1794034700000,
                    ),
                  ]),
                }),
              );
              await until(
                () => events.whereType<TailTurnFinished>().isNotEmpty,
              );

              expect(events.first, isA<TailSwitched>());
              expect(
                [for (final item in itemsIn(events)) item.text],
                [
                  'Reply with one word: cleared.',
                  'cleared.',
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Chats' threads with no line in any transcript, which note each move of a
/// transcript they're told.
final class _MovesHeard implements ThreadIndex {
  final moves = <({int chatId, String from, String to})>[];

  @override
  TaggedThread? taggedOf(int chatId, int number) => null;

  @override
  List<ThreadSpan> spansOf(int chatId) => const [];

  @override
  Future<void> readOn(int chatId) async {}

  @override
  Future<void>? catchingUp(int chatId) => null;

  @override
  void transcriptMoved(
    int chatId, {
    required String from,
    required String to,
  }) => moves.add((chatId: chatId, from: from, to: to));
}
