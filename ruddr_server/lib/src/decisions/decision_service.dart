import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart' show Column;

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
/// Beside its versions, the folder keeps the decision's captures, one per
/// name, a new one replacing the old, so an older version shows today's;
/// and `thread.jsonl`, a JSON line for each patch, the settle and each
/// link, each written whole. A settled decision takes only notes, replies
/// and links.
///
/// A caller of the CLI acts in its chat's project: a decision's id there is
/// `<topic>/<code>`, as `shell/p8`.
final class DecisionService {
  DecisionService({
    required this.directory,
    required this.withSession,
    required this.team,
    this.git = 'git',
    this.environment,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The server's data directory: the decisions' folders are under its
  /// `decisions/`.
  final String directory;
  final WithSession withSession;

  /// Who calls, from the token a call of the CLI carries (§20).
  final TeamService team;

  /// The git executable that reads the projects' commits, and the
  /// environment it runs in.
  final String git;
  final Map<String, String>? environment;

  final DateTime Function() _now;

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

  /// A capture's name: its option, state, width and theme.
  static final _captureName = RegExp(
    r'^([A-Za-z]|[1-9][0-9]*)\.([^./]+)\.([1-9][0-9]*)\.([^./]+)\.png$',
  );

  /// A commit, as `link` takes it: 7 to 40 hex digits.
  static final _commit = RegExp(r'^[0-9a-f]{7,40}$');

  /// Reads the rows kept, and builds each settled decision one of whose
  /// linked commits reached main meanwhile.
  Future<void> start() async {
    try {
      final rows = await withSession(
        (session) => Decision.db.find(session, orderBy: (t) => t.id),
      );
      _rows
        ..clear()
        ..addEntries([for (final row in rows) MapEntry(row.id!, row)]);
      for (final row in rows) {
        await _followMain(row);
      }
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
    final row = await _write(
      () => _open(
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
    final line = '${_idOf(row)} · ${_openedState(row)}';
    return kind == DecisionKind.check ? line : '$line · v${row.latestVersion}';
  }

  /// Runs [write] after the writes before it, in the order the server
  /// took them.
  Future<T> _write<T>(Future<T> Function() write) {
    final written = _writing.then((_) => write());
    _writing = written.then<void>((_) {}, onError: (Object _) {});
    return written;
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
  /// A settled one is built first when one of its linked commits is on
  /// main now.
  ///
  /// Throws [AgentException]: `unauthorized` as [open]; `invalid` for an
  /// id that isn't `<topic>/<code>`; `notFound` for no such decision in the
  /// caller's project, or no such version of it.
  Future<String> show(String token, String id, {int? version}) async {
    final caller = await _callerOf(token);
    final row = await _write(() => _followMain(_rowOf(caller, id)));
    final number = version ?? row.latestVersion;
    final markdown = await _versionOf(row, number);
    return '${_idOf(row)} · ${await _stateOf(row)} · v$number\n$markdown';
  }

  /// Replaces block [block] of the caller's decision [id] whole with
  /// [markdown], or appends it as the next option, as `ruddr decision
  /// patch` does (patchedDecision): a new version, written once, one more
  /// than the last written. Returns the CLI's line, as
  /// `shell/p8 · v2 · block A`.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision, and as patchedDecision.
  Future<String> patch(
    String token,
    String id,
    String block,
    String markdown,
  ) async {
    final caller = await _callerOf(token);
    return _write(() async {
      final row = _openRowOf(caller, id);
      final patched = patchedDecision(
        await _versionOf(row, row.latestVersion),
        row.kind,
        block,
        markdown,
      );
      final version = await _nextVersion(row);
      await _writeOnce('$directory/${row.folder}/v$version.md', patched);
      await _addToThread(row, {
        'kind': 'patch',
        'block': block,
        'version': version,
      });
      await _update(
        row.copyWith(latestVersion: version),
        (t) => [t.latestVersion],
      );
      return '${_idOf(row)} · v$version · block $block';
    });
  }

  /// Copies the PNGs at [paths], absolute, into the caller's decision
  /// [id]'s captures, as `ruddr decision capture` does: each under its own
  /// name, `<option>.<state>.<width>.<theme>.png`, its option one of the
  /// latest version's in either case, kept in lower case; one of a name
  /// already there replaces it. Returns the CLI's line, as `16 captures:
  /// a, b × phone, desktop × 2560, 1920 × light, dark`, or `8 captures
  /// replaced on a`.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision, a check, no paths, a path that isn't absolute,
  /// a name not so, an option the decision hasn't, or a file that is no
  /// PNG. Nothing is copied then.
  Future<String> addCaptures(
    String token,
    String id,
    List<String> paths,
  ) async {
    final caller = await _callerOf(token);
    if (paths.isEmpty) throw _invalid('capture needs the PNGs to add');
    return _write(() async {
      final row = _openRowOf(caller, id);
      if (row.kind == DecisionKind.check) {
        throw _invalid('a check has no options to capture');
      }
      final options = [
        for (final block in (await _blocksOf(row, row.latestVersion)).skip(2))
          block.id.toLowerCase(),
      ];
      final named = <String, String>{};
      for (final path in paths) {
        if (!path.startsWith('/')) throw _invalid('$path is no absolute path');
        final name = path.substring(path.lastIndexOf('/') + 1);
        final match = _captureName.firstMatch(name);
        if (match == null) {
          throw _invalid(
            '"$name" is no capture\'s name: one is '
            '<option>.<state>.<width>.<theme>.png',
          );
        }
        final option = match.group(1)!.toLowerCase();
        if (!options.contains(option)) {
          throw _invalid('"$name" is of no option of ${_idOf(row)}');
        }
        if (!await _isPng(path)) throw _invalid('$path is no PNG');
        named['$option${name.substring(option.length)}'] = path;
      }
      final folder = Directory('$directory/${row.folder}/captures');
      await folder.create();
      final added = <String>[];
      final replaced = <String>[];
      for (final MapEntry(key: name, value: path) in named.entries) {
        final target = '${folder.path}/$name';
        (await File(target).exists() ? replaced : added).add(name);
        final part = await File(path).copy('$target.part');
        await part.rename(target);
      }
      return _capturedLine(added, replaced);
    });
  }

  /// Puts the caller's decision [id], not blocking, in Needs you, as
  /// `ruddr decision wait` does: its agent waits for your answer now.
  /// Returns the CLI's line, `shell/p17 · waiting · in Needs you`, for one
  /// waiting already too.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision.
  Future<String> wait(String token, String id) async {
    final caller = await _callerOf(token);
    return _write(() async {
      final row = _openRowOf(caller, id);
      if (row.state == DecisionState.notBlocking) {
        await _update(
          row.copyWith(state: DecisionState.waiting, goesOnWith: null),
          (t) => [t.state, t.goesOnWith],
        );
      }
      return '${_idOf(row)} · waiting · in Needs you';
    });
  }

  /// Settles the caller's decision [id] on [options], as `ruddr decision
  /// settle` does: one option of one choice, any of several, none for a
  /// check's Done. The chosen options' captures are kept and the rest
  /// deleted. Returns the CLI's line, as `shell/p8 · settled on A · 8
  /// captures kept, 8 deleted`, or `round2/c1 · done` for a check.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision, an option the latest version hasn't, or a
  /// count of options its kind doesn't take.
  Future<String> settle(String token, String id, List<String> options) async {
    final caller = await _callerOf(token);
    return _write(() async {
      final row = _openRowOf(caller, id);
      final known = [
        for (final block in (await _blocksOf(row, row.latestVersion)).skip(2))
          block.id,
      ];
      final chosen = <String>[];
      for (final option in options) {
        final match = known
            .where((id) => id.toLowerCase() == option.toLowerCase())
            .firstOrNull;
        if (match == null) {
          throw _invalid(
            row.kind == DecisionKind.check
                ? 'a check settles on no option: its one answer is Done'
                : '${_idOf(row)} has no option "$option"',
          );
        }
        if (!chosen.contains(match)) chosen.add(match);
      }
      if (row.kind == DecisionKind.one && chosen.length != 1) {
        throw _invalid('${_idOf(row)} settles on one option');
      }
      await _addToThread(row, {'kind': 'settle', 'options': chosen});
      var kept = 0;
      var deleted = 0;
      for (final name in await _capturesOf(row)) {
        final option = name.substring(0, name.indexOf('.'));
        if (chosen.any((id) => id.toLowerCase() == option)) {
          kept++;
        } else {
          await File('$directory/${row.folder}/captures/$name').delete();
          deleted++;
        }
      }
      await _update(
        row.copyWith(state: DecisionState.settled, goesOnWith: null),
        (t) => [t.state, t.goesOnWith],
      );
      if (row.kind == DecisionKind.check) return '${_idOf(row)} · done';
      return '${_idOf(row)} · settled on '
          '${chosen.isEmpty ? 'none' : chosen.join(', ')} · '
          '${_count(kept, 'capture')} kept, $deleted deleted';
    });
  }

  /// Links [commits] of the project's repository to the caller's decision
  /// [id], as `ruddr decision link` does. A settled one is built once one
  /// of the commits linked to it is on the repository's `main`, as this
  /// link, a restart or a read of it finds it. Returns the CLI's line, as
  /// `search/p2 · built · 3 commits`, or `shell/p8 · settled on A · 3
  /// commits, none on main yet`.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for no commits, one that isn't 7 to 40 hex digits, a project with no
  /// git repository, or a commit it hasn't.
  Future<String> link(String token, String id, List<String> commits) async {
    final caller = await _callerOf(token);
    if (commits.isEmpty) throw _invalid('link needs the commits');
    for (final commit in commits) {
      if (!_commit.hasMatch(commit)) {
        throw _invalid('"$commit" is no commit: one is 7 to 40 hex digits');
      }
    }
    return _write(() async {
      var row = _rowOf(caller, id);
      final gitDir = await _gitDirOf(row.projectId);
      for (final commit in commits) {
        if (!await _gitHolds(gitDir, ['cat-file', '-e', '$commit^{commit}'])) {
          throw _invalid('no commit $commit in the project\'s repository');
        }
      }
      await _addToThread(row, {'kind': 'link', 'commits': commits});
      final linked = await _commitsOf(row);
      row = await _followMain(row);
      final count = _count(linked.length, 'commit');
      return switch (row.state) {
        DecisionState.built => '${_idOf(row)} · built · $count',
        DecisionState.settled =>
          '${_idOf(row)} · ${await _stateOf(row)} · $count, none on main yet',
        _ => '${_idOf(row)} · ${await _stateOf(row)} · $count',
      };
    });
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
  /// the app shows it: its blocks, and the decision's captures' names. A
  /// settled one is built first when one of its linked commits is on main
  /// now.
  ///
  /// Throws [AgentException] `notFound` for no such decision, or no such
  /// version of it.
  Future<DecisionVersion> get(int decisionId, {int? version}) async {
    final row = await _write(() async {
      await _read.future;
      final row = _rows[decisionId];
      if (row == null) throw _notFound('no decision $decisionId');
      return _followMain(row);
    });
    final number = version ?? row.latestVersion;
    return DecisionVersion(
      decisionId: decisionId,
      version: number,
      blocks: await _blocksOf(row, number),
      captures: await _capturesOf(row),
    );
  }

  /// The bytes of decision [decisionId]'s capture [name], as the app shows
  /// it.
  ///
  /// Throws [AgentException] `notFound` for no such decision, or no such
  /// capture of it.
  Future<ByteData> capture(int decisionId, String name) async {
    await _read.future;
    final row = _rows[decisionId];
    if (row == null) throw _notFound('no decision $decisionId');
    if (!(await _capturesOf(row)).contains(name)) {
      throw _notFound('${_idOf(row)} has no capture $name');
    }
    final bytes = await File(
      '$directory/${row.folder}/captures/$name',
    ).readAsBytes();
    return ByteData.sublistView(bytes);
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

  /// [caller]'s project's decision [id], while it isn't settled: a settled
  /// decision takes only notes, replies and links.
  Decision _openRowOf(({int chatId, int projectId}) caller, String id) {
    final row = _rowOf(caller, id);
    if (row.state == DecisionState.settled ||
        row.state == DecisionState.built) {
      throw _invalid(
        '${_idOf(row)} is settled: it takes only notes, replies and links',
      );
    }
    return row;
  }

  /// Writes [row]'s [columns], keeps it, and tells the watchers.
  Future<Decision> _update(
    Decision row,
    List<Column> Function(DecisionTable t) columns,
  ) async {
    final updated = await withSession(
      (session) => Decision.db.updateRow(session, row, columns: columns),
    );
    _rows[updated.id!] = updated;
    if (!_changes.isClosed) {
      _changes.add(
        DecisionEvent(kind: DecisionEventKind.changed, decision: updated),
      );
    }
    return updated;
  }

  /// The number [row]'s next version takes: one more than the last its
  /// folder holds, one its row never came to point at included.
  Future<int> _nextVersion(Decision row) async {
    final version = RegExp(r'^v([1-9][0-9]*)\.md$');
    var last = row.latestVersion;
    await for (final entry in Directory(
      '$directory/${row.folder}',
    ).list(followLinks: false)) {
      final number = int.tryParse(
        version.firstMatch(_nameOf(entry))?.group(1) ?? '',
      );
      if (number != null && number > last) last = number;
    }
    return last + 1;
  }

  /// [row]'s thread, `thread.jsonl`: its entries in order.
  Future<List<Map<String, Object?>>> _threadOf(Decision row) async {
    final file = File('$directory/${row.folder}/thread.jsonl');
    if (!await file.exists()) return [];
    return [
      for (final line in await file.readAsLines())
        if (line.trim().isNotEmpty) jsonDecode(line) as Map<String, Object?>,
    ];
  }

  /// Adds [entry], stamped with the time, to [row]'s thread, the file
  /// written whole.
  Future<void> _addToThread(Decision row, Map<String, Object?> entry) async {
    final path = '$directory/${row.folder}/thread.jsonl';
    final file = File(path);
    final before = await file.exists() ? await file.readAsString() : '';
    final line = jsonEncode({
      'kind': entry['kind'],
      'at': _now().toUtc().toIso8601String(),
      ...entry,
    });
    final part = File('$path.part');
    await part.writeAsString('$before$line\n', flush: true);
    await part.rename(path);
  }

  /// The options [row] was settled on, by its thread's last settle.
  Future<List<String>> _settledOn(Decision row) async {
    final settles = [
      for (final entry in await _threadOf(row))
        if (entry['kind'] == 'settle') entry,
    ];
    return settles.isEmpty
        ? []
        : (settles.last['options'] as List).cast<String>();
  }

  /// The commits linked to [row], each once, in the order they were.
  Future<List<String>> _commitsOf(Decision row) async {
    final commits = <String>[];
    for (final entry in await _threadOf(row)) {
      if (entry['kind'] != 'link') continue;
      for (final commit in (entry['commits'] as List).cast<String>()) {
        if (!commits.contains(commit)) commits.add(commit);
      }
    }
    return commits;
  }

  /// [row], built when it is settled and one of the commits linked to it
  /// is on its project's `main` now; else as it was.
  Future<Decision> _followMain(Decision row) async {
    if (row.state != DecisionState.settled) return row;
    final linked = await _commitsOf(row);
    if (linked.isEmpty) return row;
    final project = await withSession(
      (session) => Project.db.findById(session, row.projectId),
    );
    final gitDir = project?.gitDir;
    if (gitDir == null) return row;
    for (final commit in linked) {
      if (await _gitHolds(gitDir, [
        'merge-base',
        '--is-ancestor',
        commit,
        'refs/heads/main',
      ])) {
        return _update(
          row.copyWith(state: DecisionState.built),
          (t) => [t.state],
        );
      }
    }
    return row;
  }

  /// The git directory of project [projectId]'s repository.
  Future<String> _gitDirOf(int projectId) async {
    final project = await withSession(
      (session) => Project.db.findById(session, projectId),
    );
    final gitDir = project?.gitDir;
    if (gitDir == null) {
      throw _invalid('your project has no git repository');
    }
    return gitDir;
  }

  /// Whether git, run with [args] in the repository [gitDir], says yes.
  Future<bool> _gitHolds(String gitDir, List<String> args) async {
    final result = await Process.run(git, [
      '--git-dir=$gitDir',
      ...args,
    ], environment: environment);
    return result.exitCode == 0;
  }

  /// Whether the file at [path] is a PNG, by its signature.
  static Future<bool> _isPng(String path) async {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    final file = File(path);
    if (!await file.exists()) return false;
    final head = <int>[];
    await for (final chunk in file.openRead(0, signature.length)) {
      head.addAll(chunk);
    }
    if (head.length != signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (head[i] != signature[i]) return false;
    }
    return true;
  }

  /// The CLI's line for captures [added] and [replaced].
  static String _capturedLine(List<String> added, List<String> replaced) {
    String on(List<String> names) => {
      for (final name in names) name.substring(0, name.indexOf('.')),
    }.join(', ');
    if (added.isEmpty) {
      return '${_count(replaced.length, 'capture')} replaced on '
          '${on(replaced)}';
    }
    final parts = [for (final name in added) name.split('.')];
    final across = [
      for (var at = 0; at < 4; at++)
        {for (final part in parts) part[at]}.join(', '),
    ].join(' × ');
    final line = '${_count(added.length, 'capture')}: $across';
    return replaced.isEmpty
        ? line
        : '$line · ${replaced.length} replaced on ${on(replaced)}';
  }

  /// [count] [thing]s, as `1 capture` or `8 captures`.
  static String _count(int count, String thing) =>
      count == 1 ? '1 $thing' : '$count ${thing}s';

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
      if (entry is File && entry.path.endsWith('.png')) {
        names.add(_nameOf(entry));
      }
    }
    return names..sort();
  }

  static String _nameOf(FileSystemEntity entry) =>
      entry.path.substring(entry.path.lastIndexOf('/') + 1);

  static String _idOf(Decision row) => '${row.topic}/${row.code}';

  /// [row]'s state, as `open` prints it.
  static String _openedState(Decision row) => switch (row.state) {
    DecisionState.waiting => 'waiting',
    DecisionState.notBlocking => switch (row.goesOnWith) {
      final option? => 'not blocking, goes on with $option',
      null => 'not blocking',
    },
    DecisionState.settled => 'settled',
    DecisionState.built => 'built',
    DecisionState.unknown => 'unknown',
  };

  /// [row]'s state, as `show` and `link` print it: a settled one with the
  /// options it was settled on, as `settled on A`, or `done` for a check.
  Future<String> _stateOf(Decision row) async {
    if (row.state != DecisionState.settled) return _openedState(row);
    if (row.kind == DecisionKind.check) return 'done';
    final options = await _settledOn(row);
    return 'settled on ${options.isEmpty ? 'none' : options.join(', ')}';
  }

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
