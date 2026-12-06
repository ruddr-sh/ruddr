import 'dart:io';

import 'package:test/test.dart';

/// Only the agents' folders name an agent (S180; other-agents.md, *The
/// contract*): the server's pieces speak to the contract, and adding an
/// agent adds a folder and a row in the registry. Outside the agents'
/// folders, `lib/src/claude/`, `lib/src/codex/`, `lib/src/antigravity/` and
/// `lib/src/grok/`, and the registry, a line of code names an agent only
/// in the entry points from before S180 that S179's contract suite and the
/// wire still call by an agent's name, each delegating to the contract.
/// Two names that aren't an agent's code count for none: the subscriptions'
/// table model, ClaudeSubscription, which only a migration renames, and
/// claude.ai's links, a site's.
void main() {
  /// The agents' folders and the registry, which name the agents.
  bool isTheAgents(String path) =>
      path.startsWith('lib/src/claude/') ||
      path.startsWith('lib/src/codex/') ||
      path.startsWith('lib/src/antigravity/') ||
      path.startsWith('lib/src/grok/') ||
      path == 'lib/src/agents/agent_programs.dart';

  /// The server's own code, its generated wire aside, by path.
  List<File> sources() => [
    for (final entry in Directory('lib').listSync(recursive: true))
      if (entry is File &&
          entry.path.endsWith('.dart') &&
          !entry.path.startsWith('lib/src/generated/') &&
          !isTheAgents(entry.path))
        entry,
  ];

  test(
    'Given the server\'s code outside the agents\' folders, '
    'when each line of code is read for an agent\'s name, its comments left out, '
    'then only the entry points from before S180 name one.',
    () {
      final naming = [
        for (final file in sources())
          for (final line in file.readAsLinesSync())
            if (!line.trimLeft().startsWith('//') &&
                RegExp('claude|codex', caseSensitive: false).hasMatch(
                  line
                      .replaceAll('ClaudeSubscription', '')
                      .replaceAll(RegExp(r'claude\\?\.ai'), ''),
                ))
              '${file.path}: ${line.trim()}',
      ]..sort();

      expect(naming, [
        'lib/src/agents/outside_sessions.dart: ClaudeSessions.projectOf(folder);',
        'lib/src/agents/outside_sessions.dart: import \'../claude/claude_sessions.dart\';',
        'lib/src/agents/outside_sessions.dart: static String claudeProjectOf(String folder) =>',
        'lib/src/machine/machine_endpoint.dart: Future<void> resetCodex(Session session) =>',
        'lib/src/machine/machine_endpoint.dart: await RuddrServices.machine.resetCodex();',
        'lib/src/machine/machine_service.dart: Future<void> resetCodex() => resetUsage(AgentKind.codex);',
        'lib/src/machine/provider_accounts.dart: AgentKind.claude: ?claude,',
        'lib/src/machine/provider_accounts.dart: AgentKind.codex: ?codex,',
        'lib/src/machine/provider_accounts.dart: Future<(UsageReset, UsageReading?)> resetCodex() => reset(AgentKind.codex);',
        'lib/src/machine/provider_accounts.dart: Future<TokenCheck> checkClaudeToken(String token) =>',
        'lib/src/machine/provider_accounts.dart: Future<UsageReading?> readClaude() => read(AgentKind.claude);',
        'lib/src/machine/provider_accounts.dart: Future<UsageReading?> readCodex() => read(AgentKind.codex);',
        'lib/src/machine/provider_accounts.dart: List<String>? claude,',
        'lib/src/machine/provider_accounts.dart: List<String>? claudeCheck,',
        'lib/src/machine/provider_accounts.dart: List<String>? codex,',
        'lib/src/machine/provider_accounts.dart: checkToken(AgentKind.claude, token);',
        'lib/src/machine/provider_accounts.dart: checks = {...checks, AgentKind.claude: ?claudeCheck},',
      ]);
    },
  );
}
