import 'dart:io';

import 'package:command_server/src/agents/codex_hooks.dart';

/// Adds the server's SessionStart hook to Codex's hooks.json (SPEC §8.2):
/// `$CODEX_HOME/hooks.json`, or `~/.codex/hooks.json`. Run it only with the
/// owner's OK: it changes their Codex settings.
Future<void> main() async {
  final environment = Platform.environment;
  final codexHome =
      environment['CODEX_HOME'] ?? '${environment['HOME']}/.codex';
  final hook = File.fromUri(
    Platform.script.resolve('../hooks/on-session-start.sh'),
  ).absolute.path;
  // Codex runs the command through a shell: quote the path, which may hold
  // spaces.
  final command = "'${hook.replaceAll("'", r"'\''")}'";
  final result = await installCodexSessionStartHook(
    codexHome: codexHome,
    command: command,
  );
  stdout.writeln(switch (result) {
    CodexHookInstall.installed =>
      'Added the SessionStart hook $command to $codexHome/hooks.json.',
    CodexHookInstall.alreadyInstalled =>
      '$codexHome/hooks.json already runs $command at SessionStart.',
  });
  stdout.writeln(
    'Codex 0.167 runs a new hook only once trusted. Its next start shows '
    '"Hooks need review": choose "Trust all and continue" once, in a Codex '
    'you start yourself, and it records the hook under [hooks.state] in '
    '$codexHome/config.toml. Until then an agent the server launches stops '
    'at that screen.',
  );
}
