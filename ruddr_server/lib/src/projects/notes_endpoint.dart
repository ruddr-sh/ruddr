import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// Your notes on a project (SPEC §19; shell.md, Notes stay plain): a title
/// and some text. Errors are [AgentException]s.
class NotesEndpoint extends Endpoint {
  /// Project [projectId]'s notes, the last updated first.
  Future<List<NoteView>> list(Session session, int projectId) =>
      RuddrServices.projects.notes(projectId);

  /// Saves [note], new or over the one with its id, a UUID v4 the app made;
  /// the last save wins. A note deleted since is refused as `gone`.
  Future<NoteView> save(Session session, NoteView note) =>
      RuddrServices.projects.save(note);

  /// Deletes note [id]; its id is never used again.
  Future<void> delete(Session session, String id) =>
      RuddrServices.projects.delete(id);
}
