import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd, codexReply, codexSessionMeta;
import 'support/pause_world.dart';

/// When a chat's session began, on its row (S95; Pause all's sheet shows
/// how long each session has run): its newest transcript's first entry.
void main() {
  withServerpod(
    'A session\'s start on its row',
    (builder, _) {
      final began = DateTime.utc(2026, 11, 14, 6, 30);

      group(
        'Given a Claude chat whose session "ss-first" began with your prompt at 06:30 and answered an hour later,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await world.launch();
            path = '${(await scratchFolder()).path}/ss-first.jsonl';
            await writeLines(path, [
              claudePrompt('first', 'Look at the parser', began),
              claudeReply(
                'answer',
                'Done.',
                began.add(const Duration(hours: 1)),
                tokens: 40000,
              ),
              claudeTurnEnd('end', began.add(const Duration(hours: 1))),
            ]);
          });

          group('when its agent reports it,', () {
            late DateTime? since;

            setUpAll(() async {
              await world.labelSession(
                agent.id,
                sessionId: 'ss-first',
                path: path,
              );
              await until(
                () => world.list.rowOf(agent.chatId)?.sessionSince != null,
              );
              since = world.list.rowOf(agent.chatId)!.sessionSince;
            });

            test('then its row says its session began at 06:30.', () {
              expect(since, began);
            });
          });
        },
      );

      group(
        'Given a Codex chat whose session "ss-codex" began at 06:30, its first message an hour later,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await world.launch(kind: AgentKind.codex);
            path = '${(await scratchFolder()).path}/ss-codex.jsonl';
            await writeLines(path, [
              codexSessionMeta('ss-codex', began),
              codexReply(
                'answer',
                'Ready.',
                began.add(const Duration(hours: 1)),
              ),
            ]);
          });

          group('when its agent reports it,', () {
            late DateTime? since;

            setUpAll(() async {
              await world.labelSession(
                agent.id,
                sessionId: 'ss-codex',
                path: path,
              );
              await until(
                () => world.list.rowOf(agent.chatId)?.sessionSince != null,
              );
              since = world.list.rowOf(agent.chatId)!.sessionSince;
            });

            test('then its row says its session began at 06:30.', () {
              expect(since, began);
            });
          });
        },
      );

      group(
        'Given a Claude chat whose session "ss-old" began at 06:30, its row read,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await world.launch();
            final path = '${(await scratchFolder()).path}/ss-old.jsonl';
            await writeLines(path, [
              claudePrompt('first', 'Look at the parser', began),
              claudeTurnEnd('end', began.add(const Duration(minutes: 5))),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'ss-old',
              path: path,
            );
            await until(
              () => world.list.rowOf(agent.chatId)?.sessionSince == began,
            );
          });

          group('when it starts session "ss-new" at 09:00,', () {
            final next = DateTime.utc(2026, 11, 14, 9);
            late DateTime? since;

            setUpAll(() async {
              final path = '${(await scratchFolder()).path}/ss-new.jsonl';
              await writeLines(path, [
                claudePrompt('next', 'Start over', next),
              ]);
              await world.labelSession(
                agent.id,
                sessionId: 'ss-new',
                path: path,
              );
              await until(
                () => world.list.rowOf(agent.chatId)?.sessionSince != began,
              );
              since = world.list.rowOf(agent.chatId)!.sessionSince;
            });

            test('then its row says its session began at 09:00.', () {
              expect(since, next);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
