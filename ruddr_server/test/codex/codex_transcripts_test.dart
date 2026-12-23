import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show codexPrompt, codexReply, codexTurnEnd;
import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;

/// A chat's history on a Codex subscription (S572's round 1;
/// subscriptions.md, *Codex's subscriptions*: sessions stay one for all):
/// Codex names a session's rollout under the home it runs in, through that
/// home's link to Main's sessions, and Ruddr keeps it at Main's own path,
/// so a chat made on a login still reads once that login is removed, and
/// its home with it.
void main() {
  const session = 'c0ffee00-0000-4000-8000-000000000001';
  const rollout =
      'sessions/2026/12/23/rollout-2026-12-23T09-00-00-$session.jsonl';

  withServerpod(
    'A chat\'s history on a Codex subscription',
    (builder, _) {
      group(
        'Given Codex\'s Second kept, its own home among Codex\'s login folders, Main\'s home holding its sessions, and a Codex chat launched on Second, whose SessionStart hook names its rollout under Second\'s home, holding a prompt and its reply,',
        () {
          late PauseWorld world;
          late Subscriptions subscriptions;
          late int second;
          late String main;
          late int chatId;

          setUpAll(() async {
            final folder = (await scratchFolder()).path;
            main = '$folder/main';
            await Directory(
              '$main/sessions/2026/12/23',
            ).create(recursive: true);
            final logins = LoginFolders('$folder/logins');
            final home = await logins.make(AgentKind.codex);
            subscriptions = await keptSubscriptions(builder, logins: logins);
            second = (await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              '$home/auth.json',
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '$folder/credentials',
              startsOn: () async => second,
              homes: {AgentKind.codex: main},
              logins: logins,
            );
            final agent = await world.agents.launch(
              LaunchRequest(kind: AgentKind.codex, cwd: folder),
            );
            chatId = agent.chatId;
            await until(
              () => world.agents.agents.containsKey(agent.id),
              what: 'its agent',
            );
            final at = DateTime.now().toUtc().subtract(
              const Duration(seconds: 5),
            );
            // Written as Codex writes it, under its home's link.
            await writeLines('$home/$rollout', [
              codexPrompt('p1', 'Ready?', at),
              codexReply('r1', 'Ready.', at),
              codexTurnEnd(at),
            ]);
            // As the SessionStart hook labels it (hooks/on-session-start.sh).
            world.terminals.label(agent.id, {
              'ruddr.s.$session': jsonEncode({
                'session_id': session,
                'transcript_path': '$home/$rollout',
                'source': 'startup',
              }),
              'ruddr.started': session,
            });
            await until(
              () async =>
                  (await world.transcripts.transcriptsOf(chatId)).isNotEmpty,
              what: 'its transcript',
            );
          });

          group('when Second is removed,', () {
            late List<ChatTranscript> kept;
            late ChatPage page;

            setUpAll(() async {
              await subscriptions.remove(second);
              kept = await world.transcripts.transcriptsOf(chatId);
              page = await world.transcripts.page(chatId);
            });

            test(
              'then the chat\'s transcript is kept at Main\'s own path, which outlives Second\'s home.',
              () {
                expect(
                  [for (final each in kept) each.path],
                  [
                    '$main/$rollout',
                  ],
                );
              },
            );

            test('then its thread still reads its prompt and its reply.', () {
              expect(page.items, hasLength(2));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
