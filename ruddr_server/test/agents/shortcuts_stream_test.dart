import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/shortcut_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// A box's lists on the wire (S230; SPEC §12.1): each in the stream's one
/// envelope, its kind saying what it holds, so an app from before a new
/// kind survives it; and the watch open until the app leaves it, its lists
/// told again as the chat starts a new session or takes another role
/// (A376), as an app takes a watch's end for a drop, and opens it again.
void main() {
  withServerpod('A box\'s lists on the wire', (sessionBuilder, endpoints) {
    /// What [lists] tells the app from now until the test ends: what it
    /// told, and whether it ended.
    ({List<ShortcutsEvent> told, bool Function() ended}) listening(
      Stream<ShortcutsEvent> lists,
    ) {
      final told = <ShortcutsEvent>[];
      var ended = false;
      final watch = lists.listen(told.add, onDone: () => ended = true);
      addTearDown(watch.cancel);
      return (told: told, ended: () => ended);
    }

    /// Chat [chatId]'s box's lists as the app watches them ([listening]).
    ({List<ShortcutsEvent> told, bool Function() ended}) watching(
      int chatId,
    ) => listening(
      endpoints.agents.watchShortcuts(asOwner(sessionBuilder), chatId),
    );

    /// A world whose agents ask [kind]'s lists through [program], logging
    /// what they log to [log].
    Future<ChatWorld> worldAsking(
      AgentKind kind,
      List<String> program, {
      void Function(String message)? log,
    }) async {
      final world = await ChatWorld.start(sessionBuilder);
      final lists = ShortcutLists(programs: {kind: program}, log: log);
      addTearDown(lists.close);
      world.agents.shortcutLists = lists;
      RuddrServices.agents = world.agents;
      addTearDown(() => RuddrServices.agents = null);
      return world;
    }

    /// Labels [agent]'s terminal with [session], as its SessionStart hook
    /// does, and waits until its chat's row runs it.
    Future<void> runs(
      ChatWorld world,
      AgentView agent,
      String session, {
      String source = 'startup',
    }) async {
      final record = '${(await scratchFolder()).path}/$session.jsonl';
      File(record).createSync();
      await world.labelSession(
        agent.id,
        sessionId: session,
        path: record,
        source: source,
      );
      await until(
        () => world.agents.chats[agent.chatId]?.sessionId == session,
        what: 'chat ${agent.chatId} running session $session',
      );
    }

    /// A world whose agents relaunch on the roles in [roles], its Claude
    /// listing audit unless its settings turn audit off
    /// ([_listingAudit]).
    Future<PauseWorld> worldWithRoles(Roles roles) async {
      final world = await PauseWorld.start(
        sessionBuilder,
        roles: roles,
        hooksDirectory: '${Directory.current.path}/hooks',
        relaunching: true,
      );
      final lists = ShortcutLists(programs: {AgentKind.claude: _listingAudit});
      addTearDown(lists.close);
      world.agents.shortcutLists = lists;
      RuddrServices.agents = world.agents;
      addTearDown(() => RuddrServices.agents = null);
      return world;
    }

    group(
      'Given an Antigravity chat, its lists asked of Antigravity as its kit recorded them,',
      () {
        late AgentView agent;

        setUp(() async {
          final world = await worldAsking(
            AgentKind.antigravity,
            Player(Kit.named('antigravity')).programTaking('shortcuts.jsonl'),
          );
          agent = await world.launch(kind: AgentKind.antigravity);
        });

        test(
          'when the app watches its box\'s lists, '
          'then they come as one lists event holding Antigravity\'s.',
          () async {
            final watch = watching(agent.chatId);
            await until(() => watch.told.isNotEmpty, what: 'its lists');
            await pumpEventQueue();

            expect(
              [
                for (final event in watch.told)
                  (event.kind, event.shortcuts?.agent),
              ],
              [(ShortcutsEventKind.lists, AgentKind.antigravity)],
            );
          },
        );
      },
    );

    group(
      'Given Antigravity\'s lists, asked as its kit recorded them,',
      () {
        late String folder;

        setUp(() async {
          await worldAsking(
            AgentKind.antigravity,
            Player(Kit.named('antigravity')).programTaking('shortcuts.jsonl'),
          );
          folder = (await scratchFolder()).path;
        });

        test(
          'when a new chat\'s box for Antigravity in a folder watches them, '
          'then they come once, and the watch stays open past them.',
          () async {
            final watch = listening(
              endpoints.agents.watchShortcutsFor(
                asOwner(sessionBuilder),
                AgentKind.antigravity,
                folder,
              ),
            );
            await until(() => watch.told.isNotEmpty, what: 'its lists');
            await pumpEventQueue();

            expect(
              [
                for (final event in watch.told)
                  (event.kind, event.shortcuts?.agent),
              ],
              [(ShortcutsEventKind.lists, AgentKind.antigravity)],
            );
            expect(watch.ended(), isFalse);
          },
        );
      },
    );

    group(
      'Given an Antigravity chat running session a, its box\'s lists asked of Antigravity for it as its kit recorded them, and kept,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late ShortcutsEvent kept;

        setUp(() async {
          world = await worldAsking(
            AgentKind.antigravity,
            Player(Kit.named('antigravity')).programTaking('shortcuts.jsonl'),
          );
          agent = await world.launch(kind: AgentKind.antigravity);
          await runs(world, agent, 'a');
          kept = await untilDone(
            endpoints.agents
                .watchShortcuts(asOwner(sessionBuilder), agent.chatId)
                .first,
            'session a\'s lists',
          );
        });

        test(
          'when its box watches them again, '
          'then they come once, as kept, and the watch stays open past them.',
          () async {
            final watch = watching(agent.chatId);
            await until(() => watch.told.isNotEmpty, what: 'its kept lists');
            await pumpEventQueue();

            expect(
              [
                for (final event in watch.told) event.shortcuts?.askedAt,
              ],
              [kept.shortcuts?.askedAt],
            );
            expect(watch.ended(), isFalse);
          },
        );

        test(
          'when the chat starts session b as its box watches them, '
          'then the kept lists come again on that watch, then Antigravity\'s asked anew for session b.',
          () async {
            final watch = watching(agent.chatId);
            await until(() => watch.told.isNotEmpty, what: 'its kept lists');
            await runs(world, agent, 'b', source: 'clear');
            await until(
              () => watch.told.length == 3,
              what: 'session b\'s lists',
            );

            expect(
              [for (final event in watch.told) event.shortcuts?.askedAt],
              [
                kept.shortcuts?.askedAt,
                kept.shortcuts?.askedAt,
                isNot(kept.shortcuts?.askedAt),
              ],
            );
          },
        );
      },
    );

    group(
      'Given an Antigravity chat running session a, its box\'s lists asked of Antigravity for it as its kit recorded them, and kept, Antigravity then answering no lists,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late ShortcutsEvent kept;
        final logged = <String>[];

        setUp(() async {
          logged.clear();
          final silent = '${(await scratchFolder()).path}/silent';
          world = await worldAsking(AgentKind.antigravity, [
            '/bin/sh',
            '-c',
            '[ -e "\$0" ] && exit 1; exec "\$@"',
            silent,
            ...Player(
              Kit.named('antigravity'),
            ).programTaking('shortcuts.jsonl'),
          ], log: logged.add);
          agent = await world.launch(kind: AgentKind.antigravity);
          await runs(world, agent, 'a');
          kept = await untilDone(
            endpoints.agents
                .watchShortcuts(asOwner(sessionBuilder), agent.chatId)
                .first,
            'session a\'s lists',
          );
          File(silent).createSync();
        });

        test(
          'when the chat starts session b as its box watches them, '
          'then the kept lists come again on that watch alone, and it stays open.',
          () async {
            final watch = watching(agent.chatId);
            await until(() => watch.told.isNotEmpty, what: 'its kept lists');
            await runs(world, agent, 'b', source: 'clear');
            await until(
              () => logged.any(
                (line) => line.startsWith('Antigravity\'s lists'),
              ),
              what: 'Antigravity asked for session b',
            );
            await pumpEventQueue();

            expect(
              [for (final event in watch.told) event.shortcuts?.askedAt],
              [kept.shortcuts?.askedAt, kept.shortcuts?.askedAt],
            );
            expect(watch.ended(), isFalse);
          },
        );
      },
    );

    group(
      'Given a Claude chat running session review-session, whose Claude lists audit unless its settings turn audit off, and a reviewer role that leaves audit out, its box told audit,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late ({List<ShortcutsEvent> told, bool Function() ended}) watch;

        setUp(() async {
          final roles = await scratchFolder();
          File('${roles.path}/reviewer.md').writeAsStringSync(
            '---\nagent: claude\nskills-off: audit\n---\nYou review.\n',
          );
          world = await worldWithRoles(Roles(directory: roles.path));
          agent = await claudeIn(
            world,
            session: 'review-session',
            state: 'working',
          );
          watch = watching(agent.chatId);
          await until(() => watch.told.isNotEmpty, what: 'its lists');
        });

        test(
          'when the chat takes the role and resumes its own session, '
          'then its box is told its lists again on that watch, audit left out.',
          () async {
            await world.agents.setRole(agent.chatId, 'reviewer');
            world.terminals.status(agent.id, 'done');
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.role == 'reviewer' &&
                  world.resumedAgentOf(agent) != null,
              what: 'the chat back in its reviewer role',
            );
            await until(
              () => watch.told.length == 2,
              what: 'its lists in the reviewer role',
            );

            expect(
              [
                for (final event in watch.told)
                  [
                    for (final skill in event.shortcuts!.skills) skill.name,
                  ],
              ],
              [
                ['audit'],
                isEmpty,
              ],
            );
            expect(
              world.chatOf(agent.chatId).sessionId,
              'review-session',
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat started on Codex 0.169.0, which answers "/status" in its chat, in a role that leaves out probe-kiwi, and Codex 0.180.0, which keeps it, installed since,',
      () {
        late AgentView agent;

        setUp(() async {
          final roles = await scratchFolder();
          File('${roles.path}/reviewer.md').writeAsStringSync(
            '---\nagent: codex\nskills-off: probe-kiwi\n---\nYou review.\n',
          );
          final world = await worldWithRoles(Roles(directory: roles.path));
          var installed = '0.169.0';
          world.agents.installedVersion = (_) => installed;
          final lists = ShortcutLists(
            programs: {
              AgentKind.codex: Player(
                Kit.named('codex'),
              ).programTaking('shortcuts.jsonl'),
            },
            versionOf: (_) => installed,
          );
          addTearDown(lists.close);
          world.agents.shortcutLists = lists;
          agent = await codexIn(
            world,
            session: 'older-codex',
            role: 'reviewer',
            state: 'idle',
          );
          installed = '0.180.0';
        });

        test(
          'when the app watches its box\'s lists, '
          'then "/status" is offered, as its own version has it.',
          () async {
            final watch = watching(agent.chatId);
            await until(() => watch.told.isNotEmpty, what: 'its lists');
            final lists = watch.told.single.shortcuts!;

            expect(
              (
                lists.commands.any((it) => it.name == 'status'),
                lists.kept.contains('status'),
              ),
              (true, false),
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat in the reviewer role on session review-session, whose Claude lists audit unless its settings turn audit off, the role leaving nothing out, its box told audit,',
      () {
        late Roles roles;
        late RoleTemplate reviewer;
        late PauseWorld world;
        late AgentView agent;
        late ({List<ShortcutsEvent> told, bool Function() ended}) watch;

        setUp(() async {
          roles = Roles(directory: (await scratchFolder()).path);
          reviewer = await roles.write(
            RoleTemplate(
              role: AgentRole(name: 'reviewer', agent: AgentKind.claude),
              body: 'You review.',
            ),
          );
          world = await worldWithRoles(roles);
          agent = await claudeIn(
            world,
            session: 'review-session',
            role: 'reviewer',
            state: 'working',
          );
          watch = watching(agent.chatId);
          await until(() => watch.told.isNotEmpty, what: 'its lists');
        });

        test(
          'when you save the role with audit turned off and the same instructions, its turn ends, and Claude resumes its own session on it for your "Go on.", '
          'then its box is told its lists again on that watch, audit left out (SPEC §19).',
          () async {
            await roles.write(
              reviewer.copyWith(
                role: reviewer.role.copyWith(skillsOff: ['audit']),
              ),
            );
            await world.status(agent.id, 'done');
            await workFor(world, agent);
            await until(
              () =>
                  world.resumedAgentOf(agent) != null &&
                  world.stateOf(agent.chatId).hcAddress ==
                      world.resumedAgentOf(agent)!.id,
              what: 'the chat resumed in the saved role',
            );
            await until(
              () => watch.told.length == 2,
              what: 'its lists in the saved role',
            );

            expect(
              [
                for (final event in watch.told)
                  [
                    for (final skill in event.shortcuts!.skills) skill.name,
                  ],
              ],
              [
                ['audit'],
                isEmpty,
              ],
            );
            expect(
              world.chatOf(agent.chatId).sessionId,
              'review-session',
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A headless Claude asked for a box's lists, which lists audit, a skill
/// of its /skills menu, unless its settings turn audit off, then none.
const _listingAudit = [
  '/bin/sh',
  '-c',
  r'''
case "$*" in
  *'"audit":"off"'*) commands='[]' ;;
  *) commands='[{"name":"audit"}]' ;;
esac
while IFS= read -r line; do
  id=$(printf '%s' "$line" | jq -r '.request_id')
  case $(printf '%s' "$line" | jq -r '.request.subtype') in
    initialize) answer="{\"commands\":$commands}" ;;
    get_skills_dialog) answer='{"skills":[{"name":"audit","advertised":true}]}' ;;
    *) answer='{"skills":[]}' ;;
  esac
  printf '{"type":"control_response","response":{"subtype":"success","request_id":"%s","response":%s}}\n' "$id" "$answer"
done
''',
  'claude',
];
