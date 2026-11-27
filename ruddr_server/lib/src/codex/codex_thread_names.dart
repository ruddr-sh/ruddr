import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../transcripts/adapter.dart';
import '../transcripts/file_tail.dart';
import '../transcripts/session_titles.dart';

/// Codex's names for its threads, its sessions' titles (S197): the lines
/// of `session_index.jsonl` beside its sessions, `{id, thread_name,
/// updated_at}`, one appended for each naming, as Codex 0.169 writes them
/// (test/contract/kits/codex/session_index.jsonl): its own after a
/// thread's first message, and each `/rename`. A thread's newest line
/// wins. Read rather than `state_5.sqlite`, whose file name carries its
/// schema's version; read once for every thread, then followed as Codex
/// appends to it, so a name it gives mid-run shows at once.
final class CodexThreadNames implements TitleIndex {
  /// Reads the index in [codexHome] and follows it; one that isn't there
  /// yet is read from its start once it appears.
  CodexThreadNames(String codexHome, {void Function(String message)? log})
    : path = '$codexHome/session_index.jsonl',
      _log = log ?? ((_) {}) {
    read = _start();
  }

  final String path;
  final void Function(String message) _log;

  /// Each thread's newest name, by its id.
  final _names = <String, String>{};
  final _titled = StreamController<String>.broadcast();
  FileTail? _tail;
  StreamSubscription<List<TailLine>>? _lines;
  var _closed = false;

  @override
  late final Future<void> read;

  @override
  String? of(String session) => _names[session];

  @override
  Stream<String> get titled => _titled.stream;

  /// Reads the index's whole lines, then follows it from their end.
  Future<void> _start() async {
    var from = 0;
    try {
      final bytes = await File(path).readAsBytes();
      from = bytes.lastIndexOf(0x0a) + 1;
      final text = utf8.decode(bytes.sublist(0, from), allowMalformed: true);
      for (final line in const LineSplitter().convert(text)) {
        _take(line, tell: false);
      }
    } on PathNotFoundException {
      // Codex has named no thread here yet.
    } on FileSystemException catch (error) {
      _log('could not read $path: $error');
    }
    if (_closed) return;
    final tail = _tail = FileTail(path, from: from, log: _log);
    _lines = tail.lines.listen((lines) {
      for (final line in lines) {
        _take(line.text, tell: true);
      }
    });
  }

  /// Takes [line]'s name as its thread's newest, telling it when [tell]
  /// and it differs from the one before. A line that names no thread, or
  /// gives it a blank name, is none.
  void _take(String? line, {required bool tell}) {
    if (line == null) return;
    if (jsonObject(line) case {
      'id': final String id,
      'thread_name': final String name,
    } when name.trim().isNotEmpty && _names[id] != name) {
      _names[id] = name;
      if (tell && !_closed) _titled.add(id);
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await read;
    await _lines?.cancel();
    await _tail?.close();
    await _titled.close();
  }
}
