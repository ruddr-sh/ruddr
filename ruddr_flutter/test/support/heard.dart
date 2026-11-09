import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// What a stream says, kept in order for the test, with the next thing it
/// says, which a test awaits instead of turns of the event loop.
class Heard<T> {
  /// Listens to [stream] until the test ends.
  Heard(Stream<T> stream) {
    final listening = stream.listen((event) {
      _said.add(event);
      final next = _next;
      _next = null;
      next?.complete(event);
    });
    addTearDown(listening.cancel);
  }

  final _said = <T>[];
  Completer<T>? _next;

  /// Everything it said, in order.
  List<T> get said => List.unmodifiable(_said);

  /// The next thing it says.
  Future<T> get next => (_next ??= Completer<T>()).future;
}
