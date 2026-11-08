import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The roles a new chat can start in, for New chat's role chip (SPEC §19).
class RolesEndpoint extends Endpoint {
  /// Every role in the server's roles/ folder, by name, read now.
  Future<List<AgentRole>> list(Session session) => RuddrServices.roles.list();
}
