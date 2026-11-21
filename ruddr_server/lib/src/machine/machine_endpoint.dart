import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The machine and each vendor's remaining (SPEC §23), for the status bar
/// and the Machine panel.
class MachineEndpoint extends Endpoint {
  /// The whole machine now, then at each change: Windows' CPU, RAM and C:,
  /// WSL's use, who holds the memory and the CPU (S143), the machine's
  /// head, and each vendor's windows.
  Stream<MachineEvent> watch(Session session) => RuddrServices.machine.watch();

  /// Where the disk goes, by project (S144): the last reading, first, with
  /// a walk at once when there's none or it's over ten minutes old, as
  /// when Disk opens; then each new reading.
  Stream<DiskEvent> watchDisk(Session session) => RuddrServices.disk.watch();

  /// Measures the disk now, as ↻ asks: the reading comes on [watchDisk].
  Future<void> measureDisk(Session session) async {
    unawaited(RuddrServices.disk.measure());
  }
}
