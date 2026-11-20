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
}
