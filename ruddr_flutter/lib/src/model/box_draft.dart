import 'package:flutter/foundation.dart';

import 'chat.dart' show AgentKind, ChatDraft, ChatId;
import 'decision.dart' show DecisionId;
import 'page.dart' show PageId;
import 'project.dart' show ProjectId;
import 'shortcuts.dart';

// What you've begun writing in a box, and where the box stands (S748;
// chat.md, *Your draft follows you*): the server keeps each by its place,
// for every device of yours.

/// What a box you write in stands on, which names it with an id
/// ([DraftPlace]).
enum DraftPlaceKind {
  /// A decision, by its id.
  decision,

  /// A page, by its id.
  page,

  /// A chat's thread, by its id.
  thread,

  /// A chat, by its id: a box of its besides its own.
  chat,

  /// A project, by its id; 0 for no project's.
  project,

  /// Nothing the server gives an id, as a file, or Ruddr itself.
  app,

  /// A chat that hasn't started: its key is the id it starts with.
  newChat,
}

/// Where a box you write in stands, the same on each of your devices: what
/// it's on, by its id, 0 where that has none, and which of its boxes it is,
/// by a [key] of the app's, empty for its first.
@immutable
final class DraftPlace {
  const DraftPlace(this.kind, this.id, [this.key = '']) : draft = null;

  const DraftPlace._(this.kind, this.id, this.key, this.draft);

  DraftPlace.decision(DecisionId decision, [String key = ''])
    : this(DraftPlaceKind.decision, decision.value, key);

  DraftPlace.page(PageId page, [String key = ''])
    : this(DraftPlaceKind.page, page.value, key);

  DraftPlace.chat(ChatId chat, String key)
    : this(DraftPlaceKind.chat, chat.value, key);

  DraftPlace.project(ProjectId project, String key)
    : this(DraftPlaceKind.project, project.value, key);

  /// The box of [project]'s issue [number] in [repository], the one the
  /// project reads for null. This device keeps it by this place alone: the
  /// server keeps it with its issue (S591), and its own calls name the issue.
  DraftPlace.issue(ProjectId project, int number, String? repository)
    : this.project(project, '$issueKey$number:${repository ?? ''}');

  const DraftPlace.app(String key) : this(DraftPlaceKind.app, 0, key);

  /// The new chat's that starts with the id [sendId].
  const DraftPlace.newChat(String sendId)
    : this(DraftPlaceKind.newChat, 0, sendId);

  /// How long a key the server takes.
  static const longestKey = 1000;

  /// What starts the key of an issue's.
  static const issueKey = 'issue:';

  /// Whether it's an issue's box ([DraftPlace.issue]).
  bool get isIssue =>
      kind == DraftPlaceKind.project && key.startsWith(issueKey);

  final DraftPlaceKind kind;
  final int id;
  final String key;

  /// Which of the box's drafts a message from it takes, by its number (S832):
  /// one written since on another device stays. Null where nothing is sent. The
  /// place is the same whatever it takes.
  final int? draft;

  /// This place, for a message that takes the box's [draft] with it.
  DraftPlace taking(int draft) => DraftPlace._(kind, id, key, draft);

  @override
  bool operator ==(Object other) =>
      other is DraftPlace &&
      other.kind == kind &&
      other.id == id &&
      other.key == key;

  @override
  int get hashCode => Object.hash(kind, id, key);

  @override
  String toString() => 'DraftPlace(${kind.name}, $id, $key)';
}

/// A picture in a box, as its draft keeps it: by the [id] the server gave
/// it as you put it in, with the [name] it goes by, and its place in the
/// draft's words, how many of their UTF-16 code units stand before it; null
/// for one that waits after them all.
@immutable
final class DraftImage {
  const DraftImage({required this.id, required this.name, this.at});

  /// The server's for it; in a note's words, which of its pictures it is
  /// ([YourImage.placement]; A608).
  final String id;
  final String name;
  final int? at;

  @override
  bool operator ==(Object other) =>
      other is DraftImage &&
      other.id == id &&
      other.name == name &&
      other.at == at;

  @override
  int get hashCode => Object.hash(id, name, at);

  @override
  String toString() => 'DraftImage($id, $name, $at)';
}

/// What a new chat you haven't started is set to, as its draft keeps it
/// beside its words: each as you picked it, null for what you didn't.
@immutable
final class NewChatDraft {
  const NewChatDraft({
    this.project,
    this.folder,
    this.kind,
    this.kindChosen = false,
    this.role,
    this.roleChosen = false,
    this.model,
    this.effort,
    this.seed,
    this.name,
  });

  /// The project it starts in; null for none.
  final ProjectId? project;

  /// The folder it starts in.
  final String? folder;

  /// Its agent, and whether you picked it yourself rather than its role.
  final AgentKind? kind;
  final bool kindChosen;

  /// Its role, and whether you picked it yourself.
  final String? role;
  final bool roleChosen;

  /// Its model, by its id where its tab tells one, and its effort.
  final String? model;
  final String? effort;

  /// What its avatar is drawn from.
  final String? seed;

  /// The name you gave it.
  final String? name;

  @override
  bool operator ==(Object other) =>
      other is NewChatDraft &&
      other.project == project &&
      other.folder == folder &&
      other.kind == kind &&
      other.kindChosen == kindChosen &&
      other.role == role &&
      other.roleChosen == roleChosen &&
      other.model == model &&
      other.effort == effort &&
      other.seed == seed &&
      other.name == name;

  @override
  int get hashCode => Object.hash(
    project,
    folder,
    kind,
    kindChosen,
    role,
    roleChosen,
    model,
    effort,
    seed,
    name,
  );
}

/// What a box holds, as its draft keeps it: its words, with no mark of its
/// pictures or its chips in them; its pictures, each in its place; the
/// skills, commands and files you picked in it, where they stand; a new
/// thread's title; what a new chat is set to; and what the app keeps beside
/// them, in a form of its own the server never reads.
@immutable
final class BoxDraft {
  const BoxDraft({
    this.text = '',
    this.images = const [],
    this.chips = const [],
    this.title = '',
    this.newChat,
    this.extra,
  });

  /// What a box with nothing in it holds.
  static const none = BoxDraft();

  final String text;
  final List<DraftImage> images;
  final List<MessageChip> chips;
  final String title;
  final NewChatDraft? newChat;
  final String? extra;

  /// It with [images] as its pictures.
  BoxDraft withImages(List<DraftImage> images) => BoxDraft(
    text: text,
    images: images,
    chips: chips,
    title: title,
    newChat: newChat,
    extra: extra,
  );

  /// Whether it holds anything of yours: words, a picture or a title. With
  /// none the server keeps no draft, but what a new chat is set to.
  bool get holds => text.isNotEmpty || images.isNotEmpty || title.isNotEmpty;

  /// What of it is the server's: with nothing of yours in it, nor a new
  /// chat's settings, none of it, so that what the app keeps beside its
  /// words, as a decision's picks, stays the app's (A553).
  BoxDraft get kept => holds || newChat != null ? this : none;

  @override
  bool operator ==(Object other) =>
      other is BoxDraft &&
      other.text == text &&
      listEquals(other.images, images) &&
      listEquals(other.chips, chips) &&
      other.title == title &&
      other.newChat == newChat &&
      other.extra == extra;

  @override
  int get hashCode => Object.hash(
    text,
    Object.hashAll(images),
    Object.hashAll(chips),
    title,
    newChat,
    extra,
  );

  @override
  String toString() =>
      'BoxDraft($text, images: $images, chips: $chips, title: $title, '
      'newChat: ${newChat != null}, extra: $extra)';
}

/// One write of a box by a device of yours, by that device's own [count] of
/// them, which only rises (S832): of two of one [device]'s, the one it made
/// later stands, whichever reaches the server last.
@immutable
final class DraftWrite {
  const DraftWrite(this.device, this.count);

  final String device;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is DraftWrite && other.device == device && other.count == count;

  @override
  int get hashCode => Object.hash(device, count);

  @override
  String toString() => 'DraftWrite($device, $count)';
}

/// When this device typed what it writes in a box: how long [ago], as it held
/// it for a while with the server out of its reach, which says it whatever its
/// clock reads, null for one typed now, and [over] which of the box's drafts,
/// by its number, null for one it knew none of. The server keeps the one typed
/// last: a draft past that one, typed or cleared since on another device,
/// stays. Of this device's own, it's the last by its [write]. With an [over]
/// and no [ago], nothing was typed: a message took the draft [over] with it, and
/// any past it stays, whenever that was typed.
typedef DraftTyped = ({Duration? ago, int? over, DraftWrite? write});

/// What the server tells of your boxes ([DraftPlace]): each of [drafts]
/// changed, or, [whole], every box that holds something, as of that number:
/// one it doesn't name holds nothing.
@immutable
final class DraftsTold {
  const DraftsTold(this.drafts, {this.whole});

  final List<(DraftPlace, ChatDraft)> drafts;
  final int? whole;
}
