import 'dart:io';

import 'package:ruddr_server/src/agents/installer_arguments.dart';
import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:ruddr_server/src/codex/codex_usage.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';

/// Adds the server's SessionStart and PermissionRequest hooks to Codex's
/// hooks.json (SPEC §8.2; S189): `$CODEX_HOME/hooks.json`, or
/// `~/.codex/hooks.json`. Run it only with the owner's OK: it changes their
/// Codex settings. Each entry runs its hook in `$RUDDR_HOOKS`
/// ([codexSessionStartCommand], [codexPermissionCommand]), so the server's
/// agents reach it from the service or a checkout, and the owner's own
/// Codex sessions run nothing. The SessionStart entry takes the place of
/// the one from before the rename to Ruddr
/// ([formerCodexSessionStartCommand]). Codex runs a hook only once trusted:
/// the installer trusts the PermissionRequest entry through Codex's own
/// app server, its hash under `[hooks.state]` in `config.toml`
/// ([trustCodexHook]), so no Codex start asks to review it. The members'
/// rule beside them, `rules/ruddr.rules`, is the server's to write as it
/// starts (S107). It takes no argument: `--help` prints what it changes,
/// and any other argument that and the argument, changing nothing (L312;
/// [installerHelpExit]).
Future<void> main(List<String> arguments) async {
  final environment = Platform.environment;
  final codexHome =
      environment['CODEX_HOME'] ?? '${environment['HOME']}/.codex';
  if (installerHelpExit(arguments, _help(codexHome)) case final code?) {
    exitCode = code;
    return;
  }
  final [session, permission] = await installCodexHooks(
    codexHome: codexHome,
    entries: const [codexSessionStartEntry, codexPermissionEntry],
  );
  // Each command runs its hook from $RUDDR_HOOKS, which the server sets at
  // launch, so it names no checkout or service folder.
  const sessionCommand = codexSessionStartCommand;
  stdout.writeln(switch (session) {
    CodexHookInstall.installed =>
      'Added the SessionStart hook to $codexHome/hooks.json: $sessionCommand',
    CodexHookInstall.replaced =>
      'The SessionStart hook in $codexHome/hooks.json from before the '
          'rename runs $sessionCommand now',
    CodexHookInstall.alreadyInstalled =>
      '$codexHome/hooks.json already runs the SessionStart hook: '
          '$sessionCommand',
  });
  const permissionCommand = codexPermissionCommand;
  final matcher = codexPermissionEntry.matcher;
  final timeout = codexPermissionEntry.timeout;
  stdout.writeln(switch (permission) {
    CodexHookInstall.installed || CodexHookInstall.replaced =>
      'Added the PermissionRequest hook to $codexHome/hooks.json, for '
          '$matcher, waiting up to $timeout s: $permissionCommand',
    CodexHookInstall.alreadyInstalled =>
      '$codexHome/hooks.json already runs the PermissionRequest hook: '
          '$permissionCommand',
  });
  final folder = await Directory.systemTemp.createTemp('ruddr-codex-trust.');
  try {
    final trust = await talkWith(
      ['codex', ...CodexAccount.readFlags],
      'Codex',
      (talk) async {
        await CodexAccount.initialize(talk);
        return trustCodexHook(
          talk,
          entry: codexPermissionEntry,
          cwd: folder.path,
        );
      },
      folder: folder.path,
      wait: const Duration(minutes: 1),
      environment: {'CODEX_HOME': codexHome},
    );
    stdout.writeln(switch (trust) {
      CodexHookTrust.trusted =>
        'Codex trusts the PermissionRequest hook now: its hash is under '
            '[hooks.state] in $codexHome/config.toml',
      CodexHookTrust.alreadyTrusted =>
        'Codex trusted the PermissionRequest hook already',
      CodexHookTrust.notListed =>
        'Codex lists no PermissionRequest hook running '
            '$permissionCommand. ${_byHand('it')}',
    });
  } on AccountException catch (error) {
    stdout.writeln(
      'Codex couldn\'t trust the PermissionRequest hook: ${error.message}. '
      '${_byHand('it')}',
    );
  } finally {
    await folder.delete(recursive: true);
  }
  if (session != CodexHookInstall.alreadyInstalled) {
    stdout.writeln(
      'Codex runs a new hook only once trusted, the SessionStart hook too. '
      '${_byHand('that hook')} It records the hook under [hooks.state] in '
      '$codexHome/config.toml.',
    );
  }
}

/// What the installer changes in [codexHome], and how it's run.
String _help(String codexHome) =>
    '''
Usage: dart run bin/install_codex_hooks.dart [--help]

Adds Ruddr's hooks to Codex, for the agents Ruddr's server launches; your
own Codex sessions run nothing of them. In Codex's folder,
  $codexHome
(\$CODEX_HOME, else ~/.codex), it changes:
  hooks.json   the SessionStart entry, and the PermissionRequest one for
               Bash; the file as it was stays beside it as
               hooks.json.bak-<ms>
  config.toml  under [hooks.state], Codex's trust of the PermissionRequest
               entry, which Codex's own app server writes: it starts Codex
Run it only with the owner's OK.

  -h, --help  Prints this and changes nothing.
''';

/// How you trust [hook] yourself, and what happens until you do.
String _byHand(String hook) =>
    'Its next start shows "Hooks need review": choose "Trust all and '
    'continue" once, in a Codex you start yourself. Until then an agent the '
    'server launches stops at that screen, and $hook doesn\'t run.';
