import 'dart:async';

import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

/// The rows' reads a chat list keeps, kept in [kept] as the server keeps
/// them, each keep asked while [hold] holds waiting until [letGo], as a
/// loaded machine is slow to keep one (S461; mechanics only).
final class HeldRowReads implements RowReads {
  HeldRowReads(this.kept);

  /// Where the reads are kept once let go.
  final RowReads kept;

  Completer<void>? _held;
  var _asked = 0;
  final _going = <Future<void>>[];

  /// How many keeps the list asked for.
  int get asked => _asked;

  /// Done once each keep the list set going by now is kept, asking for
  /// none: the list asks for one on its keeps' next turn, which an event
  /// loop's turn lets come first.
  Future<void> settled() async {
    await Future<void>.delayed(Duration.zero);
    await Future.wait([..._going]);
  }

  /// Holds each keep asked for from now until [letGo].
  void hold() => _held ??= Completer<void>();

  /// Lets each keep held go, and those asked for after at once.
  void letGo() {
    _held?.complete();
    _held = null;
  }

  @override
  Future<List<ChatRowRead>> load() => kept.load();

  @override
  Future<void> keep(List<ChatRowRead> reads) {
    _asked++;
    final held = _held?.future;
    final going = () async {
      await held;
      await kept.keep(reads);
    }();
    _going.add(going);
    return going;
  }
}
