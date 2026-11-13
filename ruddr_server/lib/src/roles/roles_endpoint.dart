import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The roles a new chat can start in, for New chat's role chip (SPEC §19).
class RolesEndpoint extends Endpoint {
  /// Every role in the server's roles/ folder, by name, read now, each
  /// model by its name as a chat's card shows it (S98; ModelLists.nameOf).
  Future<List<AgentRole>> list(Session session) async => [
    for (final role in await RuddrServices.roles.list())
      RuddrServices.models.named(role),
  ];
}
