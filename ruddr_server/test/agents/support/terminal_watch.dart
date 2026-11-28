import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';

/// An app watching a live terminal (S142): what the stream [open] makes
/// for it brought, as it came, and what it told the server it drew, in the
/// stream [open] is given, as an app from before S228 tells it. It tells
/// nothing it drew until [draw]. Cancel it when done; a test's teardown
/// does.
final class TerminalWatch {
  TerminalWatch(Stream<TerminalEvent> Function(Stream<int> drawn) open) {
    _listen(
      open(
        _tells.stream
            .where((told) => told.kind == TerminalViewKind.drawn)
            .map((told) => told.drawn!),
      ),
    );
  }

  /// An app's view watching a live terminal that tells its size (S228), in
  /// the stream [open] is given, as it tells what it drew: none until
  /// [size].
  TerminalWatch.sized(
    Stream<TerminalEvent> Function(Stream<TerminalView> view) open,
  ) {
    _listen(open(_tells.stream));
  }

  void _listen(Stream<TerminalEvent> stream) {
    _subscription = stream.listen(
      events.add,
      onError: (Object error) => _error = error,
      onDone: () => _ended.complete(_error),
    );
  }

  late final StreamSubscription<TerminalEvent> _subscription;
  final _tells = StreamController<TerminalView>();
  final _ended = Completer<Object?>();
  Object? _error;

  /// What the stream brought, in order.
  final events = <TerminalEvent>[];

  /// Done when the stream ends: with the error it ended with, or null.
  Future<Object?> get ended => _ended.future;

  /// Its output events, in order.
  List<TerminalEvent> get outputs => [
    for (final event in events)
      if (event.kind == TerminalEventKind.output) event,
  ];

  /// Each output's bytes, in order.
  List<List<int>> get bytes => [
    for (final output in outputs)
      output.bytes!.buffer.asUint8List(
        output.bytes!.offsetInBytes,
        output.bytes!.lengthInBytes,
      ),
  ];

  /// The output so far as text.
  String get text =>
      utf8.decode([for (final part in bytes) ...part], allowMalformed: true);

  /// Tells the server it drew every output it got so far.
  void draw() => _tells.add(
    TerminalView(
      kind: TerminalViewKind.drawn,
      drawn: bytes.fold<int>(0, (all, part) => all + part.length),
    ),
  );

  /// Tells the server the view is [cols] × [rows] cells.
  void size(int cols, int rows) => _tells.add(
    TerminalView(kind: TerminalViewKind.size, cols: cols, rows: rows),
  );

  /// Types [bytes] into the terminal, as the view that holds the keys
  /// (terminal/p2 A): a key press or a paste, as a terminal sends it.
  void type(List<int> bytes) => _tells.add(
    TerminalView(
      kind: TerminalViewKind.input,
      bytes: ByteData.sublistView(Uint8List.fromList(bytes)),
    ),
  );

  /// Its size events' sizes, in order.
  List<(int, int)> get sizes => [
    for (final event in events)
      if (event.kind == TerminalEventKind.size) (event.cols!, event.rows!),
  ];

  /// Waits until the output holds [wanted].
  Future<void> untilOutputHas(String wanted) =>
      until(() => text.contains(wanted), what: '"$wanted" in the output');

  /// Closes the view: cancels the stream, done once the server let go.
  Future<void> close() async {
    await _subscription.cancel();
    // Never waited for: a stream that failed before it listened to what
    // the app drew never takes its end.
    unawaited(_tells.close());
  }
}
