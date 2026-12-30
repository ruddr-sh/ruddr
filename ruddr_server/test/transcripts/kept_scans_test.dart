import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/claude/claude_reads.dart' show BackgroundTasks;
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/codex/codex_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/entry.dart' show ItemEntry;
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/kept_scans.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/line_machine.dart';
import 'package:serverpod/serverpod.dart'
    show
        Column,
        Database,
        DatabaseResult,
        Expression,
        Include,
        LockBehavior,
        LockMode,
        QueryParameters,
        Session,
        TableRow,
        Transaction,
        TransactionFunction,
        TransactionSettings;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCronSet,
        claudePrompt,
        claudeReply,
        claudeSkillLoad,
        claudeTaskStarted,
        claudeTurnEnd,
        claudeWakeSet;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart';
import 'support/held_reads.dart';

/// What a record of the commands left running tells of an item a page
/// draws (S336): its marks, and its links.
typedef ItemLinks = ({
  String id,
  ({bool? noStep, String? waitsOn}) mark,
  bool leftOne,
  bool leftRunning,
  String? callOf,
  String? scriptEndOf,
  BackgroundCommand? polledBy,
});

/// Each transcript's scan across a restart (S354; startup.md, *It keeps
/// each transcript's scan too*): kept as it moves, whoever moved it, its
/// tail included, with where it stopped and the mark of the bytes before;
/// a start reads the transcript on from there, never from its first byte,
/// while the transcript still fits it, and finds what a whole read finds.
/// What's kept is ids, commands as the chat shows them, times and places:
/// never a message, a reply or a tool's output.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 6, 9, minute);

  /// Line [number] of S58's Codex probe rollout, counting from 1.
  String probeLine(int number) =>
      fixtureLines('codex/background_commands.jsonl')[number - 1];

  /// The probe's lines from [from] to [to], counting from 1.
  List<String> probeLines(int from, int to) =>
      fixtureLines('codex/background_commands.jsonl').sublist(from - 1, to);

  /// S360's Codex probe's lines from [from] to [to], counting from 1: its
  /// cell, started by its exec call, ran `sleep 20; echo finished` in
  /// session 93456 on past its yield, waited on three times.
  List<String> cellLines(int from, int to) =>
      fixtureLines('codex/cell_completed.jsonl').sublist(from - 1, to);

  /// The id of S360's probe's exec call, whose cell ran on.
  const cellCall = 'call_574c5c9a753b4a43a0205bf0add2bf62';

  /// What [ledger] holds, as it keeps it (CommandLedger.kept).
  Map<String, dynamic> heldBy(CommandLedger ledger) => ledger
      .kept(
        KeptScan(
          chatId: 0,
          path: '',
          reading: '',
          readTo: 0,
          mark: 0,
          commands: const [],
          at: at(0),
        ),
      )
      .toJson();

  /// What [ledger] tells of each item [lines] draw, in order, as a page
  /// asks it (S336): its marks, and its links.
  List<ItemLinks> linksOf(CommandLedger ledger, List<String> lines) => [
    for (final line in lines)
      if (const CodexAdapter().parse(line) case ItemEntry(
        :final item,
        :final after,
      ))
        for (final each in [item, ...after])
          (
            id: each.id,
            mark: (
              noStep: ledger.mark(each).noStep,
              waitsOn: ledger.mark(each).waitsOn,
            ),
            leftOne: ledger.leftOne(each.toolCallId ?? each.id),
            leftRunning: ledger.leftRunning(each.toolCallId ?? each.id),
            callOf: ledger.callOf(each.id),
            scriptEndOf: ledger.scriptEndOf(each.toolCallId ?? each.id),
            polledBy: ledger.polledBy(each.id),
          ),
  ];

  withServerpod(
    'A transcript\'s scan across a restart',
    (builder, _) {
      Future<T> withSession<T>(Future<T> Function(Session) action) =>
          action(builder.build());

      /// What a server keeps its transcripts' scans in, the database's,
      /// its log in [logs].
      KeptScans keepingIn(List<String> logs) => KeptScans(
        DatabaseScanKeeps(withSession),
        keepAfter: const Duration(milliseconds: 10),
        log: logs.add,
      );

      /// A new chat's row, of a [kind] agent: its id.
      Future<int> chatOf(AgentKind kind) async => (await Chat.db.insertRow(
        builder.build(),
        withState(
          Chat(agentKind: kind, cwd: '/scratch/s354', createdAt: at(0)),
          const AgentColumns(),
        ),
      )).id!;

      /// The scan kept of the transcript at [path], from the database.
      Future<KeptScan?> keptOf(String path) =>
          DatabaseScanKeeps(withSession).load(path);

      /// Each of [json]'s keys, but the class name it's encoded with.
      Set<String> keysOf(Map<String, dynamic> json) =>
          {...json.keys}..remove('__className__');

      group(
        'Given a Claude transcript where your "Plan three days in Porto." got the background task "Wait five minutes" started, the skill plan loaded and its agent\'s reply, '
        'and the transcript scanned to its end and kept as the server stopped,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/porto.jsonl';
            await writeLines(path, [
              claudePrompt('p1', 'Plan three days in Porto.', at(0)),
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                at(1),
                description: 'Wait five minutes',
              ),
              claudeTaskStarted('b1', at(1)),
              claudeSkillLoad(
                's1',
                at(2),
                folder: '/srv/ruddr/skills/plan',
                body: 'Plan in steps.',
              ),
              claudeReply(
                'r1',
                'Porto in three days: the Ribeira, the Livraria Lello and a '
                    'port cellar in Gaia. ${'Then the river, by boat. ' * 60}',
                at(3),
                tokens: 1000,
              ),
              claudeTurnEnd('e1', at(3)),
            ]);
            final keeping = keepingIn([]);
            await (BackgroundTasks(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
          });

          group(
            'when the server starts again and reads its background tasks and skills,',
            () {
              late CountedReads reads;
              late List<BackgroundCommand> running;
              late SkillsHeld skills;
              late List<BackgroundCommand> wholeRunning;
              late SkillsHeld wholeSkills;

              setUpAll(() async {
                reads = CountedReads(only: (read) => read == path);
                final reader = BackgroundTasks(path)
                  ..keepIn(keepingIn([]), chatId);
                (running, skills) = await reads.run(
                  () async => (
                    (await reader.left()).commands,
                    await reader.skillsHeld(),
                  ),
                );
                final whole = BackgroundTasks(path);
                wholeRunning = (await whole.left()).commands;
                wholeSkills = await whole.skillsHeld();
              });

              test(
                'then it reads exactly the mark window before where its scan stopped.',
                () {
                  final end = File(path).lengthSync();
                  expect(reads.ranges, [
                    (path: path, start: end - FileTail.checked, end: end),
                  ]);
                },
              );

              test(
                'then the task "Wait five minutes" runs since 09:01, and the skill plan is held.',
                () {
                  expect(
                    [running, skills.held.keys.toList()],
                    [
                      [
                        (
                          command: 'Wait five minutes',
                          code: false,
                          since: at(1),
                        ),
                      ],
                      ['/srv/ruddr/skills/plan'],
                    ],
                  );
                },
              );

              test(
                'then what it finds is what a whole read of the transcript finds.',
                () {
                  expect(
                    [running, skills.held, skills.told],
                    [wholeRunning, wholeSkills.held, wholeSkills.told],
                  );
                },
              );
            },
          );

          group('when its kept scan is read from the database,', () {
            late KeptScan kept;

            setUpAll(() async {
              kept = (await keptOf(path))!;
            });

            test(
              'then it holds where its scan stopped and its mark, the task\'s id, command, whether that is code (S426) and a subagent (S975) and time, and the skill\'s folder, hash and place alone.',
              () {
                expect(
                  [
                    keysOf(kept.toJson()),
                    for (final command in kept.commands)
                      keysOf(command.toJson()),
                    for (final skill in kept.skills!) keysOf(skill.toJson()),
                  ],
                  [
                    {
                      'id',
                      'chatId',
                      'path',
                      'reading',
                      'readTo',
                      'mark',
                      'commands',
                      'stopping',
                      'wakes',
                      'skills',
                      'told',
                      'place',
                      'ran',
                      'at',
                    },
                    {'task', 'command', 'code', 'since', 'subagent'},
                    {'skill', 'hash', 'at'},
                  ],
                );
              },
            );

            test(
              'then none of your words, its agent\'s reply or the task\'s output reaches it.',
              () {
                final encoded = jsonEncode(kept.toJson());
                expect(
                  [
                    'Plan three days in Porto',
                    'Porto in three days',
                    'Command running in background',
                  ].where(encoded.contains),
                  isEmpty,
                );
              },
            );
          });
        },
      );

      group(
        'Given the probe\'s rollout with `sleep 15; echo probe-done` left running (lines 1 to 28), scanned to its end and kept as the server stopped, '
        'and its CommandExecution written while the server was down (line 29),',
        () {
          late int chatId;
          late String path;
          late int readTo;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 28));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            readTo = await File(path).length();
            await appendLines(path, [probeLine(29)]);
          });

          group('when the server starts again and reads its commands,', () {
            late CountedReads reads;
            late List<BackgroundCommand> running;
            late List<ItemLinks> restored;
            late List<ItemLinks> whole;

            setUpAll(() async {
              reads = CountedReads(only: (read) => read == path);
              final reader = CodexCommands(path)..keepIn(keepingIn([]), chatId);
              running = await reads.run(
                () async => (await reader.left()).commands,
              );
              restored = linksOf((await reader.ledger())!, probeLines(1, 56));
              whole = linksOf(
                (await CodexCommands(path).ledger())!,
                probeLines(1, 56),
              );
            });

            test('then none runs.', () {
              expect(running, isEmpty);
            });

            test(
              'then it reads none of the rollout before where its scan stopped but the bytes its mark checks.',
              () {
                expect([
                  for (final range in reads.ranges)
                    if (range.start < readTo - FileTail.checked) range,
                ], isEmpty);
              },
            );

            test(
              'then its record marks the CommandExecution, which a step came before, and links each call and record, as a whole read\'s does.',
              () {
                expect(restored, whole);
              },
            );
          });
        },
      );

      test(
        'Given the probe\'s rollout with `sleep 15; echo probe-done` left running (lines 1 to 28), its scan kept, then its CommandExecution (line 29) scanned by a server that crashed before it kept that, '
        'when the server starts again and reads its commands, '
        'then none runs.',
        () async {
          final chatId = await chatOf(AgentKind.codex);
          final path = '${(await scratchFolder()).path}/rollout.jsonl';
          await writeLines(path, probeLines(1, 28));
          final keeping = keepingIn([]);
          await (CodexCommands(path)..keepIn(keeping, chatId)).left();
          await keeping.keepNow();
          await appendLines(path, [probeLine(29)]);
          final crashing = KeptScans(
            _Crashed(DatabaseScanKeeps(withSession)),
            keepAfter: const Duration(milliseconds: 10),
          );
          await (CodexCommands(path)..keepIn(crashing, chatId)).left();
          await crashing.keepNow();

          final after = CodexCommands(path)..keepIn(keepingIn([]), chatId);

          expect((await after.left()).commands, isEmpty);
        },
      );

      group(
        'Given the probe\'s rollout with `sleep 15; echo probe-done` left running (lines 1 to 28), '
        'and a live tail on its reader that read on to its CommandExecution alone (line 29), fewer bytes than a mark checks, while its reader read no more, '
        'and the server stopped,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 28));
            final keeping = keepingIn([]);
            final reader = CodexCommands(path)..keepIn(keeping, chatId);
            final tail = ChatTail(
              adapter: const CodexAdapter(),
              key: 'codex',
              path: path,
              ledgerOf: (_) => reader.ledger(),
            );
            addTearDown(tail.close);
            final events = tailEventsOf(tail);
            await tail.ready;
            await appendLines(path, [probeLine(29)]);
            await until(
              () => events.whereType<TailWrote>().isNotEmpty,
              what: 'the tail to read on to line 29',
            );
            await tail.caughtUp();
            await keeping.keepNow();
          });

          group('when its kept scan is read from the database,', () {
            late KeptScan kept;

            setUpAll(() async {
              kept = (await keptOf(path))!;
            });

            test(
              'then it stopped where the tail left it, at the rollout\'s end.',
              () {
                expect(kept.readTo, File(path).lengthSync());
              },
            );
          });

          group('when the server starts again and reads its commands,', () {
            late CountedReads reads;
            late List<BackgroundCommand> running;

            setUpAll(() async {
              reads = CountedReads(only: (read) => read == path);
              final reader = CodexCommands(path)..keepIn(keepingIn([]), chatId);
              running = await reads.run(
                () async => (await reader.left()).commands,
              );
            });

            test('then none runs.', () {
              expect(running, isEmpty);
            });

            test(
              'then it reads none of the rollout before where the tail left it but the bytes its mark checks.',
              () {
                final end = File(path).lengthSync();
                expect([
                  for (final range in reads.ranges)
                    if (range.start < end - FileTail.checked) range,
                ], isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given the probe\'s rollout with `sleep 15; echo probe-done` left running (lines 1 to 28), its scan kept as the server stopped, '
        'and the server started again, with a live tail on a reader that took that scan, the rollout read no further,',
        () {
          late String path;
          late KeptScans keeping;
          late List<KeptScan> written;
          late ChatTail tail;
          late List<TailEvent> events;

          setUp(() async {
            final chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 28));
            final before = keepingIn([]);
            await (CodexCommands(path)..keepIn(before, chatId)).left();
            await before.keepNow();
            written = [];
            keeping = KeptScans(
              _Written(DatabaseScanKeeps(withSession), written),
              keepAfter: const Duration(milliseconds: 10),
            );
            final reader = CodexCommands(path)..keepIn(keeping, chatId);
            tail = ChatTail(
              adapter: const CodexAdapter(),
              key: 'codex',
              path: path,
              ledgerOf: (_) => reader.ledger(),
            );
            addTearDown(tail.close);
            events = tailEventsOf(tail);
            await tail.ready;
          });

          test(
            'when the tail reads on to its CommandExecution (line 29), and the server stops, '
            'then its scan is kept where the tail left it, at the rollout\'s end, its command no longer running.',
            () async {
              await appendLines(path, [probeLine(29)]);
              await until(
                () => events.whereType<TailWrote>().isNotEmpty,
                what: 'the tail to read on to line 29',
              );
              await tail.caughtUp();
              await keeping.keepNow();
              final kept = (await keptOf(path))!;

              expect([kept.readTo, kept.open], [File(path).lengthSync(), {}]);
            },
          );

          test(
            'when the tail reads on to its CommandExecution (line 29), '
            'then its scan is kept where the tail left it, at the rollout\'s end, its command no longer running, with no stop.',
            () async {
              await appendLines(path, [probeLine(29)]);
              final end = File(path).lengthSync();
              await until(
                () => written.any((scan) => scan.readTo == end),
                what: 'its scan to be kept at the rollout\'s end',
              );
              final kept = (await keptOf(path))!;

              expect([kept.readTo, kept.open], [end, {}]);
            },
          );
        },
      );

      group(
        'Given a Codex rollout with count_txt still at work and a background command, whose scan was kept before subagents were recorded,',
        () {
          late int chatId;
          late String path;

          setUp(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(
              path,
              fixtureLines('codex/subagents.jsonl').take(27),
            );
            final keeping = keepingIn([]);
            final before = CodexCommands(path)..keepIn(keeping, chatId);
            await before.left();
            final scan = before.kept()!;
            await keeping.keepNow();
            await DatabaseScanKeeps(withSession).keep([
              scan.copyWith(
                reading: 'codex 1',
                commands: [
                  for (final command in scan.commands)
                    if (command.subagent != true) command,
                ],
              ),
            ]);
          });

          test(
            'when the upgraded server reads the rollout, '
            'then count_txt and the background command are both listed.',
            () async {
              final reader = CodexCommands(path)..keepIn(keepingIn([]), chatId);
              final running = (await reader.left()).runs;

              expect(
                running.map((run) => (run.kind, run.id)),
                unorderedEquals([
                  (
                    BackgroundRunKind.subagent,
                    '01a2c2fc-26ee-77a2-9321-0b2ab2bf6ba3',
                  ),
                  (BackgroundRunKind.command, '45693'),
                ]),
              );
            },
          );
        },
      );

      /// The scan of the transcript at [path], chat [chatId]'s, read to
      /// [readTo], the skill at [skill] held.
      KeptScan scanOf(
        int chatId,
        String path, {
        required int readTo,
        String? skill,
      }) => KeptScan(
        chatId: chatId,
        path: path,
        reading: 'claude 1',
        readTo: readTo,
        mark: readTo,
        commands: const [],
        skills: skill == null
            ? null
            : [ScannedSkill(skill: skill, hash: 'h1', at: 1)],
        at: at(1),
      );

      group(
        'Given the scans of 40 transcripts of a Claude chat and of one of a chat deleted, its row kept as its id\'s alone,',
        () {
          late String folder;
          late List<KeptScan> scans;

          setUpAll(() async {
            folder = '/srv/${DateTime.now().microsecondsSinceEpoch}';
            final chatId = await chatOf(AgentKind.claude);
            final deleted = await chatOf(AgentKind.claude);
            final session = builder.build();
            final row = (await Chat.db.findById(session, deleted))!;
            await Chat.db.updateRow(session, row.copyWith(deletedAt: at(1)));
            scans = [
              for (var n = 1; n <= 40; n++)
                scanOf(chatId, '$folder/$n.jsonl', readTo: n * 100),
              scanOf(deleted, '$folder/deleted.jsonl', readTo: 100),
            ];
          });

          group('when they are kept together,', () {
            late _Writes writes;
            late Map<String, int> kept;

            setUpAll(() async {
              writes = _Writes();
              await DatabaseScanKeeps(
                <T>(action) => action(writes.counting(builder.build())),
              ).keep(scans);
              kept = {
                for (final row in await KeptScan.db.find(
                  builder.build(),
                  where: (t) => t.path.like('$folder/%'),
                ))
                  row.path: row.readTo,
              };
            });

            test('then the database is asked for one write.', () {
              expect(writes.count, 1);
            });

            test(
              'then each of the 40 is kept where it stopped, and the deleted chat\'s isn\'t.',
              () {
                expect(kept, {
                  for (var n = 1; n <= 40; n++) '$folder/$n.jsonl': n * 100,
                });
              },
            );
          });
        },
      );

      group(
        'Given a transcript\'s scan kept at byte 100, the skill plan held,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '/srv/${DateTime.now().microsecondsSinceEpoch}.jsonl';
            await DatabaseScanKeeps(withSession).keep([
              scanOf(chatId, path, readTo: 100, skill: '/srv/skills/plan'),
            ]);
          });

          group('when it is kept again at byte 200, no skill held,', () {
            late List<KeptScan> rows;

            setUpAll(() async {
              await DatabaseScanKeeps(
                withSession,
              ).keep([scanOf(chatId, path, readTo: 200)]);
              rows = await KeptScan.db.find(
                builder.build(),
                where: (t) => t.path.equals(path),
              );
            });

            test('then it has one row, at byte 200 with no skill.', () {
              expect(
                [for (final row in rows) (row.readTo, row.mark, row.skills)],
                [(200, 200, null)],
              );
            });
          });
        },
      );

      group(
        'Given a Codex chat deleted, its row kept as its id\'s alone, and its rollout with `sleep 15; echo probe-done` left running (lines 1 to 28),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            final session = builder.build();
            final chat = (await Chat.db.findById(session, chatId))!;
            await Chat.db.updateRow(session, chat.copyWith(deletedAt: at(1)));
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 28));
          });

          group(
            'when a reader its scan was kept in reads it, and the server stops,',
            () {
              late KeptScan? kept;

              setUpAll(() async {
                final keeping = keepingIn([]);
                await (CodexCommands(path)..keepIn(keeping, chatId)).left();
                await keeping.keepNow();
                kept = await keptOf(path);
              });

              test('then the database keeps no scan of it.', () {
                expect(kept, isNull);
              });
            },
          );
        },
      );

      group(
        'Given a Claude transcript where the task "Wait five minutes" runs and its agent replied, scanned to its end and kept as the server stopped, '
        'then written anew while the server was down, shorter, the task "Wait one minute" alone in it,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/tasks.jsonl';
            await writeLines(path, [
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                at(1),
                description: 'Wait five minutes',
              ),
              claudeTaskStarted('b1', at(1)),
              claudeReply('r1', 'Waiting on it.', at(2), tokens: 1000),
              claudeTurnEnd('e1', at(2)),
            ]);
            final keeping = keepingIn([]);
            await (BackgroundTasks(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await writeLines(path, [
              claudeBackgroundCall(
                'b2',
                'sleep 60',
                at(5),
                description: 'Wait one minute',
              ),
              claudeTaskStarted('b2', at(5)),
            ]);
          });

          group('when the server starts again and reads its background tasks,', () {
            final logs = <String>[];
            late List<BackgroundCommand> running;

            setUpAll(() async {
              running = (await (BackgroundTasks(
                path,
              )..keepIn(keepingIn(logs), chatId)).left()).commands;
            });

            test(
              'then the task "Wait one minute" alone runs, as a whole read finds.',
              () {
                expect(running, [
                  (command: 'Wait one minute', code: false, since: at(5)),
                ]);
              },
            );

            test(
              'then it says it reads the transcript whole, as shorter than where its kept scan stopped.',
              () {
                expect(
                  logs,
                  contains(
                    'reading $path whole: shorter than where its kept scan stopped',
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude transcript where the task "Wait five minutes" runs, scanned to its end and kept as the server stopped, '
        'then written anew while the server was down, as long, the task "Wait nine minutes" in its place,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/tasks.jsonl';
            List<String> waiting(String description) => [
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                at(1),
                description: description,
              ),
              claudeTaskStarted('b1', at(1)),
              claudeTurnEnd('e1', at(1)),
            ];
            await writeLines(path, waiting('Wait five minutes'));
            final keeping = keepingIn([]);
            await (BackgroundTasks(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await writeLines(path, waiting('Wait nine minutes'));
          });

          group('when the server starts again and reads its background tasks,', () {
            final logs = <String>[];
            late List<BackgroundCommand> running;

            setUpAll(() async {
              running = (await (BackgroundTasks(
                path,
              )..keepIn(keepingIn(logs), chatId)).left()).commands;
            });

            test(
              'then the task "Wait nine minutes" alone runs, as a whole read finds.',
              () {
                expect(running, [
                  (command: 'Wait nine minutes', code: false, since: at(1)),
                ]);
              },
            );

            test(
              'then it says it reads the transcript whole, as rewritten before where its kept scan stopped.',
              () {
                expect(
                  logs,
                  contains(
                    'reading $path whole: rewritten before where its kept scan stopped',
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude transcript where its agent set a wake due at 9:10 and the cron "bf38a3fb" at 9:01, scanned to its end and kept as the server stopped, '
        'and its turn\'s end written while the server was down,',
        () {
          late int chatId;
          late String path;
          late int readTo;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/wakes.jsonl';
            await writeLines(path, [
              claudePrompt('u1', 'Check back at 9:10.', at(1)),
              claudeWakeSet('w1', at(10), at(1)),
              claudeCronSet('c1', 'bf38a3fb', at(1)),
            ]);
            final keeping = keepingIn([]);
            await (BackgroundTasks(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            readTo = await File(path).length();
            await appendLines(path, [claudeTurnEnd('e1', at(2))]);
          });

          group(
            'when the server starts again and reads what its agent left running,',
            () {
              late CountedReads reads;
              late List<PendingWake> wakes;

              setUpAll(() async {
                reads = CountedReads(only: (read) => read == path);
                final reader = BackgroundTasks(path)
                  ..keepIn(keepingIn([]), chatId);
                wakes = (await reads.run(reader.left)).wakes;
              });

              test(
                'then its wake due at 9:10 and its cron "bf38a3fb" are pending, each set at 9:01.',
                () {
                  expect(wakes, [
                    (cron: null, due: at(10), since: at(1)),
                    (cron: 'bf38a3fb', due: null, since: at(1)),
                  ]);
                },
              );

              test(
                'then it reads none of the transcript before where its scan stopped but the bytes its mark checks.',
                () {
                  expect([
                    for (final range in reads.ranges)
                      if (range.start < readTo - FileTail.checked) range,
                  ], isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude transcript where no task runs, and a scan of it kept by an older reading of Claude\'s, "claude 0", where the task "Wait five minutes" runs,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/tasks.jsonl';
            await writeLines(path, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeTurnEnd('e1', at(0)),
            ]);
            final bytes = await File(path).readAsBytes();
            await DatabaseScanKeeps(withSession).keep([
              KeptScan(
                chatId: chatId,
                path: path,
                reading: 'claude 0',
                readTo: bytes.length,
                mark: FileTail.markOf(
                  bytes.sublist(
                    bytes.length > FileTail.checked
                        ? bytes.length - FileTail.checked
                        : 0,
                  ),
                ),
                commands: [
                  ScannedCommand(
                    task: 'task-b1',
                    command: 'Wait five minutes',
                    since: at(1),
                  ),
                ],
                at: at(2),
              ),
            ]);
          });

          group(
            'when the server starts again and reads its background tasks,',
            () {
              final logs = <String>[];
              late List<BackgroundCommand> running;

              setUpAll(() async {
                running = (await (BackgroundTasks(
                  path,
                )..keepIn(keepingIn(logs), chatId)).left()).commands;
              });

              test('then none runs, as a whole read finds.', () {
                expect(running, isEmpty);
              });

              test(
                'then it says it reads the transcript whole, as kept by another reading.',
                () {
                  expect(
                    logs,
                    contains(
                      'reading $path whole: kept by another reading, claude 0',
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude transcript to a wake it set with ScheduleWakeup due at 9:40, and a scan of it kept there by the reading before S452\'s, "claude 1", which read no wakes,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/wake.jsonl';
            await writeLines(path, [
              claudePrompt('p1', 'Check back at 9:40.', at(0)),
              claudeWakeSet('w1', at(40), at(1)),
            ]);
            final bytes = await File(path).readAsBytes();
            await DatabaseScanKeeps(withSession).keep([
              KeptScan(
                chatId: chatId,
                path: path,
                reading: 'claude 1',
                readTo: bytes.length,
                mark: FileTail.markOf(
                  bytes.sublist(
                    bytes.length > FileTail.checked
                        ? bytes.length - FileTail.checked
                        : 0,
                  ),
                ),
                commands: const [],
                at: at(2),
              ),
            ]);
          });

          group(
            'when its turn\'s end is written, and the server starts again and reads what its agent left running,',
            () {
              final logs = <String>[];
              late LeftRunning left;

              setUpAll(() async {
                await appendLines(path, [claudeTurnEnd('e1', at(3))]);
                left = await (BackgroundTasks(
                  path,
                )..keepIn(keepingIn(logs), chatId)).left();
              });

              test('then its wake is pending, as a whole read finds.', () {
                expect(left.wakes, [(cron: null, due: at(40), since: at(1))]);
              });

              test(
                'then it says it reads the transcript whole, as kept by another reading.',
                () {
                  expect(
                    logs,
                    contains(
                      'reading $path whole: kept by another reading, claude 1',
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude transcript to the Bash call "Wait five minutes" run in the background, scanned to its end and kept as the server stopped, '
        'and its result naming its task written while the server was down,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/tasks.jsonl';
            await writeLines(path, [
              claudePrompt('p1', 'Wait for the build.', at(0)),
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                at(1),
                description: 'Wait five minutes',
              ),
            ]);
            final keeping = keepingIn([]);
            await (BackgroundTasks(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await appendLines(path, [claudeTaskStarted('b1', at(1))]);
          });

          group(
            'when the server starts again and reads its background tasks,',
            () {
              late List<BackgroundCommand> running;

              setUpAll(() async {
                running = (await (BackgroundTasks(
                  path,
                )..keepIn(keepingIn([]), chatId)).left()).commands;
              });

              test(
                'then the task "Wait five minutes" runs since 09:01, as a whole read finds.',
                () {
                  expect(running, [
                    (command: 'Wait five minutes', code: false, since: at(1)),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S39b\'s probe transcript to Claude\'s TaskStop of its task bmyj0p2i8 (claude/task_stop.jsonl, lines 1 to 109), scanned to its end and kept as the server stopped, '
        'and the stop\'s result written while the server was down (lines 110 to 119),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            final probe = fixtureLines('claude/task_stop.jsonl');
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/task_stop.jsonl';
            await writeLines(path, probe.sublist(0, 109));
            final keeping = keepingIn([]);
            await (BackgroundTasks(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await appendLines(path, probe.sublist(109));
          });

          group(
            'when the server starts again and reads its background tasks,',
            () {
              late List<BackgroundCommand> running;

              setUpAll(() async {
                running = (await (BackgroundTasks(
                  path,
                )..keepIn(keepingIn([]), chatId)).left()).commands;
              });

              test('then none runs, as a whole read finds.', () {
                expect(running, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a Claude transcript where the skill plan was loaded and the server\'s note told its session plan changed, scanned to its end and kept as the server stopped, '
        'and plan loaded again, its body changed, written while the server was down,',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/skills.jsonl';
            await writeLines(path, [
              claudeSkillLoad(
                's1',
                at(1),
                folder: '/srv/ruddr/skills/plan',
                body: 'Plan in steps.',
              ),
              claudePrompt(
                'n1',
                typedNote([TaughtSkills.changedLine('ruddr:plan')]),
                at(2),
              ),
            ]);
            final keeping = keepingIn([]);
            await (BackgroundTasks(
              path,
            )..keepIn(keeping, chatId)).skillsHeld();
            await keeping.keepNow();
            await appendLines(path, [
              claudeSkillLoad(
                's2',
                at(3),
                folder: '/srv/ruddr/skills/plan',
                body: 'Plan in short steps.',
              ),
            ]);
          });

          group('when the server starts again and reads its skills,', () {
            late SkillsHeld skills;
            late SkillsHeld wholeSkills;

            setUpAll(() async {
              skills = await (BackgroundTasks(
                path,
              )..keepIn(keepingIn([]), chatId)).skillsHeld();
              wholeSkills = await BackgroundTasks(path).skillsHeld();
            });

            test(
              'then it holds plan\'s new body and was told plan changed, each at the place a whole read finds.',
              () {
                expect(
                  [skills.held, skills.told],
                  [
                    {
                      '/srv/ruddr/skills/plan': (
                        hash: TaughtSkills.hashOf('Plan in short steps.'),
                        at: wholeSkills.held['/srv/ruddr/skills/plan']!.at,
                      ),
                    },
                    wholeSkills.told,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given the probe\'s rollout to `sleep 10; echo waited`\'s exec call (lines 1 to 40), `sleep 15; echo probe-done` run and ended before it, scanned to its end and kept as the server stopped, '
        'and the rest written while the server was down: its output naming session 9292, its poll, its CommandExecution and its turn\'s end (lines 41 to 56),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 40));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).ledger();
            await keeping.keepNow();
            await appendLines(path, probeLines(41, 56));
          });

          group(
            'when the server starts again and reads its record of the commands left running,',
            () {
              late List<ItemLinks> restored;
              late List<ItemLinks> whole;

              setUpAll(() async {
                restored = linksOf(
                  (await (CodexCommands(
                    path,
                  )..keepIn(keepingIn([]), chatId)).ledger())!,
                  probeLines(1, 56),
                );
                whole = linksOf(
                  (await CodexCommands(path).ledger())!,
                  probeLines(1, 56),
                );
              });

              test(
                'then it marks each of the rollout\'s items, and links each call, poll and record, as a whole read\'s does.',
                () {
                  expect(restored, whole);
                },
              );

              test(
                'then it holds the poll of session 9292 waiting on `sleep 10; echo waited`, since its exec call at 21:06:49.',
                () {
                  expect(restored.map((link) => link.polledBy).nonNulls, [
                    (
                      command: 'sleep 10; echo waited',
                      code: true,
                      since: DateTime.parse('2026-11-10T21:06:49.846Z'),
                    ),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given the probe\'s rollout to `sleep 15; echo probe-done`\'s output (lines 1 to 20), its command left running, read by its reader, '
        'and a live tail on that reader, whose reads can be held,',
        () {
          late String path;
          late CodexCommands reader;
          late HeldReads tailReads;
          late List<TailEvent> events;

          setUpAll(() async {
            final chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 20));
            reader = CodexCommands(path)..keepIn(keepingIn([]), chatId);
            tailReads = HeldReads(path);
            final tail = tailReads.run(
              () => ChatTail(
                adapter: const CodexAdapter(),
                key: 'codex',
                path: path,
                ledgerOf: (_) => reader.ledger(),
              ),
            );
            addTearDown(tail.close);
            addTearDown(tailReads.release);
            events = tailEventsOf(tail);
            await tail.ready;
          });

          group(
            'when lines 21 to 29 are written, its reader\'s read of them comes first, and the tail takes them while that read waits,',
            () {
              late List<BackgroundCommand> running;
              late KeptScan kept;

              setUpAll(() async {
                // The tail's read waits until the reader's has read the
                // lines, so the tail never takes them before it (L378).
                tailReads.hold();
                await appendLines(path, probeLines(21, 29));
                final held = HeldReads(path)..holdNext();
                addTearDown(held.release);
                final read = held.run(
                  () async => (await reader.left()).commands,
                );
                await untilDone(
                  held.held,
                  'the reader\'s read of lines 21 to 29 to wait',
                );
                tailReads.release();
                await until(
                  () => events.whereType<TailWrote>().isNotEmpty,
                  what: 'the tail to take lines 21 to 29',
                );
                held.release();
                running = await untilDone(read, 'the reader\'s read to end');
                kept = reader.kept()!;
              });

              test('then none runs.', () {
                expect(running, isEmpty);
              });

              test('then its scan stops at the rollout\'s end.', () {
                expect(kept.readTo, File(path).lengthSync());
              });
            },
          );
        },
      );

      group(
        'Given the probe\'s rollout to its poll of session 9292 (lines 1 to 46), `sleep 10; echo waited` left running there, scanned to its end and kept as the server stopped, '
        'and its CommandExecution, the poll\'s output and its turn\'s end written while the server was down (lines 47 to 56),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 46));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).ledger();
            await keeping.keepNow();
            await appendLines(path, probeLines(47, 56));
          });

          group(
            'when the server starts again and reads its record of the commands left running,',
            () {
              late List<ItemLinks> restored;
              late List<ItemLinks> whole;

              setUpAll(() async {
                restored = linksOf(
                  (await (CodexCommands(
                    path,
                  )..keepIn(keepingIn([]), chatId)).ledger())!,
                  probeLines(1, 56),
                );
                whole = linksOf(
                  (await CodexCommands(path).ledger())!,
                  probeLines(1, 56),
                );
              });

              test(
                'then it marks each of the rollout\'s items, and links each call, poll and record, as a whole read\'s does.',
                () {
                  expect(restored, whole);
                },
              );
            },
          );
        },
      );

      group(
        'Given S360\'s probe to its second wait\'s output, its cell still running `sleep 20; echo finished` in session 93456 (codex/cell_completed.jsonl, lines 1 to 34), scanned to its end and kept as the server stopped, '
        'and its third wait, the command\'s CommandExecution, the wait\'s output `Script completed` and its turn\'s end written while the server was down (lines 35 to 49),',
        () {
          late int chatId;
          late String path;
          late int readTo;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, cellLines(1, 34));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            readTo = await File(path).length();
            await appendLines(path, cellLines(35, 49));
          });

          group('when its kept scan is read from the database,', () {
            late KeptScan kept;

            setUpAll(() async {
              kept = (await keptOf(path))!;
            });

            test(
              'then it holds where its scan stopped and its mark, the command\'s call, session, command, whether that is code (S426), time and place, and its links\' ids and places alone.',
              () {
                expect(
                  [
                    keysOf(kept.toJson()),
                    for (final command in kept.commands)
                      keysOf(command.toJson()),
                    for (final call in kept.calls!.values)
                      keysOf(call.toJson()),
                    for (final script in kept.cells!.values)
                      keysOf(script.toJson()),
                  ],
                  [
                    {
                      'id',
                      'chatId',
                      'path',
                      'reading',
                      'readTo',
                      'mark',
                      'commands',
                      'pending',
                      'open',
                      'calls',
                      'polls',
                      'cells',
                      'ended',
                      'scriptEnds',
                      'ran',
                      'at',
                    },
                    {
                      'call',
                      'task',
                      'command',
                      'code',
                      'since',
                      'callAt',
                      'passed',
                      'late',
                    },
                    {'commands', 'ranOn'},
                    {'command', 'polls'},
                  ],
                );
              },
            );

            test(
              'then none of your words, its agent\'s reply or the waits\' output reaches it.',
              () {
                final encoded = jsonEncode(kept.toJson());
                expect(
                  [
                    'Make exactly one `exec` call',
                    'poll its session until it exits',
                    'Wall time',
                  ].where(encoded.contains),
                  isEmpty,
                );
              },
            );
          });

          group('when the server starts again and reads its commands,', () {
            late CountedReads reads;
            late List<BackgroundCommand> running;
            late CommandLedger restored;
            late CommandLedger whole;

            setUpAll(() async {
              reads = CountedReads(only: (read) => read == path);
              final reader = CodexCommands(path)..keepIn(keepingIn([]), chatId);
              running = await reads.run(
                () async => (await reader.left()).commands,
              );
              restored = (await reader.ledger())!;
              whole = (await CodexCommands(path).ledger())!;
            });

            test('then none runs.', () {
              expect(running, isEmpty);
            });

            test(
              'then it reads none of the rollout before where its scan stopped but the bytes its mark checks.',
              () {
                expect([
                  for (final range in reads.ranges)
                    if (range.start < readTo - FileTail.checked) range,
                ], isEmpty);
              },
            );

            test(
              'then it marks each of the rollout\'s items, and links each call, wait and record, as a whole read\'s does.',
              () {
                expect(
                  linksOf(restored, cellLines(1, 49)),
                  linksOf(whole, cellLines(1, 49)),
                );
              },
            );

            test('then its record holds what a whole read\'s holds.', () {
              expect(heldBy(restored), heldBy(whole));
            });
          });
        },
      );

      group(
        'Given the probe\'s rollout to `sleep 10; echo waited` left running in session 9292, its exec call\'s output naming it (lines 1 to 41), scanned to its end and kept as a server before S426 kept it, its commands with no mark, '
        'and its poll of session 9292 written while the server was down (lines 42 to 45),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probeLines(1, 41));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            final keeps = DatabaseScanKeeps(withSession);
            final kept = (await keeps.load(path))!;
            await keeps.keep([
              kept.copyWith(
                commands: [
                  for (final command in kept.commands)
                    command.copyWith(code: null),
                ],
              ),
            ]);
            await appendLines(path, probeLines(42, 45));
          });

          group('when the server starts again and reads its commands,', () {
            final logs = <String>[];
            late List<BackgroundCommand> running;

            setUpAll(() async {
              running = (await (CodexCommands(
                path,
              )..keepIn(keepingIn(logs), chatId)).left()).commands;
            });

            test(
              'then `sleep 10; echo waited` runs since its exec call at 21:06:49, as code, as its call marks it (S426).',
              () {
                expect(running, [
                  (
                    command: 'sleep 10; echo waited',
                    code: true,
                    since: DateTime.parse('2026-11-10T21:06:49.846Z'),
                  ),
                ]);
              },
            );

            test(
              'then it reads its transcript whole, its scan kept before the mark of the command it holds running.',
              () {
                expect(
                  logs,
                  contains(
                    'reading $path whole: kept before the marks of the commands it holds running',
                  ),
                );
              },
            );
          });
        },
      );

      /// Each of [left]'s runs, by its id, its call and what it is, as one
      /// value to compare.
      List<(String?, String?, BackgroundRunKind, String?, String?, DateTime)>
      runsIn(LeftRunning left) => [
        for (final run in left.runs)
          (run.id, run.words, run.kind, run.agentType, run.model, run.since),
      ];

      group(
        'Given Claude\'s session with its subagent "Count the notes" and a command in the background, its turn waiting for "Read one note" (claude/subagents.jsonl, lines 1 to 53), scanned to its end and kept as the server stopped,',
        () {
          late int chatId;
          late String path;

          setUp(() async {
            chatId = await chatOf(AgentKind.claude);
            path = '${(await scratchFolder()).path}/session.jsonl';
            await writeLines(
              path,
              fixtureLines('claude/subagents.jsonl').take(53),
            );
            final keeping = keepingIn([]);
            await (BackgroundTasks(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
          });

          test(
            'when the server starts again and reads what runs, '
            'then it finds what a whole read finds, each subagent as it is (S975).',
            () async {
              final read = await (BackgroundTasks(
                path,
              )..keepIn(keepingIn([]), chatId)).left();

              expect(
                runsIn(read),
                runsIn(await BackgroundTasks(path).left()),
              );
            },
          );

          test(
            'when the server starts again and reads what it ran, '
            'then it finds what a whole read finds, each end, its tokens and its time, and each command\'s file (S976).',
            () async {
              await appendLines(
                path,
                fixtureLines('claude/subagents.jsonl').sublist(53),
              );
              final before = keepingIn([]);
              await (BackgroundTasks(path)..keepIn(before, chatId)).left();
              await before.keepNow();

              final read = await (BackgroundTasks(
                path,
              )..keepIn(keepingIn([]), chatId)).ran();

              expect(
                jsonEncode(read!.kept),
                jsonEncode((await BackgroundTasks(path).ran())!.kept),
              );
            },
          );

          test(
            'when the version before kept that scan, with nothing of what it ran, and the server starts again and reads it, '
            'then it reads the transcript whole, and finds the running command\'s file (S976).',
            () async {
              final keeps = DatabaseScanKeeps(withSession);
              final kept = (await keeps.load(path))!;
              await keeps.keep([
                kept.copyWith(reading: 'claude 2', ran: null),
              ]);

              final read = await (BackgroundTasks(
                path,
              )..keepIn(keepingIn([]), chatId)).ran();

              expect(
                read!.latest('bt7ayjr6x')!.printsTo,
                endsWith('/tasks/bt7ayjr6x.output'),
              );
            },
          );

          test(
            'when the result of "Read one note" is written while the server is down (line 59), and it starts again and reads what runs, '
            'then that subagent runs no more (S975).',
            () async {
              await appendLines(
                path,
                fixtureLines('claude/subagents.jsonl').sublist(53, 59),
              );

              final read = await (BackgroundTasks(
                path,
              )..keepIn(keepingIn([]), chatId)).left();

              expect(
                [for (final run in read.runs) run.words],
                ['Count the notes', 'Tick three times'],
              );
            },
          );

          test(
            'when the version before kept that scan, with "Read one note" among its calls alone and none said to be a subagent, and the server starts again and reads what runs, '
            'then it reads the transcript whole, and finds each subagent (S975).',
            () async {
              final keeps = DatabaseScanKeeps(withSession);
              final kept = (await keeps.load(path))!;
              await keeps.keep([
                kept.copyWith(
                  reading: 'claude 2',
                  commands: [
                    for (final command in kept.commands)
                      if (command.waited != true)
                        command.copyWith(subagent: null),
                  ],
                ),
              ]);

              final read = await (BackgroundTasks(
                path,
              )..keepIn(keepingIn([]), chatId)).left();

              expect(
                runsIn(read),
                runsIn(await BackgroundTasks(path).left()),
              );
            },
          );
        },
      );

      group(
        'Given Codex\'s session that gives its subagent count_txt, at rest, another task (codex/subagent_again.jsonl, lines 1 to 31), scanned to its end and kept as the server stopped,',
        () {
          late int chatId;
          late String path;

          setUp(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(
              path,
              fixtureLines('codex/subagent_again.jsonl').take(31),
            );
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
          });

          test(
            'when that the task reached it is written while the server is down (line 33), and it starts again and reads what runs, '
            'then count_txt is at work, as a task starts its turn and a message doesn\'t (S975).',
            () async {
              await appendLines(
                path,
                fixtureLines('codex/subagent_again.jsonl').sublist(31, 33),
              );

              final read = await (CodexCommands(
                path,
              )..keepIn(keepingIn([]), chatId)).left();

              expect([for (final run in read.runs) run.words], ['count_txt']);
            },
          );
        },
      );

      test(
        'Given Codex\'s session whose count_txt was given a task as it worked (codex/subagent_again.jsonl to line 33, its end at line 25 left out), scanned to its end and kept as the server stopped, '
        'when the server starts again and reads what runs, '
        'then count_txt is at work since its start, asked again since (S975).',
        () async {
          final chatId = await chatOf(AgentKind.codex);
          final path = '${(await scratchFolder()).path}/rollout.jsonl';
          final lines = fixtureLines('codex/subagent_again.jsonl');
          await writeLines(path, [
            ...lines.take(24),
            ...lines.sublist(25, 33),
          ]);
          final keeping = keepingIn([]);
          await (CodexCommands(path)..keepIn(keeping, chatId)).left();
          await keeping.keepNow();

          final read = await (CodexCommands(
            path,
          )..keepIn(keepingIn([]), chatId)).left();

          final run = read.runs.single;
          expect(
            (run.words, run.askedAt, run.since.isBefore(run.askedAt!)),
            ('count_txt', DateTime.utc(2026, 12, 29, 18, 29, 56, 672), true),
          );
        },
      );

      group(
        'Given Codex\'s session with count_txt at work and a command left running (codex/subagents.jsonl, lines 1 to 27), scanned to its end and kept as the server stopped,',
        () {
          late int chatId;
          late String path;

          setUp(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(
              path,
              fixtureLines('codex/subagents.jsonl').take(27),
            );
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
          });

          test(
            'when the server starts again and reads what runs, '
            'then it finds what a whole read finds (S975).',
            () async {
              final read = await (CodexCommands(
                path,
              )..keepIn(keepingIn([]), chatId)).left();

              expect(runsIn(read), runsIn(await CodexCommands(path).left()));
            },
          );
        },
      );

      group(
        'Given S360\'s probe to its third wait on the cell, its output not come (codex/cell_completed.jsonl, lines 1 to 38), scanned to its end and kept as the server stopped, '
        'and the command\'s CommandExecution, the wait\'s output `Script completed` and its turn\'s end written while the server was down (lines 39 to 49),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, cellLines(1, 38));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await appendLines(path, cellLines(39, 49));
          });

          group('when the server starts again and reads its commands,', () {
            late List<BackgroundCommand> running;
            late CommandLedger restored;
            late CommandLedger whole;

            setUpAll(() async {
              final reader = CodexCommands(path)..keepIn(keepingIn([]), chatId);
              running = (await reader.left()).commands;
              restored = (await reader.ledger())!;
              whole = (await CodexCommands(path).ledger())!;
            });

            test('then none runs.', () {
              expect(running, isEmpty);
            });

            test(
              'then it marks each of the rollout\'s items, and links each call, wait and record, and the wait whose output said the cell\'s script ended, as a whole read\'s does.',
              () {
                expect(
                  linksOf(restored, cellLines(1, 49)),
                  linksOf(whole, cellLines(1, 49)),
                );
              },
            );

            test(
              'then its record holds what a whole read\'s holds, the cell ended with its script.',
              () {
                expect(heldBy(restored), heldBy(whole));
              },
            );
          });
        },
      );

      group(
        'Given S360\'s probe to its third wait on the cell (codex/cell_completed.jsonl, lines 1 to 38), scanned to its end and kept as the server stopped, '
        'and the command\'s CommandExecution written while the server was down (lines 39 and 40),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, cellLines(1, 38));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await appendLines(path, cellLines(39, 40));
          });

          group('when the server starts again and reads its commands,', () {
            late List<BackgroundCommand> running;
            late CommandLedger restored;
            late CommandLedger whole;

            setUpAll(() async {
              final reader = CodexCommands(path)..keepIn(keepingIn([]), chatId);
              running = (await reader.left()).commands;
              restored = (await reader.ledger())!;
              whole = (await CodexCommands(path).ledger())!;
            });

            test('then none runs.', () {
              expect(running, isEmpty);
            });

            test(
              'then its exec call still stands, ended, while its cell\'s script runs on, as a whole read finds.',
              () {
                expect(
                  [restored.leftRunning(cellCall), whole.leftRunning(cellCall)],
                  [true, true],
                );
              },
            );
          });
        },
      );

      group(
        'Given S360\'s probe whole (codex/cell_completed.jsonl), then an exec call of `sleep 20; echo finished` made at 20:30, after session 93456 ended (line 18 so written), scanned to its end and kept as the server stopped, '
        'and its output naming session 93456 anew written while the server was down (line 20 so written),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            final probe = cellLines(1, 49);
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, [
              ...probe,
              swapped(probe[17], {
                cellCall: 'call_later',
                '2026-12-06T20:18:42.138Z': '2026-12-06T20:30:00.000Z',
              }),
            ]);
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await appendLines(path, [
              swapped(probe[19], {
                cellCall: 'call_later',
                '2026-12-06T20:18:48.702Z': '2026-12-06T20:30:05.000Z',
              }),
            ]);
          });

          group('when the server starts again and reads its commands,', () {
            late List<BackgroundCommand> running;
            late List<BackgroundCommand> wholeRunning;

            setUpAll(() async {
              running = (await (CodexCommands(
                path,
              )..keepIn(keepingIn([]), chatId)).left()).commands;
              wholeRunning = (await CodexCommands(path).left()).commands;
            });

            test(
              'then `sleep 20; echo finished` runs since 20:30, as a whole read finds.',
              () {
                final since20h30 = (
                  command: 'sleep 20; echo finished',
                  code: true,
                  since: DateTime.parse('2026-12-06T20:30:00.000Z'),
                );
                expect(
                  [running, wholeRunning],
                  [
                    [since20h30],
                    [since20h30],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given S360\'s probe to its third wait\'s output `Script completed`, after the command\'s CommandExecution (codex/cell_completed.jsonl, lines 1 to 41), scanned to its end and kept as the server stopped, '
        'and its agent\'s answer and its turn\'s end written while the server was down (lines 42 to 49),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, cellLines(1, 41));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await appendLines(path, cellLines(42, 49));
          });

          group('when the server starts again and reads its commands,', () {
            late CommandLedger restored;
            late CommandLedger whole;

            setUpAll(() async {
              restored = (await (CodexCommands(
                path,
              )..keepIn(keepingIn([]), chatId)).ledger())!;
              whole = (await CodexCommands(path).ledger())!;
            });

            test(
              'then it marks each of the rollout\'s items, and links each call, wait and record, and the wait whose output said the cell\'s script ended, as a whole read\'s does.',
              () {
                expect(
                  linksOf(restored, cellLines(1, 49)),
                  linksOf(whole, cellLines(1, 49)),
                );
              },
            );

            test(
              'then its record holds what a whole read\'s holds, session 93456 ended where its CommandExecution starts.',
              () {
                expect(heldBy(restored), heldBy(whole));
              },
            );
          });
        },
      );

      group(
        'Given S58\'s third review probe to session 55229\'s CommandExecution, before any output named it (codex/end_before_output.jsonl, lines 1 and 2), scanned to its end and kept as the server stopped, '
        'and the call\'s output naming 55229 and the turn\'s end written while the server was down (lines 3 and 4),',
        () {
          late int chatId;
          late String path;

          setUpAll(() async {
            final probe = fixtureLines('codex/end_before_output.jsonl');
            chatId = await chatOf(AgentKind.codex);
            path = '${(await scratchFolder()).path}/rollout.jsonl';
            await writeLines(path, probe.sublist(0, 2));
            final keeping = keepingIn([]);
            await (CodexCommands(path)..keepIn(keeping, chatId)).left();
            await keeping.keepNow();
            await appendLines(path, probe.sublist(2));
          });

          group('when the server starts again and reads its commands,', () {
            late List<BackgroundCommand> running;

            setUpAll(() async {
              running = (await (CodexCommands(
                path,
              )..keepIn(keepingIn([]), chatId)).left()).commands;
            });

            test('then none runs, as a whole read finds.', () {
              expect(running, isEmpty);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [keeps], as a server that crashes leaves it: no keep it asks for lands.
final class _Crashed implements ScanKeeps {
  _Crashed(this.keeps);

  final ScanKeeps keeps;

  @override
  Future<KeptScan?> load(String path) => keeps.load(path);

  @override
  Future<void> keep(List<KeptScan> scans) async {}
}

/// [keeps], each scan it kept added to [written] once kept.
final class _Written implements ScanKeeps {
  _Written(this.keeps, this.written);

  final ScanKeeps keeps;
  final List<KeptScan> written;

  @override
  Future<KeptScan?> load(String path) => keeps.load(path);

  @override
  Future<void> keep(List<KeptScan> scans) async {
    await keeps.keep(scans);
    written.addAll(scans);
  }
}

/// How many times a keep asks the database to write, whatever each writes
/// (mechanics only).
final class _Writes {
  var count = 0;

  /// [session], its database's writes counted here.
  Session counting(Session session) => _CountedSession(session, this);
}

final class _CountedSession implements Session {
  _CountedSession(this._inner, this._writes);

  final Session _inner;
  final _Writes _writes;

  @override
  Database get db => _CountedDatabase(_inner.db, _writes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The reads and writes a keep of scans may ask for, each write counted;
/// any other fails.
final class _CountedDatabase implements Database {
  _CountedDatabase(this._inner, this._writes);

  final Database _inner;
  final _Writes _writes;

  @override
  Future<R> transaction<R>(
    TransactionFunction<R> transactionFunction, {
    TransactionSettings? settings,
  }) => _inner.transaction(transactionFunction, settings: settings);

  @override
  Future<List<T>> find<T extends TableRow>({
    Expression? where,
    int? limit,
    int? offset,
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    Include? include,
    LockMode? lockMode,
    LockBehavior? lockBehavior,
  }) => _inner.find<T>(
    where: where,
    limit: limit,
    offset: offset,
    orderBy: orderBy,
    orderByList: orderByList,
    transaction: transaction,
    include: include,
    lockMode: lockMode,
    lockBehavior: lockBehavior,
  );

  @override
  Future<T?> findFirstRow<T extends TableRow>({
    Expression? where,
    int? offset,
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    Include? include,
    LockMode? lockMode,
    LockBehavior? lockBehavior,
  }) => _inner.findFirstRow<T>(
    where: where,
    offset: offset,
    orderBy: orderBy,
    orderByList: orderByList,
    transaction: transaction,
    include: include,
    lockMode: lockMode,
    lockBehavior: lockBehavior,
  );

  @override
  Future<DatabaseResult> unsafeQuery(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) {
    _writes.count++;
    return _inner.unsafeQuery(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
      parameters: parameters,
    );
  }

  @override
  Future<T> insertRow<T extends TableRow>(T row, {Transaction? transaction}) {
    _writes.count++;
    return _inner.insertRow<T>(row, transaction: transaction);
  }

  @override
  Future<T> updateRow<T extends TableRow>(
    T row, {
    List<Column>? columns,
    Transaction? transaction,
  }) {
    _writes.count++;
    return _inner.updateRow<T>(
      row,
      columns: columns,
      transaction: transaction,
    );
  }

  @override
  Future<List<T>> upsert<T extends TableRow>(
    List<T> rows, {
    required List<Column> conflictColumns,
    List<Column>? updateColumns,
    Expression? updateWhere,
    Transaction? transaction,
    bool noReturn = false,
  }) {
    _writes.count++;
    return _inner.upsert<T>(
      rows,
      conflictColumns: conflictColumns,
      updateColumns: updateColumns,
      updateWhere: updateWhere,
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
