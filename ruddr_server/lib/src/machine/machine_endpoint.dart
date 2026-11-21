import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The machine and each vendor's remaining (SPEC §23), for the status bar
/// and the Machine and Providers panels.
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

  /// Reads each vendor's account now, as Providers opens (S145): what it
  /// reads comes through [watch]. Returns once both are read or failed.
  Future<void> readProviders(Session session) =>
      RuddrServices.machine.readProviders();

  /// Reset now (S145; machine.md, Providers): has Codex use one of its
  /// account's resets, for the owner alone, then reads the account again,
  /// as [watch] then tells.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process,
  /// `invalid` when the account holds no reset or has no window to reset,
  /// so none was used, and `unavailable` when Codex's app server fails.
  Future<void> resetCodex(Session session) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.machine.resetCodex();
      });
}
