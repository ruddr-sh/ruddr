import 'dart:async';

import 'package:ruddr_client/disk_words.dart' show diskStopped;

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';
import 'adapter.dart' show isQuietEnd;
import 'chat_tail.dart';

/// An agent's last words of a turn by its own hook's call (S749; loading.md,
/// *A disk that takes no writes*), for a turn its own record can't take, as
/// your PC's disk takes no writes: Claude's Stop hook has them
/// (`last_assistant_message`).
///
/// - **Its record comes first:** the words are let go once its tail reads
///   them there, or within [settle] of the turn's end, whichever's first.
///   Words it lacks by then have the disk tried ([DiskWrites.look]), which
///   finds one that refuses before anything of Ruddr's was written.
/// - **Held in memory** while the disk takes no writes, at most [heldMost]
///   of them, and shown in their place in the chat, marked
///   ([ChatItem.fromMemory]); then kept ([HeldWords]), as [keep] is asked.
/// - **Never twice:** they go once the agent's record has them, however
///   late.
///
/// An agent whose last words no hook brings, as Codex's, Grok's and
/// Antigravity's, has a line instead, that it stopped as the disk took no
/// writes, once its turn ended with nothing of that in its record: one that
/// waits on your Allow? is in its turn still. Its record brings the words
/// once it can. The line goes as the agent works again, or the disk is back.
final class LastWords {
  LastWords({
    required this.disk,
    required this.agents,
    required this.withSession,
    required this.newestOf,
    this.settle = const Duration(seconds: 3),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final DiskWrites disk;
  final AgentService agents;
  final WithSession withSession;

  /// What a chat's transcripts hold last, as its newest page shows them.
  final Future<List<ChatItem>> Function(int chatId) newestOf;

  /// How long an agent's record has to take the words of its turn's end.
  final Duration settle;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// How many words are held in memory at most, the newest.
  static const heldMost = 500;

  /// How far a line of an agent's record may be dated from its turn's end to
  /// be that turn's last words: the same words again later are others.
  static const near = Duration(minutes: 2);

  /// The words shown, oldest first: kept ones have an id, those in memory
  /// alone none.
  final _words = <HeldWords>[];

  /// The chats whose agent stopped with no words to show, each with when.
  final _stopped = <int, DateTime>{};

  /// What each chat's record said last, and when its last turn ended there.
  final _said = <int, List<ChatItem>>{};
  final _ended = <int, DateTime>{};

  /// What waits for a chat's record to take its words.
  final _waiting =
      <({int chatId, String text, DateTime at, Completer<void> taken})>[];

  /// The chats whose agent is in a turn, as hc tells.
  final _inTurn = <int>{};

  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  /// Each change of what's held in memory alone.
  Stream<void> get moves => _moves.stream;
  final _moves = TellsInOrder<void>();

  /// The words held in memory alone, oldest first.
  List<HeldWords> get inMemory => [
    for (final words in _words)
      if (words.id == null) words,
  ];

  /// Reads the words kept, and follows the agents: their records' [tail],
  /// and hc.
  Future<void> start(Stream<({int chatId, TailEvent event})> tail) async {
    _subscriptions
      ..add(tail.listen(_onTail))
      ..add(agents.watchFleet().listen(_onFleet))
      ..add(disk.moves.listen((_) => _onDisk()));
    _words.insertAll(
      0,
      await withSession(
        (session) => HeldWords.db.find(session, orderBy: (t) => t.at),
      ),
    );
  }

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _moves.close();
  }

  /// Takes [text], chat [chatId]'s agent's last words of the turn it ends
  /// now, as its hook's call brings them. Done once they're let go or held.
  Future<void> take(int chatId, String text) async {
    if (text.trim().isEmpty || isQuietEnd(text)) return;
    final at = _moment();
    if (await _recorded(chatId, text, at)) return;
    if (await disk.look() || _closed) return;
    final read = await newestOf(chatId);
    if (read.any((item) => _isOf(item, text, at))) return;
    hold([HeldWords(chatId: chatId, text: text, at: at)]);
  }

  /// Now, as its row keeps it, which its line's id names.
  DateTime _moment() => DateTime.fromMillisecondsSinceEpoch(
    _now().millisecondsSinceEpoch,
    isUtc: true,
  );

  /// Holds [words] in memory and shows each in its chat, as those a server
  /// before this one held.
  void hold(Iterable<HeldWords> words) {
    for (final each in words) {
      _words.add(each);
      _unstop(each.chatId);
      disk.lostIn(each.chatId);
      agents.tellLine(each.chatId, _itemOf(each));
    }
    final over = inMemory.length - heldMost;
    if (over > 0) inMemory.take(over).toList().forEach(_letGo);
    _tellMoved();
  }

  /// Keeps [kept], the rows of what was held in memory, now that the disk
  /// took them: shown as any words of its agent's.
  void keep(Map<HeldWords, HeldWords> kept) {
    for (final MapEntry(key: held, value: row) in kept.entries) {
      final at = _words.indexWhere((each) => identical(each, held));
      if (at < 0) {
        // Its agent's record took it as it was written.
        unawaited(_delete(row));
        continue;
      }
      _words[at] = row;
      agents.tellLine(row.chatId, _itemOf(row));
    }
    _tellMoved();
  }

  /// Chat [chatId]'s lines: its agent's words, and that it stopped.
  List<ChatItem> linesOf(int chatId) => [
    for (final words in _words)
      if (words.chatId == chatId) _itemOf(words),
    if (_stopped[chatId] case final at?) _stoppedLine(at),
  ];

  /// Forgets chats [ids], deleted (S101; agents.md, Delete).
  Future<void> forgetChats(Iterable<int> ids) async {
    _words.removeWhere((words) => ids.contains(words.chatId));
    ids.forEach(_stopped.remove);
    ids.forEach(_said.remove);
    ids.forEach(_ended.remove);
    await withSession(
      (session) => HeldWords.db.deleteWhere(
        session,
        where: (t) => t.chatId.inSet(ids.toSet()),
      ),
    );
  }

  /// Whether chat [chatId]'s record has [text], its agent's words at [at],
  /// or takes them within [settle].
  Future<bool> _recorded(int chatId, String text, DateTime at) async {
    if (_said[chatId]?.any((item) => _isOf(item, text, at)) ?? false) {
      return true;
    }
    final waits = (
      chatId: chatId,
      text: text,
      at: at,
      taken: Completer<void>(),
    );
    _waiting.add(waits);
    await waits.taken.future.timeout(settle, onTimeout: () {});
    _waiting.remove(waits);
    return waits.taken.isCompleted;
  }

  /// Whether [item], a line of an agent's record, is [text], what it said
  /// as its turn ended at [at]: the whole of it, or its last block.
  static bool _isOf(ChatItem item, String text, DateTime at) {
    if (item.fromTranscript != true ||
        (item.kind != ChatItemKind.assistantText &&
            item.kind != ChatItemKind.progressNote) ||
        item.at.difference(at).abs() > near) {
      return false;
    }
    final said = _plain(item.text ?? '');
    return said.isNotEmpty && _plain(text).endsWith(said);
  }

  static String _plain(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  void _onTail(({int chatId, TailEvent event}) told) {
    final chatId = told.chatId;
    switch (told.event) {
      case TailItems(:final items):
        final said = [
          for (final item in items)
            if (item.kind == ChatItemKind.assistantText ||
                item.kind == ChatItemKind.progressNote)
              item,
        ];
        if (said.isEmpty) return;
        final last = [...?_said[chatId], ...said];
        _said[chatId] = last.sublist(last.length > 4 ? last.length - 4 : 0);
        for (final waits in _waiting) {
          if (waits.chatId == chatId &&
              !waits.taken.isCompleted &&
              said.any((item) => _isOf(item, waits.text, waits.at))) {
            waits.taken.complete();
          }
        }
        final late = [
          for (final words in _words)
            if (words.chatId == chatId &&
                said.any((item) => _isOf(item, words.text, words.at)))
              words,
        ];
        late.forEach(_letGo);
        if (late.isNotEmpty) _tellMoved();
      case TailTurnFinished(:final at):
        _ended[chatId] = at;
        _unstop(chatId);
      default:
    }
  }

  /// Lets go of [words], which its agent's record has.
  void _letGo(HeldWords words) {
    if (!_words.remove(words)) return;
    agents.tellLineGone(words.chatId, _idOf(words));
    if (words.id != null) unawaited(_delete(words));
  }

  Future<void> _delete(HeldWords row) async {
    try {
      await withSession((session) => HeldWords.db.deleteRow(session, row));
    } on Object catch (error) {
      _log('could not let go of chat ${row.chatId}\'s words: $error');
    }
  }

  void _onFleet(FleetEvent event) {
    switch (event.kind) {
      case FleetEventKind.snapshot:
        _inTurn.clear();
        for (final view in event.agents ?? const <AgentView>[]) {
          if (_isInTurn(view)) _goesOn(view.chatId);
        }
      case FleetEventKind.added || FleetEventKind.changed:
        final view = event.agent;
        if (view == null) return;
        if (_isInTurn(view)) {
          _goesOn(view.chatId);
        } else if (_inTurn.remove(view.chatId)) {
          unawaited(_rested(view.chatId));
        }
      default:
    }
  }

  /// Whether [view]'s agent is in a turn: at work, or waiting on your answer
  /// to go on with it.
  static bool _isInTurn(AgentView view) =>
      view.live &&
      (view.status?.state == AgentState.working ||
          view.status?.state == AgentState.blocked);

  /// Chat [chatId]'s agent is in a turn, so it hasn't stopped.
  void _goesOn(int chatId) {
    _inTurn.add(chatId);
    _unstop(chatId);
  }

  /// Chat [chatId]'s agent rests from now, as hc tells: with the disk taking
  /// no writes, and neither its hook nor its record saying how its turn
  /// ended by then, its chat says that it stopped.
  Future<void> _rested(int chatId) async {
    if (disk.stop == null) return;
    final at = _now().toUtc();
    // Its hook's call first, which waits as long for its record.
    await Future<void>.delayed(settle * 2);
    final since = at.subtract(near);
    if (_closed ||
        disk.stop == null ||
        _inTurn.contains(chatId) ||
        (_ended[chatId]?.isAfter(since) ?? false) ||
        _words.any((it) => it.chatId == chatId && it.at.isAfter(since))) {
      return;
    }
    _stopped[chatId] = at;
    disk.lostIn(chatId);
    agents.tellLine(chatId, _stoppedLine(at));
  }

  /// Takes back that chat [chatId]'s agent stopped.
  void _unstop(int chatId) {
    if (_stopped.remove(chatId) == null) return;
    agents.tellLineGone(chatId, _stoppedId);
  }

  void _onDisk() {
    if (disk.stop == null) [..._stopped.keys].forEach(_unstop);
  }

  void _tellMoved() {
    if (!_moves.isClosed) _moves.add(null);
  }

  /// The same in memory and kept, so its line is told again in its place.
  static String _idOf(HeldWords words) =>
      'last:${words.at.millisecondsSinceEpoch}';

  static ChatItem _itemOf(HeldWords words) => ChatItem(
    id: _idOf(words),
    kind: ChatItemKind.assistantText,
    text: words.text,
    truncated: false,
    running: false,
    queued: false,
    fromMemory: words.id == null ? true : null,
    at: words.at,
  );

  static const _stoppedId = 'disk:stopped';

  ChatItem _stoppedLine(DateTime at) => ChatItem(
    id: _stoppedId,
    kind: ChatItemKind.diskOutage,
    text: diskStopped(full: disk.stop?.full ?? false),
    truncated: false,
    running: false,
    queued: false,
    disk: DiskTrouble(
      kind: (disk.stop?.full ?? false)
          ? DiskTroubleKind.full
          : DiskTroubleKind.refuses,
      since: disk.stop?.since,
    ),
    at: at,
  );
}
