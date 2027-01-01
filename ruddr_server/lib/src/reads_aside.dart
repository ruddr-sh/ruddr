import 'dart:async';
import 'dart:isolate';

/// Work on the server's one loop that must be done there, made in parts it
/// never feels (S840): between two of them, [due] lets what waits go first, once
/// the work held the loop for 4 ms.
final class LoopTurns {
  static const _held = Duration(milliseconds: 4);
  final _since = Stopwatch()..start();

  /// The loop's turn, null while the work may go on.
  Future<void>? get due => _since.elapsed < _held
      ? null
      : Future<void>.delayed(Duration.zero, _since.reset);
}

/// What makes a read off the server's one loop ([ReadsAside.run]).
typedef ReadAside = Future<R> Function<R>(FutureOr<R> Function() read);

/// [read] made on the loop itself, where nothing reads aside.
Future<R> readOnLoop<R>(FutureOr<R> Function() read) async => read();

/// A read refused, or let go of midway, as the server stops
/// ([ReadsAside.close]): what it would have read stands as it was, so who asked
/// never takes it for gone, nor makes it anew.
final class ReadsOver extends StateError {
  ReadsOver() : super('no more is read');

  /// Whether the server stops: from then on nothing reads a transcript on,
  /// wherever it's read (S983; stopReadsApart).
  static bool stands = false;
}

/// What [read] gives, by which its caller settles something for good, as whether
/// a message went in; where it fails, what [failed] gives for its error. One the
/// server's stop cut is neither, nor is it none found (S983): its [ReadsOver]
/// goes on, so that nothing is settled by it, and the next start finds the same
/// and reads it again. Whoever takes a failed read for nothing reads it so.
Future<T> readToSettle<T>(
  Future<T> Function() read, {
  required T Function(Object error) failed,
}) async {
  try {
    return await read();
  } on ReadsOver {
    rethrow;
  } on Object catch (error) {
    return failed(error);
  }
}

/// [work], which nobody waits for: a read of it cut as the server stops ends it
/// where it stands ([ReadsOver]; S983), and is told nobody.
void untilReadsOver(Future<void> work) => unawaited(
  work.catchError((Object _) {}, test: (error) => error is ReadsOver),
);

/// [found], what a look through an agent's folders finds there, one after
/// another, until the server stops (S1004): then it ends at its next, with
/// [ReadsOver], as a read does. What it hadn't found by then isn't gone.
Stream<T> untilStop<T>(Stream<T> found) => found.map(
  (each) => ReadsOver.stands ? throw ReadsOver() : each,
);

/// A log of the server's, as it says what couldn't be done.
extension CouldNot on void Function(String message) {
  /// Says that it couldn't [what], as [error] tells: but nothing of a read that
  /// the server's stop ended ([ReadsOver]), as the stop says so of them all,
  /// once (S968).
  void couldNot(String what, Object error) {
    if (error is! ReadsOver) this('could not $what: $error');
  }
}

/// The reads you wait for that must be made as you ask, as a page of a
/// chat's history or a page's picture (S808): each is made whole in an
/// isolate kept for them, and comes back through the server's busy loop
/// once, where a file read on the loop comes back at its open, its length,
/// each part of it and its close, and what's parsed holds the loop.
///
/// Apart from the long reads of a transcript, which wait for one another two
/// at a time (readApart): none of these waits behind a gigabyte. The first
/// isolate starts with the first read, and another only for one that comes
/// while each there has a read in hand, up to [most] (S828): what you open
/// asks for many at once, as a panel of threads a page of each. They end with
/// [close], as [IsolateReads]' does, whose asks share one reading and may get
/// none: here each has its own answer, or its own error.
final class ReadsAside {
  ReadsAside({this.most = 3, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// How many isolates it keeps, at most: each reads on a core of its own,
  /// and the agents need theirs.
  final int most;

  final void Function(String message) _log;
  final _readers = <_Reader>[];
  var _closed = false;

  /// What [read] gives, made aside: a function that holds nothing but what
  /// it reads with, which goes there as a copy, as its answer comes back.
  /// It goes to the isolate with the fewest reads in hand.
  ///
  /// Throws what [read] throws; [ArgumentError] when it holds what can't go
  /// there, as an open file; [ReadsOver] once [close]d, in the middle of it
  /// too; [StateError] when what makes them ended in the middle of it.
  /// What it gives is the server's alone once it's here: the isolate keeps
  /// none of it.
  Future<R> run<R>(FutureOr<R> Function() read) async {
    if (_closed) throw ReadsOver();
    var reader = _readers.isEmpty
        ? null
        : _readers.reduce((a, b) => b.inHand < a.inHand ? b : a);
    if (reader == null || (reader.inHand > 0 && _readers.length < most)) {
      _readers.add(reader = _Reader(_log));
    }
    return reader.run(read);
  }

  Future<void> close() async {
    _closed = true;
    for (final reader in _readers) {
      reader.close();
    }
  }
}

/// One read made in an isolate of its own, which ends with it: what it reads
/// with goes there as a copy taken as it's asked, and what it gives comes back
/// as it is, as `Isolate.run` has it. Unlike that one's, it can be ended midway
/// ([end]), however long it would take (S828).
final class ReadAlone<R> {
  ReadAlone(FutureOr<R> Function() read) {
    _from.listen(_said);
    Isolate.spawn(
      _make,
      (read, _from.sendPort),
      onError: _from.sendPort,
      onExit: _from.sendPort,
      debugName: 'a read apart',
    ).then((isolate) {
      _isolate = isolate;
      // It was ended as it started.
      if (_answer.isCompleted) isolate.kill(priority: Isolate.immediate);
    }, onError: _failed);
  }

  final _from = ReceivePort('a read apart');
  final _answer = Completer<R>();
  Isolate? _isolate;

  /// What the read gives, or throws; [ReadsOver] once it was [end]ed.
  Future<R> get answer => _answer.future;

  /// Ends it where it stands.
  void end() {
    if (_answer.isCompleted) return;
    _failed(ReadsOver(), StackTrace.current);
    _isolate?.kill(priority: Isolate.immediate);
  }

  void _said(Object? said) {
    switch (said) {
      case (final Object? value, null):
        if (_answer.isCompleted) return;
        _from.close();
        _answer.complete(value as R);
      case (_, (final Object error, final StackTrace stack)):
        _failed(error, stack);
      // The error that ended it, then its end.
      case [final Object? error, _]:
        _failed(StateError('what read it ended: $error'), StackTrace.empty);
      case null:
        _failed(StateError('what read it ended'), StackTrace.empty);
    }
  }

  void _failed(Object error, StackTrace stack) {
    if (_answer.isCompleted) return;
    _from.close();
    _answer.completeError(error, stack);
  }

  /// The isolate's own.
  static Future<void> _make(
    (FutureOr<Object?> Function() read, SendPort to) asked,
  ) async {
    final (read, to) = asked;
    final Object? value;
    try {
      value = await read();
    } on Object catch (error, stack) {
      try {
        to.send((null, (error, stack)));
      } on ArgumentError {
        to.send((null, (RemoteError('$error', '$stack'), stack)));
      }
      return;
    }
    Isolate.exit(to, (value, null));
  }
}

/// Those [readUntilStop] makes now.
final _untilStop = <ReadAlone<Object?>>{};

/// What [read] gives, made in an isolate of its own, as [ReadAlone] is: a long
/// one that the server's stop ends where it stands (S983; [endReads]), as a
/// long file's of a review.
///
/// Throws what [read] throws; [ReadsOver] once the server stops, in the middle
/// of it too.
Future<R> readUntilStop<R>(FutureOr<R> Function() read) async {
  if (ReadsOver.stands) throw ReadsOver();
  final alone = ReadAlone(read);
  _untilStop.add(alone);
  try {
    return await alone.answer;
  } finally {
    _untilStop.remove(alone);
  }
}

/// No more is read, as the server stops ([ReadsOver.stands]): what
/// [readUntilStop] reads ends where it stands.
void endReads() {
  ReadsOver.stands = true;
  for (final read in _untilStop) {
    read.end();
  }
}

/// What a read made by [readTelling] is given as it goes: [tell] what it found,
/// and whether it's to stop ([stopped]), which it learns between two waits.
typedef ReadTold<T> = ({void Function(T told) tell, bool Function() stopped});

/// Makes [read] of [ask] in an isolate of its own, which ends with it, for a
/// long one that tells what it finds as it goes: each thing it tells goes to
/// [told], and its end to [over], once, with why, by its kind alone, where it
/// couldn't go on. Returns what stops it: nothing is told after.
///
/// It's asked to stop, never killed as [ReadAlone] is: it closes its file
/// then, which an isolate killed as it reads would leave open. [read] is a
/// function that holds nothing, and [ask] plain data, sent there; [name] is
/// the isolate's.
void Function() readTelling<A, T>(
  FutureOr<void> Function(A ask, ReadTold<T> to) read,
  A ask, {
  required String name,
  required void Function(T told) told,
  required void Function(String? failed) over,
}) {
  final from = ReceivePort(name);
  SendPort? stop;
  var ended = false;
  void end([String? failed]) {
    from.close();
    if (ended) return;
    ended = true;
    over(failed);
  }

  from.listen((said) {
    switch (said) {
      case final SendPort to:
        stop = to;
        if (!ended) return;
        to.send(null);
        from.close();
      case (told: final T each):
        if (!ended) told(each);
      case true:
        end();
      // What it threw, by its kind alone: its words may be a chat's.
      case [final Object? error, _]:
        end('$error'.split('\n').first.split(':').first);
      case _:
        end('it stopped');
    }
  });
  unawaited(
    Isolate.spawn(
      _readTelling<A, T>,
      (read: read, ask: ask, to: from.sendPort),
      onError: from.sendPort,
      onExit: from.sendPort,
      debugName: name,
    ).then<void>((_) {}, onError: (Object error) => end('$error')),
  );
  return () {
    if (ended) return;
    ended = true;
    // Kept open until it can be told, where it isn't up yet.
    if (stop case final stop?) {
      stop.send(null);
      from.close();
    }
  };
}

/// The isolate's own.
Future<void> _readTelling<A, T>(
  ({FutureOr<void> Function(A ask, ReadTold<T> to) read, A ask, SendPort to})
  start,
) async {
  final (:read, :ask, :to) = start;
  final stop = ReceivePort('what stops it');
  var stopped = false;
  stop.listen((_) => stopped = true);
  to.send(stop.sendPort);
  try {
    await read(ask, (
      tell: (each) => to.send((told: each)),
      stopped: () => stopped,
    ));
  } finally {
    stop.close();
  }
  to.send(true);
}

/// One isolate of [ReadsAside]'s: it starts with its first read, and again
/// with the next once it ended.
final class _Reader {
  _Reader(this._log);

  final void Function(String message) _log;

  /// The reads asked and not answered, by their numbers.
  final _asked = <int, _Asked>{};
  var _last = 0;

  Isolate? _isolate;

  /// Where it answers, and, once it's up, where it takes its reads.
  ReceivePort? _from;
  SendPort? _to;
  var _closed = false;

  /// How many reads it was asked and hasn't answered.
  int get inHand => _asked.length;

  /// What [read] gives, made there ([ReadsAside.run]).
  Future<R> run<R>(FutureOr<R> Function() read) async {
    final number = ++_last;
    final asked = _asked[number] = _Asked(read);
    if (_to case final to?) {
      _send(to, number, asked);
    } else if (_from == null) {
      unawaited(_start());
    }
    return await asked.answer.future as R;
  }

  /// Asks for [asked]; one that can't go there fails, and no other does.
  void _send(SendPort to, int number, _Asked asked) {
    try {
      to.send((number, asked.read));
    } on ArgumentError catch (error, stack) {
      _asked.remove(number);
      asked.answer.completeError(error, stack);
    }
  }

  void close() {
    _closed = true;
    _ended('no more is read');
  }

  Future<void> _start() async {
    final from = _from = ReceivePort('reads aside')..listen(_said);
    try {
      final isolate = await Isolate.spawn(
        _serve,
        from.sendPort,
        onError: from.sendPort,
        onExit: from.sendPort,
        debugName: 'reads aside',
      );
      if (identical(_from, from)) {
        _isolate = isolate;
      } else {
        isolate.kill(priority: Isolate.immediate);
      }
    } on Object catch (error) {
      if (identical(_from, from)) _ended('$error');
    }
  }

  void _said(Object? said) {
    switch (said) {
      case final SendPort to:
        _to = to;
        for (final MapEntry(key: number, value: asked)
            in _asked.entries.toList()) {
          _send(to, number, asked);
        }
      case (final int number, final Object? value, null):
        _asked.remove(number)?.answer.complete(value);
      case (final int number, _, (final Object error, final StackTrace stack)):
        _asked.remove(number)?.answer.completeError(error, stack);
      // The error that ended it, before its end; then its end.
      case [final Object? error, _]:
        _ended('$error');
      case null:
        _ended('it stopped');
    }
  }

  /// It ended, for [why]: what was asked of it fails, and the next read
  /// starts it again.
  void _ended(String why) {
    if (!_closed) _log('what reads aside ended: $why');
    _isolate?.kill(priority: Isolate.immediate);
    _from?.close();
    _isolate = null;
    _from = null;
    _to = null;
    final asked = [..._asked.values];
    _asked.clear();
    for (final each in asked) {
      each.answer.completeError(
        _closed ? ReadsOver() : StateError('what read it ended: $why'),
      );
    }
  }

  /// The isolate's own: each read as it's asked, whatever the others wait
  /// for.
  static Future<void> _serve(SendPort to) async {
    final reads = ReceivePort('what is read aside');
    to.send(reads.sendPort);
    await for (final asked in reads) {
      final (number, read) = asked as (int, FutureOr<Object?> Function());
      unawaited(_answer(to, number, read));
    }
  }

  static Future<void> _answer(
    SendPort to,
    int number,
    FutureOr<Object?> Function() read,
  ) async {
    try {
      to.send((number, await read(), null));
    } on Object catch (error, stack) {
      try {
        to.send((number, null, (error, stack)));
      } on Object {
        // An error that can't be sent goes by its words.
        to.send((number, null, (StateError('$error'), stack)));
      }
    }
  }
}

/// A read [ReadsAside] was asked for, and its answer, once it comes.
final class _Asked {
  _Asked(this.read);

  final FutureOr<Object?> Function() read;
  final answer = Completer<Object?>();
}
