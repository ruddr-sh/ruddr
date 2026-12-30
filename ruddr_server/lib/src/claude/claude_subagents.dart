import 'dart:io';

import '../transcripts/adapter.dart' show jsonObject, stringOf;
import '../transcripts/launch_reads.dart' show LeftRun;
import '../transcripts/subagent_runs.dart';

/// When a subagent of the Claude session whose transcript is [transcript]
/// last wrote (S823): the newest of their files' dates, each
/// `agent-<id>.jsonl` in the folder `subagents` of the one Claude names
/// after the session, beside its transcript. Null for a session with none.
Future<DateTime?> claudeSubagentsWroteAt(String transcript) async {
  final folder = _folderOf(transcript);
  if (folder == null) return null;
  DateTime? newest;
  try {
    if (!await folder.exists()) return null;
    await for (final file in folder.list(recursive: true, followLinks: false)) {
      final name = file.path.split('/').last;
      if (!name.startsWith(_agent) || !name.endsWith(_lines)) continue;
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

const _lines = '.jsonl';
const _agent = 'agent-';
const _meta = '.meta.json';

/// The folder of the subagents of the Claude session whose transcript is
/// [transcript], theirs in turn among them; null for a path that isn't one.
Directory? _folderOf(String transcript) => transcript.endsWith(_lines)
    ? Directory(
        '${transcript.substring(0, transcript.length - _lines.length)}'
        '/subagents',
      )
    : null;

/// The records Claude keeps of a session's subagents (S974's probe, on Claude
/// Code 2.1.358), its transcript [transcript]: each one's own transcript,
/// `agent-<id>.jsonl`, and what it is, `agent-<id>.meta.json`, written as it
/// starts: its kind, its description, the call that started it and the model
/// it got.
final class ClaudeSubagents implements SubagentRecords {
  ClaudeSubagents(this.transcript);

  final String transcript;

  /// The records read so far, by their ids: what each says of its subagent
  /// stays as it was written.
  final _read = <String, ({String? call, SubagentRecord record})>{};

  @override
  Future<SubagentRecord?> of(LeftRun run) async {
    final folder = _folderOf(transcript);
    if (folder == null) return null;
    if (run.id case final id?) {
      if (!_isId(id)) return null;
      return await _recordOf(folder, id) ?? await _transcriptOf(folder, id);
    }
    final call = run.call;
    if (call == null || !await folder.exists()) return null;
    await for (final file in folder.list(followLinks: false)) {
      final name = file.path.split('/').last;
      if (!name.startsWith(_agent) || !name.endsWith(_meta)) continue;
      final id = name.substring(_agent.length, name.length - _meta.length);
      await _recordOf(folder, id);
      if (_read[id] case (call: final its, :final record) when its == call) {
        return record;
      }
    }
    return null;
  }

  /// What [folder] says subagent [id] is; null for one it doesn't say yet, or
  /// whose file is still being written.
  Future<SubagentRecord?> _recordOf(Directory folder, String id) async {
    if (_read[id] case final read?) return read.record;
    final Map<String, Object?>? meta;
    try {
      meta = jsonObject(
        await File('${folder.path}/$_agent$id$_meta').readAsString(),
      );
    } on FileSystemException {
      return null;
    }
    if (meta == null) return null;
    final record = (
      id: id,
      path: _pathOf(folder, id),
      words: stringOf(meta['description']),
      agentType: stringOf(meta['agentType']),
      model: stringOf(meta['model']),
    );
    _read[id] = (call: stringOf(meta['toolUseId']), record: record);
    return record;
  }

  /// Subagent [id]'s own transcript, of a version that says nothing else of
  /// it; null while it isn't there.
  Future<SubagentRecord?> _transcriptOf(Directory folder, String id) async {
    final path = _pathOf(folder, id);
    return await File(path).exists()
        ? (id: id, path: path, words: null, agentType: null, model: null)
        : null;
  }

  /// Whether [id] can name a file there and no other: a session's transcript
  /// names it, whose words are its agent's.
  static bool _isId(String id) => _id.hasMatch(id);
  static final _id = RegExp(r'^[A-Za-z0-9_-]+$');

  static String _pathOf(Directory folder, String id) =>
      '${folder.path}/$_agent$id$_lines';
}
