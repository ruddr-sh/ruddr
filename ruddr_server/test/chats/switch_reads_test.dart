import 'dart:convert';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, codexReply;

/// A chat's reads of its transcript under way as its session switches to
/// another, as a `/clear` switches it (S185; SPEC §12.5): what its agent
/// left running in the background (S58), and when its session began
/// (S95), are the new transcript's on its row, never the old one's read
/// late. A transcript that holds lines already as the switch comes, as a
/// resumed session's, which the tail reads from its end, has its newest
/// message on the row then, with no snapshot of hc's to bring it (S474),
/// and a summary of the session before it, read late, puts back none of
/// it.
void main() {
  withServerpod(
    'A chat\'s reads across a switch of its transcript',
    (sessionBuilder, _) {
      group(
        'Given a Claude chat whose agent left `sleep 20` running in the background (the probe up to line 56), and the looks at how long its transcript is held, as only those reads look,',
        () {
          late HeldTranscript held;
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            path = '${(await scratchFolder()).path}/running.jsonl';
            held = HeldTranscript(path);
            world = await held.run(() => ChatWorld.start(sessionBuilder));
            addTearDown(held.release);
            // Its terminal made before the probe's lines, so its process
            // wrote them (S239; mechanics only).
            world.terminals.createdAt = DateTime.utc(2026, 11, 9);
            agent = await world.launch();
            await writeLines(
              path,
              fixtureLines('claude/background_tasks.jsonl').sublist(0, 56),
            );
            await world.labelSession(
              agent.id,
              sessionId: 'running',
              path: path,
            );
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.runningCommand ==
                  'Run a 20-second background sleep probe',
            );
            held.holdLengths();
          });

          group(
            'when its agent writes "Waiting.", so what runs is read again, held, its session switches to the transcript "next", where none runs, the read is let go and ends, and its agent writes "Started." there,',
            () {
              final shown = <String?>[];

              setUpAll(() async {
                await appendLines(path, [
                  claudeReply(
                    'r1',
                    'Waiting.',
                    DateTime.utc(2026, 11, 10, 21),
                    tokens: 1000,
                  ),
                ]);
                await held.held;
                final next = '$path.next';
                await writeLines(next, [
                  claudePrompt(
                    'p1',
                    'Start over.',
                    DateTime.utc(2026, 11, 10, 21, 1),
                  ),
                ]);
                await world.labelSession(
                  agent.id,
                  sessionId: 'next',
                  path: next,
                  source: 'clear',
                );
                await until(
                  () => world.list.rowOf(agent.chatId)?.runningCommand == null,
                );
                // What the row shows from the switch on: the old
                // transcript's lines were all told before it.
                final told = world.list.changes
                    .where((event) => event.row?.chatId == agent.chatId)
                    .listen((event) => shown.add(event.row!.runningCommand));
                addTearDown(told.cancel);
                held.release();
                await held.ended;
                await appendLines(next, [
                  claudeReply(
                    'r2',
                    'Started.',
                    DateTime.utc(2026, 11, 10, 21, 2),
                    tokens: 1000,
                  ),
                ]);
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.latestMessage ==
                      'Started.',
                );
              });

              test(
                'then its row never shows `sleep 20` running after the switch: the old transcript\'s read shows none.',
                () {
                  expect(
                    shown,
                    isNot(contains('Run a 20-second background sleep probe')),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat in the transcript "mid", whose first line tells no time, so its session\'s start is unknown, and the reads of "mid" from its start held,',
        () {
          late HeldTranscript held;
          late ChatWorld world;
          late AgentView agent;
          late String mid;

          setUpAll(() async {
            mid = '${(await scratchFolder()).path}/mid.jsonl';
            held = HeldTranscript(mid);
            world = await held.run(() => ChatWorld.start(sessionBuilder));
            addTearDown(held.release);
            agent = await world.launch();
            await writeLines(mid, [
              jsonEncode({
                'type': 'summary',
                'summary': 'The parser',
                'leafUuid': 'leaf-1',
              }),
            ]);
            await world.labelSession(agent.id, sessionId: 'mid', path: mid);
            await until(() => world.list.rowOf(agent.chatId) != null);
            held.holdStarts();
          });

          group(
            'when its agent writes your message "Plan the parser." at 08:00, so its start is read, held, its session switches to the transcript "new", which began at 09:00, the read is let go and ends, and its agent writes "Started." there,',
            () {
              late DateTime? since;

              setUpAll(() async {
                await appendLines(mid, [
                  claudePrompt(
                    'p1',
                    'Plan the parser.',
                    DateTime.utc(2026, 11, 14, 8),
                  ),
                ]);
                await held.held;
                final next = '$mid.new';
                await writeLines(next, [
                  claudePrompt(
                    'p2',
                    'Start over.',
                    DateTime.utc(2026, 11, 14, 9),
                  ),
                ]);
                await world.labelSession(
                  agent.id,
                  sessionId: 'new',
                  path: next,
                  source: 'clear',
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.sessionSince ==
                      DateTime.utc(2026, 11, 14, 9),
                );
                held.release();
                await held.ended;
                await appendLines(next, [
                  claudeReply(
                    'r2',
                    'Started.',
                    DateTime.utc(2026, 11, 14, 9, 1),
                    tokens: 1000,
                  ),
                ]);
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.latestMessage ==
                      'Started.',
                );
                since = world.list.rowOf(agent.chatId)!.sessionSince;
              });

              test(
                'then its row says its session began at 09:00: the read of "mid" wrote none.',
                () {
                  expect(since, DateTime.utc(2026, 11, 14, 9));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose latest message is "Old message", its tail slow to leave its transcript, and a `/clear` that starts the transcript "next", with "New message" at 09:00, while hc is away,',
        () {
          late HeldTranscript held;
          late ChatWorld world;
          late AgentView agent;
          late String next;

          setUpAll(() async {
            final old = '${(await scratchFolder()).path}/old.jsonl';
            next = '$old.next';
            held = HeldTranscript(old);
            world = await held.run(() => ChatWorld.start(sessionBuilder));
            addTearDown(held.release);
            agent = await world.launch();
            await writeLines(old, [
              claudePrompt('p1', 'Old message', DateTime.utc(2026, 11, 7, 8)),
            ]);
            await world.labelSession(agent.id, sessionId: 'old', path: old);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'Old message',
              what: 'its row to read "Old message"',
            );
            held.holdLeaving();
            await world.core.down();
            await until(
              () => !world.agents.gateway.connected,
              what: 'hc gone',
            );
            await writeLines(next, [
              claudePrompt('p2', 'New message', DateTime.utc(2026, 11, 7, 9)),
            ]);
            world.labelUnheard(
              agent.id,
              sessionId: 'next',
              path: next,
              source: 'clear',
              at: DateTime.utc(2026, 11, 7, 9).millisecondsSinceEpoch,
            );
          });

          group(
            'when hc comes back, its row reads the end of "next", and its tail moves there after,',
            () {
              late String? message;

              setUpAll(() async {
                await world.core.restart(
                  seq: 0,
                  terminals: world.terminals.records.values.toList(),
                );
                // That read tells when "next" began last.
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.sessionSince ==
                      DateTime.utc(2026, 11, 7, 9),
                  what: 'its row to read "next"',
                );
                await untilDone(held.held, 'its tail leaving its transcript');
                held.release();
                await until(
                  () => world.transcripts.placeOf(agent.chatId)?.path == next,
                  what: 'its tail on "next"',
                );
                message = world.list.rowOf(agent.chatId)?.latestMessage;
              });

              test('then its row says "New message".', () {
                expect(message, 'New message');
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat that a `/clear` moved from the transcript "first" to "second", its latest message "Second message" at 09:00, its tail slow to leave "second", and a `/resume` back to "first", with "Back again" at 10:00, while hc is away,',
        () {
          late HeldTranscript held;
          late ChatWorld world;
          late AgentView agent;
          late String first;

          setUpAll(() async {
            first = '${(await scratchFolder()).path}/first.jsonl';
            final second = '$first.second';
            held = HeldTranscript(second);
            world = await held.run(() => ChatWorld.start(sessionBuilder));
            addTearDown(held.release);
            agent = await world.launch();
            await writeLines(first, [
              claudePrompt('p1', 'First message', DateTime.utc(2026, 11, 7, 8)),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'first',
              path: first,
              at: DateTime.utc(2026, 11, 7, 8).millisecondsSinceEpoch,
            );
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'First message',
              what: 'its row to read "First message"',
            );
            await writeLines(second, [
              claudePrompt(
                'p2',
                'Second message',
                DateTime.utc(2026, 11, 7, 9),
              ),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'second',
              path: second,
              source: 'clear',
              at: DateTime.utc(2026, 11, 7, 9).millisecondsSinceEpoch,
            );
            await until(
              () {
                final row = world.list.rowOf(agent.chatId);
                return row?.latestMessage == 'Second message' &&
                    row?.sessionSince == DateTime.utc(2026, 11, 7, 9) &&
                    world.transcripts.placeOf(agent.chatId)?.path == second;
              },
              what: 'its row to read "second", and its tail to follow it',
            );
            held.holdLeaving();
            await world.core.down();
            await until(
              () => !world.agents.gateway.connected,
              what: 'hc gone',
            );
            await appendLines(first, [
              claudePrompt('p3', 'Back again', DateTime.utc(2026, 11, 7, 10)),
            ]);
            world.labelUnheard(
              agent.id,
              sessionId: 'first',
              path: first,
              source: 'resume',
              at: DateTime.utc(2026, 11, 7, 10).millisecondsSinceEpoch,
            );
          });

          group(
            'when hc comes back, its row reads the end of "first", and its tail moves there after,',
            () {
              late String? message;

              setUpAll(() async {
                await world.core.restart(
                  seq: 0,
                  terminals: world.terminals.records.values.toList(),
                );
                // That read tells when "first" began last.
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.sessionSince ==
                      DateTime.utc(2026, 11, 7, 8),
                  what: 'its row to read "first"',
                );
                await untilDone(held.held, 'its tail leaving "second"');
                held.release();
                await until(
                  () => world.transcripts.placeOf(agent.chatId)?.path == first,
                  what: 'its tail on "first"',
                );
                message = world.list.rowOf(agent.chatId)?.latestMessage;
              });

              test('then its row says "Back again".', () {
                expect(message, 'Back again');
              });
            },
          );
        },
      );

      group(
        'Given a Codex chat whose latest message is "Old message", and the rollout "next" its agent began since, "New message" in it, which hc doesn\'t name yet,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String next;

          setUpAll(() async {
            final old = '${(await scratchFolder()).path}/old.jsonl';
            next = '$old.next';
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.codex);
            await writeLines(old, [
              codexReply('r1', 'Old message', DateTime.utc(2026, 11, 7, 8)),
            ]);
            await world.labelSession(agent.id, sessionId: 'old', path: old);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'Old message',
              what: 'its row to read "Old message"',
            );
            await writeLines(next, [
              codexReply('r2', 'New message', DateTime.utc(2026, 11, 7, 9)),
            ]);
          });

          group(
            'when hc goes away and comes back, naming "old" still, names "next" after, and its agent writes "Newer message" there,',
            () {
              final shown = <String?>[];

              setUpAll(() async {
                await world.core.down();
                await until(
                  () => !world.agents.gateway.connected,
                  what: 'hc gone',
                );
                await world.core.restart(
                  seq: 0,
                  terminals: world.terminals.records.values.toList(),
                );
                await until(
                  () => world.agents.gateway.connected,
                  what: 'hc back',
                );
                await world.labelSession(
                  agent.id,
                  sessionId: 'next',
                  path: next,
                  source: 'clear',
                  at: DateTime.utc(2026, 11, 7, 9).millisecondsSinceEpoch,
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.latestMessage ==
                      'New message',
                  what: 'its row to read "New message"',
                );
                final told = world.list.changes
                    .where((event) => event.row?.chatId == agent.chatId)
                    .listen((event) => shown.add(event.row!.latestMessage));
                addTearDown(told.cancel);
                await appendLines(next, [
                  codexReply(
                    'r3',
                    'Newer message',
                    DateTime.utc(2026, 11, 7, 9, 1),
                  ),
                ]);
                await until(
                  () => shown.lastOrNull == 'Newer message',
                  what: 'its row to read "Newer message"',
                );
              });

              test(
                'then its row never goes back to "Old message".',
                () {
                  expect(shown, isNot(contains('Old message')));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose session began at 08:00, its row read, and a second rail starting, its summary of the session\'s transcript held as it reads when it was written,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late HeldWrittenAt held;
          late ChatList rail;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch();
            final old = '${(await scratchFolder()).path}/old.jsonl';
            await writeLines(old, [
              claudePrompt(
                'old',
                'Plan the parser.',
                DateTime.utc(2026, 11, 14, 8),
              ),
            ]);
            await world.labelSession(agent.id, sessionId: 'old', path: old);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.sessionSince ==
                  DateTime.utc(2026, 11, 14, 8),
            );
            held = HeldWrittenAt(old)..hold();
            rail = ChatList(
              agents: world.agents,
              transcripts: world.transcripts,
            );
            addTearDown(rail.close);
            addTearDown(held.release);
            held.run(rail.start);
            await untilDone(
              held.looked,
              'the summary reading its old transcript',
            );
          });

          group(
            'when a `/clear` starts the transcript "next" at 09:00, which the second rail shows, and the held summary then returns,',
            () {
              final shown = <DateTime?>[];
              late DateTime? since;

              setUpAll(() async {
                final next = '${(await scratchFolder()).path}/next.jsonl';
                await writeLines(next, [
                  claudePrompt(
                    'new',
                    'Start over.',
                    DateTime.utc(2026, 11, 14, 9),
                  ),
                ]);
                await world.labelSession(
                  agent.id,
                  sessionId: 'next',
                  path: next,
                  source: 'clear',
                );
                await until(
                  () =>
                      rail.rowOf(agent.chatId)?.sessionSince ==
                      DateTime.utc(2026, 11, 14, 9),
                );
                final told = rail.changes
                    .where((event) => event.row?.chatId == agent.chatId)
                    .listen((event) => shown.add(event.row!.sessionSince));
                addTearDown(told.cancel);
                held.release();
                await untilDone(rail.summarized, 'the held summary returning');
                since = rail.rowOf(agent.chatId)?.sessionSince;
              });

              test(
                'then its row on the second rail says its session began at 09:00, never 08:00 again: the summary took the old transcript.',
                () {
                  expect(
                    [since, shown.contains(DateTime.utc(2026, 11, 14, 8))],
                    [DateTime.utc(2026, 11, 14, 9), false],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose session "older" is titled "Older title", its row read, and a second rail starting, its summary of that session\'s transcript held as it reads when it was written,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late HeldWrittenAt held;
          late ChatList rail;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch();
            final older = '${(await scratchFolder()).path}/older.jsonl';
            await writeLines(older, [
              claudePrompt(
                'older-p',
                'Plan the docs.',
                DateTime.utc(2026, 12, 15, 9),
              ),
              claudeReply(
                'older-r',
                'Drafted.',
                DateTime.utc(2026, 12, 15, 9, 1),
                tokens: 100,
              ),
              jsonEncode({
                'type': 'ai-title',
                'aiTitle': 'Older title',
                'sessionId': 'older',
              }),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'older',
              path: older,
              at: DateTime.utc(2026, 12, 15, 9).millisecondsSinceEpoch,
            );
            await until(
              () => world.list.rowOf(agent.chatId)?.name == 'Older title',
              what: 'its row to be named "Older title"',
            );
            held = HeldWrittenAt(older)..hold();
            rail = ChatList(
              agents: world.agents,
              transcripts: world.transcripts,
            );
            addTearDown(rail.close);
            addTearDown(held.release);
            held.run(rail.start);
            await untilDone(
              held.looked,
              'the second rail\'s summary reading the transcript of "older"',
            );
          });

          group(
            'when its agent resumes the session "newest", titled "Newest title", which the second rail shows, and the held summary then returns,',
            () {
              final shown = <String?>[];
              late String? name;
              late String? message;

              setUpAll(() async {
                final newest = '${(await scratchFolder()).path}/newest.jsonl';
                await writeLines(newest, [
                  claudePrompt(
                    'newest-p',
                    'Plan the tests.',
                    DateTime.utc(2026, 12, 15, 10),
                  ),
                  claudeReply(
                    'newest-r',
                    'Tested.',
                    DateTime.utc(2026, 12, 15, 10, 1),
                    tokens: 100,
                  ),
                  jsonEncode({
                    'type': 'ai-title',
                    'aiTitle': 'Newest title',
                    'sessionId': 'newest',
                  }),
                ]);
                await world.labelSession(
                  agent.id,
                  sessionId: 'newest',
                  path: newest,
                  source: 'resume',
                  at: DateTime.utc(2026, 12, 15, 10).millisecondsSinceEpoch,
                );
                await until(
                  () => rail.rowOf(agent.chatId)?.name == 'Newest title',
                  what: 'the second rail\'s row to be named "Newest title"',
                );
                await until(
                  () => rail.rowOf(agent.chatId)?.latestMessage == 'Tested.',
                  what: 'the second rail\'s row to read "Tested."',
                );
                final told = rail.changes
                    .where((event) => event.row?.chatId == agent.chatId)
                    .listen((event) => shown.add(event.row!.name));
                addTearDown(told.cancel);
                held.release();
                await untilDone(rail.summarized, 'the held summary returning');
                name = rail.rowOf(agent.chatId)?.name;
                message = rail.rowOf(agent.chatId)?.latestMessage;
              });

              test(
                'then its row on the second rail is named "Newest title", never "Older title" again: the held summary read the session before (S474).',
                () {
                  expect(
                    [name, shown.contains('Older title')],
                    ['Newest title', false],
                  );
                },
              );

              test(
                'then its row on the second rail still reads "Tested.": the held summary\'s "Drafted." stands before it (S674).',
                () {
                  expect(message, 'Tested.');
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose row reads "Drafted." from its first transcript,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch();
            final first = '${(await scratchFolder()).path}/first.jsonl';
            await writeLines(first, [
              claudePrompt(
                'first-p',
                'Plan the docs.',
                DateTime.utc(2026, 12, 15, 9),
              ),
              claudeReply(
                'first-r',
                'Drafted.',
                DateTime.utc(2026, 12, 15, 9, 1),
                tokens: 100,
              ),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'first',
              path: first,
              at: DateTime.utc(2026, 12, 15, 9).millisecondsSinceEpoch,
            );
            await until(
              () => world.list.rowOf(agent.chatId)?.latestMessage == 'Drafted.',
              what: 'its row to read "Drafted."',
            );
          });

          group(
            'when its agent resumes a session whose transcript holds "Plan the tests." at 10:00 and "Tested." at 10:01 already,',
            () {
              late String? message;

              setUpAll(() async {
                final resumed = '${(await scratchFolder()).path}/resumed.jsonl';
                await writeLines(resumed, [
                  claudePrompt(
                    'resumed-p',
                    'Plan the tests.',
                    DateTime.utc(2026, 12, 15, 10),
                  ),
                  claudeReply(
                    'resumed-r',
                    'Tested.',
                    DateTime.utc(2026, 12, 15, 10, 1),
                    tokens: 100,
                  ),
                ]);
                await world.labelSession(
                  agent.id,
                  sessionId: 'resumed',
                  path: resumed,
                  source: 'resume',
                  at: DateTime.utc(2026, 12, 15, 10).millisecondsSinceEpoch,
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.latestMessage !=
                      'Drafted.',
                  what: 'its row to read past "Drafted."',
                );
                message = world.list.rowOf(agent.chatId)?.latestMessage;
              });

              test(
                'then its row reads "Tested.", the resumed transcript\'s newest message (S474).',
                () {
                  expect(message, 'Tested.');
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
