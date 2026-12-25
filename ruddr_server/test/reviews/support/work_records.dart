import 'dart:convert';

import '../../chats/support/link_lines.dart' show claudeToolUse;

/// The line of Claude's Write of the file at [path], made in [cwd] at [at],
/// as its record keeps it: what a chat's review reads its work from (S130).
String claudeWrite(String path, {required String cwd, required DateTime at}) =>
    _inFolder(
      claudeToolUse('toolu_${path.hashCode}', 'Write', {
        'file_path': path,
        'content': 'written\n',
      }, at),
      cwd,
    );

/// The line of Claude's Read of the file at [path], made in [cwd] at [at].
String claudeRead(String path, {required String cwd, required DateTime at}) =>
    _inFolder(
      claudeToolUse('toolu_r${path.hashCode}', 'Read', {'file_path': path}, at),
      cwd,
    );

/// The line of Claude's Bash call running [command] in [cwd] at [at].
String claudeCommand(
  String command, {
  required String cwd,
  required DateTime at,
}) => _inFolder(
  claudeToolUse('toolu_${command.hashCode}', 'Bash', {
    'command': command,
  }, at),
  cwd,
);

/// [line], a Claude record's line, written in [cwd], as each of its lines
/// names the folder it was written in.
String _inFolder(String line, String cwd) => jsonEncode({
  ...jsonDecode(line) as Map<String, Object?>,
  'cwd': cwd,
});
