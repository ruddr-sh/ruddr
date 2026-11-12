import 'package:flutter/foundation.dart';

import 'chat.dart';

/// A chat's state as the window shows it (quiet.md, *The state*): its
/// blocks, in the order each was first written, `now`, the headline, among
/// them, and when you last looked.
@immutable
class StateView {
  const StateView({this.blocks = const [], this.seenAt});

  final List<StateBlock> blocks;

  /// When the newest version you were shown was written (state.seen); null
  /// for none, when every block counts as changed.
  final DateTime? seenAt;

  /// Whether it has no block: its chat shows no strip (quiet.md, *No state,
  /// no strip*).
  bool get isEmpty => blocks.isEmpty;

  /// The headline, `now`'s latest line, if it has one.
  String? get headline => blockOf(StateBlock.now)?.latest?.text;

  /// Its block [id], if it has one.
  StateBlock? blockOf(String id) =>
      blocks.where((block) => block.id == id).firstOrNull;

  /// The blocks under the headline that are open, in the order each was
  /// first written.
  List<StateBlock> get open => [
    for (final block in blocks)
      if (!block.isHeadline && block.droppedAt == null) block,
  ];

  /// The work dropped, under Done until you clear it, the latest drop
  /// first: a fact or a flag dropped is out of the panel.
  List<StateBlock> get done => [
    for (final block in blocks)
      if (block.droppedAt != null && block.kind.isWork) block,
  ]..sort((a, b) => b.droppedAt!.compareTo(a.droppedAt!));

  /// The blocks but the headline with a version after [mark], when you
  /// last looked, the oldest change first; with no mark, all of them.
  List<StateBlock> changedSince(DateTime? mark) => [
    for (final block in blocks)
      if (!block.isHeadline && block.changedSince(mark)) block,
  ]..sort((a, b) => a.changedAt.compareTo(b.changedAt));

  /// When its newest version was written: when it was last updated.
  DateTime? get updatedAt {
    DateTime? newest;
    for (final block in blocks) {
      if (newest == null || block.changedAt.isAfter(newest)) {
        newest = block.changedAt;
      }
    }
    return newest;
  }

  StateView copyWith({List<StateBlock>? blocks, DateTime? seenAt}) =>
      StateView(blocks: blocks ?? this.blocks, seenAt: seenAt ?? this.seenAt);

  @override
  bool operator ==(Object other) =>
      other is StateView &&
      listEquals(other.blocks, blocks) &&
      other.seenAt == seenAt;

  @override
  int get hashCode => Object.hash(Object.hashAll(blocks), seenAt);
}

/// One block of a chat's state: the headline, `now`, or one with a title
/// over a timeline of its lines (quiet.md, *A block is its title over a
/// timeline*), the members on it, and its thread of your questions and its
/// agent's answers (*Questions on a block*).
@immutable
class StateBlock {
  const StateBlock({
    required this.id,
    this.title,
    this.members = const [],
    this.lines = const [],
    required this.changedAt,
    this.droppedAt,
    this.thread = const [],
    this.kind = StateKind.fix,
  });

  /// The headline's id.
  static const now = 'now';

  /// Its id in its chat: `now`, or as `s24`.
  final String id;

  /// As its agent wrote it; null for `now`.
  final String? title;

  /// The members on it, as its latest version names them.
  final List<Member> members;

  /// Its lines, the newest first.
  final List<StateLine> lines;

  /// When its latest version was written.
  final DateTime changedAt;

  /// When it was dropped, under Done until you clear it; null while it's
  /// open.
  final DateTime? droppedAt;

  /// Your questions on it and its agent's answers, in the order the server
  /// took them.
  final List<StateEntry> thread;

  /// What it is: a block of `ruddr state set` is a fix.
  final StateKind kind;

  /// Whether it is the headline.
  bool get isHeadline => id == now;

  /// Its latest line.
  StateLine? get latest => lines.firstOrNull;

  /// Its name in a line of the run and in its question field, as the page's
  /// Updated S24 and Updated Installed: its id, its first letter in
  /// capitals.
  String get name => nameOf(id);

  /// The name of the block [id], as [name] gives it.
  static String nameOf(String id) =>
      id.isEmpty ? id : id[0].toUpperCase() + id.substring(1);

  /// How many of your questions it holds.
  int get questions =>
      thread.where((entry) => entry.kind == StateEntryKind.question).length;

  /// Whether it has a version after [mark], when you last looked: with no
  /// mark, it has.
  bool changedSince(DateTime? mark) => mark == null || changedAt.isAfter(mark);

  StateBlock copyWith({List<StateEntry>? thread}) => StateBlock(
    id: id,
    title: title,
    members: members,
    lines: lines,
    changedAt: changedAt,
    droppedAt: droppedAt,
    thread: thread ?? this.thread,
    kind: kind,
  );

  @override
  bool operator ==(Object other) =>
      other is StateBlock &&
      other.id == id &&
      other.title == title &&
      listEquals(other.members, members) &&
      listEquals(other.lines, lines) &&
      other.changedAt == changedAt &&
      other.droppedAt == droppedAt &&
      listEquals(other.thread, thread) &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    Object.hashAll(members),
    Object.hashAll(lines),
    changedAt,
    droppedAt,
    Object.hashAll(thread),
    kind,
  );
}

/// What a block of a chat's state is (design page 8, *What the agent
/// writes*).
enum StateKind {
  /// A feature, in progress, up next or done.
  feature,

  /// A fix, in progress, up next or done.
  fix,

  /// A fact of the routine, which the agent keeps current.
  fact,

  /// A flag for you: a case you'd rarely meet.
  flag,

  /// One the app doesn't know yet, as from a newer server.
  other;

  /// Whether it is work, a feature or a fix: dropped, it is done, under
  /// Done until you clear it; any other goes out of the panel.
  bool get isWork => this == feature || this == fix;
}

/// One line of a block's timeline: the first line of one of its versions.
@immutable
class StateLine {
  const StateLine({
    required this.version,
    required this.text,
    required this.at,
  });

  /// The version it's the first line of.
  final int version;

  final String text;

  /// When that version was written.
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is StateLine &&
      other.version == version &&
      other.text == text &&
      other.at == at;

  @override
  int get hashCode => Object.hash(version, text, at);
}

/// What an entry of a block's thread is.
enum StateEntryKind {
  /// Your question on the block, from the window.
  question,

  /// Its agent's answer to one of the block's questions.
  answer,
}

/// One entry of a block's thread (quiet.md, *Questions on a block*).
@immutable
class StateEntry {
  const StateEntry({
    required this.id,
    required this.kind,
    this.question,
    required this.text,
    required this.at,
  });

  /// Its id in its block's thread, `q1`, `q2`…, questions and answers
  /// counted together.
  final String id;

  final StateEntryKind kind;

  /// An answer's question, by its id.
  final String? question;

  /// Its Markdown, as written.
  final String text;

  /// When the server took it.
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is StateEntry &&
      other.id == id &&
      other.kind == kind &&
      other.question == question &&
      other.text == text &&
      other.at == at;

  @override
  int get hashCode => Object.hash(id, kind, question, text, at);
}
