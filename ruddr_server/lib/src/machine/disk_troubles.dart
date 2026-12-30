import 'dart:async';

import 'package:ruddr_client/disk_words.dart' as words;

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../calls/fcm_sender.dart' show PushData, PushWords;
import '../calls/push_sender.dart';
import '../generated/protocol.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';
import '../transcripts/last_words.dart';
import 'disk_note.dart';
import 'disk_writes.dart';

/// What Ruddr tells of your PC's disk (S749; loading.md, *A disk that takes
/// no writes*): that it takes no writes ([DiskWrites]), full or not, and
/// before that, that the drive your agents' work stands on has [lowAt] left
/// at most ([left]), which is over once their work stands on another (S920).
///
/// - **Every device** has it on the machine's stream ([now]), from memory.
/// - **Your phone is called once** as each begins, whatever's in front
///   elsewhere, and the call leaves as it's over: never once an agent it
///   stopped, whose own call can't be kept. One that couldn't leave, the
///   network away, goes again until it does or it's over (S894;
///   [PushSender]).
/// - **Once it takes writes again** ([_keep]), in one write: when it was,
///   with the chats something was lost in, each of which says so
///   ([linesOf]), and what was held in memory ([LastWords]). Until that
///   write goes through, it isn't over.
/// - **A server that starts before it's over** goes on where the one before
///   it was ([DiskNote]): from the same time, and with no second call but one
///   still owed. Every start tries the disk once, so that one whose database
///   opened only to be read knows it before the disk is back.
final class DiskTroubles {
  DiskTroubles({
    required this.disk,
    required this.lastWords,
    required this.agents,
    required this.withSession,
    this.note,
    this.sender,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {}) {
    disk
      ..over = _keep
      ..driveIsFull = (() => (_left?.bytes ?? lowAt) <= _fullAt);
  }

  final DiskWrites disk;
  final LastWords lastWords;
  final AgentService agents;
  final WithSession withSession;
  final DiskNote? note;

  /// Pushes a call to your phones, and tells it gone, as the calls' does: none
  /// without it.
  final PushSender? sender;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// What a drive has left, at most, to be low, and over which it's low no
  /// more, so that one at the edge calls you once.
  static const lowAt = 10 << 30;
  static const lowOver = 11 << 30;

  /// What a drive has left, at most, for a disk on it that takes no writes to
  /// be full: with WSL's, its own says an error of the drive's, never why.
  static const _fullAt = 64 << 20;

  /// The times it took no writes that a chat lost something in, oldest
  /// first.
  final _outages = <DiskOutage>[];

  /// The time it's low, now; null while it isn't.
  DiskOutage? _low;

  /// What the drive your agents' work stands on, [_drive], has left, as last
  /// read; null for one not read yet.
  ({int bytes, String? drive, bool growsHere})? _left;
  String? _drive;

  /// What your phone is called for now: the stop, else what it's low on; null
  /// for neither, as once a stop that came while it's low is over.
  _DiskCall? _call;

  /// Whether [start] read what was kept.
  var _read = false;

  var _calls = Future<void>.value();
  final _subscriptions = <StreamSubscription<void>>[];
  var _closed = false;

  /// Each change of [now].
  Stream<void> get moves => _moves.stream;
  final _moves = TellsInOrder<void>();

  /// What's wrong with it now; null while nothing is.
  DiskTrouble? get now {
    final stop = disk.stop;
    final left = _left;
    if (stop == null && (_low == null || left == null)) return null;
    return DiskTrouble(
      kind: stop == null
          ? DiskTroubleKind.low
          : stop.full
          ? DiskTroubleKind.full
          : DiskTroubleKind.refuses,
      since: stop?.since ?? _low!.since,
      drive: left?.drive,
      left: left?.bytes,
      growsHere: left?.growsHere,
    );
  }

  /// Reads the times before, and takes up what the server before this one
  /// was in: [disk] tries it, and says whether it's over.
  Future<void> start() async {
    _subscriptions
      ..add(disk.moves.listen((_) => _onDisk()))
      ..add(lastWords.moves.listen((_) => _note()));
    final rows = await withSession((session) => DiskOutage.db.find(session));
    for (final row in rows..sort((a, b) => a.since.compareTo(b.since))) {
      if (row.kind != DiskTroubleKind.low) {
        _outages.add(row);
      } else if (row.until == null) {
        _low = row;
        // Unless the disk took no writes meanwhile, which says more.
        _call ??= _lowCallOf(row);
      }
    }
    var tries = true;
    if (await note?.read() case final before? when !_closed) {
      if (_stopIn(before) case final stop?) {
        tries = false;
        // Your phone was called already, unless it's owed still.
        _callOver();
        _call = _stopCallOf(
          stop,
          reached: _ints(before['reached']),
          owed: before['owed'] == true,
        );
        disk.takeUp(stop);
        lastWords.hold([
          for (final held in before['words'] as List? ?? const [])
            if (held case {
              'chatId': final int chatId,
              'text': final String text,
              'at': final int at,
            })
              HeldWords(chatId: chatId, text: text, at: _time(at)),
        ]);
      }
    }
    _read = true;
    // One kept before S920 names no drive, and your agents' work may stand on
    // another by now: it's over, and the first reading decides anew.
    if (_low case final low? when low.drive == null) _end();
    // What came before the server had this.
    if (disk.stop != null) _onDisk();
    _weigh();
    if (tries) unawaited(disk.look());
  }

  /// Once each call begun so far, or told gone, is, and what's noted.
  Future<void> get settled async {
    await _calls;
    await note?.settled;
  }

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await settled;
    await _moves.close();
  }

  /// Takes what the drive your agents' work stands on has left, [bytes], as
  /// the machine's reading has it, by its name, [drive], and whether WSL's
  /// disk grows on it. Null [bytes], for one that couldn't be read, leaves
  /// what that drive had left as last read.
  void left(int? bytes, {String? drive, bool growsHere = false}) {
    final was = now;
    if (drive != _drive) _left = null;
    _drive = drive;
    if (bytes != null) {
      _left = (bytes: bytes, drive: drive, growsHere: growsHere);
    }
    _weigh();
    if (was?.kind != now?.kind ||
        was?.since != now?.since ||
        _saidLeft(was) != _saidLeft(now)) {
      _tell();
    }
  }

  /// Whether what the drive has left makes it low, or low no more, as it is
  /// once your agents' work stands on another drive (S920): never while the
  /// disk takes no writes, which says more.
  void _weigh() {
    if (!_read || disk.stop != null) return;
    if ((_low, _drive) case (
      final low?,
      final drive?,
    ) when low.drive != drive) {
      _end();
    }
    final left = _left;
    if (left == null) return;
    if (_low == null && left.bytes <= lowAt) {
      _begin();
    } else if (_low != null && left.bytes > lowOver) {
      _end();
    } else if (_low != null) {
      _takeUp();
    }
  }

  /// What [trouble] says is left, which moves by whole gigabytes alone.
  static int? _saidLeft(DiskTrouble? trouble) => switch (trouble?.left) {
    final left? when trouble!.kind == DiskTroubleKind.low => words.gigabytesOf(
      left,
    ),
    _ => null,
  };

  /// It's low from now: kept at once, as the disk takes it, so that a
  /// restart calls you no second time.
  void _begin() {
    final left = _left!;
    final low = _low = DiskOutage(
      kind: DiskTroubleKind.low,
      since: _now().toUtc(),
      chatIds: [],
      drive: left.drive,
    );
    final call = _call = _lowCallOf(low)..went = true;
    _inTurn('keep that the disk is low', () async {
      final kept = await withSession(
        (session) => DiskOutage.db.insertRow(session, low),
      );
      low.id = kept.id;
      await _push(call);
    });
  }

  void _end() {
    final low = _low!..until = _now().toUtc();
    _low = null;
    _callOver();
    _inTurn('keep that the disk has room', () async {
      low.pushedTo = null;
      await _update(low);
    });
  }

  Future<void> _update(DiskOutage row) async {
    if (row.id == null) return;
    await withSession((session) => DiskOutage.db.updateRow(session, row));
  }

  void _onDisk() {
    final stop = disk.stop;
    if (stop == null) {
      _callOver();
      unawaited(note?.clear());
      _weigh();
    } else {
      if (_call?.since != stop.since) {
        // What it had left says nothing more.
        _callOver();
        _call = _stopCallOf(stop);
      }
      _note();
      _takeUp();
    }
    _tell();
  }

  /// Keeps when it took no writes, [stop], over at [until], and what was
  /// held in memory, in one write; then shows both.
  Future<void> _keep(DiskStop stop, DateTime until) async {
    final held = lastWords.inMemory;
    final (row, kept) = await withSession(
      (session) => session.db.transaction((transaction) async {
        final row = await DiskOutage.db.insertRow(
          session,
          DiskOutage(
            kind: stop.full ? DiskTroubleKind.full : DiskTroubleKind.refuses,
            since: stop.since,
            until: until,
            chatIds: [...stop.lostIn],
          ),
          transaction: transaction,
        );
        final kept = <HeldWords, HeldWords>{};
        for (final words in held) {
          // A chat deleted meanwhile takes its words with it.
          if (agents.chat(words.chatId) == null) continue;
          kept[words] = await HeldWords.db.insertRow(
            session,
            words,
            transaction: transaction,
          );
        }
        return (row, kept);
      }),
    );
    _outages.add(row);
    lastWords.keep(kept);
    for (final chatId in row.chatIds) {
      agents.tellLine(chatId, _lineOf(row));
    }
  }

  /// Chat [chatId]'s lines of the times something was lost in it.
  List<ChatItem> linesOf(int chatId) => [
    for (final row in _outages)
      if (row.chatIds.contains(chatId)) _lineOf(row),
  ];

  static ChatItem _lineOf(DiskOutage row) => ChatItem(
    id: 'disk:${row.id}',
    kind: ChatItemKind.diskOutage,
    truncated: false,
    running: false,
    queued: false,
    disk: DiskTrouble(kind: row.kind, since: row.since, until: row.until),
    at: row.until!,
  );

  /// The call of [low], in the words of what's left as it goes. Its row says
  /// whom it reached, once it left: nothing for one owed still.
  _DiskCall _lowCallOf(DiskOutage low) => _DiskCall(
    low.since,
    words: () {
      final left = _left!;
      return (
        heading: words.diskHeading(
          words.DiskTroubleKind.low,
          drive: left.drive,
          left: left.bytes,
        ),
        title: words.diskMeaning(
          words.DiskTroubleKind.low,
          growsHere: left.growsHere,
        ),
      );
    },
    keep: (call) {
      low.pushedTo = call.owed && call.reached.isEmpty
          ? null
          : [...call.reached];
      return _update(low);
    },
    reached: low.pushedTo ?? const [],
    owed: low.pushedTo == null,
  );

  /// The call of [stop], whose note says whom it [reached] and whether it's
  /// [owed] still.
  _DiskCall _stopCallOf(
    DiskStop stop, {
    List<int> reached = const [],
    bool owed = true,
  }) => _DiskCall(
    stop.since,
    words: () {
      final kind = stop.full
          ? words.DiskTroubleKind.full
          : words.DiskTroubleKind.refuses;
      return (
        heading: words.diskHeading(kind),
        title: words.diskMeaning(kind),
      );
    },
    keep: (_) async => _note(),
    reached: reached,
    owed: owed,
  );

  /// Sends what your phone is called for, where it's owed and didn't go since
  /// the server started.
  void _takeUp() {
    final call = _call;
    if (call == null || !call.owed || call.went) return;
    call.went = true;
    _inTurn('call your phone of the disk', () => _push(call));
  }

  /// Pushes [call], in its turn, unless it's over: again where it couldn't
  /// leave, with what it says by then, to those it didn't reach.
  Future<void> _push(_DiskCall call) async {
    final sender = this.sender;
    if (sender == null || !identical(call, _call)) return;
    final (:reached, :owed) = await sender.push(
      _callIdOf(call.since),
      _data,
      call.words(),
      but: {...call.reached},
      again: () async {
        if (_closed || !identical(call, _call)) return false;
        _inTurn('call your phone of the disk again', () => _push(call));
        return true;
      },
    );
    call.reached.addAll(reached);
    call.owed = owed;
    // Over meanwhile, its gone comes next.
    if (identical(call, _call)) await call.keep(call);
  }

  /// What your phone is called for is over, or gives way to what says more: the
  /// call goes from the devices it reached.
  void _callOver() {
    final call = _call;
    _call = null;
    if (call == null) return;
    _inTurn('tell the call of the disk gone', () async {
      if (call.reached.isEmpty) return;
      await sender?.gone(_callIdOf(call.since), _data, [...call.reached]);
    });
  }

  /// A call of the disk's by the second it began, below zero, as no call's
  /// row is.
  static int _callIdOf(DateTime since) =>
      -(since.millisecondsSinceEpoch ~/ 1000);

  static const PushData _data = (
    type: CallType.disk,
    chatId: null,
    decisionId: null,
    approvalId: null,
    threadId: null,
  );

  /// Runs [step] after those before it, logging what it could not [what].
  void _inTurn(String what, Future<void> Function() step) {
    _calls = _calls.then((_) async {
      try {
        await step();
      } on Object catch (error) {
        _log('could not $what: $error');
      }
    });
  }

  /// Notes what a server that starts before it's over goes on from.
  void _note() {
    if (disk.stop == null) return;
    unawaited(
      note?.write(() {
        final stop = disk.stop;
        return {
          'since': stop?.since.millisecondsSinceEpoch,
          'full': stop?.full,
          'lostIn': [...?stop?.lostIn],
          'reached': [...?_call?.reached],
          'owed': _call?.owed,
          'words': [
            for (final words in lastWords.inMemory)
              {
                'chatId': words.chatId,
                'text': words.text,
                'at': words.at.millisecondsSinceEpoch,
              },
          ],
        };
      }),
    );
  }

  static DiskStop? _stopIn(Map<String, Object?> note) => switch (note) {
    {'since': final int since, 'full': final bool full} => DiskStop(
      _time(since),
      full: full,
      lostIn: _ints(note['lostIn']),
    ),
    _ => null,
  };

  static List<int> _ints(Object? list) => [
    if (list is List) ...list.whereType<int>(),
  ];

  static DateTime _time(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  void _tell() {
    if (!_moves.isClosed) _moves.add(null);
  }
}

/// What your phone is called for, of the disk: from when, and whom it reached.
final class _DiskCall {
  _DiskCall(
    this.since, {
    required this.words,
    required this.keep,
    required List<int> reached,
    required this.owed,
  }) : reached = {...reached};

  final DateTime since;

  /// What it says, as it goes.
  final PushWords Function() words;

  /// Keeps whom it reached and whether it's owed, for the next start.
  final Future<void> Function(_DiskCall call) keep;

  /// The devices it reached, by id.
  final Set<int> reached;

  /// Whether it couldn't leave for one of your phones yet.
  bool owed;

  /// Whether it went anywhere since the server started.
  var went = false;
}
