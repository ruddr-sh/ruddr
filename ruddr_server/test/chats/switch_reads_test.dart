import 'dart:convert';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;

/// A chat's reads of its transcript under way as its session switches to
/// another, as a `/clear` switches it (S185; SPEC §12.5): what its agent
/// left running in the background (S58), and when its session began
/// (S95), are the new transcript's on its row, never the old one's read
/// late.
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
