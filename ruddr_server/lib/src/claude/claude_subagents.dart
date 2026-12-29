import 'dart:io';

/// When a subagent of the Claude session whose transcript is [transcript]
/// last wrote (S823): the newest of their files' dates, each
/// `agent-<id>.jsonl` in the folder `subagents` of the one Claude names
/// after the session, beside its transcript. Null for a session with none.
Future<DateTime?> claudeSubagentsWroteAt(String transcript) async {
  const lines = '.jsonl';
  if (!transcript.endsWith(lines)) return null;
  final session = transcript.substring(0, transcript.length - lines.length);
  final folder = Directory('$session/subagents');
  DateTime? newest;
  try {
    if (!await folder.exists()) return null;
    await for (final file in folder.list(recursive: true, followLinks: false)) {
      final name = file.path.split('/').last;
      if (!name.startsWith('agent-') || !name.endsWith(lines)) continue;
      final stat = await file.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      if (newest == null || stat.modified.isAfter(newest)) {
        newest = stat.modified;
      }
    }
  } on FileSystemException {
    // A folder that goes as it's read tells what it told so far.
  }
  return newest;
}
