import 'dart:async';
import 'dart:isolate';

/// What makes a read off the server's one loop ([ReadsAside.run]).
typedef ReadAside = Future<R> Function<R>(FutureOr<R> Function() read);

/// [read] made on the loop itself, where nothing reads aside.
Future<R> readOnLoop<R>(FutureOr<R> Function() read) async => read();

/// The reads you wait for that must be made as you ask, as a page of a
/// chat's history or a page's picture (S808): each is made whole in an
/// isolate kept for them, and comes back through the server's busy loop
/// once, where a file read on the loop comes back at its open, its length,
/// each part of it and its close, and what's parsed holds the loop.
///
/// Apart from the long reads of a transcript, which wait for one another two
/// at a time (readApart): none of these waits behind a gigabyte. The isolate
/// starts with the first and ends with [close], as [IsolateReads]' does,
/// whose asks share one reading and may get none: here each has its own
/// answer, or its own error.
final class ReadsAside {
  ReadsAside({void Function(String message)? log}) : _log = log ?? ((_) {});

  final void Function(String message) _log;

  /// The reads asked and not answered, by their numbers.
  final _asked = <int, _Asked>{};
  var _last = 0;

  Isolate? _isolate;

  /// Where it answers, and, once it's up, where it takes its reads.
  ReceivePort? _from;
  SendPort? _to;
  var _closed = false;

  /// What [read] gives, made aside: a function that holds nothing but what
  /// it reads with, which goes there as a copy, as its answer comes back.
  ///
  /// Throws what [read] throws; [ArgumentError] when it holds what can't go
  /// there, as an open file; [StateError] once [close]d, or when what makes
  /// them ended in the middle of it.
  /// What it gives is the server's alone once it's here: the isolate keeps
  /// none of it.
  Future<R> run<R>(FutureOr<R> Function() read) async {
    if (_closed) throw StateError('no more is read');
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

  Future<void> close() async {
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
      each.answer.completeError(StateError('what read it ended: $why'));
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
