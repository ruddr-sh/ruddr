import 'dart:convert';

import '../agents/left_out.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import 'claude_left_out.dart';

/// Claude Code's skills and commands (S230; shortcuts.md, Each agent lists
/// its own; probed on 2.1.332): a headless Claude, which saves no session
/// and is sent no message, answers `initialize` with its `commands`, its
/// skills among them; `get_skills_dialog` with the rows of its /skills
/// menu, each skill of yours, the project's, a plugin's or claude.ai's with
/// where it comes from and whether it's listed as a command; and
/// `reload_skills` with the skills its model can run, its own built-in ones
/// marked. A skill is a command its menu lists, or a built-in one
/// `reload_skills` marks; every other command is a command.
///
/// It runs with your settings, so your skills and plugins and what you
/// turned off count, but with every hook off, yours and Ruddr's, and no
/// MCP server started; and without Ruddr's plugins, so Ruddr's own skills
/// stay out. What the chat's role leaves out is off in its settings, as
/// its launch turns it off (ClaudeLeftOut).
final class ClaudeShortcuts extends ShortcutPart {
  const ClaudeShortcuts();

  /// Its flags for a list's talk, before its settings: printing, control
  /// requests in and out as JSON lines, no MCP server, and no session saved.
  static const listFlags = [
    '-p',
    '--input-format',
    'stream-json',
    '--output-format',
    'stream-json',
    '--verbose',
    '--strict-mcp-config',
    '--no-session-persistence',
  ];

  @override
  List<String> flagsFor(LeftOut leftOut) => [
    ...listFlags,
    '--settings',
    jsonEncode({
      'disableAllHooks': true,
      if (leftOut.skills.isNotEmpty)
        'skillOverrides': {for (final skill in leftOut.skills) skill: 'off'},
    }),
  ];

  /// The claude.ai connectors left out with them, as its launch leaves them
  /// out.
  @override
  Map<String, String> environmentFor(LeftOut leftOut) => leftOut.env;

  @override
  Future<AgentLists> read(
    AccountTalk talk, {
    String? version,
    required TalkAgain again,
  }) async {
    final initialized = await talk.control('initialize', {});
    final menu = await talk.control('get_skills_dialog', {});
    final reloaded = await talk.control('reload_skills', {});
    final listed = <String, Map<String, Object?>>{};
    for (final row in objectsIn(menu['skills'])) {
      if (row['advertised'] != true) continue;
      for (final name in {row['name'], row['display_name']}) {
        if (textIn(name) case final name?) listed[name] ??= row;
      }
    }
    final builtIn = {
      for (final row in objectsIn(reloaded['skills']))
        if (row['builtin'] == true) ?textIn(row['name']),
    };
    final skills = <AgentShortcut>[];
    final commands = <AgentShortcut>[];
    for (final command in objectsIn(initialized['commands'])) {
      final name = textIn(command['name']);
      if (name == null) continue;
      AgentShortcut shortcut(ShortcutKind kind, ShortcutSource source) =>
          AgentShortcut(
            kind: kind,
            name: name,
            description: textIn(command['description']) ?? '',
            hint: textIn(command['argumentHint']),
            source: source,
            plugin: source == ShortcutSource.plugin && name.contains(':')
                ? name.substring(0, name.indexOf(':'))
                : null,
          );
      if (listed[name] case final row?) {
        skills.add(shortcut(ShortcutKind.skill, sourceOf(row['source'])));
      } else if (builtIn.contains(name)) {
        skills.add(shortcut(ShortcutKind.skill, ShortcutSource.agent));
      } else {
        commands.add(
          shortcut(
            ShortcutKind.command,
            command['builtin'] == true
                ? ShortcutSource.agent
                : ShortcutSource.unknown,
          ),
        );
      }
    }
    return (skills: eachOnce(skills), commands: eachOnce(commands));
  }

  /// Where a row of its /skills menu says its skill comes from.
  static ShortcutSource sourceOf(Object? label) => switch (label) {
    'user' => ShortcutSource.user,
    'project' => ShortcutSource.project,
    'plugin' => ShortcutSource.plugin,
    'claude.ai sync' => ShortcutSource.synced,
    'built-in' || 'bundled' => ShortcutSource.agent,
    'policy' || 'managed' => ShortcutSource.admin,
    _ => ShortcutSource.unknown,
  };
}
