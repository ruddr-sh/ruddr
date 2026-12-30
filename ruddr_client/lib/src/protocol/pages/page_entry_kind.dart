/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// What an entry of a page's thread is (decisions.md, A page in the app).
enum PageEntryKind implements _isc.SerializableModel {
  /// Your note on an element of the page, which starts its own thread.
  note,

  /// Your words in a note's thread, after its note: one in a resolved
  /// note opens it again.
  write,

  /// Its agent's answer in a note's thread (`ruddr note reply`).
  reply,

  /// Its agent's resolve of a note with no change (`ruddr note resolve`),
  /// or yours from its card's head in the app (L117), marked `yours`.
  resolve,

  /// A version its agent published (`ruddr page publish`), which
  /// resolves the notes it answers.
  version,

  /// Your read of a note's replies (pages.read), once the app showed its
  /// card whole: the replies in its thread up to it are no longer unread.
  read,

  /// Your delete of a note or a write of yours while it waits to be sent
  /// (S81): it never reaches its agent, and a note's writes go with it.
  delete,

  /// Your Send notes, or the switch to at once, that sent the notes and
  /// writes that waited (S81), up to `upTo`: their lines come into the chat
  /// at its time.
  send,

  /// Its agent's drop of the page (`ruddr page drop`, S83), naming the
  /// open questions it withdrew: the page left its chat's pages, and its
  /// line comes into the chat at its time.
  drop,

  /// Its agent's `ruddr page open` of the page it dropped (S83): the page
  /// is back on that chat's pages, moved there from another chat as an
  /// open does, its withdrawn questions still withdrawn; its line comes
  /// into the chat at its time.
  back,

  /// An open of the page by another chat's agent, which moved it there
  /// (S114), naming the chat it left and the one it came to: its line
  /// comes into both, in the one it came to on the page's card, in the one
  /// it left where its card stood.
  move,

  /// A review's new head (S115): its line comes into the chat as
  /// `Commit <sha> <subject>`, its `address` the commit and its `text` the
  /// subject.
  commit,

  /// A folder that joined a chat's review (S130): its line comes into
  /// the chat as `Folder <name> · <branch>`, its `text` the folder's
  /// name and branch.
  folder,

  /// A finding of a unit's reviewer on a line of its patch (S131), in
  /// its team's review: its file and lines in `path`, carrying the
  /// unit's name, at its round's commit, `address`; its words in `text`,
  /// by its reviewer, `by`, in its `round`. Its thread is the reviewer's,
  /// read-only to you, resolved once a later round's findings come or
  /// the unit passes.
  finding,

  /// Your edit of a note or a write of yours while it waits to be sent
  /// (S136), in its note's thread: its words and images, in place of the
  /// ones it had. Its agent gets it as edited, never its earlier words.
  edit,

  /// A draft for GitHub in a review's thread (S258; review.md, Round 2:
  /// "Draft comment asks the agent for your reply, which stands in the
  /// thread, Draft, yours to edit or discard"): its agent's, asked with
  /// Draft comment (`ruddr note draft`), or your edit of it, marked
  /// `yours`. The latest in a thread is its draft, until a discard or
  /// Post review takes it. Nothing reaches GitHub until Post review.
  draft,

  /// Your discard of a thread's draft (S258): it never reaches GitHub.
  discard,

  /// Post review sent a thread's draft (S258): what GitHub made of it in
  /// `github`, a reply's own id, or for a comment on lines or your
  /// summary, the id of the review it went in; its page in `url`.
  posted,

  /// A review's close (S291; review.md, A PR's review closes with its
  /// PR): its PR merged or closed, as gh's read found it, its URL in
  /// `url`, or its agent closed it (`ruddr review close`), with none; how
  /// in `text`, `merged` or `closed`. Its line comes into the chat at its
  /// time, as `#191 merged: its review closed`. With none of your notes
  /// on the review, its page was dropped too.
  close,

  /// Its agent's own note on a review's lines, or on the review itself
  /// (S333; `ruddr note open`), as yours are: its file and lines in
  /// `path` at the commit `address` names, those lines' text there in
  /// `element`, or `review` for the review itself; its Markdown in
  /// `text`. It starts its own thread, which you answer as your note's,
  /// your words going to its agent as they do there, and its agent
  /// answers with `ruddr note reply`. It stays open until a resolve, its
  /// agent's or yours, and your words after that open it again.
  agentNote,

  /// Your opening again of a thread you had resolved (S1006), as you open
  /// GitHub's thread again on GitHub (`reviews.resolveThread`): your words in
  /// it, or its agent's, stand open as before its resolve. Nobody is told.
  reopen,
  unknown;

  static PageEntryKind fromJson(String name) {
    switch (name) {
      case 'note':
        return PageEntryKind.note;
      case 'write':
        return PageEntryKind.write;
      case 'reply':
        return PageEntryKind.reply;
      case 'resolve':
        return PageEntryKind.resolve;
      case 'version':
        return PageEntryKind.version;
      case 'read':
        return PageEntryKind.read;
      case 'delete':
        return PageEntryKind.delete;
      case 'send':
        return PageEntryKind.send;
      case 'drop':
        return PageEntryKind.drop;
      case 'back':
        return PageEntryKind.back;
      case 'move':
        return PageEntryKind.move;
      case 'commit':
        return PageEntryKind.commit;
      case 'folder':
        return PageEntryKind.folder;
      case 'finding':
        return PageEntryKind.finding;
      case 'edit':
        return PageEntryKind.edit;
      case 'draft':
        return PageEntryKind.draft;
      case 'discard':
        return PageEntryKind.discard;
      case 'posted':
        return PageEntryKind.posted;
      case 'close':
        return PageEntryKind.close;
      case 'agentNote':
        return PageEntryKind.agentNote;
      case 'reopen':
        return PageEntryKind.reopen;
      case 'unknown':
        return PageEntryKind.unknown;
      default:
        return PageEntryKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
