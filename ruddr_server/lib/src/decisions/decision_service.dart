import 'dart:async';
import 'dart:io';

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../team/team_service.dart';
import 'decision_markdown.dart';

/// The decisions (SPEC §25; decisions.md): the agent opens one through the
/// agents' CLI and reads it back, and the app follows them and reads their
/// versions.
///
/// A decision is its folder, `decisions/<project>/<topic>/<code>/` in the
/// server's data directory, with each version as `v<N>.md`, the Markdown
/// as sent, and one pointer row ([Decision]). Every write is taken whole,
/// one at a time, in the order the server takes it: a version is written
/// once and never changed, and the row follows the folder, never ahead of
/// it, so a folder left without one still holds its code, and a code is
/// never given twice in a topic. Nothing goes into the project's
/// repository.
///
/// A caller of the CLI acts in its chat's project: a decision's id there is
/// `<topic>/<code>`, as `shell/p8`.
final class DecisionService {
  DecisionService({
    required this.directory,
    required this.withSession,
    required this.team,
  });

  /// The server's data directory: the decisions' folders are under its
  /// `decisions/`.
  final String directory;
  final WithSession withSession;

  /// Who calls, from the token a call of the CLI carries (§20).
  final TeamService team;

  /// The pointer rows, by id, in the order they were opened.
  final _rows = <int, Decision>{};

  final _changes = StreamController<DecisionEvent>.broadcast(sync: true);

  /// The writes, one at a time, in the order the server took them.
  Future<void> _writing = Future.value();

  /// Whether the rows kept were read: every call waits for it.
  final _read = Completer<void>();
  var _isRead = false;

  /// A topic: lowercase letters, digits and `-`.
  static final _topic = RegExp(r'^[a-z0-9-]+$');

  /// A decision's id in its project: its topic, then its code.
  static final _id = RegExp(r'^([a-z0-9-]+)/([pc][1-9][0-9]*)$');

  /// Reads the rows kept.
  Future<void> start() async {
    try {
      final rows = await withSession(
        (session) => Decision.db.find(session, orderBy: (t) => t.id),
      );
      _rows
        ..clear()
        ..addEntries([for (final row in rows) MapEntry(row.id!, row)]);
      _isRead = true;
      if (!_read.isCompleted) _read.complete();
    } on Object catch (error, stack) {
      if (!_read.isCompleted) _read.completeError(error, stack);
      rethrow;
    }
  }

  /// Ends the decisions' streams.
  Future<void> close() => _changes.close();

  /// Opens a decision in [topic] of the caller's project, its version 1
  /// [markdown] (decisionBlocks), as `ruddr decision open` does: one its
  /// agent waits for with [waits], else one it goes on meanwhile with
  /// [goesOnWith], one of its options; a check, [DecisionKind.check], is
  /// either waited for or not blocking. Its code is the topic's next:
  /// `pN`, or `cN` for a check. Returns the CLI's line, as
  /// `shell/p8 · waiting · v1`, or `round2/c1 · not blocking` for a check.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a chat of no project, a topic that isn't
  /// lowercase letters, digits and `-`, [waits] and [goesOnWith] together,
  /// neither for a decision, [goesOnWith] for a check or naming none of its
  /// options, or Markdown decisionBlocks refuses.
  Future<String> open(
    String token, {
    required String topic,
    required DecisionKind kind,
    required bool waits,
    String? goesOnWith,
    required String markdown,
  }) async {
    final caller = await _callerOf(token);
    if (!_topic.hasMatch(topic)) {
      throw _invalid(
        'topic "$topic": a topic is lowercase letters, digits and -',
      );
    }
    if (kind == DecisionKind.unknown) throw _invalid('no such kind');
    if (waits && goesOnWith != null) {
      throw _invalid('--waits and --goes-on-with don\'t go together');
    }
    if (kind == DecisionKind.check && goesOnWith != null) {
      throw _invalid('a check has no option to go on with');
    }
    if (kind != DecisionKind.check && !waits && goesOnWith == null) {
      throw _invalid(
        'a decision is waited for (--waits) or goes on with an option '
        '(--goes-on-with)',
      );
    }
    final blocks = decisionBlocks(markdown, kind);
    if (goesOnWith != null &&
        !blocks.skip(2).any((block) => block.id == goesOnWith)) {
      throw _invalid('no option "$goesOnWith" to go on with');
    }
    final opened = _writing.then(
      (_) => _open(
        Decision(
          projectId: caller.projectId,
          topic: topic,
          code: '',
          chatId: caller.chatId,
          state: waits ? DecisionState.waiting : DecisionState.notBlocking,
          kind: kind,
          latestVersion: 1,
          goesOnWith: goesOnWith,
          folder: '',
        ),
        markdown,
      ),
    );
    _writing = opened.then<void>((_) {}, onError: (Object _) {});
    final row = await opened;
    final line = '${_idOf(row)} · ${_openedState(row)}';
    return kind == DecisionKind.check ? line : '$line · v${row.latestVersion}';
  }

  /// Writes [draft]'s folder with [markdown] as its v1.md, under the
  /// topic's next code, then its row, and tells the watchers.
  Future<Decision> _open(Decision draft, String markdown) async {
    await _read.future;
    final prefix = draft.kind == DecisionKind.check ? 'c' : 'p';
    final topicFolder = 'decisions/${draft.projectId}/${draft.topic}';
    final code = '$prefix${await _lastNumber(draft, prefix, topicFolder) + 1}';
    final folder = '$topicFolder/$code';
    await Directory('$directory/$folder').create(recursive: true);
    await _writeOnce('$directory/$folder/v1.md', markdown);
    final row = await withSession(
      (session) => Decision.db.insertRow(
        session,
        draft.copyWith(code: code, folder: folder),
      ),
    );
    _rows[row.id!] = row;
    if (!_changes.isClosed) {
      _changes.add(
        DecisionEvent(kind: DecisionEventKind.changed, decision: row),
      );
    }
    return row;
  }

  /// The highest number [prefix]'s codes took in [draft]'s topic, by its
  /// rows and by the folders in [topicFolder], those left without a row
  /// included; 0 for none.
  Future<int> _lastNumber(
    Decision draft,
    String prefix,
    String topicFolder,
  ) async {
    final code = RegExp('^$prefix([1-9][0-9]*)\$');
    var last = 0;
    void take(String name) {
      final number = int.tryParse(code.firstMatch(name)?.group(1) ?? '');
      if (number != null && number > last) last = number;
    }

    for (final row in _rows.values) {
      if (row.projectId == draft.projectId && row.topic == draft.topic) {
        take(row.code);
      }
    }
    final folder = Directory('$directory/$topicFolder');
    if (await folder.exists()) {
      await for (final entry in folder.list(followLinks: false)) {
        take(_nameOf(entry));
      }
    }
    return last;
  }

  /// Writes [text] to [path] whole, through a part file beside it, once:
  /// a version already there is never changed.
  static Future<void> _writeOnce(String path, String text) async {
    if (await File(path).exists()) {
      throw StateError('$path is written already');
    }
    final part = File('$path.part');
    await part.writeAsString(text, flush: true);
    await part.rename(path);
  }

  /// Version [version] of the caller's decision [id], the latest when
  /// null, as `ruddr decision show` prints it: a line with its id, its
  /// state and the version's number, then the version's Markdown as sent.
  ///
  /// Throws [AgentException]: `unauthorized` as [open]; `invalid` for an
  /// id that isn't `<topic>/<code>`; `notFound` for no such decision in the
  /// caller's project, or no such version of it.
  Future<String> show(String token, String id, {int? version}) async {
    final row = _rowOf(await _callerOf(token), id);
    final number = version ?? row.latestVersion;
    final markdown = await _versionOf(row, number);
    return '${_idOf(row)} · ${_openedState(row)} · v$number\n$markdown';
  }

  /// The caller's project's open decisions, waited for or not blocking,
  /// in the order they were opened, as `ruddr decision list --open` prints
  /// them: one line each, its id, its state and its question.
  ///
  /// Throws [AgentException] `unauthorized` as [open].
  Future<String> listOpen(String token) async {
    final caller = await _callerOf(token);
    final lines = <String>[];
    for (final row in _rows.values.toList()) {
      if (row.projectId != caller.projectId) continue;
      if (row.state != DecisionState.waiting &&
          row.state != DecisionState.notBlocking) {
        continue;
      }
      final question = (await _blocksOf(row, row.latestVersion)).first.text;
      lines.add('${_idOf(row)} · ${_listedState(row)} · $question');
    }
    return lines.isEmpty ? 'no open decisions' : lines.join('\n');
  }

  /// The ids of the caller's project's decisions that [text] names or that
  /// hold it, its case aside, the newest first, as `ruddr decision find`
  /// prints them: on one line, or `none found`. [text] names a decision by
  /// its code in any topic, as `p1` or `c1`, or by its id, as `shell/p1`;
  /// it is held by one whose latest version has it in a block.
  ///
  /// Throws [AgentException]: `unauthorized` as [open]; `invalid` for
  /// blank [text].
  Future<String> find(String token, String text) async {
    final caller = await _callerOf(token);
    final wanted = text.trim().toLowerCase();
    if (wanted.isEmpty) throw _invalid('find needs the text to look for');
    final found = <String>[];
    for (final row in _rows.values.toList().reversed) {
      if (row.projectId != caller.projectId) continue;
      if (row.code == wanted || _idOf(row) == wanted) {
        found.add(_idOf(row));
        continue;
      }
      final blocks = await _blocksOf(row, row.latestVersion);
      if (blocks.any(
        (block) =>
            block.text.toLowerCase().contains(wanted) ||
            (block.title?.toLowerCase().contains(wanted) ?? false),
      )) {
        found.add(_idOf(row));
      }
    }
    return found.isEmpty ? 'none found' : found.join(' · ');
  }

  /// Every decision's row, then each change, as `decisions.watch` streams
  /// them.
  Stream<DecisionEvent> watch() {
    StreamSubscription<DecisionEvent>? changes;
    var cancelled = false;
    late final StreamController<DecisionEvent> controller;
    void follow() {
      controller.add(
        DecisionEvent(
          kind: DecisionEventKind.snapshot,
          decisions: _rows.values.toList(),
        ),
      );
      changes = _changes.stream.listen(
        controller.add,
        onDone: controller.close,
      );
    }

    controller = StreamController<DecisionEvent>(
      onListen: () async {
        if (_isRead) return follow();
        try {
          await _read.future;
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
          return;
        }
        if (!cancelled) follow();
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Version [version] of decision [decisionId], the latest when null, as
  /// the app shows it: its blocks, and the decision's captures' names.
  ///
  /// Throws [AgentException] `notFound` for no such decision, or no such
  /// version of it.
  Future<DecisionVersion> get(int decisionId, {int? version}) async {
    await _read.future;
    final row = _rows[decisionId];
    if (row == null) throw _notFound('no decision $decisionId');
    final number = version ?? row.latestVersion;
    return DecisionVersion(
      decisionId: decisionId,
      version: number,
      blocks: await _blocksOf(row, number),
      captures: await _capturesOf(row),
    );
  }

  /// The caller's chat and project. Throws [AgentException]
  /// `unauthorized` for a [token] of no live chat, `invalid` for a chat of
  /// no project.
  Future<({int chatId, int projectId})> _callerOf(String token) async {
    final chat = await team.callerOf(token);
    await _read.future;
    final projectId = chat.projectId;
    if (projectId == null) throw _invalid('your chat belongs to no project');
    return (chatId: chat.id!, projectId: projectId);
  }

  /// [caller]'s project's decision [id].
  Decision _rowOf(({int chatId, int projectId}) caller, String id) {
    final match = _id.firstMatch(id);
    if (match == null) {
      throw _invalid(
        '"$id" is no decision\'s id: one is <topic>/<code>, as shell/p8',
      );
    }
    for (final row in _rows.values) {
      if (row.projectId == caller.projectId &&
          row.topic == match.group(1) &&
          row.code == match.group(2)) {
        return row;
      }
    }
    throw _notFound('no decision $id in your project');
  }

  /// [row]'s version [version], its Markdown as sent.
  Future<String> _versionOf(Decision row, int version) async {
    if (version < 1 || version > row.latestVersion) {
      throw _notFound('${_idOf(row)} has no v$version');
    }
    return File('$directory/${row.folder}/v$version.md').readAsString();
  }

  /// [row]'s version [version], in blocks.
  Future<List<DecisionBlock>> _blocksOf(Decision row, int version) async =>
      decisionBlocks(await _versionOf(row, version), row.kind);

  /// The names of [row]'s captures, in name order.
  Future<List<String>> _capturesOf(Decision row) async {
    final folder = Directory('$directory/${row.folder}/captures');
    if (!await folder.exists()) return [];
    final names = <String>[];
    await for (final entry in folder.list(followLinks: false)) {
      if (entry is File) names.add(_nameOf(entry));
    }
    return names..sort();
  }

  static String _nameOf(FileSystemEntity entry) =>
      entry.path.substring(entry.path.lastIndexOf('/') + 1);

  static String _idOf(Decision row) => '${row.topic}/${row.code}';

  /// [row]'s state, as `open` and `show` print it.
  static String _openedState(Decision row) => switch (row.state) {
    DecisionState.waiting => 'waiting',
    DecisionState.notBlocking => switch (row.goesOnWith) {
      final option? => 'not blocking, goes on with $option',
      null => 'not blocking',
    },
    DecisionState.unknown => 'unknown',
  };

  /// [row]'s state, as `list --open` prints it.
  static String _listedState(Decision row) => switch (row.goesOnWith) {
    final option? when row.state == DecisionState.notBlocking =>
      'goes on with $option',
    _ => _openedState(row),
  };

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);
}
