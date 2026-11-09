import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../team/team_service.dart';

/// The chats' state (quiet.md, The state; SPEC §20): a chat's agent keeps
/// where things stand in a few blocks through the agents' CLI, and the app
/// follows them and marks what it showed you.
///
/// A block is its folder, `state/<project>/<chat>/<block>/` in the server's
/// data directory, with each version as `v<N>.md`, the Markdown as sent
/// (a drop's: its last line), and `v<N>.json` beside it, written first:
/// its time, the block's title and members as of it, and whether it is the
/// drop. A version exists once its `.md` does, numbered one more than the
/// folder's last. Then one pointer row ([StateBlock]) per block. Every
/// write is taken whole, one at a time for the whole server, in the order
/// the server takes it: a version is written once and never changed, and
/// the row follows the folder, never ahead of it; at the start each row
/// catches up to its folder. A dropped block takes no write until it goes,
/// at the first 06:00 local after its drop: its row, then its folder, so
/// its id starts anew. Nothing goes into the project's repository.
///
/// `now` is the headline: a block with no title or members, never dropped.
/// Every other block's first write names its title.
final class StateService {
  StateService({
    required this.directory,
    required this.withSession,
    required this.team,
    DateTime Function()? now,
    Timer Function(Duration wait, void Function() fire)? timer,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// The server's data directory: the chats' state is under its `state/`.
  final String directory;
  final WithSession withSession;

  /// Who calls, from the token a call of the CLI carries (§20), and the
  /// members `--who` names in the caller's team.
  final TeamService team;

  final DateTime Function() _now;

  /// Starts the timer that removes the dropped blocks the morning after.
  final Timer Function(Duration wait, void Function() fire) _timer;
  final void Function(String message) _log;

  /// The headline's id.
  static const headline = 'now';

  /// The hour, local, a dropped block goes at, the morning after its drop
  /// (quiet.md, Done today).
  static const morningHour = 6;

  /// A block's id: lowercase letters, digits and `-`.
  static final _id = RegExp(r'^[a-z0-9-]+$');

  /// A version's Markdown in a block's folder.
  static final _version = RegExp(r'^v([1-9][0-9]*)\.md$');

  /// A number, as a project's or a chat's folder is named.
  static final _number = RegExp(r'^[1-9][0-9]*$');

  /// The pointer rows, by id, in the order they were made: each block's
  /// first write.
  final _rows = <int, StateBlock>{};

  /// The lines of the rows read so far, by the row's id, the oldest first,
  /// up to the version each row points at.
  final _lines = <int, List<StateLine>>{};

  /// The seen marks, by chat.
  final _seen = <int, StateSeen>{};

  /// Each chat's changes, as [watch] streams them.
  final _changes = StreamController<({int chatId, StateEvent event})>.broadcast(
    sync: true,
  );

  /// The writes, one at a time, in the order the server took them.
  Future<void> _writing = Future.value();

  /// Whether the rows kept were read: every call waits for it.
  final _read = Completer<void>();

  /// Wakes the server at the next dropped block's morning.
  Timer? _morning;

  var _closed = false;

  /// Reads the rows kept and the seen marks, and catches each row up to
  /// its folder: a folder without its row gets one, a row without its
  /// folder goes, and a dropped block past its morning goes. Then waits for
  /// the next dropped block's morning.
  Future<void> start() async {
    try {
      final rows = await withSession(
        (session) => StateBlock.db.find(session, orderBy: (t) => t.id),
      );
      final marks = await withSession((session) => StateSeen.db.find(session));
      _rows
        ..clear()
        ..addEntries([for (final row in rows) MapEntry(row.id!, row)]);
      _seen
        ..clear()
        ..addEntries([for (final mark in marks) MapEntry(mark.chatId, mark)]);
      await _catchUp();
      await _goneByMorning();
      if (!_read.isCompleted) _read.complete();
    } on Object catch (error, stack) {
      if (!_read.isCompleted) _read.completeError(error, stack);
      rethrow;
    }
  }

  /// Ends the state's streams and its morning's timer.
  Future<void> close() async {
    _closed = true;
    _morning?.cancel();
    await _changes.close();
  }

  /// Writes a new version of block [block] of the caller's chat from
  /// [markdown], as `ruddr state set` does: its first line is the block's
  /// new line, the rest that line's detail. A block's first write names its
  /// [title], and a later one with [title] retitles it; [who] names the
  /// members on it, in the caller's team, replacing those before, none
  /// clearing them; without it they stay. Returns the CLI's line, as
  /// `s24 · v5`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `invalid` for a chat of no project, an id that isn't lowercase
  /// letters, digits and `-`, [title] or [who] for `now`, a blank or
  /// multi-line [title], a blank first line, a new block without [title],
  /// or a dropped one; `notFound` for a name of [who] no one in the
  /// caller's team has.
  Future<String> set(
    String token,
    String block, {
    String? title,
    List<String>? who,
    required String markdown,
  }) async {
    final caller = await _callerOf(token);
    _checkId(block);
    if (block == headline && (title != null || who != null)) {
      throw _invalid('now is the headline: it takes no --title or --who');
    }
    final named = title?.trim();
    if (named != null && (named.isEmpty || named.contains('\n'))) {
      throw _invalid('a title is one line, not blank');
    }
    if (_lineOf(markdown).isEmpty) {
      throw _invalid(
        "the first line is the block's new line: pipe in one that isn't "
        "blank: state set $block <<'MD'",
      );
    }
    final members = who == null
        ? null
        : [
            for (final name in {...who})
              StateMember(
                name: name,
                chatId: team.chatNamed(caller.chat, name).id!,
              ),
          ];
    return _write(() async {
      final row = _rowOf(caller.chat.id!, block);
      if (row != null) _open(row);
      if (row == null && block != headline && named == null) {
        throw _invalid(
          '$block is new: its first write names its title, with --title',
        );
      }
      final written = await _writeVersion(
        caller,
        row,
        block,
        markdown,
        title: named ?? row?.title,
        members: members ?? row?.members ?? const [],
      );
      return '$block · v${written.latestVersion}';
    });
  }

  /// Drops block [block] of the caller's chat with its last [line], as
  /// `ruddr state drop` does: a version holding the line, the block under
  /// Done today until the first 06:00 local after it, when it goes. Returns
  /// the CLI's line, as `s24 · dropped`.
  ///
  /// Throws [AgentException]: as [set] for the caller and [block];
  /// `invalid` for `now`, a blank [line] or a block dropped already;
  /// `notFound` for no such block in the caller's chat.
  Future<String> drop(String token, String block, String line) async {
    final caller = await _callerOf(token);
    _checkId(block);
    if (block == headline) {
      throw _invalid('now is the headline: it is never dropped');
    }
    if (_lineOf(line).isEmpty) {
      throw _invalid(
        "a drop names the block's last line: state drop $block '<last line>'",
      );
    }
    return _write(() async {
      final row = _open(
        _rowOf(caller.chat.id!, block) ??
            (throw _notFound("no block $block in your chat's state")),
      );
      await _writeVersion(
        caller,
        row,
        block,
        line,
        title: row.title,
        members: row.members,
        dropped: true,
      );
      _wakeAtMorning();
      return '$block · dropped';
    });
  }

  /// The caller's chat's state, as `ruddr state show` prints it for its
  /// agent after a compaction: `now · <headline>`, then each open block, in
  /// the order each was first written, as
  /// `<id> · <title> · <members> · <latest line>`, then
  /// `done today: <id> · <last line>` for each dropped one; each latest
  /// version's detail under its line. `no state` for none.
  ///
  /// Throws [AgentException]: as [set] for the caller.
  Future<String> show(String token) async {
    final caller = await _callerOf(token);
    return _write(() async {
      final rows = _rowsOf(caller.chat.id!);
      if (rows.isEmpty) return 'no state';
      final now = <String>[];
      final open = <String>[];
      final done = <String>[];
      for (final row in rows) {
        final markdown = await _markdownOf(row, row.latestVersion);
        final line = _lineOf(markdown);
        final detail = _detailOf(markdown);
        if (row.block == headline) {
          now.addAll(['now · $line', ?detail]);
        } else if (row.droppedAt == null) {
          open.addAll([
            [
              row.block,
              ?row.title,
              if (row.members.isNotEmpty)
                row.members.map((member) => member.name).join(', '),
              line,
            ].join(' · '),
            ?detail,
          ]);
        } else {
          done.addAll(['done today: ${row.block} · $line', ?detail]);
        }
      }
      return [...now, ...open, ...done].join('\n');
    });
  }

  /// Chat [chatId]'s state as the app shows it, as `state.watch` streams
  /// it: a snapshot of its blocks, in the order each was first written,
  /// and of the seen mark; then each block changed, whole, a new one
  /// included, each one gone, and the mark each time it moves. Taken
  /// between two writes, so the snapshot and the changes after it miss
  /// nothing and repeat nothing.
  Stream<StateEvent> watch(int chatId) {
    StreamSubscription<StateEvent>? changes;
    var cancelled = false;
    late final StreamController<StateEvent> controller;
    controller = StreamController<StateEvent>(
      onListen: () async {
        try {
          await _write(() async {
            await _read.future;
            final snapshot = StateEvent(
              kind: StateEventKind.snapshot,
              blocks: [
                for (final row in _rowsOf(chatId)) await _viewOf(row),
              ],
              seenAt: _seen[chatId]?.seenAt,
            );
            if (cancelled) return;
            controller.add(snapshot);
            changes = _changes.stream
                .where((told) => told.chatId == chatId)
                .map((told) => told.event)
                .listen(controller.add, onDone: controller.close);
          });
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Marks chat [chatId]'s state seen up to [at]: the time of the newest
  /// version the app showed you, as [watch] gave it. The mark keeps the
  /// latest it's given, for every device, never moving back, so a call that
  /// comes late marks only what was shown; [watch] tells each move.
  Future<void> seen(int chatId, DateTime at) => _write(() async {
    await _read.future;
    final mark = _toMillisecond(at);
    final kept = _seen[chatId];
    if (kept != null && !mark.isAfter(kept.seenAt)) return;
    final saved = await withSession(
      (session) => kept == null
          ? StateSeen.db.insertRow(
              session,
              StateSeen(chatId: chatId, seenAt: mark),
            )
          : StateSeen.db.updateRow(
              session,
              kept.copyWith(seenAt: mark),
              columns: (t) => [t.seenAt],
            ),
    );
    _seen[chatId] = saved;
    _tell(chatId, StateEvent(kind: StateEventKind.seen, seenAt: mark));
  });

  /// The first 06:00 local after [droppedAt]: when a block dropped then
  /// goes.
  static DateTime morningAfter(DateTime droppedAt) {
    final local = droppedAt.toLocal();
    final today = DateTime(local.year, local.month, local.day, morningHour);
    return today.isAfter(local)
        ? today
        : DateTime(local.year, local.month, local.day + 1, morningHour);
  }

  /// Runs [write] after the writes before it, in the order the server
  /// took them.
  Future<T> _write<T>(Future<T> Function() write) {
    final written = _writing.then((_) => write());
    _writing = written.then<void>((_) {}, onError: (Object _) {});
    return written;
  }

  /// Writes block [block]'s next version, [markdown] as sent, in [row]'s
  /// folder, or a new one of [caller]'s chat for no [row]: its record
  /// first, then the Markdown, then the row, which the watchers are told.
  Future<StateBlock> _writeVersion(
    _Caller caller,
    StateBlock? row,
    String block,
    String markdown, {
    required String? title,
    required List<StateMember> members,
    bool dropped = false,
  }) async {
    final folder =
        row?.folder ?? 'state/${caller.projectId}/${caller.chat.id}/$block';
    final path = '$directory/$folder';
    await Directory(path).create(recursive: true);
    final version = await _nextVersion(path, row?.latestVersion ?? 0);
    final at = _toMillisecond(_now());
    await _writeWhole(
      '$path/v$version.json',
      jsonEncode({
        'at': at.toIso8601String(),
        'title': title,
        'members': [
          for (final member in members)
            {'name': member.name, 'chatId': member.chatId},
        ],
        'dropped': dropped,
      }),
    );
    await _writeOnce('$path/v$version.md', markdown);
    final written = StateBlock(
      id: row?.id,
      chatId: caller.chat.id!,
      block: block,
      title: title,
      members: members,
      latestVersion: version,
      changedAt: at,
      droppedAt: dropped ? at : null,
      folder: folder,
    );
    final saved = await withSession(
      (session) => row == null
          ? StateBlock.db.insertRow(session, written)
          : StateBlock.db.updateRow(session, written),
    );
    // The lines read so far, while they end at the version before: one a
    // failed write left in the folder is read again.
    final lines = row == null ? null : _lines.remove(row.id!);
    _rows[saved.id!] = saved;
    if (lines != null && version == row!.latestVersion + 1) {
      _lines[saved.id!] = [
        ...lines,
        StateLine(version: version, text: _lineOf(markdown), at: at),
      ];
    }
    _tell(
      saved.chatId,
      StateEvent(kind: StateEventKind.changed, block: await _viewOf(saved)),
    );
    return saved;
  }

  /// The number a block's next version takes in the folder at [path]: one
  /// more than the last it holds, one its row never came to point at
  /// included, and than [last].
  Future<int> _nextVersion(String path, int last) async {
    final versions = await _versionsIn(path);
    return [last, ...versions].fold(0, (a, b) => a > b ? a : b) + 1;
  }

  /// The numbers of the versions the folder at [path] holds: those whose
  /// `.md` is there.
  static Future<List<int>> _versionsIn(String path) async {
    final folder = Directory(path);
    if (!await folder.exists()) return const [];
    return [
      await for (final entry in folder.list(followLinks: false))
        if (_version.firstMatch(_nameOf(entry)) case final match?)
          int.parse(match.group(1)!),
    ]..sort();
  }

  /// Writes [text] to [path] whole, through a part file beside it,
  /// replacing one a version never written left.
  static Future<void> _writeWhole(String path, String text) async {
    final part = File('$path.part');
    await part.writeAsString(text, flush: true);
    await part.rename(path);
  }

  /// Writes [text] to [path] whole, once: a version already there is never
  /// changed.
  static Future<void> _writeOnce(String path, String text) async {
    if (await File(path).exists()) {
      throw StateError('$path is written already');
    }
    await _writeWhole(path, text);
  }

  /// Catches each row up to its folder's last version, gives a folder
  /// without its row one, and removes a row without its folder: the row
  /// follows the folder. What a removal set aside goes; a dropped block
  /// past its morning, whose row went first, then goes as any does
  /// ([_goneByMorning]).
  Future<void> _catchUp() async {
    final folders = <String, ({int chatId, String block})>{};
    final state = Directory('$directory/state');
    if (await state.exists()) {
      await for (final project in state.list(followLinks: false)) {
        if (project is! Directory || !_number.hasMatch(_nameOf(project))) {
          continue;
        }
        await for (final chat in project.list(followLinks: false)) {
          if (chat is! Directory || !_number.hasMatch(_nameOf(chat))) continue;
          await for (final block in chat.list(followLinks: false)) {
            final name = _nameOf(block);
            if (block is! Directory) continue;
            if (name.startsWith('.') && name.endsWith('.gone')) {
              await block.delete(recursive: true);
            } else if (_id.hasMatch(name)) {
              folders['state/${_nameOf(project)}/${_nameOf(chat)}/$name'] = (
                chatId: int.parse(_nameOf(chat)),
                block: name,
              );
            }
          }
        }
      }
    }
    for (final row in [..._rows.values]) {
      folders.remove(row.folder);
      final last = await _lastVersionIn(row.folder);
      if (last == null) {
        await withSession((session) => StateBlock.db.deleteRow(session, row));
        _rows.remove(row.id);
        _log('chat ${row.chatId}\'s ${row.block} had no folder: its row went');
      } else if (last.version != row.latestVersion) {
        final caught = await withSession(
          (session) => StateBlock.db.updateRow(
            session,
            _rowAt(row.chatId, row.block, row.folder, last, id: row.id),
          ),
        );
        _rows[caught.id!] = caught;
        _log(
          'chat ${row.chatId}\'s ${row.block} caught up to v${last.version}',
        );
      }
    }
    for (final MapEntry(key: folder, value: block) in folders.entries) {
      if (_rowOf(block.chatId, block.block) != null) continue;
      final last = await _lastVersionIn(folder);
      if (last == null) continue;
      final row = await withSession(
        (session) => StateBlock.db.insertRow(
          session,
          _rowAt(block.chatId, block.block, folder, last),
        ),
      );
      _rows[row.id!] = row;
      _log(
        'chat ${block.chatId}\'s ${block.block} got its row, at v${last.version}',
      );
    }
  }

  /// The row of [chatId]'s block [block] in [folder], as its version
  /// [last] has it.
  static StateBlock _rowAt(
    int chatId,
    String block,
    String folder,
    _Version last, {
    int? id,
  }) => StateBlock(
    id: id,
    chatId: chatId,
    block: block,
    title: last.title,
    members: last.members,
    latestVersion: last.version,
    changedAt: last.at,
    droppedAt: last.dropped ? last.at : null,
    folder: folder,
  );

  /// The last version [folder] holds, from the data directory, with its
  /// record; null for none.
  Future<_Version?> _lastVersionIn(String folder) async {
    final versions = await _versionsIn('$directory/$folder');
    if (versions.isEmpty) return null;
    return _recordOf(folder, versions.last);
  }

  /// Version [version]'s record in [folder], from the data directory.
  Future<_Version> _recordOf(String folder, int version) async {
    final record =
        jsonDecode(
              await File('$directory/$folder/v$version.json').readAsString(),
            )
            as Map<String, Object?>;
    return (
      version: version,
      at: DateTime.parse(record['at']! as String).toUtc(),
      title: record['title'] as String?,
      members: [
        for (final member in record['members']! as List<Object?>)
          if (member case {'name': final String name, 'chatId': final int chat})
            StateMember(name: name, chatId: chat),
      ],
      dropped: record['dropped'] == true,
    );
  }

  /// Removes each dropped block past its morning, its row then its folder,
  /// and tells the watchers; then waits for the next morning.
  Future<void> _goneByMorning() async {
    final now = _now();
    for (final row in [..._rows.values]) {
      final dropped = row.droppedAt;
      if (dropped == null || morningAfter(dropped).isAfter(now)) continue;
      await withSession((session) => StateBlock.db.deleteRow(session, row));
      _rows.remove(row.id);
      _lines.remove(row.id);
      _tell(row.chatId, StateEvent(kind: StateEventKind.gone, gone: row.block));
      await _removeFolder(row.folder);
    }
    _wakeAtMorning();
  }

  /// Sets the timer for the next dropped block's morning, if any.
  void _wakeAtMorning() {
    _morning?.cancel();
    _morning = null;
    if (_closed) return;
    DateTime? next;
    for (final row in _rows.values) {
      if (row.droppedAt case final dropped?) {
        final morning = morningAfter(dropped);
        if (next == null || morning.isBefore(next)) next = morning;
      }
    }
    if (next == null) return;
    final wait = next.difference(_now());
    _morning = _timer(wait.isNegative ? Duration.zero : wait, () {
      _morning = null;
      unawaited(
        _write(_goneByMorning).catchError((Object error) {
          _log('could not remove the blocks dropped before today: $error');
          if (!_closed) {
            _morning = _timer(const Duration(minutes: 1), _wakeAtMorning);
          }
        }),
      );
    });
  }

  /// Removes [folder], from the data directory: renamed aside first, so
  /// what a stop leaves of it is never read as a block.
  Future<void> _removeFolder(String folder) async {
    final source = Directory('$directory/$folder');
    if (!await source.exists()) return;
    final aside = Directory('${source.parent.path}/.${_nameOf(source)}.gone');
    if (await aside.exists()) await aside.delete(recursive: true);
    await (await source.rename(aside.path)).delete(recursive: true);
  }

  /// [row] as the app shows it, its lines the newest first.
  Future<StateBlockView> _viewOf(StateBlock row) async => StateBlockView(
    block: row.block,
    title: row.title,
    members: row.members,
    lines: (await _linesOf(row)).reversed.toList(),
    changedAt: row.changedAt,
    droppedAt: row.droppedAt,
  );

  /// [row]'s lines, the oldest first, up to the version it points at.
  Future<List<StateLine>> _linesOf(StateBlock row) async {
    final kept = _lines[row.id!];
    if (kept != null) return kept;
    final lines = [
      for (final version in await _versionsIn('$directory/${row.folder}'))
        if (version <= row.latestVersion)
          StateLine(
            version: version,
            text: _lineOf(await _markdownOf(row, version)),
            at: (await _recordOf(row.folder, version)).at,
          ),
    ];
    return _lines[row.id!] = lines;
  }

  /// Version [version]'s Markdown of [row].
  Future<String> _markdownOf(StateBlock row, int version) =>
      File('$directory/${row.folder}/v$version.md').readAsString();

  /// [chatId]'s block [block]'s row, or null.
  StateBlock? _rowOf(int chatId, String block) => _rows.values
      .where((row) => row.chatId == chatId && row.block == block)
      .firstOrNull;

  /// [chatId]'s rows, in the order each block was first written.
  List<StateBlock> _rowsOf(int chatId) => [
    for (final row in _rows.values)
      if (row.chatId == chatId) row,
  ];

  /// [row], while it isn't dropped: a dropped block takes no write until
  /// it goes.
  static StateBlock _open(StateBlock row) {
    if (row.droppedAt != null) {
      throw _invalid(
        '${row.block} was dropped: it takes no write until it goes, at 06:00',
      );
    }
    return row;
  }

  void _tell(int chatId, StateEvent event) {
    if (!_changes.isClosed) _changes.add((chatId: chatId, event: event));
  }

  /// The caller's chat and its project. Throws [AgentException]
  /// `unauthorized` for a [token] of no live chat, `invalid` for a chat of
  /// no project.
  Future<_Caller> _callerOf(String token) async {
    final chat = await team.callerOf(token);
    await _read.future;
    final projectId = chat.projectId;
    if (projectId == null) throw _invalid('your chat belongs to no project');
    return (chat: chat, projectId: projectId);
  }

  static void _checkId(String block) {
    if (!_id.hasMatch(block)) {
      throw _invalid(
        'block "$block": an id is lowercase letters, digits and -, as s24',
      );
    }
  }

  /// [markdown]'s first line, the block's line on its timeline, trimmed.
  static String _lineOf(String markdown) => markdown.split('\n').first.trim();

  /// [markdown]'s detail, after its first line, without the blank lines
  /// around it; null for none.
  static String? _detailOf(String markdown) {
    final newline = markdown.indexOf('\n');
    if (newline < 0) return null;
    final lines = markdown.substring(newline + 1).split('\n');
    while (lines.isNotEmpty && lines.first.trim().isEmpty) {
      lines.removeAt(0);
    }
    final detail = lines.join('\n').trimRight();
    return detail.isEmpty ? null : detail;
  }

  /// [at] in UTC, to its millisecond, as the database keeps a time: so a
  /// version's time reads the same from its record, its row and the app's
  /// mark, a restart's included.
  static DateTime _toMillisecond(DateTime at) =>
      DateTime.fromMillisecondsSinceEpoch(
        at.millisecondsSinceEpoch,
        isUtc: true,
      );

  static String _nameOf(FileSystemEntity entity) =>
      entity.path.substring(entity.path.lastIndexOf('/') + 1);

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);
}

/// Who calls the CLI: its chat and that chat's project.
typedef _Caller = ({Chat chat, int projectId});

/// A version of a block, as its record in the folder has it.
typedef _Version = ({
  int version,
  DateTime at,
  String? title,
  List<StateMember> members,
  bool dropped,
});
