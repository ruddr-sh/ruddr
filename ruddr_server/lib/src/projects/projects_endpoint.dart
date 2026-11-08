import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The projects (SPEC §19): the rail's Projects view lists them. Errors
/// are [AgentException]s.
class ProjectsEndpoint extends Endpoint {
  /// Every project, in the order they were made, each with its notes'
  /// count.
  Future<List<ProjectView>> list(Session session) =>
      RuddrServices.projects.list();
}
