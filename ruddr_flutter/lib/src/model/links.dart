import 'package:flutter/foundation.dart';

import 'chat.dart' show ChatId;

// A chat's artifacts and links, as its Pages lists them after its open
// pages (live.md, *The chat's Pages*; S103's chat.links; L118).

/// An artifact of a chat, as its agent's record tells it: published there,
/// linked to it, or linked in its messages.
@immutable
class ArtifactLink {
  const ArtifactLink({
    required this.url,
    required this.at,
    this.title,
    this.path,
    this.version,
    this.chat,
  });

  /// Its address on claude.ai.
  final Uri url;

  /// The chat whose record tells it, in a project's artifacts, which list
  /// one two chats tell once under each (S113); null in a chat's own.
  final ChatId? chat;

  /// When it last went by.
  final DateTime at;

  /// Its title as last published or linked; null when none tells it.
  final String? title;

  /// The file it was last published from; null when none names it.
  final String? path;

  /// Its latest publish's number, as `v3` counts it; null when none here
  /// tells it.
  final int? version;

  @override
  bool operator ==(Object other) =>
      other is ArtifactLink &&
      other.url == url &&
      other.at == at &&
      other.title == title &&
      other.path == path &&
      other.version == version &&
      other.chat == chat;

  @override
  int get hashCode => Object.hash(url, at, title, path, version, chat);
}

/// The order of a project's artifacts, as the server lists them (S113):
/// the newest first, then by address, then by chat.
int newestArtifactFirst(ArtifactLink a, ArtifactLink b) {
  final byTime = b.at.compareTo(a.at);
  if (byTime != 0) return byTime;
  final byUrl = '${a.url}'.compareTo('${b.url}');
  return byUrl != 0
      ? byUrl
      : (a.chat?.value ?? 0).compareTo(b.chat?.value ?? 0);
}

/// A link that went by in a chat: in a message, in a call its agent made,
/// or as an address one of its commands printed.
@immutable
class ChatLink {
  const ChatLink({
    required this.url,
    required this.at,
    this.title,
    this.from,
    this.local = false,
  });

  /// Its address, as the server keeps it, which removing it names.
  final String url;

  /// When it last went by.
  final DateTime at;

  /// The words of the latest Markdown link to it that aren't its address;
  /// null for none.
  final String? title;

  /// The call it last went by in, as its line sums it up; null when that
  /// was a message.
  final String? from;

  /// Whether it is on your own machines, as localhost is.
  final bool local;

  @override
  bool operator ==(Object other) =>
      other is ChatLink &&
      other.url == url &&
      other.at == at &&
      other.title == title &&
      other.from == from &&
      other.local == local;

  @override
  int get hashCode => Object.hash(url, at, title, from, local);
}

/// What a chat's Pages lists after its open pages: its artifacts, then
/// every link that went by in it, each once, the newest first; none you
/// removed, until it goes by again.
@immutable
class ChatLinks {
  const ChatLinks({
    this.artifacts = const [],
    this.links = const [],
    this.read = true,
  });

  /// None yet: the server hasn't said.
  const ChatLinks.unread() : this(read: false);

  final List<ArtifactLink> artifacts;
  final List<ChatLink> links;

  /// Whether the server has said which there are: until it has, none here
  /// says nothing of what the chat has.
  final bool read;

  @override
  bool operator ==(Object other) =>
      other is ChatLinks &&
      other.read == read &&
      listEquals(other.artifacts, artifacts) &&
      listEquals(other.links, links);

  @override
  int get hashCode =>
      Object.hash(read, Object.hashAll(artifacts), Object.hashAll(links));
}
