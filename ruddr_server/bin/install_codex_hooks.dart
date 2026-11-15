import 'dart:io';

import 'package:ruddr_server/src/agents/codex_hooks.dart';

/// Adds the server's SessionStart hook to Codex's hooks.json (SPEC §8.2):
/// `$CODEX_HOME/hooks.json`, or `~/.codex/hooks.json`. Run it only with the
/// owner's OK: it changes their Codex settings. The entry runs the hook in
/// `$RUDDR_HOOKS` ([codexSessionStartCommand]), so the server's agents
/// reach it from the service or a checkout, and the owner's own Codex
/// sessions run nothing. It takes the place of the entry from before the
/// rename to Ruddr ([formerCodexSessionStartCommand]). The members' rule
/// beside it, `rules/ruddr.rules`, is the server's to write as it starts
/// (S107).
Future<void> main() async {
  final environment = Platform.environment;
  final codexHome =
      environment['CODEX_HOME'] ?? '${environment['HOME']}/.codex';
  // The command runs the hook from $RUDDR_HOOKS, which the server sets
  // at launch, so it names no checkout or service folder.
  const command = codexSessionStartCommand;
  final result = await installCodexSessionStartHook(
    codexHome: codexHome,
    command: command,
    replaces: const [formerCodexSessionStartCommand],
  );
  stdout.writeln(switch (result) {
    CodexHookInstall.installed =>
      'Added the SessionStart hook to $codexHome/hooks.json: $command',
    CodexHookInstall.replaced =>
      'The SessionStart hook in $codexHome/hooks.json from before the '
          'rename runs $command now',
    CodexHookInstall.alreadyInstalled =>
      '$codexHome/hooks.json already runs the SessionStart hook: $command',
  });
  stdout.writeln(
    'Codex 0.167 runs a new hook only once trusted. Its next start shows '
    '"Hooks need review": choose "Trust all and continue" once, in a Codex '
    'you start yourself, and it records the hook under [hooks.state] in '
    '$codexHome/config.toml. Until then an agent the server launches stops '
    'at that screen.',
  );
}
