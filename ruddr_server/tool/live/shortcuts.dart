// What a live run records of an agent's skills and commands (S230;
// shortcuts.md; other-agents.md, Contract tests): its lists' talk, as the
// server asks it (ShortcutLists), run by the run's CLI through the
// recorder, in a scratch folder holding the probe's skills and command,
// for a role that leaves out one of them, with a scratch home of its own,
// so no skill of the owner's is recorded. A read that runs its program
// more than once, as Antigravity's (S389), records each run in order; and
// Antigravity's leaves no conversation in its home, which the run checks
// through agy's own list.
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/agents/shortcut_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import 'agents.dart';

/// The probe's skill the run's role leaves out.
const leftOutSkill = 'probe-kiwi';

/// The probe's files in the scratch folder, by their paths there: a skill
/// for Claude, and for Codex, each also the one the role leaves out, and a
/// command of Claude's; Grok reads both folders, and its `commands/` too.
const probeFiles = {
  '.claude/skills/probe-pineapple/SKILL.md': _pineapple,
  '.claude/skills/$leftOutSkill/SKILL.md': _kiwi,
  '.claude/commands/probe-mango.md': _mango,
  '.agents/skills/probe-pineapple/SKILL.md': _pineapple,
  '.agents/skills/$leftOutSkill/SKILL.md': _kiwi,
};

const _pineapple =
    '---\nname: probe-pineapple\n'
    'description: Reply with the word PINEAPPLE when asked to use it.\n'
    '---\nReply with exactly one word: PINEAPPLE.\n';
const _kiwi =
    '---\nname: $leftOutSkill\n'
    'description: Reply with the word KIWI when asked to use it.\n'
    '---\nReply with exactly one word: KIWI.\n';
const _mango =
    '---\ndescription: Reply with the word MANGO.\n---\n'
    'Reply with exactly one word: MANGO.\n';

/// The skill of the scratch home's own, in each agent's user scope.
const _user =
    '---\nname: probe-user\n'
    'description: Reply with the word LIME when asked to use it.\n'
    '---\nReply with exactly one word: LIME.\n';

/// Records [agent]'s lists' talk into [out]'s `shortcuts.jsonl`, run by
/// [cli]: in a scratch folder in [out] holding [probeFiles], a git
/// repository, for a role that leaves out [leftOutSkill]; with its home a
/// scratch one there holding a skill of its user scope's.
Future<void> recordShortcuts(
  LiveAgent agent,
  String out, {
  required String cli,
  void Function(String line) note = print,
}) async {
  await Directory(out).create(recursive: true);
  final scratch = await Directory(out).createTemp('shortcuts.');
  try {
    final work = await Directory('${scratch.path}/work').create();
    for (final MapEntry(key: path, value: text) in probeFiles.entries) {
      final file = File('${work.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }
    final git = await Process.run('git', ['init', '-q', work.path]);
    if (git.exitCode != 0) throw StateError('git init: ${git.stderr}');
    final home = await Directory('${scratch.path}/home').create();
    // Claude's and Codex's own folders there, which Codex needs before it
    // starts.
    await Directory('${home.path}/.claude').create();
    await Directory('${home.path}/.codex').create();
    for (final path in const [
      '.claude/skills/probe-user/SKILL.md',
      '.agents/skills/probe-user/SKILL.md',
      '.gemini/config/skills/probe-user/SKILL.md',
      '.grok/skills/probe-user/SKILL.md',
    ]) {
      final file = File('${home.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(_user);
    }
    // Its login there, for an agent that finds it under its home alone.
    await agent.talkHome?.call(home.path, Platform.environment['HOME']!);
    final recorder = '${Directory.current.path}/tool/live/record_process.dart';
    // Each of its runs in order, as a read that runs its program more than
    // once records them, as Antigravity's (S389).
    final recording = File('$out/shortcuts.jsonl');
    if (await recording.exists()) await recording.delete();
    final lists = ShortcutLists(
      programs: {
        agent.kind: [
          'env',
          'HOME=${home.path}',
          if (agent.kind == AgentKind.claude)
            'CLAUDE_CONFIG_DIR=${home.path}/.claude',
          if (agent.kind == AgentKind.codex) 'CODEX_HOME=${home.path}/.codex',
          if (agent.kind == AgentKind.grok) 'GROK_HOME=${home.path}/.grok',
          for (final MapEntry(:key, :value) in agent.updaterOff.entries)
            '$key=$value',
          Platform.resolvedExecutable,
          recorder,
          '--append',
          recording.path,
          cli,
        ],
      },
      versionOf: (_) => null,
      log: note,
    );
    try {
      final listed = await lists
          .watch(
            agent.kind,
            work.path,
            LeftOut.of(
              AgentRole(
                name: 'probe',
                agent: agent.kind,
                skillsOff: const [leftOutSkill],
              ),
              agent.kind,
            ),
          )
          .last;
      note(
        '${agent.name}: its lists, ${listed.skills.length} skills and '
        '${listed.commands.length} commands, '
        '${programOf(agent.kind)!.name}\'s',
      );
    } finally {
      await lists.close();
    }
    if (agent.kind == AgentKind.antigravity) {
      await _noConversationLeft(cli, home.path, work.path);
    }
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// Fails unless agy's own list of the conversations in [home] holds none
/// once its lists were read in [work] (S389): the one its ACP opened for
/// its commands was removed.
Future<void> _noConversationLeft(String cli, String home, String work) async {
  final listed = await Process.run(
    'env',
    ['HOME=$home', cli, 'conversations', 'list', '--limit', '0'],
    workingDirectory: work,
  );
  if (listed.exitCode != 0 ||
      !'${listed.stdout}'.contains('No saved conversations found.')) {
    throw StateError(
      'agy kept a conversation of its lists\' read: ${listed.stdout}'
      '${listed.stderr}',
    );
  }
}
