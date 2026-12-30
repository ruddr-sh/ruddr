import 'dart:io';

import 'package:test/test.dart';

/// Only the agents' folders name an agent (S180; other-agents.md, *The
/// contract*): the server's pieces speak to the contract, and adding an
/// agent adds a folder and a row in the registry. Outside the agents'
/// folders, `lib/src/claude/`, `lib/src/codex/`, `lib/src/antigravity/` and
/// `lib/src/grok/`, and the registry, no line of code names an agent. One
/// name that isn't an agent's code counts for none: claude.ai's links, a
/// site's.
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
    'then none names one.',
    () {
      final naming = [
        for (final file in sources())
          for (final line in file.readAsLinesSync())
            if (!line.trimLeft().startsWith('//') &&
                RegExp('claude|codex', caseSensitive: false).hasMatch(
                  line.replaceAll(RegExp(r'claude\\?\.ai'), ''),
                ))
              '${file.path}: ${line.trim()}',
      ]..sort();

      expect(naming, isEmpty);
    },
  );
}
