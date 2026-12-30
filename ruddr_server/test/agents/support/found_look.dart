import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

/// Bring in's look at the sessions no chat holds: what its watch tells first,
/// by repository.
extension FoundLook on FoundAgents {
  Future<List<FoundRepository>> look() async =>
      (await watch().first).repositories!;
}
