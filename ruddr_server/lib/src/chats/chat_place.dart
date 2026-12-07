import '../generated/protocol.dart';

/// Where a chat's decisions, pages and state are kept (S355; agents.md,
/// *Chats with no project*).
extension ChatPlace on Chat {
  /// Its place: its project's id, or, for a chat in no project, its own id
  /// negated. The topics and codes of a project are its chats' together,
  /// and a chat in no project has its own, which never meet another
  /// chat's or a project's. A row's `projectId` holds it, which no project
  /// matches for a chat in no project, so Projects never lists what such
  /// a chat keeps.
  int get place => projectId ?? -id!;
}

/// Whether [place], as a row's `projectId` holds it, is a project's
/// ([ChatPlace.place]; S355): a chat in no project's is its own, negated,
/// which no project's list or search takes.
bool isProjectPlace(int place) => place > 0;
