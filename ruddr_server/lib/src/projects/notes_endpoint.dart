import 'dart:typed_data';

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
  /// the last save wins. A note deleted since is refused as `gone`. Its
  /// new [images] go with it (L114), one for each empty id it names, as a
  /// message's do (S72); an app built before L114 calls without them.
  Future<NoteView> save(
    Session session,
    NoteView note, {
    List<ChatImage>? images,
  }) => RuddrServices.projects.save(note, images: images ?? const []);

  /// Deletes note [id]; its id is never used again.
  Future<void> delete(Session session, String id) =>
      RuddrServices.projects.delete(id);

  /// The bytes of note [noteId]'s image [imageId], as its `images` names
  /// it (L114): from the note's own folder, since a note has no chat for
  /// `chat.image` to read it from; `notFound` for one that isn't there.
  Future<ByteData> image(Session session, String noteId, String imageId) =>
      RuddrServices.projects.image(noteId, imageId);
}
