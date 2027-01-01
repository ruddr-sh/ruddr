import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:pool/pool.dart';
import 'package:ruddr_client/counts.dart';
import 'package:ruddr_client/message_words.dart' show chatNameOf;
import 'package:ruddr_client/review_moves.dart' show reviewMoveIn;
import 'package:serverpod/serverpod.dart'
    show Column, ColumnOrderingOperations, Session, Transaction;

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../agents/message_chips.dart';
import '../chats/chat_images.dart';
import '../chats/chat_marks.dart' show MarkMaker;
import '../chats/chat_place.dart';
import '../decisions/decision_service.dart';
import '../decisions/given_yours.dart';
import '../decisions/owed_lines.dart';
import '../decisions/thread_file.dart';
import '../files_at_once.dart';
import '../generated/protocol.dart';
import '../projects/project_service.dart';
import '../raw_columns.dart';
import '../reads_aside.dart' show ReadAside, ReadsOver, readOnLoop;
import '../refusals.dart';
import '../server_clock.dart';
import '../team/team_service.dart';
import '../sent_in.dart';
import '../serial.dart';
import '../tells_in_order.dart';
import '../units/unit_rows.dart';
import '../whole_file.dart';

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
/// start each row catches up to its folder. A done feature or fix takes
/// one write only, `ruddr state item`, which puts it back in progress; in
/// a chat with no team it leaves the list once you've read it, its row
/// and its history kept (S367). A fact or a flag out of the panel keeps
/// its history, and `fact` or `flag` puts it back. Nothing goes into the
/// project's repository.
///
/// A line only when something changed (S331; state.md, An item's
/// history): each line comes from its source, the item's own words or one
/// of its units' steps, and names it on the wire, as its record does, the
/// unit's name in `unit`, left out for the item's own words, as what a
/// block of `ruddr state set` holds is; a version whose line repeats its
/// source's last adds none, as a blank one doesn't, and its record says
/// so, `repeats`, naming the newest version before it whose line shows,
/// `lineAt`, so a read of the history goes to it at once, and the newest
/// that's news, `newsAt`: itself when it moves where the item stands, as
/// done or back in the panel, which is news with no line. It's kept all
/// the same, for what else it moves. The
/// versions written before S331, each item's up to its newest as the first
/// start that knows S331 finds it, take these marks once ([_markLines]):
/// the one change a version ever takes.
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
/// app; each question goes into the chat's agent once, with your notes and
/// as they do ([OwedQuestions]; S893), and the agent answers with
/// `ruddr state reply`. A dropped block takes no new question, but takes
/// answers until it's cleared.
///
/// Each time you open a chat's state, as the app tells it seen as it opens,
/// is logged (S87; [StateOpen]): when, the items you read in it, and the chat's
/// context then, which a question to its agent would have had it read
/// again. [savings] reads the log back for `ruddr savings`.
///
/// Since round 3 (S367; state-r3/p1 A, p4 A; state.md, What the agent
/// writes; flags.md): a team's chat's agent writes its headline alone,
/// Ruddr writing its items from its units ([unitItem]), and an agent with
/// no team its list; a chat with no team's item is gone from its list
/// once it's done and you've read it, its history kept ([_readDone]);
/// flags are retired, `ruddr state flag`
/// writing none; a coordinator's state carries its land queue
/// ([landsOf]), and every chat's when you last closed its panel
/// ([closed]). The start cleared once what round 3 retired
/// ([_clearRetired]).
final class StateService implements OwedQuestions {
  StateService({
    required this.directory,
    required this.withSession,
    required this.team,
    this.agents,
    this.decisions,
    this.rowOf,
    this.notes,
    this.images,
    this.readAside = readOnLoop,
    Pool? files,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _files = files ?? filesBound(),
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The server's data directory: the chats' state is under its `state/`.
  final String directory;
  final WithSession withSession;

  /// Who calls, from the token a call of the CLI carries (§20), and the
  /// members `--who` names in the caller's team.
  final TeamService team;

  /// The agents your questions go to, each of which takes what you picked in
  /// one in a form of its own.
  final AgentService? agents;

  /// The decisions an item's `--waits` names, which tell as each settles;
  /// without them, `--waits` names none. They type your questions into the
  /// agents with your notes (S893); without them, none is.
  final DecisionService? decisions;

  /// A chat's row on the rail, as the chat list reads it (S87): the
  /// context its transcript tells and the chat's name, for the log of the
  /// state's opens; without it, an open's context is unknown.
  final ChatListRow? Function(int chatId)? rowOf;

  /// The projects' notes, whose agents' notes, the flags filed as notes
  /// before round 3 (S150), the start clears once ([_clearRetired]).
  final ProjectService? notes;

  /// The chats' images (S72): your questions' images, kept with their
  /// chat's (S192). Without it, a question that carries images is
  /// refused.
  final ChatImages? images;

  /// What reads the versions a chat's blocks' views need together, off the
  /// server's loop ([_readAhead]; S1040).
  final ReadAside readAside;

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

  /// The threads, by their files' paths, as the decisions' are held (S527;
  /// S903): read as the server starts, and changed by each write.
  late final _threads = HeldThreads<StateEntry>(_entriesIn, log: _log);

  /// Each chat's headline, its `now` block's latest line, by chat.
  final _headlines = <int, StateLine>{};

  /// The seen marks, by chat.
  final _seen = <int, StateSeen>{};

  /// When you last closed each chat's State panel (S367), by chat.
  final _closed = <int, StateClosed>{};

  /// The land queue each coordinator's state was told last (S367), by
  /// chat ([landsMoved]).
  final _toldLands = <int, List<StateLand>>{};

  /// Each chat's changes, as [watch] streams them.
  final _changes = TellsInOrder<({int chatId, StateEvent event})>();

  /// The chat whose headline changed, as each does.
  final _headlineChanges = TellsInOrder<int>();

  /// Your questions that never reached their agent, by their block's
  /// row and their number, as this server knows it (S192): asked since
  /// it started, and never handed to hc, or handed and refused outright.
  /// One hc may have typed, its answer lost, leaves it, and so does one
  /// typed in; one asked before the start isn't known here. An item
  /// cleared drops these alone's images ([_clear]).
  final _neverGiven = <(int, int)>{};

  /// The decisions as each changes, as [decisions] tells them.
  StreamSubscription<Decision>? _decisionChanges;

  /// The wait each row's changes told last, by the row's id, from the
  /// start's: what a read outside the writes shows (S349), so it holds the
  /// waits the changes told before it and none after. The decisions' read
  /// and each decision's change are told, in turn with the writes, of the
  /// items whose wait they change.
  final _toldWaits = <int, StateWait?>{};

  /// The writes, one at a time, in the order the server took them.
  final _writes = Serial('state');

  /// The reads of each row's versions under way, outside the writes, by
  /// the row's id (S349): its folder goes once they're done.
  final _reads = ReadsUnderWay<int>();

  /// Whether the rows kept were read: every call waits for it.
  final _read = Completer<void>();

  /// Reads the rows kept and the seen marks, and catches each row up to
  /// its folder: a folder without its row gets one, and a row without its
  /// folder goes. Then reads the headlines and the threads, gives the
  /// decisions the questions owed, which go in with your notes, and follows
  /// the decisions the items wait on. The log of the opens loses those older
  /// than a year (S87). Once it's read, clears what round 3 retired
  /// ([_clearRetired]), then marks the versions written before S331
  /// ([_markLines]), each in turn with the writes.
  Future<void> start() async {
    try {
      final rows = await withSession(
        (session) => StateBlock.db.find(session, orderBy: (t) => t.id),
      );
      final marks = await withSession((session) => StateSeen.db.find(session));
      final closes = await withSession(
        (session) => StateClosed.db.find(session),
      );
      await _trimOpens();
      _closed
        ..clear()
        ..addEntries([
          for (final close in closes) MapEntry(close.chatId, close),
        ]);
      _rows
        ..clear()
        ..addEntries([for (final row in rows) MapEntry(row.id!, row)]);
      _seen
        ..clear()
        ..addEntries([for (final mark in marks) MapEntry(mark.chatId, mark)]);
      await _catchUp();
      // Which versions are older than S331, before any write follows them.
      var marksLines = true;
      try {
        await _readUnmarked();
      } on Object catch (error) {
        marksLines = false;
        _log('could not read which versions from before S331 to mark: $error');
      }
      for (final row in _rows.values) {
        await _threads.read(_threadPathOf(row));
        _toldWaits[row.id!] = _waitOf(row);
        if (row.block == headline) {
          _headlines[row.chatId] = StateLine(
            version: row.latestVersion,
            text: _lineOf(await _markdownOf(row, row.latestVersion)),
            at: row.changedAt,
          );
        }
      }
      // Yours not typed in yet go in from there, with your notes.
      decisions?.questions = this;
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
      _marking = () async {
        try {
          await _clearRetired();
        } on Object catch (error) {
          _log('could not clear what round 3 retired: $error');
        }
        if (!marksLines) return;
        try {
          await _markLines();
        } on Object catch (error) {
          _log('could not mark the versions from before S331: $error');
        }
      }();
    } on Object catch (error, stack) {
      if (!_read.isCompleted) _read.completeError(error, stack);
      rethrow;
    }
  }

  /// Ends the state's streams, once the start's passes under way
  /// ([_clearRetired], [_markLines]) stop after the item they're at, and
  /// the writes given so far, whose files go under the data directory, are
  /// done (S681).
  Future<void> close() async {
    _closing = true;
    await _marking;
    await _decisionChanges?.cancel();
    await _writes.idle;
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
    if (block != headline) _ownItems(caller);
    if (block == headline && (title != null || who != null)) {
      throw _invalid('now is the headline: it takes no --title or --who');
    }
    final named = title == null ? null : _oneLine(title, 'a title');
    if (_lineOf(markdown).isEmpty) {
      throw _invalid(
        "the first line is the block's new line: give one that isn't "
        "blank: state set $block <<'MD'",
      );
    }
    final members = _membersOf(caller, who);
    return _write(() async {
      final row = _liveRowOf(caller.chat.id!, block);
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
    _ownItems(caller);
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
        "the first line is the item's new line: give one that isn't "
        "blank: state item $block … <<'MD'",
      );
    }
    final members = _membersOf(caller, who);
    return _write(() async {
      final row = _liveRowOf(caller.chat.id!, block);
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
  /// item's [UnitItem.who] when given. A line its unit wrote last
  /// ([UnitItem.repeats]) adds none to the item's history (S331): its
  /// version moves where the item stands or its members, and none is
  /// written when that moves nothing. Nothing either for no [item], an
  /// item that's gone or a fact or a flag now, which the log says unless
  /// it's done, as an item done and cleared is.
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
      // Its versions from before S331 marked first, as a write of its own
      // words marks them.
      if (_rowOf(chat.id!, item.block) case final row?) await _markOwed(row);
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
    // An item its unit makes anew has no line before to repeat.
    final repeats = row != null && item.repeats;
    final moves =
        row == null ||
        _standingOf(row) != (dropped: item.done, upNext: item.upNext);
    if (row != null &&
        repeats &&
        !moves &&
        _sameMembers(row.members, members)) {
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
      unit: item.unit,
      repeats: repeats,
      quiet: repeats ? await _quietAfter(row, moves: moves) : null,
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

  /// The file that says what round 3 retired was cleared
  /// ([_clearRetired]), in the state's folder.
  String get _retiredCleared => '$directory/state/.retired-cleared';

  /// Clears, once, what round 3 retired (S367; state-r3/p1 A, p4 A;
  /// state.md, flags.md), each item cleared ([_clear]),
  /// told as gone with no news, in turn with the writes: every chat's
  /// flags, and their notes in Notes ([ProjectService.retireFlags]); a
  /// team's chat's blocks its agent wrote, all but its headline, its facts
  /// and the items its units are under ([_inTeam]); and a chat with no
  /// team's items done and read gone from its list, as one goes once read
  /// since ([_readDone]).
  /// Then the file that says it's done ([_retiredCleared]), so no later
  /// start clears again. A stop before it, [close] included, or an item
  /// that can't be cleared, which is logged, has the next start clear
  /// what's left.
  Future<void> _clearRetired() async {
    if (await File(_retiredCleared).exists()) return;
    final teams = await _teamChats();
    final underUnits = {
      for (final unit in await withSession(
        (session) => TeamUnit.db.find(
          session,
          where: (t) => t.coordinatorChatId.inSet(teams),
        ),
      ))
        if (unit.item case final item?) (unit.coordinatorChatId, item),
    };
    var cleared = true;
    for (final id in [..._rows.keys]) {
      if (_closing) return;
      await _write(() async {
        final row = _rows[id];
        if (row == null || _closing) return;
        final inTeam = teams.contains(row.chatId);
        final retired =
            row.kind == StateItemKind.flag ||
            (inTeam &&
                row.block != headline &&
                row.kind != StateItemKind.fact &&
                !underUnits.contains((row.chatId, row.block)));
        try {
          if (!retired) {
            // A chat with no team's item done and read is gone from its
            // list, as a read since does.
            if (!inTeam) await _readDone(row);
            return;
          }
          await _clear(row);
        } on Object catch (error) {
          cleared = false;
          _log(
            'chat ${row.chatId}\'s ${row.block}, which round 3 retired, '
            'stays till the next start: $error',
          );
        }
      });
    }
    if (_closing) return;
    await notes?.retireFlags();
    if (!cleared) return;
    await File(_retiredCleared).parent.create(recursive: true);
    await _writeWhole(_retiredCleared, 'S367\n');
  }

  /// The chats in a team as their rows say ([_inTeam]): each member, its
  /// `coordinatorChatId` set, and its coordinator, of the chats not
  /// deleted. The start's pass reads them from the rows, as the agents'
  /// directory, which [_inTeam] reads, loads them after the state starts
  /// (`run`), and may not hold them yet.
  Future<Set<int>> _teamChats() async => {
    for (final member in await withSession(
      (session) => Chat.db.find(
        session,
        where: (t) =>
            t.deletedAt.equals(null) & t.coordinatorChatId.notEquals(null),
      ),
    )) ...[member.id!, member.coordinatorChatId!],
  };

  /// Whether [row] is a feature or a fix done, read up to its done
  /// version (S367; state.md, One list, for a chat with no team): [upTo],
  /// when it was read already.
  Future<bool> _doneAndRead(StateBlock row, {int? upTo}) async =>
      _isWork(row.kind) &&
      row.droppedAt != null &&
      (upTo ?? await _readOf(_shownOf(row))) >= row.latestVersion;

  /// The one way a done item goes (S367; state-r3/p1 A; state.md, One
  /// list, for a chat with no team: a row leaves once it's done and you've
  /// read it): [row], a feature or a fix done in a chat with no team, read
  /// up to its done version ([_doneAndRead]), by `state.read`, Mark all
  /// read or before round 3, is gone from its chat's list for good, told
  /// as gone once, on this edge alone: its row keeps the time it went,
  /// `goneAt`, which is all [_gone] reads, its read version at its done
  /// version. The chat's team is read here alone, never after: a teammate
  /// starting later brings nothing back. Its row and its history stay,
  /// as the read may be the tap that opens its history (state.md, Reading
  /// what's new; [blockOf]). From then on, whatever comes changes its
  /// history alone, never its list: a reply ([_tellChanged]), a read from
  /// another device, which marks nothing more, an agent's write naming it,
  /// refused as no such item ([_liveRowOf]), or an item made anew under
  /// its id, which continues its row ([_writeVersion]). Returns whether it
  /// is gone now. [upTo] is the version it's read up to, when it was read
  /// already ([read]).
  Future<bool> _readDone(StateBlock row, {int? upTo}) async {
    if (_gone(row) ||
        _inTeam(row.chatId) ||
        !await _doneAndRead(row, upTo: upTo)) {
      return false;
    }
    final saved = await withSession(
      (session) => StateBlock.db.updateRow(
        session,
        row.copyWith(
          readVersion: row.latestVersion,
          goneAt: _toMillisecond(_now()),
        ),
        columns: (t) => [t.readVersion, t.goneAt],
      ),
    );
    _rows[saved.id!] = saved;
    _tell(row.chatId, StateEvent(kind: StateEventKind.gone, gone: row.block));
    return true;
  }

  /// Whether [row] is gone from its chat's list for good, as its row
  /// alone says, from the read that took it out ([_readDone]): nothing
  /// else decides it, the chat's team as it is now included. No view lists
  /// it ([_listedOf]) and no change of it is told ([_tellChanged]); its
  /// history still reads ([blockOf]).
  bool _gone(StateBlock row) => row.goneAt != null;

  /// [chatId]'s row of [block] as its agent's write takes it: none for one
  /// gone ([_gone]), so a write that needs the item is refused as no such
  /// item, its history kept, and one that makes it anew continues its row
  /// ([_writeVersion]).
  StateBlock? _liveRowOf(int chatId, String block) {
    final row = _rowOf(chatId, block);
    return row == null || _gone(row) ? null : row;
  }

  /// The file that holds, while the versions written before S331 wait to
  /// be marked ([_markLines]), each item's newest of them by its row's id,
  /// in the state's folder: those up to it are older than S331, those
  /// after it say what they are.
  String get _linesBefore => '$directory/state/.lines-before';

  /// The file that says the versions written before S331 are marked
  /// ([_markLines]), in the state's folder.
  String get _linesMarked => '$directory/state/.lines-marked';

  /// The items whose versions written before S331 wait to be marked
  /// ([_markLines]): the newest of those, by the item's row's id.
  final _unmarked = <int, int>{};

  /// The start's passes under way, what round 3 retired cleared
  /// ([_clearRetired]) then the versions written before S331 marked
  /// ([_markLines]); null before them.
  Future<void>? _marking;

  /// Whether [close] was called: the start's passes stop after the item
  /// they're at.
  var _closing = false;

  /// Reads which items' versions written before S331 wait to be marked
  /// ([_unmarked]), as the start reads the rows, before any write: none
  /// once they're marked ([_linesMarked]); those a start before found
  /// ([_linesBefore]); else each item's up to its newest now, which no
  /// write since S331 has followed yet, kept for the starts after it.
  Future<void> _readUnmarked() async {
    _unmarked.clear();
    if (await File(_linesMarked).exists()) return;
    final before = File(_linesBefore);
    if (await before.exists()) {
      final kept =
          jsonDecode(await before.readAsString()) as Map<String, Object?>;
      _unmarked.addAll({
        for (final MapEntry(:key, :value) in kept.entries)
          int.parse(key): value! as int,
      });
      return;
    }
    _unmarked.addAll({
      for (final row in _rows.values) row.id!: row.latestVersion,
    });
    await before.parent.create(recursive: true);
    await _writeWhole(
      before.path,
      jsonEncode({
        for (final MapEntry(:key, :value) in _unmarked.entries) '$key': value,
      }),
    );
  }

  /// Marks, once, the versions the items kept from before S331 (S331;
  /// state.md, An item's history), as a version's record says since: one
  /// whose line is one a unit under its item wrote, word for word
  /// ([_unitWrote]), names that unit (`unit`), and one whose line repeats
  /// its source's last, that unit's or the item's own words' ([_repeats]),
  /// says so (`repeats`); and each whose line shows none, a repeat or a
  /// blank one, names the newest version before it with a line (`lineAt`)
  /// and the newest that's news (`newsAt`), its record written whole again
  /// with them. Those are each item's versions up to the
  /// newest the first start that knew S331 found ([_unmarked]); the
  /// versions after it say what they are. Each item is marked whole in
  /// turn with the writes, unless a write to it marked it first
  /// ([_markOwed]), and its watchers told of it when that changed a
  /// record. Then the file that says it's done ([_linesMarked]), so no
  /// later start reads them again; a stop before it, [close] included, has
  /// the next start mark those left, to the same. An item that can't be
  /// read is logged and left to the next start, the file that keeps what's
  /// left ([_linesBefore]) holding it alone, until one marks it.
  ///
  /// It runs once the rows are read, rather than before, because it reads
  /// every version kept, and writes again the record of each a unit wrote
  /// and each repeat: about 7,100 and 3,600 on the owner's machine on
  /// 2026-12-04, a minute's work at the load the team keeps, which the
  /// server's start would wait for.
  Future<void> _markLines() async {
    if (await File(_linesMarked).exists()) return;
    for (final id in [..._unmarked.keys]) {
      if (_closing) return;
      await _write(() async {
        if (_closing) return;
        final row = _rows[id];
        if (row == null) {
          _unmarked.remove(id);
        } else if (await _markOwed(row)) {
          final shown = _shownOf(row);
          _tellChanged(shown, await _viewOf(shown));
        }
      });
    }
    if (_closing) return;
    _unmarked.removeWhere((id, _) => !_rows.containsKey(id));
    if (_unmarked.isNotEmpty) {
      await _writeWhole(
        _linesBefore,
        jsonEncode({
          for (final MapEntry(:key, :value) in _unmarked.entries) '$key': value,
        }),
      );
      return;
    }
    await _writeWhole(_linesMarked, 'S331\n');
    await File(_linesBefore).delete();
  }

  /// Marks [row]'s versions written before S331 as [_markLines] does, if
  /// they wait to be ([_unmarked]), in turn with the writes. Returns
  /// whether that wrote a record again. One that fails waits still.
  Future<bool> _markOwed(StateBlock row) async {
    final newest = _unmarked.remove(row.id);
    if (newest == null) return false;
    try {
      final units = {
        for (final unit in await withSession(
          (session) => TeamUnit.db.find(
            session,
            where: (t) =>
                t.coordinatorChatId.equals(row.chatId) &
                t.item.equals(row.block),
          ),
        ))
          unit.name,
      };
      return await _markLinesIn(row, newest, units);
    } on Object catch (error) {
      _unmarked[row.id!] = newest;
      _log(
        'chat ${row.chatId}\'s ${row.block}: its lines from before S331 '
        'stay unmarked till the next start: $error',
      );
      return false;
    } finally {
      _held.remove(row.id);
    }
  }

  /// Marks [row]'s versions up to [newest] as [_markLines] does, the
  /// oldest first, with [units] the names of the units under it. Returns
  /// whether it wrote a record again.
  Future<bool> _markLinesIn(
    StateBlock row,
    int newest,
    Set<String> units,
  ) async {
    var wrote = false;
    // Each source's last line: a unit's by its name, the item's own by null.
    final last = <String?, String>{};
    // Where the item stood as of the version before, its newest line and
    // its newest news.
    _Standing? stood;
    int? lineAt;
    int? newsAt;
    for (final version in await _versionsOf(row)) {
      if (version > newest) break;
      final path = '$directory/${row.folder}/v$version.json';
      final record =
          jsonDecode(await File(path).readAsString()) as Map<String, Object?>;
      final line = _lineOf(await _markdownOf(row, version));
      final unit = _unitWrote(line, units);
      final standing = (
        dropped: record['dropped'] == true,
        upNext: record['next'] == true,
      );
      final repeats = _repeats(line, last[unit]);
      final shows = line.isNotEmpty && !repeats;
      final quiet = shows
          ? null
          : (lineAt: lineAt, newsAt: stood == standing ? newsAt : version);
      if (line.isNotEmpty) last[unit] = line;
      stood = standing;
      if (shows) lineAt = version;
      newsAt = quiet?.newsAt ?? version;
      if (unit == record['unit'] &&
          repeats == (record['repeats'] == true) &&
          quiet?.lineAt == record['lineAt'] &&
          quiet?.newsAt == record['newsAt']) {
        continue;
      }
      await _writeWhole(
        path,
        jsonEncode({
          for (final MapEntry(:key, :value) in record.entries)
            if (!_marks.contains(key)) key: value,
          'unit': ?unit,
          if (repeats) 'repeats': true,
          'lineAt': ?quiet?.lineAt,
          'newsAt': ?quiet?.newsAt,
        }),
      );
      wrote = true;
    }
    return wrote;
  }

  /// The keys of a record the marking writes ([_markLinesIn]).
  static const _marks = {'unit', 'repeats', 'lineAt', 'newsAt'};

  /// The unit of [units] that wrote [line], as a unit's line on its item
  /// read, word for word, from S79 to S331 (`Units._itemLineOf`): its name,
  /// ` · ` and where it stood, as `S316 · queued for server-implementer`;
  /// null for any other, the item's own words, even one that opens as a
  /// unit's does, as `S316 · waiting on CI, S317 next`.
  static String? _unitWrote(String line, Set<String> units) {
    final match = _unitLine.firstMatch(line);
    if (match == null) return null;
    final name = match.group(1)!;
    return units.contains(name) ? name : null;
  }

  /// A unit's line on its item, each way one read from S79 to S331.
  static final _unitLine = RegExp(
    r'^(\S+) · (?:queued for \S+|\S+ works on it|at your gate, round \d+|'
    r'in review, round \d+ · \S+|'
    r"round \d+'s findings · \S+ fixes them|passed, round \d+|"
    r"parked, round \d+: a repeat, the owner's decision|"
    r'parked, round \d+: its coordinator lands it with its flags, or '
    r'splits it|held|dropped|landed(?: as [0-9a-f]+)?)$',
  );

  /// Whether [line], from its source whose last was [last], repeats it
  /// (S331): the same words, whatever else its version moves. A version
  /// that moves where the item stands, done, back in progress, back in the
  /// panel or started, is news all the same ([_newsOf]), with no line.
  static bool _repeats(String line, String? last) =>
      line.isNotEmpty && line == last;

  /// Whether [a] and [b] are the same members, in the same order.
  static bool _sameMembers(List<StateMember> a, List<StateMember> b) =>
      a.length == b.length &&
      [
        for (var i = 0; i < a.length; i++)
          a[i].name == b[i].name && a[i].chatId == b[i].chatId,
      ].every((same) => same);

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
    _ownItems(caller);
    if (_lineOf(line).isEmpty) {
      throw _invalid(
        "done names the item's last line: state done $block '<line>'",
      );
    }
    return _write(() async {
      final row =
          _liveRowOf(caller.chat.id!, block) ??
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
    _ownItems(caller);
    if (!_isWork(kind)) throw _invalid('an item up next is a feature or a fix');
    final named = _oneLine(title, 'a title');
    if (_lineOf(line).isEmpty) {
      throw _invalid(
        "an item up next names its line: state next $block --feature "
        "'<title>' '<line>'",
      );
    }
    return _write(() async {
      final row = _liveRowOf(caller.chat.id!, block);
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
  ) => _setFact(token, block, label, value);

  /// Flags nothing, as `ruddr state flag` does since round 3 (S367;
  /// state-r3/p4 A; flags.md): flags are retired, an edge the owner would
  /// meet becoming a unit at its land and any other staying in its unit's
  /// record.
  ///
  /// Throws [AgentException]: as [set] for the caller; `invalid`, saying
  /// so, for any other.
  Future<String> flag(
    String token,
    String block,
    String title,
    String line,
  ) async {
    await _callerOf(token);
    throw _invalid(_flagsRetired);
  }

  /// What `ruddr state flag` says since round 3 (S367).
  static const _flagsRetired =
      'flags are retired: an edge the owner would meet in normal use '
      "becomes a unit at its land, and any other stays in its unit's record";

  /// Writes fact [block] of the caller's chat with its [label] and
  /// [value], as [fact] does.
  Future<String> _setFact(
    String token,
    String block,
    String label,
    String value,
  ) async {
    final caller = await _callerOf(token);
    _checkId(block);
    if (block == headline) {
      throw _invalid("now is the headline: state set now <<'MD'");
    }
    final named = _oneLine(label, 'a label');
    if (_lineOf(value).isEmpty) {
      throw _invalid(
        "a fact names its value: state fact $block '<label>' '<value>'",
      );
    }
    return _write(() async {
      final row = _liveRowOf(caller.chat.id!, block);
      if (row != null && row.kind != StateItemKind.fact) {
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
        value,
        title: named,
        members: const [],
        item: (kind: StateItemKind.fact, upNext: false, waits: null),
      );
      return '$block · v${written.latestVersion}';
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
    _ownItems(caller);
    final last = line == null || _lineOf(line).isEmpty ? null : line;
    return _write(() async {
      final row = _open(
        _liveRowOf(caller.chat.id!, block) ??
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
      return '$block · dropped';
    });
  }

  /// Your question [text] on block [block] of chat [chatId], from the app
  /// (quiet.md, Questions on a block): the next entry of the block's
  /// thread, as `q1`, told as the block changed, its version and changed
  /// time as they were. Then it goes into the chat's agent, waking it as
  /// your note does ([DecisionService.questionAsked]), with the block
  /// it's on, as `s24 question q1 · “…”`. Its [images], each where its
  /// token stands in [text], are kept with the chat's, as a note's on its
  /// decisions are (S84, S192), and its line names each by its place
  /// among the message's, each one's path on a line of its own after it
  /// (S97); a question of images alone has no words. Its [chips], the
  /// skills and files you picked in it, are kept as you picked them, as a
  /// page's note's are, and its agent gets each in its own form as it's
  /// typed (S757). Returns the entry.
  ///
  /// With [sendId], the app's id for it, it's taken once, as a note's is
  /// (S491, S497; [sentIn]): a question of an id taken before writes
  /// nothing and types nothing, and is answered with the entry that one
  /// took, though its block was dropped since.
  ///
  /// Throws [AgentException]: `invalid` for a blank [text] with no
  /// images, images refused as a message's are, a chip refused as a
  /// note's is, or a dropped block,
  /// which takes no new question; `notFound` for no such block in the
  /// chat's state.
  Future<StateEntry> ask(
    int chatId,
    String block,
    String text, {
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    // Trimmed as every message of yours is, a picture's space kept (A343).
    final kept = MessageChips.trimmed(text, chips);
    if (kept.text.isEmpty && images.isEmpty) {
      throw _invalid('a question needs its text');
    }
    ChatImages.checkIn(this.images, images);
    MessageChips.refuseCommands(chips);
    return _write(() async {
      await _read.future;
      final row =
          _rowOf(chatId, block) ??
          (throw refusal(
            AgentErrorKind.notFound,
            "no block $block in chat $chatId's state",
            says: 'This is no longer in its state.',
          ));
      final thread = _threadOf(row);
      if (sentIn(thread, sendId, (entry) => entry.sendId) case final sent?) {
        return sent;
      }
      if (row.droppedAt != null) {
        throw _invalid('$block was dropped: it takes no new question');
      }
      agents?.withChips(chatId, text, chips);
      final entry = await _addToThread(
        row,
        kind: StateEntryKind.question,
        text: kept.text,
        chips: kept.chips,
        images: images,
        sendId: sendId,
      );
      _neverGiven.add((row.id!, _numberOf(entry.id)));
      decisions?.questionAsked(chatId, _keyOf(row, entry));
      return entry;
    });
  }

  /// [entry], your question on [row], as the decisions know it among yours
  /// ([DecisionService.questionAsked]): `state:4:q2`.
  static String _keyOf(StateBlock row, StateEntry entry) =>
      'state:${row.id}:${entry.id}';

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
        "an answer is the Markdown you give: state reply $block "
        "$question <<'MD'",
      );
    }
    return _write(() async {
      final row =
          _rowOf(caller.chat.id!, block) ??
          (throw _notFound("no block $block in your chat's state"));
      final asked = _threadOf(row).any(
        (entry) =>
            entry.id == question && entry.kind == StateEntryKind.question,
      );
      if (!asked) throw _notFound('$block has no question $question');
      // An answer to a question on the gone item an item made anew under
      // its id continues (S367; [_writeVersion]) goes in its history alone.
      final answer = await _addToThread(
        row,
        kind: StateEntryKind.answer,
        text: text,
        question: question,
        told: _numberOf(question) >= row.questionsFrom,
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
  /// until you read or clear it; and `fact: <id> · <label> · <value>`, none
  /// for one out of the panel, nor for a flag of before round 3, which
  /// went (S367). Each latest version's detail goes under its line. `no
  /// state` for none.
  ///
  /// Read in its own time, as [stateOf] is (S349), its blocks' files
  /// together, within the server's bound on the files read at once
  /// ([_files]; L589).
  ///
  /// Throws [AgentException]: as [set] for the caller.
  Future<String> show(String token) async {
    final caller = await _callerOf(token);
    final rows = _listedOf(caller.chat.id!);
    if (rows.isEmpty) return 'no state';
    final waits = {for (final row in rows) row.id!: _waitOf(row)};
    return _reading(rows, () async {
      final now = <String>[];
      final open = <String>[];
      final next = <String>[];
      final done = <String>[];
      final facts = <String>[];
      final markdowns = await Future.wait([
        for (final row in rows)
          _files.withResource(() => _markdownOf(row, row.latestVersion)),
      ]);
      for (final (index, row) in rows.indexed) {
        final markdown = markdowns[index];
        final line = _lineOf(markdown);
        final detail = _detailOf(markdown);
        if (row.block == headline) {
          now.addAll(['now · $line', ?detail]);
        } else if (!_isWork(row.kind)) {
          if (row.droppedAt != null || row.kind != StateItemKind.fact) {
            continue;
          }
          facts.addAll([
            'fact: ${[row.block, ?row.title, line].join(' · ')}',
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
        ...facts,
      ].join('\n');
    });
  }

  /// Chat [chatId]'s state as the app shows it, as `state.watch` streams
  /// it: a snapshot of its blocks, in the order each was first written,
  /// of the seen mark, of when you last closed its panel and of its team's
  /// units and land queue; then each block changed, a new one included,
  /// each one gone, the mark and the close each time they move, and each
  /// unit and the queue as they do. Each block as its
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
          final shown = _showing(_listedOf(chatId));
          final seenAt = _seen[chatId]?.seenAt;
          final closedAt = _closed[chatId]?.closedAt;
          final lands = _landsOf(chatId);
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
            units: await _unitsOf(chatId, lands),
            lands: lands,
            closedAt: closedAt,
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
  /// seen mark; when you last closed its panel (S367); and its team's units
  /// whole, with their steps, and its land queue.
  ///
  /// Read in its own time (S349), never in turn with the writes or another
  /// chat's read: its rows, its mark and their waits are taken in one step
  /// with how many changes [changes] told then, and the versions they
  /// point at read after, its blocks' at once within the server's bound
  /// (S352; [filesAtOnce]), beside its units'. Those numbered after are
  /// what it doesn't hold, but a unit saved as it was read, which it holds
  /// and which comes again whole.
  ///
  /// With [recentUnits], of its team's units those of the last day
  /// ([_unitsShown]), with what there is of the week's others
  /// ([earlierUnits]).
  Future<({ChatState state, int told})> stateOf(
    int chatId, {
    bool recentUnits = false,
  }) async {
    await _read.future;
    final told = _told;
    final shown = _showing(_framedOf(chatId));
    final seenAt = _seen[chatId]?.seenAt;
    final closedAt = _closed[chatId]?.closedAt;
    final lands = _landsOf(chatId);
    final units = _unitsOf(chatId, lands, recent: recentUnits)..ignore();
    final earlier = (recentUnits ? _earlierOf(chatId) : null)?..ignore();
    return (
      state: ChatState(
        blocks: await _reading(
          [for (final one in shown) one.row],
          () => _viewsOf(shown),
        ),
        seenAt: seenAt,
        units: await units,
        earlierUnits: await earlier,
        lands: lands,
        closedAt: closedAt,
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
  final _numbered = TellsInOrder<({int chatId, StateEvent event, int told})>();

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

  /// How long one is sent with its state to an app that takes the recent
  /// ones alone (S924): the most Today shows at once, so that it opens whole
  /// at any zoom.
  static const _unitsShown = Duration(days: 1);

  /// Tells [unit]'s coordinator's state of it as it is now (S102;
  /// state.md, Today and Next): after each of its steps and each move, as
  /// its row is written. Told as each change of the state is ([_tell]), to
  /// the models that hold that state ([changes]) as to [watch]'s watchers,
  /// whoever follows (S350). In turn with the state's writes, so a
  /// snapshot taken before it misses nothing. Once it has landed, each unit
  /// still queued or held after its land is told again after it, as one
  /// landed with no land of the queue, by hand, ends their wait (S407).
  Future<void> unitChanged(TeamUnit unit) => _write(() async {
    final views = await withSession((session) async {
      final waiting = unit.status == UnitStatus.landed
          ? await _waitingFor(session, unit.coordinatorChatId, {unit.name})
          : const <TeamUnit>[];
      return _unitViewsOf(session, unit.coordinatorChatId, [
        unit,
        ...waiting,
      ], lands: _landsOf(unit.coordinatorChatId));
    });
    for (final view in views) {
      _tell(
        unit.coordinatorChatId,
        StateEvent(kind: StateEventKind.unit, unit: view),
      );
    }
  });

  /// Tells the state of [units], all of one team, as [unitChanged] tells
  /// one, all read at once (S597): as a unit's add or move places those of
  /// its member after it again. None is landed, so none's land frees
  /// another.
  Future<void> unitsChanged(List<TeamUnit> units) => _write(() async {
    if (units.isEmpty) return;
    final chatId = units.first.coordinatorChatId;
    final views = await withSession(
      (session) =>
          _unitViewsOf(session, chatId, units, lands: _landsOf(chatId)),
    );
    for (final view in views) {
      _tell(chatId, StateEvent(kind: StateEventKind.unit, unit: view));
    }
  });

  /// Tells chat [chatId]'s state again of each unit of its team still
  /// queued or held to start after one of [names], whose land left its
  /// queue (S407): ended, as its index, its push and its after-land script
  /// are done, which no write of theirs says. In turn with the state's
  /// writes, as [unitChanged]'s.
  Future<void> _waitersMoved(int chatId, Set<String> names) => _write(() async {
    final views = await withSession(
      (session) async => _unitViewsOf(
        session,
        chatId,
        await _waitingFor(session, chatId, names),
        lands: _landsOf(chatId),
      ),
    );
    for (final view in views) {
      _tell(chatId, StateEvent(kind: StateEventKind.unit, unit: view));
    }
  });

  /// The units of chat [chatId]'s team still queued or held to start
  /// after the land of one of [names] (S407).
  static Future<List<TeamUnit>> _waitingFor(
    Session session,
    int chatId,
    Set<String> names,
  ) => TeamUnit.db.find(
    session,
    where: (t) =>
        t.coordinatorChatId.equals(chatId) &
        t.afterLand.inSet(names) &
        t.status.inSet({UnitStatus.queued, UnitStatus.held}),
    orderBy: (t) => t.id,
  );

  /// Keeps chat [chatId]'s State panel closed at [at], as the app says when
  /// you close it on either device (S367; state.md, Today and Next: the
  /// dashed line marks it): the latest it's given, for every device, never
  /// moving back, so a call that comes late moves nothing; [watch] tells
  /// each move.
  Future<void> closed(int chatId, DateTime at) => _write(() async {
    await _read.future;
    final mark = _toMillisecond(at);
    final kept = _closed[chatId];
    if (kept != null && !mark.isAfter(kept.closedAt)) return;
    _closed[chatId] = await withSession(
      (session) => kept == null
          ? StateClosed.db.insertRow(
              session,
              StateClosed(chatId: chatId, closedAt: mark),
            )
          : StateClosed.db.updateRow(
              session,
              kept.copyWith(closedAt: mark),
              columns: (t) => [t.closedAt],
            ),
    );
    _tell(chatId, StateEvent(kind: StateEventKind.closed, closedAt: mark));
  });

  /// The land queue of a coordinator's team as its units keep it (S367;
  /// state.md, Today and Next: the coordinator's lane holds it), in its
  /// order: the lands being checked first, then those that wait their
  /// turn; set by the units as they start, none without them.
  List<StateLand> Function(int chatId)? landsOf;

  /// Chat [chatId]'s land queue now ([landsOf]).
  List<StateLand> _landsOf(int chatId) =>
      landsOf?.call(chatId) ?? const <StateLand>[];

  /// Tells chat [chatId]'s state its land queue as it is now (S367), as the
  /// units say it may have moved: a land queued, taken, ended, split or
  /// moved. Nothing when it's the one told last; told whole, in its order,
  /// so a change told twice, or after a read that holds it, moves nothing.
  ///
  /// The units that start after one whose land left the queue are told
  /// again, as they may wait for it no longer (S407; [_waitersMoved]).
  void landsMoved(int chatId) {
    final lands = _landsOf(chatId);
    final before = _toldLands[chatId] ?? const <StateLand>[];
    if (_sameLands(before, lands)) return;
    _toldLands[chatId] = lands;
    _tell(chatId, StateEvent(kind: StateEventKind.lands, lands: lands));
    final left = _namesIn(before).difference(_namesIn(lands));
    if (left.isEmpty) return;
    unawaited(
      _waitersMoved(chatId, left).catchError((Object error) {
        _log('could not tell the units that start after a land: $error');
      }),
    );
  }

  /// The names of the units of [lands].
  static Set<String> _namesIn(List<StateLand> lands) => {
    for (final land in lands)
      for (final unit in land.units) unit.name,
  };

  /// Whether [a] and [b] are the same queue.
  static bool _sameLands(List<StateLand> a, List<StateLand> b) =>
      jsonEncode([for (final land in a) land.toJson()]) ==
      jsonEncode([for (final land in b) land.toJson()]);

  /// The units of chat [chatId]'s team, as its coordinator's state draws
  /// them (S102), beside its land queue [lands]: those open, and those
  /// landed or dropped in the last [_unitsKept], or, with [recent], in the
  /// last [_unitsShown], each with its steps, in the order they were added;
  /// none for a chat with no team.
  Future<List<StateUnit>> _unitsOf(
    int chatId,
    List<StateLand> lands, {
    bool recent = false,
  }) async {
    final since = _now().toUtc().subtract(recent ? _unitsShown : _unitsKept);
    return withSession((session) async {
      final units = await TeamUnit.db.find(
        session,
        where: (t) =>
            t.coordinatorChatId.equals(chatId) &
            (t.status.notInSet(_over) | (t.steppedAt > since)),
        orderBy: (t) => t.id,
      );
      return _unitViewsOf(session, chatId, units, lands: lands);
    });
  }

  /// Where a unit is over.
  static const _over = {UnitStatus.landed, UnitStatus.dropped};

  /// The units of chat [chatId]'s team that a state with the recent ones
  /// alone leaves out ([_unitsOf]; S924): those landed or dropped in the
  /// last [_unitsKept] and not in the last [_unitsShown], by now, so that
  /// one the state left out is among them however long ago it was read.
  Future<List<TeamUnit>> _earlier(Session session, int chatId) {
    final now = _now().toUtc();
    return TeamUnit.db.find(
      session,
      where: (t) =>
          t.coordinatorChatId.equals(chatId) &
          t.status.inSet(_over) &
          (t.steppedAt > now.subtract(_unitsKept)) &
          (t.steppedAt <= now.subtract(_unitsShown)),
      orderBy: (t) => t.id,
    );
  }

  /// What there is of chat [chatId]'s [_earlier] units, for its state sent
  /// without them; null for none.
  Future<EarlierUnits?> _earlierOf(int chatId) => withSession((session) async {
    final units = await _earlier(session, chatId);
    if (units.isEmpty) return null;
    return EarlierUnits(
      // By each as the state draws it, its steps by when the last was: what
      // it is says it whole, so the mark takes no server's key.
      mark: MarkMaker.digest('earlier units', [
        for (final unit in units) ...[
          _unitViewOf(unit, const [], turn: null, landed: const {}),
          unit.steppedAt,
        ],
      ]),
      since: [
        for (final unit in units) unit.addedAt,
      ].reduce((a, b) => a.isBefore(b) ? a : b),
      items: {for (final unit in units) ?unit.item}.toList(),
    );
  });

  /// The units a state of chat [chatId] sent with its recent ones alone
  /// left out ([stateOf]; S924), as the app reads them as its State panel
  /// opens: each as the state draws it, with its steps, in the order they
  /// were added.
  Future<List<StateUnit>> earlierUnits(int chatId) => withSession(
    (session) async => _unitViewsOf(
      session,
      chatId,
      await _earlier(session, chatId),
      lands: _landsOf(chatId),
    ),
  );

  /// [units] of chat [chatId]'s team as its coordinator's state draws
  /// them ([_unitViewOf]), each with its steps, beside its land queue
  /// [lands]: one that starts after another's land names it until that
  /// land has ended, landed and in none of [lands], as its index, its
  /// push and its after-land script come after its commit (S407; SPEC
  /// §19, A land).
  static Future<List<StateUnit>> _unitViewsOf(
    Session session,
    int chatId,
    List<TeamUnit> units, {
    required List<StateLand> lands,
  }) async {
    if (units.isEmpty) return const <StateUnit>[];
    final steps = await _stepsOf(session, units);
    final turns = await _turnsOf(session, chatId, units);
    final first = {for (final unit in units) ?unit.afterLand};
    final landing = _namesIn(lands);
    final ended = first.isEmpty
        ? const <String>{}
        : {
            for (final unit in await TeamUnit.db.find(
              session,
              where: (t) =>
                  t.coordinatorChatId.equals(chatId) &
                  t.name.inSet(first) &
                  t.status.equals(UnitStatus.landed),
            ))
              if (!landing.contains(unit.name)) unit.name,
          };
    return [
      for (final unit in units)
        _unitViewOf(
          unit,
          steps[unit.id] ?? const [],
          turn: turns[unit.id],
          landed: ended,
        ),
    ];
  }

  /// The turn of each of [units] among all of chat [chatId]'s team's, by its
  /// id ([StateUnit.turn]).
  static Future<Map<int, int>> _turnsOf(
    Session session,
    int chatId,
    List<TeamUnit> units,
  ) async {
    final t = TeamUnit.t;
    final id = t.id.quoted;
    final rows = await session.db.unsafeQuery(
      'SELECT $id, "turn" FROM '
      '(SELECT $id, ROW_NUMBER() OVER (ORDER BY $id) - 1 AS "turn" '
      'FROM "${t.tableName}" WHERE ${t.coordinatorChatId.quoted} = $chatId) '
      'WHERE $id IN (${units.map((unit) => unit.id!).join(', ')})',
    );
    return {for (final row in rows) row[0] as int: row[1] as int};
  }

  /// The steps of [units], by their unit's id, the oldest first, as its
  /// coordinator's state draws them ([_unitViewOf]): without their patches,
  /// and with a move's text alone. The others' are left where they're kept:
  /// a team's notes come to megabytes, and none of them is drawn (S913).
  static Future<Map<int, List<UnitStep>>> _stepsOf(
    Session session,
    List<TeamUnit> units,
  ) async {
    final t = UnitStep.t;
    final columns = [
      for (final column in t.columns)
        if (column != t.patchSha) column,
    ];
    String selected(Column<Object?> column) => column == t.text
        ? "CASE WHEN ${t.kind.quoted} = '${UnitStepKind.moved.name}' "
              'THEN ${column.quoted} END'
        : column.quoted;
    final rows = await session.db.unsafeQuery(
      'SELECT ${columns.map(selected).join(', ')} FROM "${t.tableName}" '
      'WHERE ${t.unitId.quoted} IN (${units.map((unit) => unit.id!).join(', ')}) '
      'ORDER BY ${t.id.quoted}',
    );
    final steps = <int, List<UnitStep>>{};
    for (final row in rows) {
      final step = UnitStep.fromJson({
        for (final (index, column) in columns.indexed)
          column.columnName: column.read(row[index]),
      });
      (steps[step.unitId] ??= []).add(step);
    }
    return steps;
  }

  /// [unit] as its coordinator's state draws it, with its [steps], the
  /// oldest first ([_stepsOf]), and of their texts only a move of its
  /// review's, which names its reviewers (S395). It names
  /// the unit whose land it waits for while that land hasn't ended, its
  /// unit not among [landed], and it's neither landed nor dropped itself,
  /// and the one whose land ends its hold while it's held (S407); and
  /// whether its result is a report alone (S794; [UnitRows.isReport]).
  static StateUnit _unitViewOf(
    TeamUnit unit,
    List<UnitStep> steps, {
    required int? turn,
    required Set<String> landed,
  }) => StateUnit(
    name: unit.name,
    title: unit.title,
    kind: unit.kind,
    member: unit.member,
    reviewer: unit.reviewer,
    status: unit.status,
    afterLand: switch (unit.afterLand) {
      final first?
          when !landed.contains(first) &&
              unit.status != UnitStatus.landed &&
              unit.status != UnitStatus.dropped =>
        first,
      _ => null,
    },
    heldUntil: unit.status == UnitStatus.held ? unit.heldUntil : null,
    goesInWith: unit.status == UnitStatus.passed ? unit.goesInWith : null,
    reports: UnitRows.isReport(unit),
    place: unit.place,
    item: unit.item,
    turn: turn,
    steps: [
      for (final step in steps)
        if (step.text != null && reviewMoveIn(step.text) == null)
          step.copyWith(text: null)
        else
          step,
    ],
  );

  /// Marks chat [chatId]'s state read up to [at], as Mark all read does:
  /// the time of the newest version the app showed you, as [watch] gave
  /// it; every item's versions up to it count as read. The mark keeps the
  /// latest it's given, for every device, never moving back, so a call that
  /// comes late marks only what was shown; [watch] tells each move, then
  /// each item it read, and each gone, done and read in a chat with no team
  /// (S367). A call [opened], as an app from before S102 says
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
      for (final row in _listedOf(chatId))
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
    // Those done and read leave the list (S367), in a chat with no team.
    for (final (:shown, view: _) in read) {
      await _readDone(_rows[shown.row.id] ?? shown.row);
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

  /// Chat [chatId] as [savings] names it: its number, then its name as the
  /// rail has it; the number alone for one deleted since.
  String _chatLabel(int chatId) => switch (rowOf?.call(chatId)) {
    final row? =>
      'chat $chatId ${chatNameOf(member: row.memberName, title: row.name)}',
    null => 'chat $chatId',
  };

  /// [day] as `2026-11-12`.
  static String _dayOf(DateTime day) =>
      '${day.year}-${_twoDigits(day.month)}-${_twoDigits(day.day)}';

  static String _twoDigits(int value) => '$value'.padLeft(2, '0');

  /// Marks item [block] of chat [chatId] read up to [version], the version
  /// the app showed you, as ✓ on its row, a rest on it or a click on it
  /// does. The mark is kept for every device and never moves back, so a
  /// call that comes late marks only what was shown; [watch] tells the item
  /// as it's read, or gone, done and read in a chat with no team, as it
  /// leaves the list, its history kept (S367; [_readDone]): a read from
  /// another device, or a second of yours, then marks nothing more.
  ///
  /// Throws [AgentException] `notFound` for no such item in the chat's
  /// state, or a [version] it doesn't have.
  ///
  /// What it shows is read before the write (S600), so no write waits for
  /// its versions' files, and read again when the item moved meanwhile.
  Future<void> read(int chatId, String block, int version) async {
    await _read.future;
    while (true) {
      final row =
          _rowOf(chatId, block) ??
          (throw refusal(
            AgentErrorKind.notFound,
            "no item $block in chat $chatId's state",
            says: 'This is no longer in its state.',
          ));
      if (version < 1 || version > row.latestVersion) {
        throw _notFound('$block has no v$version');
      }
      if (version <= row.readVersion) return;
      final from = _shownOf(row);
      final next = _shownOf(row.copyWith(readVersion: version));
      final (:upTo, :view, :failed) = await _reading([row], () async {
        final before = await _readOf(from);
        // One whose view can't be read is marked read all the same, and its
        // failure told then.
        try {
          final upTo = await _readOf(next);
          final view = upTo == before ? null : await _viewOf(next);
          return (upTo: upTo, view: view, failed: null);
        } on Object catch (error, stack) {
          return (upTo: null, view: null, failed: (error, stack));
        }
      });
      final marked = await _write(() async {
        if (!_stands(from)) return false;
        final saved = await withSession(
          (session) => StateBlock.db.updateRow(
            session,
            next.row,
            columns: (t) => [t.readVersion],
          ),
        );
        _rows[saved.id!] = saved;
        if (failed case (final error, final stack)?) {
          Error.throwWithStackTrace(error, stack);
        }
        // Done and read, it leaves the list (S367), in a chat with no team.
        if (await _readDone(saved, upTo: upTo)) {
          await _countRead(chatId, 1);
        } else if (view != null) {
          // Kept and told in one step (S349).
          _tellChanged(_shownOf(saved), view);
          await _countRead(chatId, 1);
        }
        return true;
      });
      if (marked) return;
    }
  }

  /// Whether what [shown] holds still stands: its row, its chat's mark and
  /// its wait, as a write finds them (S600).
  bool _stands(_Shown shown) {
    final row = shown.row;
    return identical(_rows[row.id], row) &&
        _seen[row.chatId]?.seenAt == shown.mark &&
        _sameWait(_waitOf(row), shown.wait);
  }

  /// Forgets the states of [chatIds], deleted (S101; agents.md, Delete):
  /// their blocks' rows, then their folders, each once the reads of it
  /// under way are done (S349), their seen marks and closes, and what's
  /// kept of them here. The times you opened them stay, counts with no text, for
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
        await StateClosed.db.deleteWhere(
          session,
          where: (t) => t.chatId.inSet(ids),
        );
      });

      for (final row in rows) {
        _rows.remove(row.id);
        _threads.forget('$directory/${row.folder}');
        _toldWaits.remove(row.id);
        _held.remove(row.id);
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
        _closed.remove(chatId);
        _toldLands.remove(chatId);
      }
    });
  }

  /// Runs [write] after the writes before it, in the order the server
  /// took them.
  Future<T> _write<T>(Future<T> Function() write) => _writes.run(write);

  /// Writes block [block]'s next version, [markdown] as sent, in [row]'s
  /// folder, or a new one of [caller]'s chat for no [row], as [item] has
  /// it: its record first, then the Markdown, then the row, which the
  /// watchers are told. Its words are the item's own: a first line that
  /// repeats their last ([_ownLineOf]) adds no line to its history (S331).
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
    final line = _lineOf(markdown);
    // An item made anew under the id of one gone (S367; [_gone]) continues
    // its row: the gone one's lines and thread stay in its history, its
    // versions go on from the gone one's last, which a late read of those
    // names alone, and its questions from the gone one's last.
    final gone = row == null ? _rowOf(caller.chat.id!, block) : null;
    final base = row ?? gone;
    // Its own words before S331 told apart from its units' steps first.
    if (row != null) await _markOwed(row);
    final repeats = row != null && _repeats(line, await _ownLineOf(row));
    final moves =
        row == null ||
        _standingOf(row) != (dropped: dropped, upNext: item.upNext);
    final next = await _nextRecord(
      caller,
      base,
      block,
      questionsFrom: gone == null ? null : _lastQuestionOf(gone) + 1,
      title: title,
      members: members,
      dropped: dropped,
      item: item,
      repeats: repeats,
      quiet: line.isEmpty || repeats
          ? await _quietAfter(row, moves: moves)
          : null,
    );
    await _writeOnce(next.markdown, markdown);
    final saved = await withSession(
      (session) => base == null
          ? StateBlock.db.insertRow(session, next.row)
          : StateBlock.db.updateRow(session, next.row),
    );
    return _kept(saved, markdown, version: next.version, at: next.at);
  }

  /// Block [block]'s next version's record, in [row]'s folder or a new one
  /// of [caller]'s chat for no [row], as [item] has it, written, naming the
  /// [unit] whose step it tells, whether its line [repeats] its source's
  /// last, and for one whose line shows none in the item's history, a
  /// repeat or a blank one, [quiet]: the newest version before it whose
  /// line does, so a read of its history goes to it at once, and the
  /// newest that's news, itself for none, as one that moves where the item
  /// stands is ([_quietAfter]); returns its row, unsaved, its number, its
  /// time, and the path its Markdown goes to.
  Future<({StateBlock row, int version, DateTime at, String markdown})>
  _nextRecord(
    _Caller caller,
    StateBlock? row,
    String block, {
    required String? title,
    required List<StateMember> members,
    required bool dropped,
    required _Item item,
    String? unit,
    bool repeats = false,
    _Quiet? quiet,
    int? questionsFrom,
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
        'unit': ?unit,
        if (repeats) 'repeats': true,
        if (quiet != null) ...{
          'lineAt': ?quiet.lineAt,
          'newsAt': quiet.newsAt ?? version,
        },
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
        questionsFrom: questionsFrom ?? row?.questionsFrom ?? 1,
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
  /// to [row]'s thread, numbered next and stamped with the time, with its
  /// [chips] (S757), its [images] kept with its chat's first (S192) and the
  /// app's [sendId] for it (S497), then the watchers told of the block,
  /// unless not [told]; none of the images stays when the file wasn't
  /// written. Returns the entry.
  Future<StateEntry> _addToThread(
    StateBlock row, {
    required StateEntryKind kind,
    required String text,
    String? question,
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    bool told = true,
    String? sendId,
  }) async {
    final kept = this.images?.keep(row.chatId, images) ?? const <String>[];
    final path = _threadPathOf(row);
    try {
      await ThreadFile(path, held: _threads).add({
        'id': 'q${_lastQuestionOf(row) + 1}',
        'kind': kind.name,
        'question': ?question,
        'text': text,
        'chips': ?MessageChips.kept(chips),
        if (kept.isNotEmpty) 'images': kept,
        'sendId': ?sendId,
      }, _toMillisecond(_now()));
    } on Object {
      this.images?.dropIds(row.chatId, kept);
      rethrow;
    }
    final entry = _threadOf(row).last;
    final shown = _shownOf(row);
    final view = await _viewOf(shown);
    if (told) _tellChanged(shown, view);
    return entry;
  }

  /// [row]'s thread, as held ([_threads]); none before its first.
  ThreadView<StateEntry> _threadOf(StateBlock row) =>
      _threads.now(_threadPathOf(row));

  /// The path of [row]'s thread's file.
  String _threadPathOf(StateBlock row) =>
      '$directory/${row.folder}/thread.jsonl';

  /// The number of the last entry of [row]'s thread, as 3 for q3, past the
  /// lines after it that can't be read; 0 for none.
  int _lastQuestionOf(StateBlock row) {
    final thread = _threadOf(row);
    return thread.fold(0, (last, entry) {
          final number = _numberOf(entry.id);
          return number > last ? number : last;
        }) +
        thread.lostLast;
  }

  /// The questions and answers of [lines], a thread's, in the order the
  /// server took them.
  static List<StateEntry> _entriesIn(List<Map<String, Object?>> lines) => [
    for (final line in lines)
      if (line case {
        'id': final String id,
        'kind': final String kind,
        'text': final String text,
        'at': final String at,
      } when DateTime.tryParse(at) != null)
        StateEntry(
          id: id,
          kind: StateEntryKind.fromJson(kind),
          question: line['question'] as String?,
          text: text,
          chips: MessageChips.of(line),
          images: switch (line['images']) {
            final List<Object?> ids => ids.whereType<String>().toList(),
            _ => null,
          },
          at: DateTime.parse(at).toUtc(),
          sendId: line['sendId'] as String?,
        ),
  ];

  /// Your questions on [row]'s block, in order.
  Iterable<StateEntry> _questionsOn(StateBlock row) =>
      _threadOf(row).where((entry) => entry.kind == StateEntryKind.question);

  /// How far [row]'s agent was given your questions on its block: each goes
  /// at once.
  GivenYours _givenOf(StateBlock row) => GivenYours(
    latest: _questionsOn(
      row,
    ).fold(0, (last, asked) => math.max(last, _numberOf(asked.id))),
    given: row.typedUpTo,
  );

  @override
  bool owes(int chatId) =>
      _rows.values.any((row) => row.chatId == chatId && _givenOf(row).owesAny);

  @override
  ({List<OwedOfYours> lines, Map<int, int> upTo}) owedTo(
    int chatId, {
    DateTime? before,
  }) {
    final lines = <OwedOfYours>[];
    final upTo = <int, int>{};
    for (final row in _rowsOf(chatId)) {
      final given = _givenOf(row);
      final owed = [
        for (final asked in _questionsOn(row))
          if (given.owes(_numberOf(asked.id))) asked,
      ].takeWhile((asked) => before == null || asked.at.isBefore(before));
      for (final entry in owed) {
        lines.add((
          stand: (
            sent: entry.at,
            place: -1,
            wrote: entry.at,
            taken: decisions?.takenAt(_keyOf(row, entry)) ?? 0,
          ),
          // Its picks in the form of the agent that takes it now (S757). A
          // question of images alone has no words to quote.
          line: switch (agents?.withChips(
                chatId,
                entry.text,
                entry.chips ?? const [],
              ) ??
              entry.text) {
            '' => '${row.block} question ${entry.id}',
            final text => '${row.block} question ${entry.id} · “$text”',
          },
          paths: _pathsOf(row.chatId, entry),
          then: null,
          below: null,
        ));
      }
      if (given.movedBy([for (final asked in owed) _numberOf(asked.id)])
          case final last?) {
        upTo[row.id!] = last;
      }
    }
    return (lines: lines, upTo: upTo);
  }

  /// Each block's row keeps the latest typed in, never moved back; one gone
  /// meanwhile took its questions with it. Their images stay from here
  /// ([_neverGiven]).
  @override
  Future<void> given(Map<int, int> upTo) => _write(() async {
    for (final MapEntry(key: id, value: last) in upTo.entries) {
      final row = _rows[id];
      if (row == null) continue;
      final moved = _givenOf(row).movedBy([last]);
      if (moved == null) continue;
      _rows[id] = await withSession(
        (session) => StateBlock.db.updateRow(
          session,
          row.copyWith(typedUpTo: moved),
          columns: (t) => [t.typedUpTo],
        ),
      );
    }
    _neverGiven.removeWhere(
      (question) => question.$2 <= (upTo[question.$1] ?? 0),
    );
  });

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
    return _numbersOf([
      await for (final entry in folder.list(followLinks: false)) _nameOf(entry),
    ]);
  }

  /// The numbers of the versions a folder of [files], their names, holds, in
  /// order ([_versionsIn]).
  static List<int> _numbersOf(List<String> files) => [
    for (final file in files)
      if (_version.firstMatch(file) case final match?)
        int.parse(match.group(1)!),
  ]..sort();

  /// Writes [text] to [path] whole, through a part file beside it,
  /// replacing one a version never written left.
  static Future<void> _writeWhole(String path, String text) =>
      writeFileWhole(path, text, makesFolder: false);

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
  /// follows the folder. What a removal set aside goes; an item whose
  /// clearing stopped after its row went gets its row back ([_clear]).
  ///
  /// The folders are listed together first ([_listed]): a row at the last
  /// version its folder holds, with none aside, is caught up, and its
  /// folder isn't read again.
  Future<void> _catchUp() async {
    final (:blocks, :gone) = await _listed(directory);
    for (final folder in gone) {
      await Directory(folder).delete(recursive: true);
    }
    final folders = <String, ({int chatId, String block})>{
      for (final MapEntry(key: folder, :value) in blocks.entries)
        folder: (chatId: value.chatId, block: value.block),
    };
    for (final row in [..._rows.values]) {
      folders.remove(row.folder);
      if (blocks[row.folder] case final held?
          when !held.aside && held.last == row.latestVersion) {
        continue;
      }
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

  /// The blocks' folders under [directory]'s state, by their paths from it,
  /// each with the last version it holds, null for none, and whether one of
  /// its files is aside ([_settled]); and those a removal set aside. Listed
  /// in an isolate of its own (S723): they hold every version there was,
  /// some 12,500 files, which listed one folder after another on the
  /// server's took half a second of each start.
  static Future<
    ({
      Map<String, ({int chatId, String block, int? last, bool aside})> blocks,
      List<String> gone,
    })
  >
  _listed(String directory) => Isolate.run(() {
    final blocks =
        <String, ({int chatId, String block, int? last, bool aside})>{};
    final gone = <String>[];
    List<Directory> foldersIn(Directory folder) => [
      for (final entry in folder.listSync(followLinks: false))
        if (entry is Directory) entry,
    ];
    final state = Directory('$directory/state');
    if (!state.existsSync()) return (blocks: blocks, gone: gone);
    for (final project in foldersIn(state)) {
      if (!_place.hasMatch(_nameOf(project))) continue;
      for (final chat in foldersIn(project)) {
        if (!_number.hasMatch(_nameOf(chat))) continue;
        for (final block in foldersIn(chat)) {
          final name = _nameOf(block);
          if (name.startsWith('.') && name.endsWith('.gone')) {
            gone.add(block.path);
          } else if (_id.hasMatch(name)) {
            final files = [
              for (final entry in block.listSync(followLinks: false))
                _nameOf(entry),
            ];
            blocks['state/${_nameOf(project)}/${_nameOf(chat)}/$name'] = (
              chatId: int.parse(_nameOf(chat)),
              block: name,
              last: _numbersOf(files).lastOrNull,
              aside: files.any((file) => file.endsWith('.md$_aside')),
            );
          }
        }
      }
    }
    return (blocks: blocks, gone: gone);
  });

  /// The last version [folder] holds, from the data directory, with its
  /// record; null for none.
  Future<_Version?> _lastVersionIn(String folder) async {
    final versions = await _versionsIn('$directory/$folder');
    if (versions.isEmpty) return null;
    return _recordOf(folder, versions.last);
  }

  /// Version [version]'s record in [folder], from the data directory: a key
  /// it leaves out holds what a block of `ruddr state set` does, the item's
  /// own words with a line of their own. The steps and step an item written
  /// before S77 kept go unread.
  Future<_Version> _recordOf(String folder, int version) async => _recordFrom(
    version,
    await File('$directory/$folder/v$version.json').readAsString(),
  );

  static _Version _recordFrom(int version, String text) {
    final record = jsonDecode(text) as Map<String, Object?>;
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
      unit: record['unit'] as String?,
      repeats: record['repeats'] == true,
      lineAt: record['lineAt'] as int?,
      newsAt: record['newsAt'] as int?,
    );
  }

  /// Removes [row]: its row, which the watchers are told, then its folder,
  /// once the reads of it under way are done (S349); then the images of
  /// your questions on it that never reached its agent ([_neverGiven]),
  /// which nothing names any more (S192). Those that did, or may have,
  /// stay with the chat's, as the line its agent got names them. A stop
  /// between leaves the folder, which gets its row back at the start
  /// ([_catchUp]), for the start's clearing to take again
  /// ([_clearRetired]).
  Future<void> _clear(StateBlock row) async {
    final unsent = [
      for (final entry in _threadOf(row))
        if (entry.kind == StateEntryKind.question &&
            _neverGiven.remove((row.id!, _numberOf(entry.id))))
          ...?entry.images,
    ];
    await withSession((session) => StateBlock.db.deleteRow(session, row));
    _rows.remove(row.id);
    _threads.forget('$directory/${row.folder}');
    _toldWaits.remove(row.id);
    _held.remove(row.id);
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
  /// you read it a few, whatever their number ([_readIn]; S352); and held
  /// for the next view of it ([_heldOf]; S820), but [whole], which may hold
  /// thousands.
  Future<StateBlockView> _viewOf(_Shown shown, {bool whole = false}) async {
    final row = shown.row;
    final read = whole ? <int, Future<_LineIn>>{} : _heldOf(row).lines;
    final (:lines, :news) = await _readView(
      shown,
      (
        versions: () => _versionsHeld(row),
        record: (version) => _recordHeld(row, version),
        line: (version) => _once(
          read,
          version,
          () => _lineIn(row, version, record: whole ? null : _recordHeld),
        ),
      ),
      since: _releasesSince,
      whole: whole,
    );
    return StateBlockView(
      block: row.block,
      title: row.title,
      members: row.members,
      lines: lines,
      changedAt: row.changedAt,
      droppedAt: row.droppedAt,
      thread: whole ? shown.thread : const [],
      kind: row.block == headline ? StateItemKind.headline : row.kind,
      upNext: row.upNext,
      waits: shown.wait,
      version: row.latestVersion,
      news: news,
    );
  }

  DateTime get _releasesSince => _now().toUtc().subtract(releasesKept);

  /// What [shown]'s view shows of its versions ([_viewOf]), by [reads]: its
  /// lines, a fact titled `Released…` those [since] then, and its news.
  static Future<({List<StateLine> lines, StateNews? news})> _readView(
    _Shown shown,
    _FolderReads reads, {
    required DateTime since,
    bool whole = false,
  }) async {
    final row = shown.row;
    final released =
        row.block != headline &&
        row.kind == StateItemKind.fact &&
        (row.title?.startsWith('Released') ?? false);
    final named = whole || released ? null : await _newestNamed(row, reads);
    final lines = <StateLine>[?named?.line];
    // Its folder is listed for the rest alone.
    final versions = named == null ? await reads.versions() : const <int>[];
    for (var at = versions.length - 1; at >= 0; at--) {
      final (:line, :lineAt, newsAt: _) = await reads.line(versions[at]);
      if (line == null) {
        // One that shows no line names the newest before it that does
        // (S331): those between show none either.
        if (lineAt != null) at = _after(versions, lineAt, at);
        continue;
      }
      // The versions are written in turn, each at its time: one before the
      // week ends the week's.
      if (!whole && (!released || line.at.isBefore(since))) {
        if (lines.isEmpty) lines.add(line);
        break;
      }
      lines.add(line);
    }
    return (
      lines: lines,
      news: _carriesNews(row)
          ? await _newsOf(
              shown,
              reads,
              newsAt: named != null
                  ? named.newsAt
                  : versions.isEmpty
                  ? null
                  : (await reads.line(versions.last)).newsAt ?? versions.last,
            )
          : null,
    );
  }

  /// Reads what the views of [shown] need of its folders, of those whose newest
  /// version no view read yet: all of them together, off the server's loop
  /// (S1040), and held for the views that come next. On the loop, each folder
  /// listed and each version read there came back to it a few times, behind all
  /// that a start does, and a chat's state holds scores of items done, most of
  /// them since you last looked. What can't be read so, its view reads itself,
  /// but as the server stops, which ends it ([ReadsOver]).
  Future<void> _readAhead(List<_Shown> shown) async {
    final asks = <_Shown>[];
    final holds = <_HeldVersions>[];
    for (final one in shown) {
      final held = _heldOf(one.row);
      if (held.lines.containsKey(one.row.latestVersion)) continue;
      asks.add((row: one.row, wait: null, mark: one.mark, thread: const []));
      holds.add(held);
    }
    if (asks.isEmpty) return;
    final List<_FolderRead?> read;
    try {
      read = await _foldersRead(
        readAside,
        directory,
        asks,
        since: _releasesSince,
      );
    } on ReadsOver {
      rethrow;
    } on Object {
      return;
    }
    for (final (at, held) in holds.indexed) {
      if (read[at] case (:final versions, :final records, :final lines)) {
        if (versions?.lastOrNull == held.latest) held.versions ??= versions;
        for (final MapEntry(key: version, value: record) in records.entries) {
          held.records[version] ??= Future.value(record);
        }
        for (final MapEntry(key: version, value: line) in lines.entries) {
          held.lines[version] ??= Future.value(line);
        }
      }
    }
  }

  /// What each of [asks]' views reads of its folder ([_readView]), read by
  /// [readAside]; null for one that can't be.
  static Future<List<_FolderRead?>> _foldersRead(
    ReadAside readAside,
    String directory,
    List<_Shown> asks, {
    required DateTime since,
  }) => readAside(() async {
    Future<_FolderRead?> read(_Shown ask) async {
      final path = '$directory/${ask.row.folder}';
      List<int>? versions;
      final records = <int, _Version>{};
      final lines = <int, _LineIn>{};
      _Version recordOf(int version) => records[version] ??= _recordFrom(
        version,
        File('$path/v$version.json').readAsStringSync(),
      );
      _LineIn lineOf(int version) {
        final record = recordOf(version);
        return lines[version] ??= _lineFrom(
          record,
          record.repeats ? '' : File('$path/v$version.md').readAsStringSync(),
        );
      }

      try {
        await _readView(
          ask,
          (
            versions: () async => versions ??= [
              for (final version in _numbersOf([
                for (final entry in Directory(path).listSync()) _nameOf(entry),
              ]))
                if (version <= ask.row.latestVersion) version,
            ],
            record: (version) async => recordOf(version),
            line: (version) async => lineOf(version),
          ),
          since: since,
        );
      } on Object {
        return null;
      }
      return (versions: versions, records: records, lines: lines);
    }

    return [for (final ask in asks) await read(ask)];
  });

  /// The newest of [row]'s lines that shows, and the newest of its versions
  /// that's news, read from the version the row names, with no look through its
  /// folder (S1040): a write keeps the two in step, and a start catches up a row
  /// that isn't ([_catchUp]). Null where the folder must be listed: that version
  /// isn't in place yet, as a unit's is put there after its row, or it names no
  /// line before it, as one written before S331.
  static Future<({StateLine line, int newsAt})?> _newestNamed(
    StateBlock row,
    _FolderReads reads,
  ) async {
    try {
      final newest = row.latestVersion;
      final last = await reads.line(newest);
      var (at, :line, :lineAt) = (newest, line: last.line, lineAt: last.lineAt);
      while (line == null) {
        if (lineAt == null || lineAt >= at) return null;
        at = lineAt;
        (:line, :lineAt, newsAt: _) = await reads.line(at);
      }
      return (line: line, newsAt: last.newsAt ?? newest);
    } on FileSystemException {
      return null;
    }
  }

  /// [shown]'s views, in its order: what they read of their folders first, all
  /// at once off the server's loop ([_readAhead]), then the rest within the
  /// server's bound on the files its chats' models read ([_files]; S352).
  Future<List<StateBlockView>> _viewsOf(List<_Shown> shown) async {
    await _readAhead(shown);
    return Future.wait([
      for (final one in shown) _files.withResource(() => _viewOf(one)),
    ]);
  }

  /// What a view of [row] a write tells shows besides its versions, as the
  /// state holds it now: the decision it waits on, as the decisions read
  /// it, the mark of its chat and its thread.
  _Shown _shownOf(StateBlock row) => _shownAt(row, _seen[row.chatId]?.seenAt);

  /// [_shownOf], its chat's mark at [mark].
  _Shown _shownAt(StateBlock row, DateTime? mark) => (
    row: row,
    wait: _waitOf(row),
    mark: mark,
    thread: _threadOf(row),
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
        thread: _threadOf(row),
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
  /// has it, by [reads]: the version you read, and whether it finished since;
  /// null for nothing. With none of its lines since (S352): the app draws only
  /// that it changed, and its history, read whole as it opens ([blockOf]),
  /// holds them, so a view reads no more of its versions for more of them.
  /// Versions since that are no news are nothing (S331): the newest that
  /// is, [newsAt], a line or a move of where the item stands, done, back
  /// in progress, back in the panel or started, read already. A version
  /// that repeats its source's line and moves nothing is none.
  static Future<StateNews?> _newsOf(
    _Shown shown,
    _FolderReads reads, {
    required int? newsAt,
  }) async {
    final row = shown.row;
    final read = await _readIn(shown, reads);
    if (read >= row.latestVersion) return null;
    if (newsAt != null && newsAt <= read) return null;
    return StateNews(
      readVersion: read,
      finished: row.droppedAt != null,
      lines: const [],
    );
  }

  /// The newest of [shown]'s row's versions you read: the one `state.read`
  /// kept, or the newest up to [shown]'s mark, whichever is later.
  Future<int> _readOf(_Shown shown) => _readIn(shown, (
    versions: () => _versionsOf(shown.row),
    record: (version) => _recordHeld(shown.row, version),
    line: (version) => _lineIn(shown.row, version),
  ));

  /// [_readOf], by [reads], its versions listed only when the mark needs them.
  /// Of those after the one `state.read` kept, a few are read whatever
  /// their number (S352): the versions are written in turn, each at its
  /// time, so those up to the mark come first, and halving them finds the
  /// newest of those by its record's time, from the first after the one
  /// kept; then the newest of it and those before it with a line, or
  /// news since S331, one that shows none naming it (`newsAt`): a move of
  /// where the item stands is read as a line is.
  static Future<int> _readIn(_Shown shown, _FolderReads reads) async {
    final row = shown.row;
    final mark = shown.mark;
    if (mark == null) return row.readVersion;
    if (!row.changedAt.isAfter(mark)) return row.latestVersion;
    final after = [
      for (final version in await reads.versions())
        if (version > row.readVersion) version,
    ];
    Future<bool> byMark(int at) async =>
        !(await reads.record(after[at])).at.isAfter(mark);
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
      final (:line, lineAt: _, :newsAt) = await reads.line(after[at]);
      if (line != null) return after[at];
      if (newsAt != null && newsAt <= after[at]) {
        return newsAt > row.readVersion ? newsAt : row.readVersion;
      }
    }
    return row.readVersion;
  }

  /// The place in [versions], the oldest first, to go on from at [at] for
  /// the one before [lineAt], so the next step back reads [lineAt]: [at]
  /// itself for none such before it.
  static int _after(List<int> versions, int lineAt, int at) {
    if (lineAt >= versions[at]) return at;
    final place = versions.indexOf(lineAt);
    return place < 0 ? at : place + 1;
  }

  /// What the views of each block read of its folder, by its row's id
  /// (S820).
  final _held = <int, _HeldVersions>{};

  /// What the views of [row] read of its folder so far: a version is
  /// written once, so that stands till the row points at another. The one
  /// write that goes over a version's record lets go of it ([_markOwed]).
  _HeldVersions _heldOf(StateBlock row) {
    final held = _held[row.id!];
    if (held != null &&
        held.folder == row.folder &&
        held.latest == row.latestVersion) {
      return held;
    }
    final now = _HeldVersions(row.folder, row.latestVersion);
    // A view as the row stood before, read later, holds nothing.
    return identical(_rows[row.id], row) ? _held[row.id!] = now : now;
  }

  /// [_versionsOf], held once the newest is among them: a unit's version is
  /// put in place after its row points at it.
  Future<List<int>> _versionsHeld(StateBlock row) async {
    final held = _heldOf(row);
    if (held.versions case final versions?) return versions;
    final versions = await _versionsOf(row);
    if (versions.lastOrNull == row.latestVersion) held.versions = versions;
    return versions;
  }

  /// Version [version]'s record of [row], held as its views' other reads
  /// are.
  Future<_Version> _recordHeld(StateBlock row, int version) => _once(
    _heldOf(row).records,
    version,
    () => _recordOf(row.folder, version),
  );

  /// What [held] holds of [version], read by [read] when it's the first
  /// asked for; one that can't be read is read again the next time.
  static Future<T> _once<T>(
    Map<int, Future<T>> held,
    int version,
    Future<T> Function() read,
  ) {
    if (held[version] case final reading?) return reading;
    final reading = held[version] = read();
    reading.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(held[version], reading)) held.remove(version);
      },
    );
    return reading;
  }

  /// The numbers of [row]'s versions, the oldest first, up to the one it
  /// points at.
  Future<List<int>> _versionsOf(StateBlock row) async => [
    for (final version in await _versionsIn('$directory/${row.folder}'))
      if (version <= row.latestVersion) version,
  ];

  /// [row]'s version [version] as a line, from its folder: its Markdown's
  /// first line, at its record's time, naming the unit whose step it tells;
  /// none for a blank one, nor for one that repeats its source's last
  /// (S331), which no frame or view shows, each with the newest version
  /// before it that shows one and the newest that's news, when its record
  /// names them (`lineAt`, `newsAt`). Its record is read through [record],
  /// when given.
  Future<_LineIn> _lineIn(
    StateBlock row,
    int version, {
    Future<_Version> Function(StateBlock row, int version)? record,
  }) async {
    final kept =
        await (record?.call(row, version) ?? _recordOf(row.folder, version));
    return _lineFrom(kept, kept.repeats ? '' : await _markdownOf(row, version));
  }

  /// The line of the version [kept], whose Markdown is [markdown] ([_lineIn]).
  static _LineIn _lineFrom(_Version kept, String markdown) {
    final text = kept.repeats ? '' : _lineOf(markdown);
    if (text.isEmpty) {
      return (line: null, lineAt: kept.lineAt, newsAt: kept.newsAt);
    }
    return (
      line: StateLine(
        version: kept.version,
        text: text,
        at: kept.at,
        unit: kept.unit,
      ),
      lineAt: null,
      newsAt: kept.version,
    );
  }

  /// For a version whose line shows none, a repeat or a blank one, written
  /// after [row]'s (S331): the newest of them whose line shows in its
  /// history ([_newestOf]), and the newest that's news, none, the version
  /// itself, when it [moves] where the item stands.
  Future<_Quiet> _quietAfter(StateBlock? row, {required bool moves}) async {
    final (:lineAt, :newsAt) = await _newestOf(row);
    return (lineAt: lineAt, newsAt: moves ? null : newsAt);
  }

  /// The newest of [row]'s versions whose line shows in its history, and
  /// the newest that's news, a line or a move of where the item stands, as
  /// its versions name them (S331): its newest's, read from it, a version
  /// written before S331 that shows none and names none counting as news;
  /// none for a version that can't be read, which a read of the history
  /// then walks back over, and which counts as news.
  Future<_Quiet> _newestOf(StateBlock? row) async {
    if (row == null) return (lineAt: null, newsAt: null);
    try {
      final versions = await _versionsOf(row);
      int? newsAt;
      for (var at = versions.length - 1; at >= 0; at--) {
        final (:line, :lineAt, newsAt: news) = await _lineIn(
          row,
          versions[at],
        );
        newsAt ??= news ?? versions[at];
        if (line != null) return (lineAt: versions[at], newsAt: newsAt);
        if (lineAt != null) return (lineAt: lineAt, newsAt: newsAt);
      }
      return (lineAt: null, newsAt: newsAt);
    } on FileSystemException {
      return (lineAt: null, newsAt: null);
    } on FormatException {
      return (lineAt: null, newsAt: null);
    }
  }

  /// Where [row] stands: done, or out of the panel, and up next.
  static _Standing _standingOf(StateBlock row) =>
      (dropped: row.droppedAt != null, upNext: row.upNext);

  /// The last line of [row]'s own words, the newest first line of its
  /// versions that no unit wrote, a blank one aside; null for none, or
  /// one that can't be read, which a write then doesn't take as repeated.
  Future<String?> _ownLineOf(StateBlock row) async {
    try {
      for (final version in (await _versionsOf(row)).reversed) {
        if ((await _recordOf(row.folder, version)).unit != null) continue;
        final line = _lineOf(await _markdownOf(row, version));
        if (line.isNotEmpty) return line;
      }
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
    return null;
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

  /// [chatId]'s rows its list holds ([_rowsOf]): all but those that left
  /// it, done and read in a chat with no team ([_gone]).
  List<StateBlock> _listedOf(int chatId) => [
    for (final row in _rowsOf(chatId))
      if (!_gone(row)) row,
  ];

  /// [chatId]'s rows a frame of its state draws, in the order each block
  /// was first written: all but a flag or a fact dropped, which leave the
  /// panel (S352; state.md, Flags fold below Done, and the routine's pills).
  List<StateBlock> _framedOf(int chatId) => [
    for (final row in _listedOf(chatId))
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
  /// one told; nothing for a row gone ([_gone]), whose watchers were told
  /// it went, and whose changes are its history's alone.
  void _tellChanged(_Shown shown, StateBlockView view) {
    if (_gone(shown.row)) return;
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

  /// Refuses [caller]'s write of an item, a team's chat's (S367;
  /// state-r3/p1 A; state.md, What the agent writes): Ruddr writes a team's
  /// items from its units, and its agent writes its headline alone.
  void _ownItems(_Caller caller) {
    if (_inTeam(caller.chat.id!)) throw _invalid(_teamWrites);
  }

  /// What a team's agent is told as it writes an item (S367).
  static const _teamWrites =
      "Ruddr writes a team's items from its units: write your headline "
      "alone, state set now <<'MD'";

  /// Whether chat [chatId] is a team's (S367; state-r3/p1 A): a
  /// coordinator with a member, or a member, whether its team has units or
  /// not.
  bool _inTeam(int chatId) =>
      team.agents.chat(chatId)?.coordinatorChatId != null ||
      team.membersOf(chatId).isNotEmpty;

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

/// A version of a block, as its record in the folder has it: the [unit]
/// whose step it tells, null for the item's own words, whether its line
/// [repeats] that source's last, and for one whose line shows none, the
/// newest version before it whose line does, [lineAt], and the newest
/// that's news, [newsAt] (S331).
typedef _Version = ({
  int version,
  DateTime at,
  String? title,
  List<StateMember> members,
  bool dropped,
  _Item item,
  String? unit,
  bool repeats,
  int? lineAt,
  int? newsAt,
});

/// A version's line in its item's history (S331): none for a blank one or
/// a repeat, which names, when its record does, the newest version before
/// it whose line shows, [lineAt], and the newest that's news, itself or
/// one before it, [newsAt]; one with a line is its own news.
typedef _LineIn = ({StateLine? line, int? lineAt, int? newsAt});

/// What reads a block's folder for a view of it ([StateService._readView]): its
/// versions' numbers, the oldest first, up to the one its row points at, and one
/// version's record, and its line.
typedef _FolderReads = ({
  Future<List<int>> Function() versions,
  Future<_Version> Function(int version) record,
  Future<_LineIn> Function(int version) line,
});

/// What a view needed of a block's folder ([StateService._foldersRead]): its
/// versions' numbers, null when it listed none, and the records and lines it
/// read, by their versions.
typedef _FolderRead = ({
  List<int>? versions,
  Map<int, _Version> records,
  Map<int, _LineIn> lines,
});

/// What a block's views read of its [folder] while its newest version is
/// [latest] ([StateService._heldOf]; S820): its versions' numbers, and of
/// each version a view needed, its record and its line.
final class _HeldVersions {
  _HeldVersions(this.folder, this.latest);

  final String folder;
  final int latest;
  List<int>? versions;
  final records = <int, Future<_Version>>{};
  final lines = <int, Future<_LineIn>>{};
}

/// What a version whose line shows none names (S331): the newest version
/// before it whose line shows, [lineAt], and the newest that's news,
/// [newsAt], itself when null as it's written ([_nextRecord]).
typedef _Quiet = ({int? lineAt, int? newsAt});

/// Where an item stands, as a version leaves it (S331): done, or out of the
/// panel, and up next.
typedef _Standing = ({bool dropped, bool upNext});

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
/// [unit]'s name and new [line], which [repeats] the unit's line before
/// it when its status, round and reviewer didn't change (S331), its
/// members [who] when given, and where it stands from its units (S102):
/// [done] once each is landed or dropped, [upNext] while each waits to
/// start, else under way. A new item is [makes]: the title and kind of
/// the first unit added under it.
typedef UnitItem = ({
  String block,
  String unit,
  String line,
  bool repeats,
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
