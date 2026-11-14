import 'dart:io';

import 'package:ruddr_server/src/agents/codex_hooks.dart';

/// Adds the server's SessionStart hook to Codex's hooks.json (SPEC §8.2):
/// `$CODEX_HOME/hooks.json`, or `~/.codex/hooks.json`. Run it only with the
/// owner's OK: it changes their Codex settings. The entry runs the hook in
/// `$RUDDR_HOOKS` ([codexSessionStartCommand]), so the server's agents
/// reach it from the service or a checkout, and the owner's own Codex
/// sessions run nothing. It takes the place of the entry from before the
/// rename to Ruddr ([formerCodexSessionStartCommand]). Beside it, the one
/// sandbox rule a Codex member needs for `ruddr unit next` and `show`
/// (S79), in `rules/ruddr.rules` ([codexUnitRule]).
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
  // The members' one sandbox rule for `ruddr unit next` and `show` (S79).
  stdout.writeln(
    await installCodexUnitRule(codexHome: codexHome)
        ? 'Wrote $codexHome/rules/ruddr.rules: a Codex member runs '
              '`ruddr unit next` and `ruddr unit show` with no approval'
        : '$codexHome/rules/ruddr.rules already lets a Codex member run '
              '`ruddr unit next` and `ruddr unit show`',
  );
  stdout.writeln(
    'Codex 0.167 runs a new hook only once trusted. Its next start shows '
    '"Hooks need review": choose "Trust all and continue" once, in a Codex '
    'you start yourself, and it records the hook under [hooks.state] in '
    '$codexHome/config.toml. Until then an agent the server launches stops '
    'at that screen.',
  );
}
