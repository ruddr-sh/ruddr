import 'dart:async';
import 'dart:isolate';

import 'machine_holders.dart';
import 'system_reader.dart';

/// What the server asks of this PC's processes, all of them read at once
/// (S726), answered where they're read ([ProcessReads]): what it asks goes
/// there, and what it answers comes back, as plain data.
abstract interface class ProcessAsk<R extends Object> {
  /// What it asks, of [look].
  R answer(ProcessLook look);
}

/// One reading of the processes, which every ask it was made for is
/// answered of.
final class ProcessLook {
  ProcessLook(this.reading, this._reader);

  /// The system as it was read; null where it can't be.
  final SystemReading? reading;

  final ProcessReader _reader;

  /// Who holds what, kept from one of the machine's readings to the next.
  MachineHolders get holders => _reader.holders;

  /// Forgets the machine's readings so far, as after a while with none.
  void startOver() => _reader.holders = MachineHolders();

  /// [SystemReader.fileWatchers], as they are now.
  ({int held, int most})? get fileWatchers => _reader.system.fileWatchers;

  final _variables = <(int, String), String?>{};

  /// [SystemReader.variableOf], read once for all of the reading's asks.
  String? variableOf(int pid, String name) => _variables.putIfAbsent((
    pid,
    name,
  ), () => _reader.system.variableOf(pid, name));
}

/// Where the processes are read: their reader, and what it keeps from one
/// reading to the next.
final class ProcessReader {
  ProcessReader(this.system);

  final SystemReader system;

  MachineHolders holders = MachineHolders();

  /// Reads the processes, once for all of [asks], and answers each.
  Future<List<ProcessAnswer>> read(List<ProcessAsk<Object>> asks) async {
    final look = ProcessLook(await system.read(), this);
    return [
      for (final ask in asks) ProcessAnswer.of(() => ask.answer(look)),
    ];
  }
}

/// What an ask was answered: its [value], or the [error] it met.
final class ProcessAnswer {
  const ProcessAnswer._(this.value, this.error);

  factory ProcessAnswer.of(Object Function() answer) {
    try {
      return ProcessAnswer._(answer(), null);
    } on Object catch (error) {
      return ProcessAnswer._(null, '$error');
    }
  }

  final Object? value;
  final String? error;
}

/// Reads this PC's processes, all of them at once, for whatever needs them:
/// the machine's figures, and what a terminal left running.
abstract interface class ProcessReads {
  /// [ask]'s answer, of a reading made after it was asked; null for none, as
  /// when what reads ended in the middle of it, or once [close]d.
  Future<R?> read<R extends Object>(ProcessAsk<R> ask);

  /// Ends it, and a reading under way with it: each ask not answered yet,
  /// and every one after, gets none.
  void close();
}

/// [ProcessReads] off the server's one loop (S726): a reading opens three
/// small files for each of some 500 processes, one after another, 0.1 to
/// 0.4 s of a busy PC, which each of your calls waited behind. An isolate
/// kept for it reads them and works out what each ask needs; the loop only
/// hands the asks on and takes the answers.
///
/// One reading at a time: what's asked while one is under way shares the
/// next, so forty agents that stop at once cost one reading or two, never
/// forty.
///
/// The isolate starts with the first ask and ends with [close]. One that
/// ends by itself gives none to the asks it had, is said in the log, once
/// for as long as the server runs, and is started again for the next.
final class IsolateReads implements ProcessReads {
  /// Reads by what [system] makes, in the isolate: a function that holds
  /// nothing that can't be sent there.
  IsolateReads(this.system, {void Function(String message)? log})
    : _log = log ?? ((_) {});

  final SystemReader Function() system;
  final void Function(String message) _log;

  /// The asks of the reading under way, and those that wait for the next.
  var _reading = <_Waiting>[];
  var _waiting = <_Waiting>[];

  /// The isolate, once it's started, where it answers and, once it's up,
  /// where it takes its asks.
  Isolate? _isolate;
  ReceivePort? _from;
  SendPort? _to;
  var _closed = false;

  @override
  Future<R?> read<R extends Object>(ProcessAsk<R> ask) async {
    if (_closed) return null;
    final waiting = (ask: ask, answered: Completer<Object?>());
    _waiting.add(waiting);
    _next();
    return await waiting.answered.future as R?;
  }

  @override
  void close() {
    _closed = true;
    _gone();
    final left = [..._reading, ..._waiting];
    _reading = [];
    _waiting = [];
    for (final each in left) {
      each.answered.complete(null);
    }
  }

  /// Hands what waits to the isolate, started first where there's none,
  /// unless a reading is under way.
  void _next() {
    if (_closed || _reading.isNotEmpty || _waiting.isEmpty) return;
    if (_to case final to?) {
      _reading = _waiting;
      _waiting = [];
      to.send([for (final each in _reading) each.ask]);
    } else if (_from == null) {
      unawaited(_start());
    }
  }

  Future<void> _start() async {
    final from = _from = ReceivePort('processes')..listen(_said);
    try {
      final isolate = await Isolate.spawn(
        _serve,
        (to: from.sendPort, system: system),
        onError: from.sendPort,
        onExit: from.sendPort,
        debugName: 'processes',
      );
      if (identical(_from, from)) {
        _isolate = isolate;
      } else {
        // Closed as it started.
        isolate.kill(priority: Isolate.immediate);
      }
    } on Object catch (error) {
      if (identical(_from, from)) _ended('$error');
    }
  }

  /// Takes what the isolate, or its end, says.
  void _said(Object? said) {
    switch (said) {
      case final SendPort to:
        _to = to;
      case final List<ProcessAnswer> answers:
        final asked = _reading;
        _reading = [];
        for (final (index, ProcessAnswer(:value, :error)) in answers.indexed) {
          if (error != null) _sayOnce('could not tell the processes: $error');
          asked[index].answered.complete(value);
        }
      // The error that ended it, before its end.
      case [final Object? error, _]:
        return _ended('$error');
      case null:
        return _ended('it stopped');
    }
    _next();
  }

  /// The isolate ended by itself, for [why]: the asks it had get none, or,
  /// where it never came up, those that wait for it.
  void _ended(String why) {
    _sayOnce(
      'what reads the processes ended, and starts again for the next '
      'reading: $why',
    );
    final cameUp = _to != null;
    _gone();
    final asked = cameUp ? _reading : _waiting;
    if (cameUp) {
      _reading = [];
    } else {
      _waiting = [];
    }
    for (final each in asked) {
      each.answered.complete(null);
    }
    _next();
  }

  void _gone() {
    _isolate?.kill(priority: Isolate.immediate);
    _from?.close();
    _isolate = null;
    _from = null;
    _to = null;
  }

  final _saidBefore = <String>{};

  void _sayOnce(String message) {
    if (_saidBefore.add(message.split(':').first)) _log(message);
  }

  /// The isolate's own: makes one reading for each list of asks it's sent.
  /// It waits on no listing and no file as it reads ([SystemReader.read]),
  /// so it can be ended at any moment.
  static Future<void> _serve(
    ({SendPort to, SystemReader Function() system}) start,
  ) async {
    final reader = ProcessReader(start.system());
    final asks = ReceivePort('what is asked of the processes');
    start.to.send(asks.sendPort);
    await for (final asked in asks) {
      start.to.send(await reader.read(asked as List<ProcessAsk<Object>>));
    }
  }
}

/// An ask [IsolateReads] holds, and its answer, once it comes.
typedef _Waiting = ({ProcessAsk<Object> ask, Completer<Object?> answered});
