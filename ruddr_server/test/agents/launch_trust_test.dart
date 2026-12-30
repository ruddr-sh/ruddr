import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/repositories.dart';
import 'package:test/test.dart';
import 'package:toml/toml.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// Each launch trusts its folder first (S604; the owner, 2026-12-22: "Users
/// should not need to approve Workspaces if they requested already"): a new
/// chat's, a member's, a resume's and a fresh start's, on Claude and on
/// Codex, so none stops at its agent's own trust question.
void main() {
  withServerpod("A launch's folder", (sessionBuilder, _) {
    late String home;
    late String atlas;
    late String worktree;
    late ChatWorld world;

    /// The folders each agent's own config trusted as hc ran each terminal,
    /// and where it ran.
    late List<({String cwd, Set<String> claude, Set<String> codex})> atRuns;

    setUp(() async {
      home = (await scratchFolder()).path;
      await Directory('$home/.codex').create();
      atlas = await gitRepository(name: 'atlas');
      worktree = '$atlas-map';
      final added = await Process.run('git', [
        '-C',
        atlas,
        ...['worktree', 'add', '-q', worktree, '-b', 'map'],
      ], environment: scratchGit);
      if (added.exitCode != 0) throw StateError('${added.stderr}');
      world = await ChatWorld.start(
        sessionBuilder,
        home: home,
        roles: await teamRoles(),
        keeps: AgentKeeps.of(
          const {},
          home,
          repositories: Repositories(environment: scratchGit),
        ),
      );
      atRuns = [];
      final answer = world.core.onCall;
      world.core.onCall = (method, params) {
        if (method == 'terminal.run') {
          atRuns.add((
            cwd: params['cwd']! as String,
            claude: _claudeTrusts(home),
            codex: _codexTrusts(home),
          ));
        }
        return answer(method, params);
      };
    });

    /// Takes every trust away, as when its repository moved from where each
    /// agent kept it.
    Future<void> trustGoes() async {
      await File('$home/.claude.json').writeAsString('{"theme": "dark"}');
      await File('$home/.codex/config.toml').writeAsString('model = "gpt-6"\n');
    }

    group('Given a worktree of atlas, which no agent worked in yet,', () {
      test('when a Claude chat starts there, '
          'then Claude trusts atlas as its agent runs.', () async {
        await world.launch(kind: AgentKind.claude, cwd: worktree);

        expect(atRuns.single.claude, {atlas});
      });

      test('when a Claude chat starts there, '
          'then nothing is written in Codex\'s own home (S952).', () async {
        await world.launch(kind: AgentKind.claude, cwd: worktree);

        expect(Directory('$home/.codex').listSync(), isEmpty);
      });

      test('when a Codex chat starts there, '
          'then Codex trusts atlas as its agent runs.', () async {
        await world.launch(kind: AgentKind.codex, cwd: worktree);

        expect(atRuns.single.codex, {atlas});
      });
    });

    group("Given a Claude coordinator in atlas's worktree, "
        'and a trust of it gone since,', () {
      late Teammate coordinator;

      setUp(() async {
        coordinator = await coordinatorIn(world, cwd: worktree);
        await trustGoes();
      });

      test('when it starts its Codex reviewer, '
          'then Codex trusts atlas as the reviewer runs.', () async {
        await startIn(world, coordinator, 'reviewer');

        expect(atRuns.last.codex, {atlas});
      });

      test('when it starts its Claude implementer, '
          'then Claude trusts atlas as the implementer runs.', () async {
        await startIn(world, coordinator, 'implementer');

        expect(atRuns.last.claude, {atlas});
      });
    });

    group("Given a paused Claude chat in atlas's worktree, "
        'and a trust of it gone since,', () {
      late AgentView chat;

      setUp(() async {
        chat = await world.launch(kind: AgentKind.claude, cwd: worktree);
        await world.pause(
          chat.chatId,
          session: '0b0e5d9c-aaaa-4a1a-8a1a-000000006041',
        );
        await trustGoes();
      });

      test('when you resume it, '
          'then Claude trusts atlas as its agent runs.', () async {
        await world.agents.resume(chat.chatId);

        expect(
          [atRuns.length, atRuns.last.claude],
          [
            2,
            {atlas},
          ],
        );
      });

      test('when you start it fresh, '
          'then Claude trusts atlas as its agent runs.', () async {
        await world.agents.startFresh(chat.chatId);

        expect(
          [atRuns.length, atRuns.last.claude],
          [
            2,
            {atlas},
          ],
        );
      });
    });

    group("Given a paused Codex chat in atlas's worktree, "
        'and a trust of it gone since,', () {
      late AgentView chat;

      setUp(() async {
        chat = await world.launch(kind: AgentKind.codex, cwd: worktree);
        await world.pause(
          chat.chatId,
          session: '0b0e5d9c-aaaa-4a1a-8a1a-000000006042',
        );
        await trustGoes();
      });

      test('when you resume it, '
          'then Codex trusts atlas as its agent runs.', () async {
        await world.agents.resume(chat.chatId);

        expect(
          [atRuns.length, atRuns.last.codex],
          [
            2,
            {atlas},
          ],
        );
      });

      test('when you start it fresh, '
          'then Codex trusts atlas as its agent runs.', () async {
        await world.agents.startFresh(chat.chatId);

        expect(
          [atRuns.length, atRuns.last.codex],
          [
            2,
            {atlas},
          ],
        );
      });
    });

    group('Given the repositories atlas and harbor, '
        'and no agent that worked in either yet,', () {
      late String harbor;

      setUp(() async {
        harbor = await gitRepository(name: 'harbor');
      });

      test(
        'when a Claude chat starts in each at once, '
        'then Claude trusts its own as each runs, and both in the end.',
        () async {
          await Future.wait([
            world.launch(kind: AgentKind.claude, cwd: atlas),
            world.launch(kind: AgentKind.claude, cwd: harbor),
          ]);

          expect(
            [
              for (final run in atRuns) run.claude.contains(run.cwd),
              _claudeTrusts(home),
            ],
            [
              true,
              true,
              {atlas, harbor},
            ],
          );
        },
      );

      test(
        'when a Codex chat starts in each at once, '
        'then Codex trusts its own as each runs, and both in the end.',
        () async {
          await Future.wait([
            world.launch(kind: AgentKind.codex, cwd: atlas),
            world.launch(kind: AgentKind.codex, cwd: harbor),
          ]);

          expect(
            [
              for (final run in atRuns) run.codex.contains(run.cwd),
              _codexTrusts(home),
            ],
            [
              true,
              true,
              {atlas, harbor},
            ],
          );
        },
      );
    });

    group("Given both agents' configs, which can be read and not written,", () {
      setUp(() async {
        await trustGoes();
        // Claude's is replaced from beside it, Codex's written in place.
        final locked = [home, '$home/.codex', '$home/.codex/config.toml'];
        Future<void> mode(String how) async {
          final ran = await Process.run('chmod', [how, ...locked]);
          if (ran.exitCode != 0) throw StateError('${ran.stderr}');
        }

        await mode('a-w');
        addTearDown(() => mode('u+w'));
      });

      test('when a Claude chat starts, '
          'then its agent runs all the same, with nothing trusted.', () async {
        final chat = await world.launch(kind: AgentKind.claude, cwd: worktree);

        expect(
          [chat.live, atRuns.single.claude],
          [true, isEmpty],
        );
      });

      test('when a Codex chat starts, '
          'then its agent runs all the same, with nothing trusted.', () async {
        final chat = await world.launch(kind: AgentKind.codex, cwd: worktree);

        expect(
          [chat.live, atRuns.single.codex],
          [true, isEmpty],
        );
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The folders Claude's config in [home] trusts, as it is now.
Set<String> _claudeTrusts(String home) {
  final config = File('$home/.claude.json');
  if (!config.existsSync()) return const {};
  final read = jsonDecode(config.readAsStringSync()) as Map;
  return {
    for (final MapEntry(:key, :value)
        in ((read['projects'] as Map?) ?? const {}).entries)
      if ((value as Map)['hasTrustDialogAccepted'] == true) key as String,
  };
}

/// The folders Codex's config in [home] trusts, as it is now.
Set<String> _codexTrusts(String home) {
  final config = File('$home/.codex/config.toml');
  if (!config.existsSync()) return const {};
  final read = TomlDocument.parse(config.readAsStringSync()).toMap();
  return {
    for (final MapEntry(:key, :value)
        in ((read['projects'] as Map?) ?? const {}).entries)
      if ((value as Map)['trust_level'] == 'trusted') key as String,
  };
}
