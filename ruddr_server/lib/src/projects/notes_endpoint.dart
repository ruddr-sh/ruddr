import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;

/// Your notes on a project (SPEC §19; shell.md, Notes stay plain): a title
/// and some text; and the flags its agents left, each a note naming its
/// chat (S150; flags.md). Errors are [AgentException]s.
class NotesEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// Project [projectId]'s notes, the last updated first.
  Future<List<NoteView>> list(Session session, int projectId) =>
      RuddrServices.projects.notes(projectId);

  /// Saves [note], new or over the one with its id, a UUID v4 the app made;
  /// the last save wins. A note deleted since is refused as `gone`. Its
  /// new [images] go with it (L114), one for each empty id it names, as a
  /// message's do (S72); an app built before L114 calls without them. The
  /// skills and files you picked in it are kept as [NoteView.chips], which
  /// the message it's sent to an agent in takes (S757).
  /// Saved, it empties the [box] it was written in (S748; `drafts.set`).
  Future<NoteView> save(
    Session session,
    NoteView note, {
    List<ChatImage>? images,
    DraftPlace? box,
  }) => RuddrServices.sentFrom(
    box,
    null,
    () => RuddrServices.projects.save(note, images: images ?? const []),
  );

  /// Deletes note [id]; its id is never used again. A flag's goes out of
  /// its chat's state too (S150).
  Future<void> delete(Session session, String id) =>
      RuddrServices.projects.delete(id);

  /// Moves note [id] to project [projectId] (S501), as it stands: its id,
  /// title, words, pictures, author and time kept. `projects.watch` tells
  /// both projects, with their notes' counts and when a note last moved in
  /// or out of each (`notesMovedAt`). A move to the project it's
  /// in already answers with the note, so a move sent again moves it once.
  /// `notFound` for no such note or project; `gone` for a note deleted.
  Future<NoteView> move(Session session, String id, int projectId) =>
      RuddrServices.projects.move(id, projectId);

  /// Opens project [projectId]'s flags' fold (S150; flags.md): the flags
  /// filed until now count as seen, on every device, and `projects.watch`
  /// tells the project with its `flagsSeenAt`. Never moved back.
  Future<void> openFlags(Session session, int projectId) =>
      RuddrServices.projects.openFlags(projectId);

  /// Post as an issue (S150; github.md, What Post sends): posts [title] and
  /// [body] as a new issue of note [noteId]'s project's repository on
  /// GitHub, as your gh login, then deletes the note, a flag's out of its
  /// chat's state too. Returns the issue's number and page. A project with
  /// no repository on GitHub is refused as `invalid`, and GitHub's refusal
  /// is `failed`, the note kept. With [sendId], the app's id for it, it's
  /// posted once (S714): a call of an id that made its issue is answered
  /// with that one, its note gone, and posts nothing; an app built before
  /// S714 calls without. An agent's process is refused (§20, Only the app
  /// speaks for you).
  Future<PostedIssue> postIssue(
    Session session,
    String noteId,
    String title,
    String body, {
    String? sendId,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.projects.postIssue(
      noteId,
      title,
      body,
      sendId: sendId,
    );
  });

  /// The bytes of note [noteId]'s image [imageId], as its `images` names
  /// it (L114): from the note's own folder, since a note has no chat for
  /// `chat.image` to read it from; `notFound` for one that isn't there.
  Future<ByteData> image(Session session, String noteId, String imageId) =>
      RuddrServices.projects.image(noteId, imageId);
}
