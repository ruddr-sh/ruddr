import 'dart:io';

import '../agents/left_out.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';

/// Cursor's skills and commands (S230; shortcuts.md, Each agent lists its
/// own; probed on 2026.11.22): its ACP agent, asked for a new session in
/// the folder it runs in, sends `available_commands_update` with its own
/// commands, your team's from its dashboard, and its skills, yours and the
/// project's, each by its name and description alone: it doesn't say
/// which is which, nor where each comes from, so each goes in both lists,
/// as its terminal runs both as `/name` (the coordinator's answer 3). It
/// needs your login; no prompt goes in.
///
/// It runs on a copy of your Cursor config that the lists keep, its login
/// linked, since its session rewrites the config's default model's effort
/// (S230's probe: xhigh to high), so your own config is never written
/// (answer 5). Its session joins ACP's own list in that copy, never its
/// CLI's chats, so neither its resume list nor Bring in shows it.
final class CursorShortcuts extends ShortcutPart {
  /// Its config's copy made from the config under [home], the user's home,
  /// `~/.cursor/cli-config.json`, and its login there,
  /// `~/.config/cursor/auth.json`: the server's own home when not given.
  const CursorShortcuts({this.home});

  final String? home;

  @override
  List<String> flagsFor(LeftOut leftOut) => const ['acp'];

  @override
  bool get jsonRpc => true;

  /// `XDG_CONFIG_HOME` on a copy of your config, made afresh in [folder],
  /// its login linked, not copied.
  @override
  Future<Map<String, String>> environmentFor(
    LeftOut leftOut,
    String folder,
  ) async {
    final owner = home ?? Platform.environment['HOME'];
    final config = await Directory(
      '$folder/cursor-config/cursor',
    ).create(recursive: true);
    if (owner != null) {
      final settings = File('$owner/.cursor/cli-config.json');
      if (await settings.exists()) {
        await settings.copy('${config.path}/cli-config.json');
      }
      final login = Link('${config.path}/auth.json');
      if (!await login.exists()) {
        await login.create('$owner/.config/cursor/auth.json');
      }
    }
    return {'XDG_CONFIG_HOME': '$folder/cursor-config'};
  }

  @override
  Future<AgentLists> read(AccountTalk talk, {String? version}) async {
    await talk.call('initialize', {
      'protocolVersion': 1,
      'clientCapabilities': {
        'fs': {'readTextFile': false, 'writeTextFile': false},
        'terminal': false,
      },
    });
    final update = talk.next(
      (message) => switch (message) {
        {
          'method': 'session/update',
          'params': {
            'update': {'sessionUpdate': 'available_commands_update'},
          },
        } =>
          true,
        _ => false,
      },
    );
    // Its own folder, where the talk runs: no path in what's said. A session
    // it refuses or drops fails the read, and the list it never sent with
    // it, failing as the talk ends, is no error of the server's.
    try {
      await talk.call('session/new', {'cwd': '.', 'mcpServers': <Object?>[]});
    } on Object {
      update.ignore();
      rethrow;
    }
    final listed = switch (await update) {
      {
        'params': {
          'update': {'availableCommands': final Object? commands},
        },
      } =>
        objectsIn(commands),
      _ => const <Map<String, Object?>>[],
    };
    List<AgentShortcut> as(ShortcutKind kind) => eachOnce([
      for (final command in listed)
        if (textIn(command['name']) case final name?)
          AgentShortcut(
            kind: kind,
            name: name,
            description: textIn(command['description']) ?? '',
            hint: switch (command['input']) {
              {'hint': final String hint} when hint.trim().isNotEmpty => hint,
              _ => null,
            },
            source: ShortcutSource.unknown,
          ),
    ]);
    return (skills: as(ShortcutKind.skill), commands: as(ShortcutKind.command));
  }
}
