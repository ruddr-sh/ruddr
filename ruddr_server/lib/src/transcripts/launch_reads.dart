import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'pager.dart';

/// The model and effort the transcript at [path], of a [kind] agent, names
/// its agent ran with, read back from its end (SPEC §8.5): for Claude, its
/// latest reply's model (its effort it doesn't name); for Codex, its
/// latest turn's model and effort. Nones for a file that names none.
Future<({String? model, String? effort})> launchNamedIn(
  AgentKind kind,
  String path,
) async {
  final file = File(path);
  if (!await file.exists()) return (model: null, effort: null);
  final raf = await file.open();
  try {
    await for (final (offset: _, :text) in linesBefore(
      raf,
      await raf.length(),
    )) {
      if (text == null) continue;
      if (_launchIn(kind, text) case final named?) return named;
    }
  } finally {
    await raf.close();
  }
  return (model: null, effort: null);
}

/// What [line] names of its agent's launch, or null for a line that names
/// none: Claude's reply's model, one Claude made up for a line of its own
/// (`<synthetic>`) aside, or Codex's turn context.
({String? model, String? effort})? _launchIn(AgentKind kind, String line) {
  switch (kind) {
    case AgentKind.claude:
      if (!line.contains('"assistant"')) return null;
      final json = jsonObject(line);
      final message = json?['message'];
      if (json?['type'] != 'assistant' || message is! Map) return null;
      final model = stringOf(message['model']);
      if (model == null || model.isEmpty || model.startsWith('<')) {
        return null;
      }
      return (model: model, effort: null);
    case AgentKind.codex:
      if (!line.contains('"turn_context"')) return null;
      final json = jsonObject(line);
      final payload = json?['payload'];
      if (json?['type'] != 'turn_context' || payload is! Map) return null;
      return (
        model: stringOf(payload['model']),
        effort: stringOf(payload['effort']),
      );
    case AgentKind.unknown:
      return null;
  }
}

/// The background tasks a Claude agent started that haven't ended, as its
/// transcript at [path] tells (SPEC §8.6; S39's probe on Claude Code
/// 2.1.319, S39b's on 2.1.321): a Bash call run in the background names its
/// task in its result, `toolUseResult.backgroundTaskId`, and the agent takes
/// the task's `<task-notification>`, naming it by `<task-id>`, once it
/// ended, as a user line at rest or a queued command mid-turn. A task the
/// agent stops with TaskStop gets no notification: it ends with that call's
/// result, which names it in `toolUseResult.task_id`. Read as the file
/// grows, each read going on from where the last stopped, a line still
/// being written read whole the next time.
final class BackgroundTasks {
  BackgroundTasks(this.path);

  final String path;
  var _offset = 0;
  final _running = <String>{};

  /// The ids of the agent's TaskStop calls whose result hasn't come yet.
  final _stops = <String>{};

  static final _taskId = RegExp(r'<task-id>([^<]+)</task-id>');

  /// Whether one still runs, by the transcript as it is now.
  Future<bool> anyRunning() async {
    final file = File(path);
    if (!await file.exists()) return _running.isNotEmpty;
    final raf = await file.open();
    try {
      final end = await raf.length();
      await raf.setPosition(_offset);
      final pending = <int>[];
      var lineStart = _offset;
      while (lineStart + pending.length < end) {
        final chunk = await raf.read(1024 * 1024);
        if (chunk.isEmpty) break;
        var from = 0;
        for (var i = 0; i < chunk.length; i++) {
          if (chunk[i] != 0x0a) continue;
          pending.addAll(chunk.sublist(from, i));
          _read(utf8.decode(pending, allowMalformed: true));
          lineStart += pending.length + 1;
          pending.clear();
          from = i + 1;
        }
        pending.addAll(chunk.sublist(from));
      }
      // A partial line is read again, whole, next time.
      _offset = lineStart;
    } finally {
      await raf.close();
    }
    return _running.isNotEmpty;
  }

  void _read(String line) {
    final starts = line.contains('backgroundTaskId');
    final ends = line.contains('<task-notification>');
    final stops = line.contains('"TaskStop"');
    final stopped = _stops.isNotEmpty && line.contains('"task_id"');
    if (!starts && !ends && !stops && !stopped) return;
    final json = jsonObject(line);
    if (json == null) return;
    if (stops && json['type'] == 'assistant') {
      for (final block in _blocksOf(json)) {
        if (block case {
          'type': 'tool_use',
          'name': 'TaskStop',
          'id': final String id,
        }) {
          _stops.add(id);
        }
      }
    }
    if (json['type'] == 'user') {
      if (starts) {
        if (json['toolUseResult'] case {
          'backgroundTaskId': final String id,
        } when id.isNotEmpty) {
          _running.add(id);
        }
      }
      if (stopped) {
        // A stop that failed has no task in its result: the task runs on.
        for (final block in _blocksOf(json)) {
          if (block case {
            'type': 'tool_result',
            'tool_use_id': final String call,
          } when _stops.remove(call)) {
            if (json['toolUseResult'] case {'task_id': final String id}) {
              _running.remove(id);
            }
          }
        }
      }
    }
    if (!ends) return;
    // Where the agent takes it: not its enqueue, which it may not take yet.
    final taken = switch (json['type']) {
      'user' => true,
      'attachment' => (json['attachment'] as Map?)?['type'] == 'queued_command',
      _ => false,
    };
    if (!taken) return;
    for (final match in _taskId.allMatches(line)) {
      _running.remove(match[1]);
    }
  }

  /// The content blocks of [json]'s message: none when its content is
  /// text.
  static Iterable<Object?> _blocksOf(Map<String, Object?> json) =>
      switch (json['message']) {
        {'content': final List<Object?> blocks} => blocks,
        _ => const [],
      };
}
