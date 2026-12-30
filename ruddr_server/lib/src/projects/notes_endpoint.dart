import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../chats/box_drafts.dart' show draftTyped;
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

  /// Saves [note] whole, new or over the one with its id, a UUID v4 the app
  /// made, for an app before A608; the last save wins. An app since says only
  /// what changed ([setTitle], [setWords], [addPicture], [takePicture]). A
  /// note deleted since is refused as `gone`. Its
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

  /// Writes note [id]'s [title], and nothing else of it (A608); saved, it
  /// empties the [box] it was written in, as [save] does. A note that isn't
  /// there yet, whose id is a UUID v4 the app made, starts in project
  /// [projectId], which is read for that alone. What a device held while it
  /// couldn't reach the server says how long ago you typed it, [typedAgo], and
  /// over which revision of the note ([NoteView.rev]), [typedOver]: one typed
  /// after it on another device stays (A589). [write] says which of the
  /// device's own writes it is, as `drafts.set` takes it. Returns the note as it
  /// stands; a
  /// note deleted since is refused as `gone`.
  Future<NoteView> setTitle(
    Session session,
    String id,
    int projectId,
    String title, {
    DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    DraftWrite? write,
  }) => RuddrServices.sentFrom(
    box,
    null,
    () => RuddrServices.projects.setTitle(
      id,
      projectId,
      title,
      typed: draftTyped(typedAgo, typedOver, write),
    ),
  );

  /// Writes note [id]'s [words], with none of its pictures' tokens in them, and
  /// the [chips] picked there, where they stand in them, as [setTitle] writes
  /// its title (A608). [places] says where the app shows each of the note's
  /// pictures in them: one it doesn't name stands where it did while the words
  /// before it are the same, else after them all, and one named that the note
  /// no longer has stays out of it.
  Future<NoteView> setWords(
    Session session,
    String id,
    int projectId,
    String words, {
    List<NotePlace>? places,
    List<MessageChip>? chips,
    DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    DraftWrite? write,
  }) => RuddrServices.sentFrom(
    box,
    null,
    () => RuddrServices.projects.setWords(
      id,
      projectId,
      words,
      places: places ?? const [],
      chips: chips ?? const [],
      typed: draftTyped(typedAgo, typedOver, write),
    ),
  );

  /// Puts [image], as a message carries one, in note [id] (A608), [after] the
  /// words that stood before it in its box, or after them all once they
  /// changed; it touches no word. [placement] is the app's id for it: a
  /// picture that's there already, as one that goes again, changes nothing.
  /// A note that isn't there yet starts with it in project [projectId].
  /// Returns the note as it stands; a note deleted since is refused as `gone`.
  Future<NoteView> addPicture(
    Session session,
    String id,
    int projectId,
    String placement,
    ChatImage image, {
    required String after,
    DraftPlace? box,
  }) => RuddrServices.sentFrom(
    box,
    null,
    () => RuddrServices.projects.addPicture(
      id,
      projectId,
      placement,
      image,
      after: after,
    ),
  );

  /// Takes the picture [placement] out of note [id] ([NoteView.placements];
  /// A608); nothing for one that isn't there. Returns the note as it stands; a
  /// note deleted since is refused as `gone`.
  Future<NoteView> takePicture(Session session, String id, String placement) =>
      RuddrServices.projects.takePicture(id, placement);

  /// Deletes note [id]; its id is never used again. A flag's goes out of
  /// its chat's state too (S150).
  Future<void> delete(Session session, String id) =>
      RuddrServices.projects.delete(id);

  /// Moves note [id] to project [projectId] (S501), as it stands: its id,
  /// title, words, pictures, author and time kept. `projects.watch` tells
  /// both projects, with their notes' counts and when that was
  /// (`notesMovedAt`), as it tells a note's own project of each change of it.
  /// A move to the project it's in already answers with the note, so a move
  /// sent again moves it once.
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
  /// chat's state too; one with a picture stays instead, the issue's page
  /// after its words, as GitHub takes none (A618), and so does one the app
  /// says [holdsPictures] that aren't here yet. Returns the issue's number
  /// and page, and whether its note stays. A project with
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
    bool? holdsPictures,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.projects.postIssue(
      noteId,
      title,
      body,
      sendId: sendId,
      holdsPictures: holdsPictures ?? false,
    );
  });

  /// The bytes of note [noteId]'s image [imageId], as its `images` names
  /// it (L114): from the note's own folder, since a note has no chat for
  /// `chat.image` to read it from; `notFound` for one that isn't there.
  Future<ByteData> image(Session session, String noteId, String imageId) =>
      RuddrServices.projects.image(noteId, imageId);
}
