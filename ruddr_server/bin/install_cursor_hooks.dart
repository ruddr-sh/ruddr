import 'dart:io';

import 'package:ruddr_server/src/cursor/cursor_hooks.dart';

/// Adds the two entries Ruddr's Cursor agents need to your Cursor's
/// `hooks.json` (S187; other-agents/p11 A): `~/.cursor/hooks.json`. Run it
/// only with the owner's OK: it changes their Cursor settings. Cursor runs
/// the prompt's and the stop's hooks of Ruddr's plugin only when that file
/// names the same events, so each entry names one, and
/// answers as no hook would (`cursorEventEntries`): your own Cursor
/// sessions go on as before, and Ruddr's work stays in its plugin, for its
/// own agents alone.
Future<void> main() async {
  final cursorHome = '${Platform.environment['HOME']}/.cursor';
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
