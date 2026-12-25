import 'package:ruddr_server/src/machine/late_start.dart';

import '../../transcripts/support/fixtures.dart' show scratchFolder;
import 'fake_clock.dart';

/// A PC's boots, as a server on it reads and keeps them ([LateStart]), its
/// record in a scratch folder: each server started on it has [start], and
/// [restarted] is the PC's restart (mechanics only).
final class Boots {
  Boots._(this._record, this._clock) : _at = _clock.now();

  final String _record;
  final FakeClock _clock;

  /// Which of its boots it's in, from 1 on.
  int get boot => _boot;
  var _boot = 1;
  DateTime _at;

  /// The late start of the server that started last.
  LateStart get running => _running;
  late LateStart _running;

  static Future<Boots> on(FakeClock clock) async =>
      Boots._('${(await scratchFolder()).path}/boot', clock);

  /// The PC restarted at [at], nothing on it started again yet.
  void restarted({required DateTime at}) {
    _boot++;
    _at = at;
  }

  /// The late start of a server that starts now, which waits for nothing,
  /// as one in WSL.
  LateStart start() => _running = LateStart(
    waits: false,
    boot: () async => (id: 'boot-$_boot', uptime: _clock.now().difference(_at)),
    record: _record,
    now: _clock.now,
  );
}
