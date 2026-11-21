import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';

/// An app watching a live terminal (S142): what the stream [open] makes
/// for it brought, as it came, and what it told the server it drew, in the
/// stream [open] is given. It tells nothing it drew until [draw]. Cancel
/// it when done; a test's teardown does.
final class TerminalWatch {
  TerminalWatch(Stream<TerminalEvent> Function(Stream<int> drawn) open) {
    _subscription = open(_drawn.stream).listen(
      events.add,
      onError: (Object error) => _error = error,
      onDone: () => _ended.complete(_error),
    );
  }

  late final StreamSubscription<TerminalEvent> _subscription;
  final _drawn = StreamController<int>();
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
  void draw() => _drawn.add(bytes.fold(0, (all, part) => all + part.length));

  /// Waits until the output holds [wanted].
  Future<void> untilOutputHas(String wanted) =>
      until(() => text.contains(wanted), what: '"$wanted" in the output');

  /// Closes the view: cancels the stream, done once the server let go.
  Future<void> close() async {
    await _subscription.cancel();
    // Never waited for: a stream that failed before it listened to what
    // the app drew never takes its end.
    unawaited(_drawn.close());
  }
}
