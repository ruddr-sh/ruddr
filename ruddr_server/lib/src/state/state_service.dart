import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pool/pool.dart';
import 'package:ruddr_client/counts.dart';
import 'package:serverpod/serverpod.dart'
    show ColumnOrderingOperations, Session, Transaction;

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../chats/chat_images.dart';
import '../chats/chat_place.dart';
import '../decisions/decision_service.dart';
import '../files_at_once.dart';
import '../generated/protocol.dart';
import '../projects/project_service.dart';
import '../team/team_service.dart';
import '../serial.dart';
import '../transcripts/adapter.dart' show typedNote;

/// The chats' state (quiet.md, The state; design page 8, What the agent
/// writes; SPEC §20): a chat's agent keeps where things stand in items
/// through the agents' CLI, and the app follows them and marks what it
/// showed you.
///
/// An item is a feature or a fix, in progress, up next or done, with no
/// steps or stage (the owner, 2026-11-12, note state/n1: "There is no need
/// for the `--steps` and `--at`"); or a fact of the routine, or a flag. A
/// block of `ruddr state set` is a fix, done once dropped.
///
/// An item is its folder, `state/<project>/<chat>/<block>/` in the
/// server's data directory, with each version as `v<N>.md`, the Markdown as
/// sent (a drop's: its last line), and `v<N>.json` beside it, written
/// first: its time, the item's title and members as of it, whether it is
/// the drop, and what the item is and where it stands, each key left out
/// where it holds what a block of `ruddr state set` does, so a block's
/// record reads as it did. A version exists once its `.md` does, numbered
/// one more than the folder's last; its first line is a line of the item's
/// history, none for a blank one. Then one pointer row ([StateBlock]) per
/// item. Every write is taken whole, one at a time for the whole server,
/// in the order the server takes it: a version is written once and never
/// changed, and the row follows the folder, never ahead of it; at the
/// start each row catches up to its folder. A done feature or fix stays
/// under Done until you clear it (Clear all), however long ago it
/// finished: its row goes, then its folder, so its id starts anew. Until
/// then it takes one write only, `ruddr state item`, which puts it back in
/// progress; a fact or a flag out of the panel keeps its history, and
/// `fact` or `flag` puts it back. Nothing goes into the project's
/// repository.
///
/// A chat's state is read in its own time, never in turn with the writes
/// or another chat's read (S349): in one step it takes the chat's rows, its
/// mark, each row's wait and how many changes were told, then reads the
/// versions those rows point at, which no write changes. Each write reads
/// what it tells first, then changes what it keeps and tells it in one
/// step, so a read falls between two changes told, and holds those told
/// before it and none after. A folder goes only once the reads of its row
/// under way are done.
///
/// What changed on an item since you read it is worked out here, so the
/// agent writes no summary (design page 8, What's new): you read an item
/// up to the version the app showed you (`state.read`: ✓ on its row, a
/// rest or a click on it), or the whole chat up to the time of the newest
/// version shown (`state.seen`: Mark all read). Each mark is kept for
/// every device and never moves back; an item counts as read up to the
/// later of the two. The headline and the facts carry no news.
///
/// `now` is the headline: a block with no title or members, never dropped.
/// Every other item's first write names its title.
///
/// An item can wait on a decision of its project (`--waits`): its view
/// shows it while that decision waits, and none once it's settled, told
/// to the app as the item changed, with no write.
///
/// A block's questions and answers are its thread (quiet.md, Questions on
/// a block), `thread.jsonl` in its folder: a JSON line for each, written
/// whole, once, in the order the server takes it, numbered per block as
/// `q1`, `q2`…, never changed, and gone with the folder. You ask from the
/// app; each question is typed into the chat's agent once, as a note is
/// ([typedNote]), and the agent answers with `ruddr state reply`. A
/// dropped block takes no new question, but takes answers until it's
/// cleared.
///
/// Each time you open a chat's state, as the app tells it seen as it opens,
/// is logged (S87; [StateOpen]): when, the items you read in it, and the chat's
/// context then, which a question to its agent would have had it read
/// again. [savings] reads the log back for `ruddr savings`.
///
/// A flag is also a note of its chat's project (S150; flags.md): each
/// flag written files its note ([notes]), each taken out takes its note
/// out, here or by a delete of its note in Notes ([takeOutFlag]), and the
/// start files the flags standing that have none, the flags from before
/// S150 among them.
final class StateService {
  StateService({
    required this.directory,
    required this.withSession,
    required this.team,
    this.agents,
    this.decisions,
    this.rowOf,
    this.notes,
    this.images,
    Pool? files,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _files = files ?? filesBound(),
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// The server's data directory: the chats' state is under its `state/`.
  final String directory;
  final WithSession withSession;

  /// Who calls, from the token a call of the CLI carries (§20), and the
  /// members `--who` names in the caller's team.
  final TeamService team;

  /// The agents your questions are typed into; without it, none is.
  final AgentService? agents;

  /// The decisions an item's `--waits` names, which tell as each settles;
  /// without them, `--waits` names none.
  final DecisionService? decisions;

  /// A chat's row on the rail, as the chat list reads it (S87): the
  /// context its transcript tells and the chat's name, for the log of the
  /// state's opens; without it, an open's context is unknown.
  final ChatListRow? Function(int chatId)? rowOf;

  /// The projects' notes, where each flag is filed as a note of its chat's
  /// project (S150); without them, a flag stays in its chat's state alone.
  final ProjectService? notes;

  /// The chats' images (S72): your questions' images, kept with their
  /// chat's (S192). Without it, a question that carries images is
  /// refused.
  final ChatImages? images;

  /// The server's bound on the files its chats' models read at once
  /// (S352; [filesAtOnce]), which its decisions share: a block's view is
  /// one of them.
  final Pool _files;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The headline's id.
  static const headline = 'now';

  /// A block's id: lowercase letters, digits and `-`.
  static final _id = RegExp(r'^[a-z0-9-]+$');

  /// A version's Markdown in a block's folder.
  static final _version = RegExp(r'^v([1-9][0-9]*)\.md$');

  /// A number, as a chat's folder is named.
  static final _number = RegExp(r'^[1-9][0-9]*$');

  /// A place's number, as its folder is named ([ChatPlace.place]): a
  /// project's, or a chat in no project's own negated (S355).
  static final _place = RegExp(r'^-?[1-9][0-9]*$');

  /// An entry's id in its block's thread: `q` and its number.
  static final _entryId = RegExp(r'^q([1-9][0-9]*)$');

  /// A decision's id in its project, as `--waits` names it: its topic,
  /// then its code, as `sync/p3`.
  static final _decisionId = RegExp(r'^[a-z0-9-]+/[pc][1-9][0-9]*$');

  /// The pointer rows, by id, in the order they were made: each block's
  /// first write.
  final _rows = <int, StateBlock>{};

  /// The threads, by their row's id, in the order the server took them.
  final _threads = <int, List<StateEntry>>{};

  /// Each chat's headline, its `now` block's latest line, by chat.
  final _headlines = <int, StateLine>{};

  /// The seen marks, by chat.
  final _seen = <int, StateSeen>{};

  /// Each chat's changes, as [watch] streams them.
  final _changes = StreamController<({int chatId, StateEvent event})>.broadcast(
    sync: true,
  );

  /// The chat whose headline changed, as each does.
  final _headlineChanges = StreamController<int>.broadcast(sync: true);

  /// The chats whose questions go into their agent typed, until hc
  /// answers.
  final _typing = <int>{};

  /// The chats whose agent was ready again while their questions went in.
  final _readyMeanwhile = <int>{};

  /// Your questions that never reached their agent, by their block's
  /// row and their number, as this server knows it (S192): asked since
  /// it started, and never handed to hc, or handed and refused outright.
  /// One hc may have typed, its answer lost, leaves it, and so does one
  /// typed in; one asked before the start isn't known here. Clear all
  /// drops these alone's images ([_clear]).
  final _neverGiven = <(int, int)>{};

  /// The agents ready again, as [agents] tells them.
  StreamSubscription<int>? _ready;

  /// The decisions as each changes, as [decisions] tells them.
  StreamSubscription<Decision>? _decisionChanges;

  /// The wait each row's changes told last, by the row's id, from the
  /// start's: what a read outside the writes shows (S349), so it holds the
  /// waits the changes told before it and none after. The decisions' read
  /// and each decision's change are told, in turn with the writes, of the
  /// items whose wait they change.
  final _toldWaits = <int, StateWait?>{};

  /// The writes, one at a time, in the order the server took them.
  final _writes = Serial();

  /// The reads of each row's versions under way, outside the writes, by
  /// the row's id (S349): its folder goes once they're done.
  final _reads = ReadsUnderWay<int>();

  /// Whether the rows kept were read: every call waits for it.
  final _read = Completer<void>();

  /// Reads the rows kept and the seen marks, and catches each row up to
  /// its folder: a folder without its row gets one, and a row without its
  /// folder goes. Then reads the headlines and the threads, types the
  /// questions owed into each agent once it's ready, and follows the
  /// decisions the items wait on. The log of the opens loses those older
  /// than a year (S87).
  Future<void> start() async {
    try {
      final rows = await withSession(
        (session) => StateBlock.db.find(session, orderBy: (t) => t.id),
      );
      final marks = await withSession((session) => StateSeen.db.find(session));
      await _trimOpens();
      _rows
        ..clear()
        ..addEntries([for (final row in rows) MapEntry(row.id!, row)]);
      _seen
        ..clear()
        ..addEntries([for (final mark in marks) MapEntry(mark.chatId, mark)]);
      await _catchUp();
      for (final row in _rows.values) {
        _threads[row.id!] = await _readThread(row);
        _toldWaits[row.id!] = _waitOf(row);
        if (row.block == headline) {
          _headlines[row.chatId] = StateLine(
            version: row.latestVersion,
            text: _lineOf(await _markdownOf(row, row.latestVersion)),
            at: row.changedAt,
          );
        }
      }
      try {
        await _fileFlags();
      } on Object catch (error) {
        _log('could not file the flags as notes: $error');
      }
      // What an agent was owed, as one paused, goes in once it's ready.
      _ready = agents?.readyChats.listen((chatId) {
        if (_typing.contains(chatId)) {
          _readyMeanwhile.add(chatId);
        } else {
          unawaited(_typeOwed(chatId));
        }
      });
      // An item shows the decision it waits on until it's settled.
      _decisionChanges = decisions?.rowChanges.listen(
        (decision) => unawaited(
          _write(() => _waitChanged(decision)).catchError((Object error) {
            _log('could not tell the items that wait on a decision: $error');
          }),
        ),
      );
      // The state starts before the decisions (`run`), so a watch till
      // they're read shows no wait: once they are, whatever the order, the
      // items' waits are read again and each watch told them, every read
      // showing them once they're told.
      if (decisions case final decisions?) {
        unawaited(
          decisions.loaded.then((_) => _write(_waitsRead)).catchError((
            Object error,
          ) {
            _log(
              'could not tell the items that wait on a decision: '
              '$error',
            );
          }),
        );
      }
      if (!_read.isCompleted) _read.complete();
      _headlines.keys.forEach(_tellHeadline);
    } on Object catch (error, stack) {
      if (!_read.isCompleted) _read.completeError(error, stack);
      rethrow;
    }
  }

  /// Ends the state's streams.
  Future<void> close() async {
    await _ready?.cancel();
    await _decisionChanges?.cancel();
    await _changes.close();
    await _numbered.close();
    await _headlineChanges.close();
  }

  /// Chat [chatId]'s headline (quiet.md, The row shows the headline): its
  /// `now` block's latest line, at the time it was written; null for none,
  /// or before [start] read it.
  StateLine? headlineOf(int chatId) => _headlines[chatId];

  /// Each chat whose headline changed, by its id: [headlineOf] gives it
  /// now.
  Stream<int> get headlineChanges => _headlineChanges.stream;

  /// Writes a new version of block [block] of the caller's chat from
  /// [markdown], as `ruddr state set` does: its first line is the block's
  /// new line, the rest that line's detail. A block's first write names its
  /// [title], and a later one with [title] retitles it; [who] names the
  /// members on it, in the caller's team, replacing those before, none
  /// clearing them; without it they stay. A new block is a fix, in
  /// progress; an item keeps what it is and where it stands.
  /// Returns the CLI's line, as `s24 · v5`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `invalid` for an id that isn't lowercase letters, digits and `-`,
  /// [title] or [who] for `now`, a blank or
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
    final named = title == null ? null : _oneLine(title, 'a title');
    if (_lineOf(markdown).isEmpty) {
      throw _invalid(
        "the first line is the block's new line: pipe in one that isn't "
        "blank: state set $block <<'MD'",
      );
    }
    final members = _membersOf(caller, who);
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
        item: row == null ? _aBlock : _itemOf(row),
      );
      return '$block · v${written.latestVersion}';
    });
  }

  /// Writes a new version of item [block] of the caller's chat from
  /// [markdown], as `ruddr state item` does, in progress: a [kind] feature
  /// or fix with [title]; its first line is the item's new line, the rest
  /// that line's detail. A later write leaves out what stays: the kind
  /// with its title, the members [who] names (none clearing them) and the
  /// decision it waits on, [waits], as `sync/p3`. An item up next starts,
  /// and a done one is back in progress, its history going on. Returns the
  /// CLI's line, as `conflict · v6`.
  ///
  /// Throws [AgentException]: as [set] for the caller, [block] and [who];
  /// `invalid` for `now`, a [kind] that is neither a feature nor a fix, a
  /// blank or multi-line [title], a blank first line, a fact or a flag, a
  /// new item without its kind, or a [waits] that is no decision's id;
  /// `notFound` for no decision [waits] in the caller's project.
  Future<String> item(
    String token,
    String block, {
    StateItemKind? kind,
    String? title,
    List<String>? who,
    String? waits,
    required String markdown,
  }) async {
    final caller = await _callerOf(token);
    _checkId(block);
    if (block == headline) {
      throw _invalid("now is the headline: state set now <<'MD'");
    }
    if (kind != null && !_isWork(kind)) {
      throw _invalid('an item in progress is a feature or a fix');
    }
    final named = title == null ? null : _oneLine(title, 'a title');
    if (waits != null && !_decisionId.hasMatch(waits)) {
      throw _invalid(
        '"$waits" is no decision\'s id: one is <topic>/<code>, as sync/p3',
      );
    }
    if (_lineOf(markdown).isEmpty) {
      throw _invalid(
        "the first line is the item's new line: pipe in one that isn't "
        "blank: state item $block … <<'MD'",
      );
    }
    final members = _membersOf(caller, who);
    return _write(() async {
      final row = _rowOf(caller.chat.id!, block);
      if (row != null && !_isWork(row.kind)) {
        throw _invalid(
          '$block is a ${row.kind.name}: state ${row.kind.name} $block '
          'changes it',
        );
      }
      if (row == null && (kind == null || named == null)) {
        throw _invalid(
          "$block is new: name it --feature '<title>' or --fix '<title>'",
        );
      }
      if (waits != null &&
          decisions?.decisionIn(caller.chat.place, waits) == null) {
        throw _notFound('no decision $waits in your project');
      }
      final written = await _writeVersion(
        caller,
        row,
        block,
        markdown,
        title: named ?? row?.title,
        members: members ?? row?.members ?? const [],
        item: (
          kind: kind ?? row!.kind,
          upNext: false,
          waits: waits ?? row?.waits,
        ),
      );
      return '$block · v${written.latestVersion}';
    });
  }

  /// Checks that [block] of chat [chatId]'s state can show units, as a
  /// unit's `--item` names it (S79): a feature or fix, in progress, up
  /// next or done, or none yet, which its first unit makes (S102).
  ///
  /// Throws [AgentException] `invalid` for an id that isn't lowercase
  /// letters, digits and `-`, the headline, a fact or a flag.
  Future<void> takesUnits(int chatId, String block) async {
    _checkId(block);
    if (block == headline) {
      throw _invalid('now is the headline: a unit shows under an item');
    }
    await _read.future;
    final row = _rowOf(chatId, block);
    if (row != null && !_isWork(row.kind)) {
      throw _invalid(
        '$block is a ${row.kind.name}: a unit shows under an item',
      );
    }
  }

  /// Runs [write], a unit's write, with the next version of chat
  /// [chatId]'s feature or fix that shows the unit, [item], written in its
  /// transaction (S79; design page 10; team/p7 C): [write] calls what it's
  /// given inside its transaction, and a restart finds the item saying what
  /// the unit's rows say. Its record goes first, its Markdown beside it
  /// aside until the transaction commits ([_settled] finishes one a stop
  /// left), and its row in the transaction; then the watchers are told,
  /// before [write]'s caller goes on. One at a time with the state's other
  /// writes.
  ///
  /// The version holds the item's new line, in progress, an item up next
  /// or done going on, or done as the unit landed or went; its members the
  /// item's [UnitItem.who] when given. Nothing for no [item], an item that's
  /// gone or a fact or a flag now, which the log says unless it's done, as
  /// an item done and cleared is, or one that says it already.
  Future<T> unitItem<T>(
    int chatId,
    UnitItem? item,
    Future<T> Function(
      Future<void> Function(Session session, Transaction transaction) writeItem,
    )
    write,
  ) async {
    await _read.future;
    final chat = team.agents.chat(chatId);
    // A team runs in a project (S355): a chat in no project has no units.
    if (item == null || chat == null || chat.projectId == null) {
      return write((_, _) async {});
    }
    final _Caller caller = (chat: chat);
    return _write(() async {
      _UnitVersion? written;
      final result = await write((session, transaction) async {
        written = await _unitVersion(caller, item, session, transaction);
      });
      if (written case final written?) {
        try {
          await File('${written.markdown}$_aside').rename(written.markdown);
          await _kept(
            written.saved,
            item.line,
            version: written.version,
            at: written.at,
          );
        } on FileSystemException catch (error) {
          // Committed: the next start finishes it ([_settled]).
          _log(
            'chat $chatId\'s ${item.block}: its unit\'s version waits for the '
            'next start: ${error.message}',
          );
        }
      }
      return result;
    });
  }

  /// What chat [caller]'s unit [item] writes in [transaction]: the record
  /// and the Markdown, aside, of its block's next version, and its row;
  /// null when it writes none.
  Future<_UnitVersion?> _unitVersion(
    _Caller caller,
    UnitItem item,
    Session session,
    Transaction transaction,
  ) async {
    final row = _rowOf(caller.chat.id!, item.block);
    // An item its first unit makes (S102), never one done and cleared.
    final made = row == null && !item.done ? item.makes : null;
    if (row == null ? made == null : !_isWork(row.kind)) {
      if (!item.done) {
        _log(
          'chat ${caller.chat.id} has no item ${item.block} for its unit\'s '
          'line: ${item.line}',
        );
      }
      return null;
    }
    final members = item.who == null
        ? row?.members ?? const <StateMember>[]
        : [
            for (final name in {...?item.who})
              ?_memberOrNull(caller.chat, name),
          ];
    if (row != null &&
        row.upNext == item.upNext &&
        (row.droppedAt != null) == item.done &&
        _sameMembers(row.members, members) &&
        await _latestIs(row, item.line)) {
      return null;
    }
    final next = await _nextRecord(
      caller,
      row,
      item.block,
      title: row?.title ?? made!.title,
      members: members,
      dropped: item.done,
      item: (
        kind: row?.kind ?? made!.kind,
        upNext: item.upNext,
        waits: item.done ? null : row?.waits,
      ),
    );
    await _writeWhole('${next.markdown}$_aside', item.line);
    final saved = row == null
        ? await StateBlock.db.insertRow(
            session,
            next.row,
            transaction: transaction,
          )
        : await StateBlock.db.updateRow(
            session,
            next.row,
            transaction: transaction,
          );
    return (
      saved: saved,
      version: next.version,
      at: next.at,
      markdown: next.markdown,
    );
  }

  /// What a version's Markdown is named while the unit's transaction that
  /// writes it hasn't committed ([unitItem]).
  static const _aside = '.aside';

  /// Finishes the version a unit's transaction wrote in [row]'s folder and
  /// committed, its Markdown still aside as the server stopped, and removes
  /// one whose transaction never committed ([unitItem]).
  Future<void> _settled(StateBlock row) async {
    final folder = Directory('$directory/${row.folder}');
    if (!await folder.exists()) return;
    await for (final entry in folder.list(followLinks: false)) {
      final name = _nameOf(entry);
      if (entry is! File || !name.endsWith('.md$_aside')) continue;
      final kept = '${folder.path}/v${row.latestVersion}.md';
      if (entry.path == '$kept$_aside' && !await File(kept).exists()) {
        await entry.rename(kept);
        _log('chat ${row.chatId}\'s ${row.block} v${row.latestVersion} kept');
      } else {
        await entry.delete();
      }
    }
  }

  /// Whether [a] and [b] are the same members, in the same order.
  static bool _sameMembers(List<StateMember> a, List<StateMember> b) =>
      a.length == b.length &&
      [
        for (var i = 0; i < a.length; i++)
          a[i].name == b[i].name && a[i].chatId == b[i].chatId,
      ].every((same) => same);

  /// Whether [row]'s latest version says [markdown], its blank lines at
  /// either end aside; a version that can't be read doesn't.
  Future<bool> _latestIs(StateBlock row, String markdown) async {
    try {
      return trimmedMarkdown(await _markdownOf(row, row.latestVersion)) ==
          trimmedMarkdown(markdown);
    } on FileSystemException {
      return false;
    }
  }

  /// [name] of [chat]'s team as an item's member; null for none now.
  StateMember? _memberOrNull(Chat chat, String name) {
    try {
      return StateMember(name: name, chatId: team.chatNamed(chat, name).id!);
    } on AgentException {
      return null;
    }
  }

  /// Moves feature or fix [block] of the caller's chat to done with its
  /// last [line], as `ruddr state done` does: a version holding the line,
  /// the item under Done until you clear it, as a drop does. One up next
  /// is done as it is. Returns the CLI's line, as `retry · done`.
  ///
  /// Throws [AgentException]: as [set] for the caller and [block];
  /// `invalid` for `now`, a blank [line], a fact or a flag, or an item done
  /// already; `notFound` for no such item in the caller's chat.
  Future<String> done(String token, String block, String line) async {
    final caller = await _callerOf(token);
    _checkId(block);
    if (block == headline) {
      throw _invalid('now is the headline: it is never done');
    }
    if (_lineOf(line).isEmpty) {
      throw _invalid(
        "done names the item's last line: state done $block '<line>'",
      );
    }
    return _write(() async {
      final row =
          _rowOf(caller.chat.id!, block) ??
          (throw _notFound("no item $block in your chat's state"));
      if (!_isWork(row.kind)) {
        throw _invalid(
          '$block is a ${row.kind.name}: state drop $block takes it out',
        );
      }
      if (row.droppedAt != null) throw _invalid('$block is done already');
      await _writeVersion(
        caller,
        row,
        block,
        line,
        title: row.title,
        members: row.members,
        dropped: true,
        item: (kind: row.kind, upNext: false, waits: null),
      );
      return '$block · done';
    });
  }

  /// Puts item [block] of the caller's chat up next, as `ruddr state next`
  /// does: a [kind] feature or fix with [title] and its [line], not started
  /// yet, with no members; a later call rewrites it while
  /// it's up next. Returns the CLI's line, as `schema · next`.
  ///
  /// Throws [AgentException]: as [set] for the caller and [block];
  /// `invalid` for `now`, a [kind] that is neither a feature nor a fix, a
  /// blank or multi-line [title], a blank [line], or an item that is in
  /// progress, done, a fact or a flag.
  Future<String> next(
    String token,
    String block, {
    required StateItemKind kind,
    required String title,
    required String line,
  }) async {
    final caller = await _callerOf(token);
    _checkId(block);
    if (block == headline) {
      throw _invalid("now is the headline: state set now <<'MD'");
    }
    if (!_isWork(kind)) throw _invalid('an item up next is a feature or a fix');
    final named = _oneLine(title, 'a title');
    if (_lineOf(line).isEmpty) {
      throw _invalid(
        "an item up next names its line: state next $block --feature "
        "'<title>' '<line>'",
      );
    }
    return _write(() async {
      final row = _rowOf(caller.chat.id!, block);
      if (row != null) {
        if (!_isWork(row.kind)) {
          throw _invalid(
            '$block is a ${row.kind.name}: state ${row.kind.name} $block '
            'changes it',
          );
        }
        if (row.droppedAt != null) {
          throw _invalid(
            '$block is done: state item $block puts it back in progress',
          );
        }
        if (!row.upNext) {
          throw _invalid(
            '$block is in progress: state item $block or state done $block',
          );
        }
      }
      await _writeVersion(
        caller,
        row,
        block,
        line,
        title: named,
        members: const [],
        item: (kind: kind, upNext: true, waits: null),
      );
      return '$block · next';
    });
  }

  /// Sets fact [block] of the caller's chat, as `ruddr state fact` does: a
  /// fact of the routine the agent keeps current, its [label], as
  /// `Released`, and its [value] as its new line, as `0.9.2 on pub.dev`.
  /// One taken out is back in the panel. Returns the CLI's line, as
  /// `release · v3`.
  ///
  /// Throws [AgentException]: as [set] for the caller and [block];
  /// `invalid` for `now`, a blank or multi-line [label], a blank [value],
  /// or an item that isn't a fact.
  Future<String> fact(
    String token,
    String block,
    String label,
    String value,
  ) => _setAside(token, block, StateItemKind.fact, label, value);

  /// Flags [block] of the caller's chat for you, as `ruddr state flag`
  /// does: a case you'd rarely meet, left as it is, its [title] and its
  /// [line], filed as a note of its chat's project (S150), none for a chat
  /// in no project, whose flags stand in its panel alone (S355). One taken
  /// out is back in the panel. Returns the CLI's line, as `ci · flag`.
  ///
  /// Throws [AgentException]: as [set] for the caller and [block];
  /// `invalid` for `now`, a blank or multi-line [title], a blank [line],
  /// or an item that isn't a flag.
  Future<String> flag(String token, String block, String title, String line) =>
      _setAside(token, block, StateItemKind.flag, title, line);

  /// Flags [block] of chat [chatId], a coordinator's, with [title] and
  /// [lines], as its land of a unit flagged them does (S227): each line a
  /// version of it, as [flag] writes one, the first last, so it's the one
  /// its row shows and the others its history, in the order given.
  ///
  /// Throws [AgentException] as [flag] does, `invalid` for no chat
  /// [chatId].
  Future<void> flagFor(
    int chatId,
    String block,
    String title,
    List<String> lines,
  ) async {
    final chat = agents?.chat(chatId);
    if (chat == null) throw _invalid('chat $chatId is gone');
    await _read.future;
    for (final line in lines.reversed) {
      await _setAsideFor(
        (chat: chat),
        block,
        StateItemKind.flag,
        title,
        line,
      );
    }
  }

  /// Writes fact or flag [block], of [kind], with [title] and [line], as
  /// [fact] and [flag] do.
  Future<String> _setAside(
    String token,
    String block,
    StateItemKind kind,
    String title,
    String line,
  ) async => _setAsideFor(await _callerOf(token), block, kind, title, line);

  /// [_setAside]'s work, for [caller].
  Future<String> _setAsideFor(
    _Caller caller,
    String block,
    StateItemKind kind,
    String title,
    String line,
  ) async {
    _checkId(block);
    if (block == headline) {
      throw _invalid("now is the headline: state set now <<'MD'");
    }
    final named = _oneLine(
      title,
      kind == StateItemKind.fact ? 'a label' : 'a title',
    );
    if (_lineOf(line).isEmpty) {
      throw _invalid(
        kind == StateItemKind.fact
            ? "a fact names its value: state fact $block '<label>' '<value>'"
            : "a flag names its line: state flag $block '<title>' '<line>'",
      );
    }
    return _write(() async {
      final row = _rowOf(caller.chat.id!, block);
      if (row != null && row.kind != kind) {
        throw _invalid(
          _isWork(row.kind)
              ? '$block is a ${row.kind.name}: state item $block changes it'
              : '$block is a ${row.kind.name}: state ${row.kind.name} '
                    '$block changes it',
        );
      }
      final written = await _writeVersion(
        caller,
        row,
        block,
        line,
        title: named,
        members: const [],
        item: (kind: kind, upNext: false, waits: null),
      );
      // Notes are a project's: a chat in no project's flags stand in its
      // panel alone (S355; agents.md, Chats with no project).
      final projectId = caller.chat.projectId;
      if (kind == StateItemKind.flag && projectId != null) {
        await notes?.fileFlag(
          projectId: projectId,
          chatId: caller.chat.id!,
          block: block,
          title: named,
          text: trimmedMarkdown(line),
          at: written.changedAt,
        );
      }
      return kind == StateItemKind.fact
          ? '$block · v${written.latestVersion}'
          : '$block · flag';
    });
  }

  /// Drops block [block] of the caller's chat with its last [line], as
  /// `ruddr state drop` does: a version holding the line, the block under
  /// Done until you clear it. A fact or a flag goes out of the panel, its
  /// history kept; it needs no [line], and one without adds no line to its
  /// history. Returns the CLI's line, as `s24 · dropped`.
  ///
  /// Throws [AgentException]: as [set] for the caller and [block];
  /// `invalid` for `now`, a feature or a fix without [line], or a block
  /// dropped already; `notFound` for no such block in the caller's chat.
  Future<String> drop(String token, String block, String? line) async {
    final caller = await _callerOf(token);
    _checkId(block);
    if (block == headline) {
      throw _invalid('now is the headline: it is never dropped');
    }
    final last = line == null || _lineOf(line).isEmpty ? null : line;
    return _write(() async {
      final row = _open(
        _rowOf(caller.chat.id!, block) ??
            (throw _notFound("no block $block in your chat's state")),
      );
      if (last == null && _isWork(row.kind)) {
        throw _invalid(
          "a drop names the block's last line: state drop $block '<last line>'",
        );
      }
      await _writeVersion(
        caller,
        row,
        block,
        last ?? '',
        title: row.title,
        members: row.members,
        dropped: true,
        item: (kind: row.kind, upNext: false, waits: null),
      );
      if (row.kind == StateItemKind.flag) {
        await notes?.unfileFlag(row.chatId, block);
      }
      return '$block · dropped';
    });
  }

  /// Takes chat [chatId]'s flag [block] out of its panel, as a delete of
  /// its note in Notes does (S150; flags.md): as `ruddr state drop` does
  /// with no line, its history kept, and then its note goes. Nothing for
  /// one out already, or no such flag.
  Future<void> takeOutFlag(int chatId, String block) => _write(() async {
    await _read.future;
    final row = _rowOf(chatId, block);
    if (row == null ||
        row.kind != StateItemKind.flag ||
        row.droppedAt != null) {
      return;
    }
    final chat = await withSession(
      (session) => Chat.db.findById(session, chatId),
    );
    if (chat == null) return;
    await _writeVersion(
      (chat: chat),
      row,
      block,
      '',
      title: row.title,
      members: row.members,
      dropped: true,
      item: (kind: row.kind, upNext: false, waits: null),
    );
    await notes?.unfileFlag(chatId, block);
  });

  /// Files each flag standing in a chat's panel that has no note standing
  /// as a note of its chat's project (S150; flags.md): the flags from
  /// before S150, as they stood, and one whose note a stop lost. A project
  /// whose fold was never opened counts them as seen, so they come with no
  /// dot. A note older than its flag's latest version, which a stop kept
  /// from it, takes that version. Then takes out the note of each flag out
  /// of its panel, which a stop between the two left. A flag whose chat
  /// was deleted keeps its note, and one in no project files none.
  Future<void> _fileFlags() async {
    final notes = this.notes;
    if (notes == null) return;
    final filed = await notes.flagsFiled();
    final projects = <int>{};
    for (final row in [..._rows.values]) {
      if (row.kind != StateItemKind.flag) continue;
      final noteAt = filed[(row.chatId, row.block)];
      if (row.droppedAt != null) {
        if (noteAt != null) await notes.unfileFlag(row.chatId, row.block);
        continue;
      }
      if (noteAt != null && !noteAt.isBefore(row.changedAt)) continue;
      final chat = await withSession(
        (session) => Chat.db.findById(session, row.chatId),
      );
      final projectId = chat?.projectId;
      if (projectId == null) continue;
      await notes.fileFlag(
        projectId: projectId,
        chatId: row.chatId,
        block: row.block,
        title: row.title ?? row.block,
        text: trimmedMarkdown(await _markdownOf(row, row.latestVersion)),
        at: row.changedAt,
      );
      if (noteAt == null) projects.add(projectId);
    }
    if (projects.isEmpty) return;
    await notes.flagsSeenWhereNone(projects);
    _log(
      'filed the flags standing as notes in projects ${projects.join(', ')}',
    );
  }

  /// Your question [text] on block [block] of chat [chatId], from the app
  /// (quiet.md, Questions on a block): the next entry of the block's
  /// thread, as `q1`, told as the block changed, its version and changed
  /// time as they were. Then typed into the chat's agent, with the block
  /// it's on, as `s24 question q1 · “…”`. Its [images], each where its
  /// token stands in [text], are kept with the chat's, as a note's on its
  /// decisions are (S84, S192), and its line names each by its place
  /// among the message's, each one's path on a line of its own after it
  /// (S97); a question of images alone has no words. Returns the entry.
  ///
  /// Throws [AgentException]: `invalid` for a blank [text] with no
  /// images, images refused as a message's are, or a dropped block,
  /// which takes no new question; `notFound` for no such block in the
  /// chat's state.
  Future<StateEntry> ask(
    int chatId,
    String block,
    String text, {
    List<ChatImage> images = const [],
  }) async {
    final words = trimmedMarkdown(text);
    if (words.isEmpty && images.isEmpty) {
      throw _invalid('a question needs its text');
    }
    ChatImages.checkIn(this.images, images);
    final asked = await _write(() async {
      await _read.future;
      final row =
          _rowOf(chatId, block) ??
          (throw _notFound("no block $block in chat $chatId's state"));
      if (row.droppedAt != null) {
        throw _invalid('$block was dropped: it takes no new question');
      }
      final entry = await _addToThread(
        row,
        kind: StateEntryKind.question,
        text: words,
        images: images,
      );
      _neverGiven.add((row.id!, _numberOf(entry.id)));
      return entry;
    });
    unawaited(_typeOwed(chatId));
    return asked;
  }

  /// The caller's agent's answer to question [question] on its block
  /// [block], from [markdown], as `ruddr state reply` writes it: the next
  /// entry of the block's thread, told as [ask]'s is. A dropped block takes
  /// answers until you clear it. Returns the CLI's line, as `s24 · q2`.
  ///
  /// Throws [AgentException]: as [set] for the caller and [block];
  /// `invalid` for a blank [markdown]; `notFound` for no such block in the
  /// caller's chat, or no question [question] on it.
  Future<String> reply(
    String token,
    String block,
    String question,
    String markdown,
  ) async {
    final caller = await _callerOf(token);
    _checkId(block);
    final text = trimmedMarkdown(markdown);
    if (text.isEmpty) {
      throw _invalid(
        "an answer is the Markdown you pipe in: state reply $block "
        "$question <<'MD'",
      );
    }
    return _write(() async {
      final row =
          _rowOf(caller.chat.id!, block) ??
          (throw _notFound("no block $block in your chat's state"));
      final asked = (_threads[row.id] ?? const <StateEntry>[]).any(
        (entry) =>
            entry.id == question && entry.kind == StateEntryKind.question,
      );
      if (!asked) throw _notFound('$block has no question $question');
      final answer = await _addToThread(
        row,
        kind: StateEntryKind.answer,
        text: text,
        question: question,
      );
      return '$block · ${answer.id}';
    });
  }

  /// The caller's chat's state, as `ruddr state show` prints it for its
  /// agent after a compaction, each part in the order its items were first
  /// written: `now · <headline>`; each item in progress, as
  /// `<id> · <title> · <members> · <latest line>`, a feature saying so
  /// after its title, as `feature`, a fix as a block of `ruddr state set`
  /// reads, and the decision it waits on, while it waits, before its line,
  /// as
  /// `waits on sync/p3`; then `up next: <id> · <title> · <kind> · <line>`
  /// for each one up next; `done: <id> · <last line>` for each one done,
  /// until you clear it; `flag: <id> · <title> · <line>` and
  /// `fact: <id> · <label> · <value>`, none for one out of the panel. Each
  /// latest version's detail goes under its line. `no state` for none.
  ///
  /// Read in its own time, as [stateOf] is (S349).
  ///
  /// Throws [AgentException]: as [set] for the caller.
  Future<String> show(String token) async {
    final caller = await _callerOf(token);
    final rows = _rowsOf(caller.chat.id!);
    if (rows.isEmpty) return 'no state';
    final waits = {for (final row in rows) row.id!: _waitOf(row)};
    return _reading(rows, () async {
      final now = <String>[];
      final open = <String>[];
      final next = <String>[];
      final done = <String>[];
      final flags = <String>[];
      final facts = <String>[];
      for (final row in rows) {
        final markdown = await _markdownOf(row, row.latestVersion);
        final line = _lineOf(markdown);
        final detail = _detailOf(markdown);
        if (row.block == headline) {
          now.addAll(['now · $line', ?detail]);
        } else if (!_isWork(row.kind)) {
          if (row.droppedAt != null) continue;
          (row.kind == StateItemKind.fact ? facts : flags).addAll([
            '${row.kind.name}: ${[row.block, ?row.title, line].join(' · ')}',
            ?detail,
          ]);
        } else if (row.droppedAt != null) {
          done.addAll(['done: ${row.block} · $line', ?detail]);
        } else if (row.upNext) {
          next.addAll([
            'up next: '
                '${[row.block, ?row.title, row.kind.name, line].join(' · ')}',
            ?detail,
          ]);
        } else {
          open.addAll([
            [
              row.block,
              ?row.title,
              if (row.kind == StateItemKind.feature) 'feature',
              if (row.members.isNotEmpty)
                row.members.map((member) => member.name).join(', '),
              if (waits[row.id] case final wait?) 'waits on ${wait.decision}',
              line,
            ].join(' · '),
            ?detail,
          ]);
        }
      }
      return [
        ...now,
        ...open,
        ...next,
        ...done,
        ...flags,
        ...facts,
      ].join('\n');
    });
  }

  /// Chat [chatId]'s state as the app shows it, as `state.watch` streams
  /// it: a snapshot of its blocks, in the order each was first written,
  /// and of the seen mark; then each block changed, a new one included,
  /// each one gone, and the mark each time it moves. Each block as its
  /// frame carries it ([_viewOf]), as the chat's model does (S193): the
  /// State panel reads one whole with [blockOf]. Its snapshot holds every
  /// block, a flag or a fact dropped too, which a chat's model leaves out
  /// ([stateOf]). Read in its own time, as [stateOf] is: the changes told
  /// after it was taken follow it, so the snapshot and the changes after
  /// it miss nothing and repeat nothing, but a unit saved as it was read,
  /// which comes again whole.
  Stream<StateEvent> watch(int chatId) {
    StreamSubscription<StateEvent>? changes;
    var cancelled = false;
    late final StreamController<StateEvent> controller;
    controller = StreamController<StateEvent>(
      onListen: () async {
        try {
          await _read.future;
          if (cancelled) return;
          final shown = _showing(_rowsOf(chatId));
          final seenAt = _seen[chatId]?.seenAt;
          // The changes told from now on, kept till the snapshot goes.
          List<StateEvent>? after = [];
          var ended = false;
          changes = _changes.stream
              .where((told) => told.chatId == chatId)
              .map((told) => told.event)
              .listen(
                (event) {
                  if (after case final kept?) {
                    kept.add(event);
                  } else {
                    controller.add(event);
                  }
                },
                onDone: () {
                  if (after == null) {
                    unawaited(controller.close());
                  } else {
                    ended = true;
                  }
                },
              );
          final snapshot = StateEvent(
            kind: StateEventKind.snapshot,
            blocks: await _reading(
              [for (final one in shown) one.row],
              () => _viewsOf(shown),
            ),
            seenAt: seenAt,
            units: await _unitsOf(chatId),
          );
          if (cancelled) return;
          controller.add(snapshot);
          final kept = after;
          after = null;
          kept.forEach(controller.add);
          if (ended) await controller.close();
        } on Object catch (error, stack) {
          await changes?.cancel();
          if (cancelled) return;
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

  /// Chat [chatId]'s state as its model holds it (S154): [watch]'s
  /// snapshot, its blocks as their first frame draws them ([_viewOf]),
  /// but a flag or a fact dropped, which no frame draws ([_framedOf]); the
  /// seen mark; and its team's units whole, with their steps.
  ///
  /// Read in its own time (S349), never in turn with the writes or another
  /// chat's read: its rows, its mark and their waits are taken in one step
  /// with how many changes [changes] told then, and the versions they
  /// point at read after, its blocks' at once within the server's bound
  /// (S352; [filesAtOnce]), beside its units'. Those numbered after are
  /// what it doesn't hold, but a unit saved as it was read, which it holds
  /// and which comes again whole.
  Future<({ChatState state, int told})> stateOf(int chatId) async {
    await _read.future;
    final told = _told;
    final shown = _showing(_framedOf(chatId));
    final seenAt = _seen[chatId]?.seenAt;
    final units = _unitsOf(chatId)..ignore();
    return (
      state: ChatState(
        blocks: await _reading(
          [for (final one in shown) one.row],
          () => _viewsOf(shown),
        ),
        seenAt: seenAt,
        units: await units,
      ),
      told: told,
    );
  }

  /// How many changes [changes] told.
  var _told = 0;

  /// Each change of a chat's state as it happens, as [watch] tells it
  /// (S154): a block changed, a new one included, as its first frame
  /// draws it ([_viewOf]); one gone; the seen mark; one of its team's
  /// units. Told in turn with the writes, as [watch]'s are, each with its
  /// number among them, from 1, as [stateOf] counts them.
  Stream<({int chatId, StateEvent event, int told})> get changes =>
      _numbered.stream;
  final _numbered =
      StreamController<({int chatId, StateEvent event, int told})>.broadcast(
        sync: true,
      );

  /// How far back a release's fact keeps its lines in a chat's model
  /// (S154): Today marks each release on its day, its wheel a week back.
  static const releasesKept = Duration(days: 7);

  /// Chat [chatId]'s block [block] whole: every line, the newest first,
  /// read from its folder as the State panel opens it (S154, S193), and
  /// its thread. Null for no such block. Read in its own time, as
  /// [stateOf] is (S349).
  Future<StateBlockView?> blockOf(int chatId, String block) async {
    await _read.future;
    final row = _rowOf(chatId, block);
    if (row == null) return null;
    final [shown] = _showing([row]);
    return _reading([row], () => _viewOf(shown, whole: true));
  }

  /// How long a landed or dropped unit stays on its coordinator's Today and
  /// Next (S102): a week, for the wheel to scroll back through.
  static const _unitsKept = Duration(days: 7);

  /// Tells [unit]'s coordinator's state of it as it is now (S102;
  /// state.md, Today and Next): after each of its steps and each move, as
  /// its row is written. Told as each change of the state is ([_tell]), to
  /// the models that hold that state ([changes]) as to [watch]'s watchers,
  /// whoever follows (S350). In turn with the state's writes, so a
  /// snapshot taken before it misses nothing.
  Future<void> unitChanged(TeamUnit unit) => _write(() async {
    final steps = await withSession(
      (session) => UnitStep.db.find(
        session,
        where: (t) => t.unitId.equals(unit.id!),
        orderBy: (t) => t.id,
      ),
    );
    _tell(
      unit.coordinatorChatId,
      StateEvent(kind: StateEventKind.unit, unit: _unitViewOf(unit, steps)),
    );
  });

  /// The units of chat [chatId]'s team, as its coordinator's state draws
  /// them (S102): those open, and those landed or dropped in the last
  /// [_unitsKept], each with its steps, in the order they were added; none
  /// for a chat with no team.
  Future<List<StateUnit>> _unitsOf(int chatId) async {
    final since = _now().toUtc().subtract(_unitsKept);
    return withSession((session) async {
      final units = await TeamUnit.db.find(
        session,
        where: (t) =>
            t.coordinatorChatId.equals(chatId) &
            (t.status.notInSet({UnitStatus.landed, UnitStatus.dropped}) |
                (t.steppedAt > since)),
        orderBy: (t) => t.id,
      );
      if (units.isEmpty) return const <StateUnit>[];
      final steps = await UnitStep.db.find(
        session,
        where: (t) => t.unitId.inSet({for (final unit in units) unit.id!}),
        orderBy: (t) => t.id,
      );
      return [
        for (final unit in units)
          _unitViewOf(unit, [
            for (final step in steps)
              if (step.unitId == unit.id) step,
          ]),
      ];
    });
  }

  /// [unit] as its coordinator's state draws it, with its [steps], the
  /// oldest first, without the text or the patch any of them keeps.
  static StateUnit _unitViewOf(TeamUnit unit, List<UnitStep> steps) =>
      StateUnit(
        name: unit.name,
        title: unit.title,
        kind: unit.kind,
        member: unit.member,
        reviewer: unit.reviewer,
        status: unit.status,
        place: unit.place,
        item: unit.item,
        steps: [
          for (final step in steps) step.copyWith(text: null, patchSha: null),
        ],
      );

  /// Marks chat [chatId]'s state read up to [at], as Mark all read does:
  /// the time of the newest version the app showed you, as [watch] gave
  /// it; every item's versions up to it count as read. The mark keeps the
  /// latest it's given, for every device, never moving back, so a call that
  /// comes late marks only what was shown; [watch] tells each move, then
  /// each item it read. A call [opened], as an app from before S102 says
  /// when the state opens or the chat's first shows in it, is a time you
  /// opened it, logged with the items it read (S87); any other counts the
  /// items it read in the chat's latest open ([opened]).
  Future<void> seen(int chatId, DateTime at, {bool opened = false}) =>
      _write(() async {
        await _read.future;
        final read = await _markSeen(chatId, _toMillisecond(at));
        if (opened) {
          await _logOpen(chatId, read);
        } else {
          await _countRead(chatId, read);
        }
      });

  /// Logs that you opened chat [chatId]'s state (S87; `ruddr savings`), as
  /// the app says when its panel opens: opening reads nothing (S102;
  /// state.md, Reading what's new), so the items you read after it, by ✓,
  /// a rest, a click or Mark all read, count as read in it, until the
  /// next open.
  Future<void> opened(int chatId) => _write(() async {
    await _read.future;
    await _logOpen(chatId, 0);
  });

  /// Counts [items] read in chat [chatId]'s latest open (S102), as
  /// [opened] says; nothing for none, or a chat never opened. A write that
  /// fails is logged.
  Future<void> _countRead(int chatId, int items) async {
    if (items == 0) return;
    try {
      await withSession((session) async {
        final last = await StateOpen.db.findFirstRow(
          session,
          where: (t) => t.chatId.equals(chatId),
          orderBy: (t) => t.at.desc(),
        );
        if (last == null) return;
        await StateOpen.db.updateRow(
          session,
          last.copyWith(items: last.items + items),
          columns: (t) => [t.items],
        );
      });
    } on Object catch (error) {
      _log('could not count chat $chatId\'s items read: $error');
    }
  }

  /// Moves chat [chatId]'s mark to [mark] if it's later, and tells it, as
  /// [seen] does; returns how many of its items it read, those whose read
  /// version moved with it.
  Future<int> _markSeen(int chatId, DateTime mark) async {
    final kept = _seen[chatId];
    if (kept != null && !mark.isAfter(kept.seenAt)) return 0;
    final readBefore = {
      for (final row in _rowsOf(chatId))
        if (_carriesNews(row)) row.id!: await _readOf(_shownOf(row)),
    };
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
    // The items it reads, read as the mark leaves them before it's kept, so
    // it's kept and told with them in one step (S349); kept whatever their
    // reads did, as its row is, with those read.
    final read = <({_Shown shown, StateBlockView view})>[];
    try {
      for (final row in _rowsOf(chatId)) {
        final before = readBefore[row.id];
        if (before == null) continue;
        final shown = _shownAt(row, mark);
        if (await _readOf(shown) != before) {
          read.add((shown: shown, view: await _viewOf(shown)));
        }
      }
    } finally {
      _seen[chatId] = saved;
      _tell(chatId, StateEvent(kind: StateEventKind.seen, seenAt: mark));
      for (final (:shown, :view) in read) {
        _tellChanged(shown, view);
      }
    }
    return read.length;
  }

  /// How soon after an open of a chat's state a second counts as the same
  /// (S87).
  static const _sameOpen = Duration(minutes: 1);

  /// How long the log keeps an open (S87).
  static const _opensKept = Duration(days: 365);

  /// The most days [savings] reads: the year the log keeps, a leap day's
  /// included.
  static const _mostDays = 366;

  /// Logs chat [chatId]'s state opened now, [items] read in it (S87): a
  /// row of its own, with the context its rail row reads now; or, within
  /// a minute of the chat's last open, that one, taking the items. Then
  /// the opens older than a year go. A write that fails leaves the mark,
  /// and is logged.
  Future<void> _logOpen(int chatId, int items) async {
    final now = _toMillisecond(_now());
    try {
      await withSession((session) async {
        // One at most: an open a minute after the chat's last one is its
        // own.
        final last = await StateOpen.db.findFirstRow(
          session,
          where: (t) =>
              t.chatId.equals(chatId) & (t.at > now.subtract(_sameOpen)),
        );
        if (last == null) {
          await StateOpen.db.insertRow(
            session,
            StateOpen(
              chatId: chatId,
              at: now,
              items: items,
              contextTokens: rowOf?.call(chatId)?.contextTokens,
            ),
          );
        } else if (items > 0) {
          await StateOpen.db.updateRow(
            session,
            last.copyWith(items: last.items + items),
            columns: (t) => [t.items],
          );
        }
      });
    } on Object catch (error) {
      _log('could not log chat $chatId\'s state opened: $error');
      return;
    }
    await _trimOpens();
  }

  /// Takes the opens older than a year out of the log (S87); one that
  /// fails is logged, and tried again at the next open or start.
  Future<void> _trimOpens() async {
    final from = _toMillisecond(_now()).subtract(_opensKept);
    try {
      await withSession(
        (session) =>
            StateOpen.db.deleteWhere(session, where: (t) => t.at < from),
      );
    } on Object catch (error) {
      _log('could not trim the state\'s opens: $error');
    }
  }

  /// `ruddr savings` (S87): how often you opened where things stand over
  /// the last [days] days, today's included, by the server's clock, local:
  /// a line of the whole, then one per day and one per chat, each with
  /// the items read and the context tokens a question to the agent would
  /// have had it read again, summed over the opens whose context its row
  /// read; the others are counted apart. The chats with most opens come
  /// first. No message's text.
  ///
  /// Throws [AgentException] `invalid` for [days] outside 1 to 366, the
  /// year the log keeps.
  Future<String> savings({required int days}) async {
    if (days < 1 || days > _mostDays) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            'savings reads 1 to $_mostDays days, the year the log keeps: '
            'not $days',
      );
    }
    await _read.future;
    final now = _now().toLocal();
    final from = DateTime(now.year, now.month, now.day - (days - 1));
    final opens = await withSession(
      (session) => StateOpen.db.find(
        session,
        where: (t) => t.at >= from.toUtc(),
        orderBy: (t) => t.at,
      ),
    );
    final span = days == 1 ? _dayOf(now) : '${_dayOf(from)} to ${_dayOf(now)}';
    if (opens.isEmpty) return '$span: where things stand never opened';
    final byDay = <String, List<StateOpen>>{};
    final byChat = <int, List<StateOpen>>{};
    for (final open in opens) {
      (byDay[_dayOf(open.at.toLocal())] ??= []).add(open);
      (byChat[open.chatId] ??= []).add(open);
    }
    final chats = byChat.keys.toList()
      ..sort((a, b) {
        final most = byChat[b]!.length.compareTo(byChat[a]!.length);
        return most != 0 ? most : a.compareTo(b);
      });
    return [
      '$span: where things stand ${_opensRead(opens, tokens: 'tokens a question would have had the agent read again')}',
      'by day:',
      for (final MapEntry(key: day, value: each) in byDay.entries)
        '  $day: ${_opensRead(each)}',
      'by chat:',
      for (final chatId in chats)
        '  ${_chatLabel(chatId)}: ${_opensRead(byChat[chatId]!)}',
    ].join('\n');
  }

  /// [opens] read as [savings] words them: how often, the items read,
  /// and the [tokens] summed, those whose context is unknown apart.
  static String _opensRead(List<StateOpen> opens, {String tokens = 'tokens'}) {
    final count = switch (opens.length) {
      1 => 'once',
      2 => 'twice',
      final many => '$many times',
    };
    final items = opens.fold(0, (sum, open) => sum + open.items);
    final known = opens.fold(0, (sum, open) => sum + (open.contextTokens ?? 0));
    final unknown = opens.where((open) => open.contextTokens == null).length;
    return [
      'opened $count',
      '$items ${items == 1 ? 'item' : 'items'} read',
      '${withThousands(known)} $tokens',
      if (unknown > 0)
        '$unknown ${unknown == 1 ? 'open\'s' : 'opens\''} context unknown',
    ].join(', ');
  }

  /// Chat [chatId] as [savings] names it: its number, then its name on the
  /// rail, else its member's, else its folder's.
  String _chatLabel(int chatId) {
    final row = rowOf?.call(chatId);
    final name =
        row?.name ??
        row?.memberName ??
        row?.cwd.substring(row.cwd.lastIndexOf('/') + 1);
    return name == null || name.isEmpty ? 'chat $chatId' : 'chat $chatId $name';
  }

  /// [day] as `2026-11-12`.
  static String _dayOf(DateTime day) =>
      '${day.year}-${_twoDigits(day.month)}-${_twoDigits(day.day)}';

  static String _twoDigits(int value) => '$value'.padLeft(2, '0');

  /// Marks item [block] of chat [chatId] read up to [version], the version
  /// the app showed you, as ✓ on its row, a rest on it or a click on it
  /// does. The mark is kept for every device and never moves back, so a
  /// call that comes late marks only what was shown; [watch] tells the item
  /// as it's read.
  ///
  /// Throws [AgentException] `notFound` for no such item in the chat's
  /// state, or a [version] it doesn't have.
  Future<void> read(int chatId, String block, int version) => _write(() async {
    await _read.future;
    final row =
        _rowOf(chatId, block) ??
        (throw _notFound("no item $block in chat $chatId's state"));
    if (version < 1 || version > row.latestVersion) {
      throw _notFound('$block has no v$version');
    }
    if (version <= row.readVersion) return;
    final before = await _readOf(_shownOf(row));
    final saved = await withSession(
      (session) => StateBlock.db.updateRow(
        session,
        row.copyWith(readVersion: version),
        columns: (t) => [t.readVersion],
      ),
    );
    // Read as it's kept before it is, so it's kept and told in one step
    // (S349); kept whatever the read did, as the row is.
    final shown = _shownOf(saved);
    StateBlockView? view;
    try {
      if (await _readOf(shown) != before) view = await _viewOf(shown);
    } finally {
      _rows[saved.id!] = saved;
    }
    if (view != null) {
      _tellChanged(shown, view);
      await _countRead(chatId, 1);
    }
  });

  /// Clears chat [chatId]'s Done, as Clear all does: each feature and fix
  /// done goes, however long ago it finished, its row then its folder, so
  /// its id starts anew; [watch] tells each one gone. A fact or a flag out
  /// of the panel stays, its history kept.
  Future<void> clearDone(int chatId) => _write(() async {
    await _read.future;
    for (final row in _rowsOf(chatId)) {
      if (_isWork(row.kind) && row.droppedAt != null) await _clear(row);
    }
  });

  /// Forgets the states of [chatIds], deleted (S101; agents.md, Delete):
  /// their blocks' rows, then their folders, each once the reads of it
  /// under way are done (S349), their seen marks, and what's kept of them
  /// here. The times you opened them stay, counts with no text, for
  /// `ruddr savings`.
  Future<void> forgetChats(Iterable<int> chatIds) {
    final ids = chatIds.toSet();
    return _write(() async {
      if (ids.isEmpty) return;
      final rows = [
        for (final row in _rows.values)
          if (ids.contains(row.chatId)) row,
      ];
      await withSession((session) async {
        await StateBlock.db.deleteWhere(
          session,
          where: (t) => t.chatId.inSet(ids),
        );
        await StateSeen.db.deleteWhere(
          session,
          where: (t) => t.chatId.inSet(ids),
        );
      });
      for (final row in rows) {
        _rows.remove(row.id);
        _threads.remove(row.id);
        _toldWaits.remove(row.id);
        _neverGiven.removeWhere((question) => question.$1 == row.id);
      }
      final chats = <String>{};
      for (final row in rows) {
        await _readsDone(row);
        final folder = Directory('$directory/${row.folder}');
        chats.add(folder.parent.path);
        try {
          if (await folder.exists()) await folder.delete(recursive: true);
        } on FileSystemException catch (error) {
          _log('could not remove ${folder.path}: $error');
        }
      }
      // Each chat's own folder, once its blocks' are gone.
      for (final path in chats) {
        final folder = Directory(path);
        try {
          if (await folder.exists() && await folder.list().isEmpty) {
            await folder.delete();
          }
        } on FileSystemException catch (error) {
          _log('could not remove $path: $error');
        }
      }
      for (final chatId in ids) {
        _headlines.remove(chatId);
        _seen.remove(chatId);
        _typing.remove(chatId);
        _readyMeanwhile.remove(chatId);
      }
    });
  }

  /// Runs [write] after the writes before it, in the order the server
  /// took them.
  Future<T> _write<T>(Future<T> Function() write) => _writes.run(write);

  /// Writes block [block]'s next version, [markdown] as sent, in [row]'s
  /// folder, or a new one of [caller]'s chat for no [row], as [item] has
  /// it: its record first, then the Markdown, then the row, which the
  /// watchers are told.
  Future<StateBlock> _writeVersion(
    _Caller caller,
    StateBlock? row,
    String block,
    String markdown, {
    required String? title,
    required List<StateMember> members,
    bool dropped = false,
    required _Item item,
  }) async {
    final next = await _nextRecord(
      caller,
      row,
      block,
      title: title,
      members: members,
      dropped: dropped,
      item: item,
    );
    await _writeOnce(next.markdown, markdown);
    final saved = await withSession(
      (session) => row == null
          ? StateBlock.db.insertRow(session, next.row)
          : StateBlock.db.updateRow(session, next.row),
    );
    return _kept(saved, markdown, version: next.version, at: next.at);
  }

  /// Block [block]'s next version's record, in [row]'s folder or a new one
  /// of [caller]'s chat for no [row], as [item] has it, written; returns
  /// its row, unsaved, its number, its time, and the path its Markdown
  /// goes to.
  Future<({StateBlock row, int version, DateTime at, String markdown})>
  _nextRecord(
    _Caller caller,
    StateBlock? row,
    String block, {
    required String? title,
    required List<StateMember> members,
    required bool dropped,
    required _Item item,
  }) async {
    final folder =
        row?.folder ?? 'state/${caller.chat.place}/${caller.chat.id}/$block';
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
        // What a block of `ruddr state set` holds goes unsaid.
        if (item.kind != StateItemKind.fix) 'kind': item.kind.name,
        if (item.upNext) 'next': true,
        'waits': ?item.waits,
      }),
    );
    return (
      row: StateBlock(
        id: row?.id,
        chatId: caller.chat.id!,
        block: block,
        title: title,
        members: members,
        latestVersion: version,
        changedAt: at,
        droppedAt: dropped ? at : null,
        folder: folder,
        typedUpTo: row?.typedUpTo ?? 0,
        kind: item.kind,
        upNext: item.upNext,
        waits: item.waits,
        readVersion: row?.readVersion ?? 0,
      ),
      version: version,
      at: at,
      markdown: '$path/v$version.md',
    );
  }

  /// Keeps [saved], the row of its block, written at [version],
  /// [markdown], at [at], and tells the watchers: its view read first, so
  /// it's kept and told in one step (S349).
  Future<StateBlock> _kept(
    StateBlock saved,
    String markdown, {
    required int version,
    required DateTime at,
  }) async {
    final block = saved.block;
    final shown = _shownOf(saved);
    final StateBlockView view;
    try {
      view = await _viewOf(shown);
    } finally {
      // Kept whatever its view's read did, as its row is: the next write
      // of its block takes it.
      _rows[saved.id!] = saved;
      _threads[saved.id!] ??= const [];
    }
    _tellChanged(shown, view);
    if (block == headline) {
      _headlines[saved.chatId] = StateLine(
        version: version,
        text: _lineOf(markdown),
        at: at,
      );
      _tellHeadline(saved.chatId);
    }
    return saved;
  }

  /// Adds an entry of [kind], [text], answering [question] for an answer,
  /// to [row]'s thread, numbered next and stamped with the time, with
  /// [images] kept with its chat's first (S192): the file written whole,
  /// through a part file, then the watchers told of the block; none of
  /// the images stays when the file wasn't written. Returns the entry.
  Future<StateEntry> _addToThread(
    StateBlock row, {
    required StateEntryKind kind,
    required String text,
    String? question,
    List<ChatImage> images = const [],
  }) async {
    final thread = _threads[row.id!] ?? const <StateEntry>[];
    final number = thread.fold(0, (last, entry) {
      final number = _numberOf(entry.id);
      return number > last ? number : last;
    });
    final kept = this.images?.keep(row.chatId, images) ?? const <String>[];
    final entry = StateEntry(
      id: 'q${number + 1}',
      kind: kind,
      question: question,
      text: text,
      images: kept.isEmpty ? null : kept,
      at: _toMillisecond(_now()),
    );
    final path = '$directory/${row.folder}/thread.jsonl';
    try {
      final file = File(path);
      final before = await file.exists() ? await file.readAsString() : '';
      await _writeWhole(
        path,
        '$before${jsonEncode({
          'id': entry.id,
          'kind': entry.kind.name,
          'question': ?entry.question,
          'text': entry.text,
          'images': ?entry.images,
          'at': entry.at.toIso8601String(),
        })}\n',
      );
    } on FileSystemException {
      this.images?.dropIds(row.chatId, kept);
      rethrow;
    }
    // Its view read first, so the entry's kept and told in one step (S349);
    // kept whatever the read did, as its file is.
    final shown = _shownOf(row);
    final StateBlockView view;
    try {
      view = await _viewOf(shown);
    } finally {
      _threads[row.id!] = [...thread, entry];
    }
    _tellChanged(shown, view);
    return entry;
  }

  /// [row]'s thread, from its folder, in the order the server took it:
  /// none without one; a line that isn't an entry is skipped.
  Future<List<StateEntry>> _readThread(StateBlock row) async {
    final file = File('$directory/${row.folder}/thread.jsonl');
    if (!await file.exists()) return const [];
    return [for (final line in await file.readAsLines()) ?_entryOf(line)];
  }

  /// The entry a line of a thread holds, or null.
  static StateEntry? _entryOf(String line) {
    if (line.trim().isEmpty) return null;
    try {
      return switch (jsonDecode(line)) {
        {
              'id': final String id,
              'kind': final String kind,
              'text': final String text,
              'at': final String at,
            } &&
            final record =>
          StateEntry(
            id: id,
            kind: StateEntryKind.fromJson(kind),
            question: record['question'] as String?,
            text: text,
            images: switch (record['images']) {
              final List<Object?> ids => ids.whereType<String>().toList(),
              _ => null,
            },
            at: DateTime.parse(at).toUtc(),
          ),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// Types into chat [chatId]'s agent your questions on its blocks it is
  /// owed: in one message ([typedNote]), each as
  /// `s24 question q1 · “…”`, its images named after it (S192), oldest
  /// first, at once and through its lane,
  /// as a note is typed ([AgentService.typeFor]). Once hc takes them, each
  /// block's row keeps the latest typed, never moved back. What hc doesn't
  /// take stays owed, and goes in once the agent is ready again
  /// ([AgentService.readyChats]), as does what a paused or pausing agent,
  /// or one with no terminal, is owed once it's back and ready: it never
  /// resumes for them. A block that goes takes what it's owed with it.
  Future<void> _typeOwed(int chatId) async {
    final agents = this.agents;
    if (agents == null || _typing.contains(chatId) || !_owes(chatId)) return;
    try {
      final owed = await _write(() async {
        if (_typing.contains(chatId) || !agents.takesTyping(chatId)) {
          return null;
        }
        final owed = _owedTo(chatId);
        if (owed.lines.isEmpty) return null;
        _typing.add(chatId);
        _readyMeanwhile.remove(chatId);
        return owed;
      });
      if (owed == null) return;
      var taken = false;
      // Whether hc may have typed them though it never said so: its
      // answer lost, or not a refusal of its own.
      var mayHave = false;
      try {
        taken = await agents.typeFor(chatId, typedNote(owed.lines));
      } on Object catch (error) {
        mayHave = !_refusedOutright(error);
        _log('chat $chatId\'s agent didn\'t take its questions: $error');
      }
      await _write(() async {
        try {
          if (taken) await _typed(owed.upTo);
          if (taken || mayHave) _given(owed.upTo);
        } finally {
          _typing.remove(chatId);
        }
      });
      // What came while they went in goes next; what hc didn't take, once
      // the agent is ready again, as it may have been meanwhile.
      if (_readyMeanwhile.remove(chatId) || taken) await _typeOwed(chatId);
    } on Object catch (error) {
      _log('could not type chat $chatId\'s questions: $error');
    }
  }

  /// Whether hc refused [error]'s typing outright, as for a blocked or a
  /// finished agent, typing none of it: an answer of its own, never a
  /// lost one ([AgentService.typeFor]).
  static bool _refusedOutright(Object error) =>
      error is AgentException &&
      const {
        AgentErrorKind.blocked,
        AgentErrorKind.stopped,
        AgentErrorKind.notFound,
        AgentErrorKind.invalid,
      }.contains(error.kind);

  /// Your questions that [upTo] names, by their block's row and the
  /// latest of them, as gone into their agent, or as maybe gone, their
  /// images kept from here ([_neverGiven]).
  void _given(Map<int, int> upTo) => _neverGiven.removeWhere(
    (question) => question.$2 <= (upTo[question.$1] ?? 0),
  );

  /// Whether chat [chatId]'s agent is owed one of your questions: one on
  /// its blocks typed into it never.
  bool _owes(int chatId) => _rowsOf(chatId).any(
    (row) => (_threads[row.id] ?? const <StateEntry>[]).any(
      (entry) =>
          entry.kind == StateEntryKind.question &&
          _numberOf(entry.id) > row.typedUpTo,
    ),
  );

  /// Your questions on chat [chatId]'s blocks never typed in: their lines,
  /// oldest first, and by block's row, the latest of them.
  ({List<String> lines, Map<int, int> upTo}) _owedTo(int chatId) {
    final owed = <({DateTime at, String line, List<String> paths})>[];
    final upTo = <int, int>{};
    for (final row in _rowsOf(chatId)) {
      var last = row.typedUpTo;
      for (final entry in _threads[row.id] ?? const <StateEntry>[]) {
        final number = _numberOf(entry.id);
        if (entry.kind != StateEntryKind.question || number <= row.typedUpTo) {
          continue;
        }
        owed.add((
          at: entry.at,
          // A question of images alone has no words to quote.
          line: switch (entry.text) {
            '' => '${row.block} question ${entry.id}',
            final text => '${row.block} question ${entry.id} · “$text”',
          },
          paths: _pathsOf(row.chatId, entry),
        ));
        if (number > last) last = number;
      }
      if (last > row.typedUpTo) upTo[row.id!] = last;
    }
    final ordered = owed.indexed.toList()
      ..sort((a, b) {
        final byTime = a.$2.at.compareTo(b.$2.at);
        return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
      });
    // Each one's images by their place among the message's (S97).
    final lines = <String>[];
    var first = 1;
    for (final (_, question) in ordered) {
      lines.add(
        ChatImages.watchLineWith(question.line, question.paths, first),
      );
      first += question.paths.length;
    }
    return (lines: lines, upTo: upTo);
  }

  /// The paths of the images [entry], your question on a block of chat
  /// [chatId], carried, in order; none with no [images] store.
  List<String> _pathsOf(int chatId, StateEntry entry) {
    final store = images;
    if (store == null) return const [];
    return [
      for (final id in entry.images ?? const <String>[])
        store.pathOf(chatId, id),
    ];
  }

  /// Keeps in each row [upTo] names the latest of your questions typed
  /// into its agent, by its id, never moved back; a row gone meanwhile
  /// took its questions with it.
  Future<void> _typed(Map<int, int> upTo) async {
    for (final MapEntry(key: id, value: last) in upTo.entries) {
      final row = _rows[id];
      if (row == null || last <= row.typedUpTo) continue;
      _rows[id] = await withSession(
        (session) => StateBlock.db.updateRow(
          session,
          row.copyWith(typedUpTo: last),
          columns: (t) => [t.typedUpTo],
        ),
      );
    }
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
  /// follows the folder. What a removal set aside goes; an item done whose
  /// Clear all stopped after its row went gets its row back, still done
  /// ([_clear]).
  Future<void> _catchUp() async {
    final folders = <String, ({int chatId, String block})>{};
    final state = Directory('$directory/state');
    if (await state.exists()) {
      await for (final project in state.list(followLinks: false)) {
        if (project is! Directory || !_place.hasMatch(_nameOf(project))) {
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
      // A unit's version its row holds comes in first (S79).
      await _settled(row);
      final last = await _lastVersionIn(row.folder);
      if (last == null) {
        await withSession((session) => StateBlock.db.deleteRow(session, row));
        _rows.remove(row.id);
        _log('chat ${row.chatId}\'s ${row.block} had no folder: its row went');
      } else if (last.version != row.latestVersion) {
        final caught = await withSession(
          (session) => StateBlock.db.updateRow(
            session,
            _rowAt(
              row.chatId,
              row.block,
              row.folder,
              last,
              id: row.id,
              typedUpTo: row.typedUpTo,
              readVersion: row.readVersion,
            ),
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
  /// [last] has it, with [typedUpTo] and [readVersion] as they were.
  static StateBlock _rowAt(
    int chatId,
    String block,
    String folder,
    _Version last, {
    int? id,
    int typedUpTo = 0,
    int readVersion = 0,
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
    typedUpTo: typedUpTo,
    kind: last.item.kind,
    upNext: last.item.upNext,
    waits: last.item.waits,
    readVersion: readVersion,
  );

  /// The last version [folder] holds, from the data directory, with its
  /// record; null for none.
  Future<_Version?> _lastVersionIn(String folder) async {
    final versions = await _versionsIn('$directory/$folder');
    if (versions.isEmpty) return null;
    return _recordOf(folder, versions.last);
  }

  /// Version [version]'s record in [folder], from the data directory: a key
  /// it leaves out holds what a block of `ruddr state set` does. The steps
  /// and step an item written before S77 kept go unread.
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
      item: (
        kind: switch (record['kind']) {
          final String kind => StateItemKind.fromJson(kind),
          _ => StateItemKind.fix,
        },
        upNext: record['next'] == true,
        waits: record['waits'] as String?,
      ),
    );
  }

  /// Removes [row], done, as Clear all does: its row, which the watchers
  /// are told, then its folder, once the reads of it under way are done
  /// (S349); then the images of your questions on it that
  /// never reached its agent ([_neverGiven]), which nothing names any
  /// more (S192). Those that did, or may have, stay with the chat's, as
  /// the line its agent got names them. A stop between leaves the folder,
  /// which gets its row back at the start, still done, for the next
  /// Clear all.
  Future<void> _clear(StateBlock row) async {
    final unsent = [
      for (final entry in _threads[row.id] ?? const <StateEntry>[])
        if (entry.kind == StateEntryKind.question &&
            _neverGiven.remove((row.id!, _numberOf(entry.id))))
          ...?entry.images,
    ];
    await withSession((session) => StateBlock.db.deleteRow(session, row));
    _rows.remove(row.id);
    _threads.remove(row.id);
    _toldWaits.remove(row.id);
    _tell(row.chatId, StateEvent(kind: StateEventKind.gone, gone: row.block));
    await _readsDone(row);
    await _removeFolder(row.folder);
    images?.dropIds(row.chatId, unsent);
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

  /// [shown]'s row as the app shows it, with the decision it waits on while
  /// that decision waits, and what changed on it since you read it, as
  /// [shown] holds them, read from the versions its row points at. As a
  /// chat's model holds it (S154), what the strip and the State panel draw
  /// in their first frame: its newest line alone, with no thread; a fact
  /// titled `Released…` its lines of the last [releasesKept], for Today,
  /// else its newest. [whole], as the State panel opens it ([blockOf]):
  /// every line, the newest first, and its thread. Only the versions it
  /// shows are read, from its folder, each once (S193), and of those since
  /// you read it a few, whatever their number ([_readIn]; S352).
  Future<StateBlockView> _viewOf(_Shown shown, {bool whole = false}) async {
    final row = shown.row;
    final versions = await _versionsOf(row);
    final read = <int, Future<StateLine?>>{};
    Future<StateLine?> lineOf(int version) =>
        read[version] ??= _lineIn(row, version);
    final kind = row.block == headline ? StateItemKind.headline : row.kind;
    final released =
        kind == StateItemKind.fact &&
        (row.title?.startsWith('Released') ?? false);
    final since = _now().toUtc().subtract(releasesKept);
    final lines = <StateLine>[];
    for (final version in versions.reversed) {
      final line = await lineOf(version);
      if (line == null) continue;
      // The versions are written in turn, each at its time: one before the
      // week ends the week's.
      if (!whole && (!released || line.at.isBefore(since))) {
        if (lines.isEmpty) lines.add(line);
        break;
      }
      lines.add(line);
    }
    return StateBlockView(
      block: row.block,
      title: row.title,
      members: row.members,
      lines: lines,
      changedAt: row.changedAt,
      droppedAt: row.droppedAt,
      thread: whole ? shown.thread : const [],
      kind: kind,
      upNext: row.upNext,
      waits: shown.wait,
      version: row.latestVersion,
      news: _carriesNews(row) ? await _newsOf(shown, versions, lineOf) : null,
    );
  }

  /// [shown]'s views, in its order, read at once within the server's
  /// bound on the files its chats' models read ([_files]; S352).
  Future<List<StateBlockView>> _viewsOf(List<_Shown> shown) => Future.wait([
    for (final one in shown) _files.withResource(() => _viewOf(one)),
  ]);

  /// What a view of [row] a write tells shows besides its versions, as the
  /// state holds it now: the decision it waits on, as the decisions read
  /// it, the mark of its chat and its thread.
  _Shown _shownOf(StateBlock row) => _shownAt(row, _seen[row.chatId]?.seenAt);

  /// [_shownOf], its chat's mark at [mark].
  _Shown _shownAt(StateBlock row, DateTime? mark) => (
    row: row,
    wait: _waitOf(row),
    mark: mark,
    thread: _threads[row.id] ?? const [],
  );

  /// What views of [rows] read outside the writes show besides their
  /// versions, as the changes told them so far (S349): each one's wait as
  /// its changes told it, its chat's mark and its thread.
  List<_Shown> _showing(List<StateBlock> rows) => [
    for (final row in rows)
      (
        row: row,
        wait: _toldWaits[row.id],
        mark: _seen[row.chatId]?.seenAt,
        thread: _threads[row.id] ?? const [],
      ),
  ];

  /// Runs [read], a read of [rows]' versions outside the writes (S349):
  /// their folders stay till it's done.
  Future<T> _reading<T>(List<StateBlock> rows, Future<T> Function() read) =>
      _reads.run([for (final row in rows) row.id!], read);

  /// Waits for the reads of [row]'s versions under way, before its folder
  /// goes: a read taken before the row went reads it whole.
  Future<void> _readsDone(StateBlock row) async {
    final reads = _reads.of(row.id!);
    if (reads == 0) return;
    _log(
      'chat ${row.chatId}\'s ${row.block}: its folder goes once the '
      '${reads == 1 ? 'read' : '$reads reads'} of it '
      'under way ${reads == 1 ? 'is' : 'are'} done',
    );
    await _reads.done(row.id!);
  }

  /// Whether [row] can carry news: an item of the work, in progress, up
  /// next or done, or a flag in the panel; not the headline or a fact,
  /// which the strip and the routine's line show as they stand, nor a flag
  /// out of the panel.
  static bool _carriesNews(StateBlock row) =>
      row.block != headline &&
      (_isWork(row.kind) ||
          (row.kind == StateItemKind.flag && row.droppedAt == null));

  /// What changed on [shown]'s row since you read it, as [shown]'s mark
  /// has it, its [versions] the oldest first, each version's line given by
  /// [lineOf]: the version you read, and whether it finished since; null
  /// for nothing. With none of its lines since (S352): the app draws only
  /// that it changed, and its history, read whole as it opens ([blockOf]),
  /// holds them, so a view reads no more of its versions for more of them.
  Future<StateNews?> _newsOf(
    _Shown shown,
    List<int> versions,
    Future<StateLine?> Function(int version) lineOf,
  ) async {
    final row = shown.row;
    final read = await _readIn(shown, () async => versions, lineOf);
    if (read >= row.latestVersion) return null;
    return StateNews(
      readVersion: read,
      finished: row.droppedAt != null,
      lines: const [],
    );
  }

  /// The newest of [shown]'s row's versions you read: the one `state.read`
  /// kept, or the newest up to [shown]'s mark, whichever is later.
  Future<int> _readOf(_Shown shown) => _readIn(
    shown,
    () => _versionsOf(shown.row),
    (version) => _lineIn(shown.row, version),
  );

  /// [_readOf], with [shown]'s row's [versions] the oldest first, listed
  /// only when the mark needs them, each version's line given by [lineOf].
  /// Of those after the one `state.read` kept, a few are read whatever
  /// their number (S352): the versions are written in turn, each at its
  /// time, so those up to the mark come first, and halving them finds the
  /// newest of those by its record's time, from the first after the one
  /// kept; then the newest of it and those before it with a line.
  Future<int> _readIn(
    _Shown shown,
    Future<List<int>> Function() versions,
    Future<StateLine?> Function(int version) lineOf,
  ) async {
    final row = shown.row;
    final mark = shown.mark;
    if (mark == null) return row.readVersion;
    if (!row.changedAt.isAfter(mark)) return row.latestVersion;
    final after = [
      for (final version in await versions())
        if (version > row.readVersion) version,
    ];
    Future<bool> byMark(int at) async =>
        !(await _recordOf(row.folder, after[at])).at.isAfter(mark);
    // None up to the mark when the first after the one kept is past it.
    if (after.isEmpty || !await byMark(0)) return row.readVersion;
    var low = 0;
    var high = after.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (await byMark(middle)) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    for (var at = low; at >= 0; at--) {
      if (await lineOf(after[at]) != null) return after[at];
    }
    return row.readVersion;
  }

  /// The numbers of [row]'s versions, the oldest first, up to the one it
  /// points at.
  Future<List<int>> _versionsOf(StateBlock row) async => [
    for (final version in await _versionsIn('$directory/${row.folder}'))
      if (version <= row.latestVersion) version,
  ];

  /// [row]'s version [version] as a line, from its folder: its Markdown's
  /// first line, at its record's time; null for a blank one, which no
  /// frame or view shows.
  Future<StateLine?> _lineIn(StateBlock row, int version) async {
    final text = _lineOf(await _markdownOf(row, version));
    if (text.isEmpty) return null;
    final record = await _recordOf(row.folder, version);
    return StateLine(version: version, text: text, at: record.at);
  }

  /// The decision [row] waits on, while that decision waits and [row]
  /// isn't dropped; null for none.
  StateWait? _waitOf(StateBlock row) {
    final id = row.waits;
    if (id == null || row.droppedAt != null) return null;
    final decision = decisions?.decisionIn(_placeOf(row), id);
    if (decision == null ||
        (decision.state != DecisionState.waiting &&
            decision.state != DecisionState.notBlocking)) {
      return null;
    }
    return StateWait(
      decision: id,
      decisionId: decision.id!,
      question: decision.question,
    );
  }

  /// Tells the watchers of each item that waits on [decision] when its
  /// change changed the wait the item's changes told: shown while it
  /// waits, none once it's settled, with no write.
  Future<void> _waitChanged(Decision decision) async {
    final id = '${decision.topic}/${decision.code}';
    for (final row in [..._rows.values]) {
      if (row.waits != id || _placeOf(row) != decision.projectId) continue;
      await _tellWaitOf(row);
    }
  }

  /// Tells the watchers each item that waits on a decision whose wait the
  /// decisions, read now, change: the state starts before them, so the
  /// waits its changes told till then were none.
  Future<void> _waitsRead() async {
    for (final row in [..._rows.values]) {
      if (row.waits != null) await _tellWaitOf(row);
    }
  }

  /// Whether [a] and [b] are the same wait: on the same decision, asking
  /// the same.
  static bool _sameWait(StateWait? a, StateWait? b) =>
      a?.decisionId == b?.decisionId && a?.question == b?.question;

  /// Tells [row] changed when the wait the decisions give it now isn't the
  /// one its changes told last.
  Future<void> _tellWaitOf(StateBlock row) async {
    final shown = _shownOf(row);
    if (_sameWait(_toldWaits[row.id], shown.wait)) return;
    _tellChanged(shown, await _viewOf(shown));
  }

  /// The place [row]'s chat keeps it in ([ChatPlace.place]), as its folder
  /// names it.
  static int _placeOf(StateBlock row) => int.parse(row.folder.split('/')[1]);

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

  /// [chatId]'s rows a frame of its state draws, in the order each block
  /// was first written: all but a flag or a fact dropped, which leave the
  /// panel (S352; state.md, Flags fold below Done, and the routine's pills).
  List<StateBlock> _framedOf(int chatId) => [
    for (final row in _rowsOf(chatId))
      if (row.droppedAt == null ||
          (row.kind != StateItemKind.flag && row.kind != StateItemKind.fact))
        row,
  ];

  /// [row], while it isn't dropped: a done block takes no write but the
  /// call that puts it back in progress, and a fact or a flag out of the
  /// panel none but the call that puts it back.
  static StateBlock _open(StateBlock row) {
    if (row.droppedAt == null) return row;
    throw _invalid(
      _isWork(row.kind)
          ? '${row.block} is done: state item ${row.block} puts it back in '
                'progress'
          : '${row.block} is out of the panel: state ${row.kind.name} '
                '${row.block} puts it back',
    );
  }

  /// Tells [shown]'s row changed, [view] its view, its wait kept as the
  /// one told.
  void _tellChanged(_Shown shown, StateBlockView view) {
    _toldWaits[shown.row.id!] = shown.wait;
    _tell(
      shown.row.chatId,
      StateEvent(kind: StateEventKind.changed, block: view),
    );
  }

  void _tell(int chatId, StateEvent event) {
    if (!_changes.isClosed) _changes.add((chatId: chatId, event: event));
    final told = ++_told;
    if (!_numbered.isClosed) {
      _numbered.add((chatId: chatId, event: event, told: told));
    }
  }

  void _tellHeadline(int chatId) {
    if (!_headlineChanges.isClosed) _headlineChanges.add(chatId);
  }

  /// The caller's chat. Throws [AgentException] `unauthorized` for a
  /// [token] of no live chat.
  Future<_Caller> _callerOf(String token) async {
    final chat = await team.callerOf(token);
    await _read.future;
    return (chat: chat);
  }

  static void _checkId(String block) {
    if (!_id.hasMatch(block)) {
      throw _invalid(
        'block "$block": an id is lowercase letters, digits and -, as s24',
      );
    }
  }

  /// [text] trimmed, while it's one line and not blank. Throws
  /// [AgentException] `invalid` otherwise, naming it as [what].
  static String _oneLine(String text, String what) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.contains('\n')) {
      throw _invalid('$what is one line, not blank');
    }
    return trimmed;
  }

  /// The members [who] names in [caller]'s team, each once, in order; null
  /// for no [who]. Throws [AgentException] `notFound` for a name no one in
  /// the team has.
  List<StateMember>? _membersOf(_Caller caller, List<String>? who) =>
      who == null
      ? null
      : [
          for (final name in {...who})
            StateMember(
              name: name,
              chatId: team.chatNamed(caller.chat, name).id!,
            ),
        ];

  /// [markdown]'s first line, the block's line on its timeline, trimmed.
  static String _lineOf(String markdown) => markdown.split('\n').first.trim();

  /// [markdown] without its blank lines at either end.
  static String trimmedMarkdown(String markdown) {
    final lines = markdown.split('\n');
    var start = 0;
    var end = lines.length;
    while (start < end && lines[start].trim().isEmpty) {
      start++;
    }
    while (end > start && lines[end - 1].trim().isEmpty) {
      end--;
    }
    return lines.sublist(start, end).join('\n').trimRight();
  }

  /// The number of an entry's [id], as 3 for q3; 0 for no such id.
  static int _numberOf(String id) =>
      int.tryParse(_entryId.firstMatch(id)?.group(1) ?? '') ?? 0;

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

/// Who calls the CLI: its chat, whose place keeps what it writes
/// ([ChatPlace.place]).
typedef _Caller = ({Chat chat});

/// A version of a block, as its record in the folder has it.
typedef _Version = ({
  int version,
  DateTime at,
  String? title,
  List<StateMember> members,
  bool dropped,
  _Item item,
});

/// What an item is and where it stands, as a version has it: its kind,
/// whether it's up next, and the decision it waits on, as `sync/p3`.
typedef _Item = ({StateItemKind kind, bool upNext, String? waits});

/// What a view of a block shows besides the versions its [row] points at,
/// taken in one step with it (S349): the decision it waits on, [wait], its
/// chat's mark, [mark], and its [thread].
typedef _Shown = ({
  StateBlock row,
  StateWait? wait,
  DateTime? mark,
  List<StateEntry> thread,
});

/// The item a unit shows, as its unit writes it (S79): its [block], its
/// new [line], its members [who] when given, and where it stands from its
/// units (S102): [done] once each is landed or dropped, [upNext] while
/// each waits to start, else under way. A new item is [makes]: the title
/// and kind of the first unit added under it.
typedef UnitItem = ({
  String block,
  String line,
  List<String>? who,
  bool done,
  bool upNext,
  ({String title, StateItemKind kind})? makes,
});

/// A unit's version of its item, written in the unit's transaction:
/// [saved] as its transaction writes it, and the version's number, time and
/// Markdown's path.
typedef _UnitVersion = ({
  StateBlock saved,
  int version,
  DateTime at,
  String markdown,
});

/// What a block of `ruddr state set` is: a fix, in progress.
const _Item _aBlock = (kind: StateItemKind.fix, upNext: false, waits: null);

/// What [row] is and where it stands.
_Item _itemOf(StateBlock row) =>
    (kind: row.kind, upNext: row.upNext, waits: row.waits);

/// Whether [kind] is work in progress, up next or done: a feature or a
/// fix, not a fact or a flag.
bool _isWork(StateItemKind kind) =>
    kind == StateItemKind.feature || kind == StateItemKind.fix;
