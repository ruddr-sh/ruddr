import 'dart:io';

import 'package:ruddr_server/src/agents/installer_arguments.dart';
import 'package:ruddr_server/src/cursor/cursor_hooks.dart';

/// Adds the two entries Ruddr's Cursor agents need to your Cursor's
/// `hooks.json` (S187; other-agents/p11 A): `~/.cursor/hooks.json`. Run it
/// only with the owner's OK: it changes their Cursor settings. Cursor runs
/// the prompt's and the stop's hooks of Ruddr's plugin only when that file
/// names the same events, so each entry names one, and
/// answers as no hook would (`cursorEventEntries`): your own Cursor
/// sessions go on as before, and Ruddr's work stays in its plugin, for its
/// own agents alone. It takes no argument: `--help` prints what it
/// changes, and any other argument that and the argument, changing nothing
/// (L312; [installerHelpExit]).
Future<void> main(List<String> arguments) async {
  final cursorHome = '${Platform.environment['HOME']}/.cursor';
  if (installerHelpExit(arguments, _help(cursorHome)) case final code?) {
    exitCode = code;
    return;
  }
  final result = await installCursorEventHooks(cursorHome: cursorHome);
  stdout.writeln(switch (result) {
    CursorHooksInstall.installed =>
      'Added ${cursorEventEntries.keys.join(', ')} to '
          '$cursorHome/hooks.json, each answering as no hook would',
    CursorHooksInstall.alreadyInstalled =>
      '$cursorHome/hooks.json already names '
          '${cursorEventEntries.keys.join(', ')}',
  });
}

/// What the installer changes in [cursorHome], and how it's run.
String _help(String cursorHome) =>
    '''
Usage: dart run bin/install_cursor_hooks.dart [--help]

Adds an entry for each of ${cursorEventEntries.keys.join(', ')}, each answering
as no hook would, after the entries in your Cursor's
  $cursorHome/hooks.json
Cursor runs the hooks of Ruddr's plugin, for Ruddr's agents alone, only
when that file names the same events, and your own Cursor sessions go on
as before. The file as it was stays beside it as hooks.json.bak-<ms>.
Run it only with the owner's OK.

  -h, --help  Prints this and changes nothing.
''';
