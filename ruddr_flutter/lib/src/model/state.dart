import 'package:flutter/foundation.dart';

import 'chat.dart';
import 'decision.dart';
import 'shortcuts.dart' show MessageChip;

/// A chat's state as the window shows it (quiet.md, *The state*): its
/// blocks, in the order each was first written, `now`, the headline, among
/// them, when you last looked and when you last closed its panel; and for a
/// coordinator, its team's units, which draw Today and Next (state.md).
@immutable
class StateView {
  const StateView({
    this.blocks = const [],
    this.seenAt,
    this.units = const [],
    this.closedAt,
    this.lands = const [],
    this.earlier,
  });

  final List<StateBlock> blocks;

  /// When the newest version you were shown was written (state.seen); null
  /// for none, when every block counts as changed.
  final DateTime? seenAt;

  /// The units of the chat's team (S102): those open, and those landed or
  /// dropped in the last day, [earlier] saying what there is of the week's
  /// others (S924), or, from a server before it, in the last 7 days; none for
  /// a chat with no team.
  final List<StateUnit> units;

  /// When you last closed its panel, on either device (S367; state.md,
  /// *Today and Next*: the dashed line marks it); null for never.
  final DateTime? closedAt;

  /// The land queue of the chat's team (S367), in its order: the lands
  /// being checked first, then those that wait their turn; none for a chat
  /// with no team, or no land under way or queued.
  final List<StateLand> lands;

  /// What there is of the week's units that [units] leaves out; null for
  /// none left out.
  final EarlierUnits? earlier;

  /// It with [older], units of the week that it left out as they were read,
  /// among its own, all in the order they were added: its own as they stand,
  /// where one of them was read too. Itself while it left none out, or none
  /// were read.
  StateView withEarlier(List<StateUnit> older) {
    if (earlier == null || older.isEmpty) return this;
    final held = {for (final unit in units) unit.name};
    final all = [
      for (final unit in older)
        if (!held.contains(unit.name)) unit,
      ...units,
    ];
    return copyWith(
      units: List.unmodifiable(
        all..sort((a, b) => (a.turn ?? 0).compareTo(b.turn ?? 0)),
      ),
    );
  }

  /// Whether it has no block: its chat shows no strip (quiet.md, *No state,
  /// no strip*).
  bool get isEmpty => blocks.isEmpty && units.isEmpty && earlier == null;

  /// The headline, `now`'s latest line, if it has one.
  String? get headline => blockOf(StateBlock.now)?.latest?.text;

  /// What Ruddr says of it by itself, for a strip with no headline (L608;
  /// state.md, *The strip*): how much is under way and how much comes next,
  /// each only where there's some, of its [team]'s units, `1 unit under way,
  /// 2 next`, or, in a chat with no team, of its own list, `2 under way, 1
  /// next`. Null with neither.
  String? known({required bool team}) {
    final (on, next) = team
        ? (
            units.where((unit) => unit.underWay).length,
            units.where((unit) => unit.waits).length,
          )
        : (
            underWay.where((block) => block.kind.isWork).length,
            upNext.where((block) => block.kind.isWork).length,
          );
    final unit = !team
        ? ''
        : on == 1
        ? 'unit '
        : 'units ';
    final parts = [
      if (on > 0) '$on ${unit}under way',
      if (next > 0) '$next next',
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// Its block [id], if it has one.
  StateBlock? blockOf(String id) =>
      blocks.where((block) => block.id == id).firstOrNull;

  /// The blocks under the headline that are open, in the order each was
  /// first written.
  List<StateBlock> get open => [
    for (final block in blocks)
      if (!block.isHeadline && block.droppedAt == null) block,
  ];

  /// The work under way, in the order each was first written: the
  /// features, then the fixes (design page 8, A: features first over two
  /// lines, then fixes on one line each).
  List<StateBlock> get underWay => [
    for (final kind in const [StateKind.feature, StateKind.fix])
      for (final block in open)
        if (block.kind == kind && !block.upNext) block,
  ];

  /// The work up next, in the order each was first written, its features
  /// first.
  List<StateBlock> get upNext => [
    for (final kind in const [StateKind.feature, StateKind.fix])
      for (final block in open)
        if (block.kind == kind && block.upNext) block,
  ];

  /// The facts of the routine, in the order each was first written.
  List<StateBlock> get facts => [
    for (final block in open)
      if (block.kind == StateKind.fact) block,
  ];

  /// The items with something new since you read them, on any device
  /// ([StateBlock.news]), among the panel's rows: the work, done too;
  /// neither the headline nor the routine's facts, nor a flag, which no
  /// row shows (state-r3/p4 A).
  List<StateBlock> get unread => [
    for (final block in blocks)
      if (block.news != null && !block.isHeadline && block.kind.isWork) block,
  ];

  /// The work done, the latest first: in a chat with no team, each a row
  /// until you've read it (state-r3/p1 A); a fact or a flag dropped is out
  /// of the panel.
  List<StateBlock> get done => [
    for (final block in blocks)
      if (block.droppedAt != null && block.kind.isWork) block,
  ]..sort((a, b) => b.droppedAt!.compareTo(a.droppedAt!));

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

  StateView copyWith({
    List<StateBlock>? blocks,
    DateTime? seenAt,
    List<StateUnit>? units,
    DateTime? closedAt,
    List<StateLand>? lands,
  }) => StateView(
    blocks: blocks ?? this.blocks,
    seenAt: seenAt ?? this.seenAt,
    units: units ?? this.units,
    closedAt: closedAt ?? this.closedAt,
    lands: lands ?? this.lands,
    earlier: earlier,
  );

  @override
  bool operator ==(Object other) =>
      other is StateView &&
      listEquals(other.blocks, blocks) &&
      other.seenAt == seenAt &&
      listEquals(other.units, units) &&
      other.closedAt == closedAt &&
      listEquals(other.lands, lands) &&
      other.earlier == earlier;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(blocks),
    seenAt,
    Object.hashAll(units),
    closedAt,
    Object.hashAll(lands),
    earlier,
  );
}

/// What a coordinator's state that came whole says of the units of the week
/// it left out (S924; state.md, *Today and Next*): those landed or dropped
/// more than a day before. Two say the same while their [mark] is the same.
@immutable
class EarlierUnits {
  const EarlierUnits({
    required this.mark,
    required this.since,
    required this.items,
  });

  /// Told of all that those units hold: another once any of them is.
  final String mark;

  /// The earliest step among them: how far the day scrolls back.
  final DateTime since;

  /// The ids of the coordinator's items they're under.
  final Set<String> items;

  @override
  bool operator ==(Object other) => other is EarlierUnits && other.mark == mark;

  @override
  int get hashCode => mark.hashCode;
}

/// A land of the team's units, as its coordinator's state draws it (S367;
/// state.md, *Today and Next*): the coordinator's lane holds the land
/// queue, the land being checked ringed, and To land lists its units, each
/// with when its check started or how long it has waited.
@immutable
class StateLand {
  const StateLand({
    required this.key,
    required this.units,
    this.checking = false,
    this.checkingAt,
    this.quietSince,
    required this.queuedAt,
  });

  /// Its key, which names it from its call to its end.
  final String key;

  /// Its units, in the order they land.
  final List<StateLandUnit> units;

  /// Whether its check is under way, its commit after it included.
  final bool checking;

  /// When its check started; null for one that waits its turn.
  final DateTime? checkingAt;

  /// Since when its check says nothing new, once that was an hour (S905);
  /// null while it says more, and from a server before S905.
  final DateTime? quietSince;

  /// When it was queued, by `ruddr unit land`.
  final DateTime queuedAt;

  @override
  bool operator ==(Object other) =>
      other is StateLand &&
      other.key == key &&
      listEquals(other.units, units) &&
      other.checking == checking &&
      other.checkingAt == checkingAt &&
      other.quietSince == quietSince &&
      other.queuedAt == queuedAt;

  @override
  int get hashCode => Object.hash(
    key,
    Object.hashAll(units),
    checking,
    checkingAt,
    quietSince,
    queuedAt,
  );
}

/// A unit of a land (S367): its name, as `S79`, its title and its kind.
@immutable
class StateLandUnit {
  const StateLandUnit({
    required this.name,
    required this.title,
    required this.kind,
  });

  final String name;
  final String title;

  /// A feature or a fix.
  final StateKind kind;

  @override
  bool operator ==(Object other) =>
      other is StateLandUnit &&
      other.name == name &&
      other.title == title &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(name, title, kind);
}

/// A unit of the team, as its coordinator's state draws it (S102; state.md,
/// *Today and Next*): a bar on the lane of whoever took each of its steps,
/// from one to the next, and a block in its member's Next while it waits
/// there.
@immutable
class StateUnit {
  const StateUnit({
    required this.name,
    required this.title,
    required this.kind,
    required this.member,
    this.reviewer,
    required this.status,
    this.afterLand,
    this.heldUntil,
    this.goesInWith,
    this.reports = false,
    required this.place,
    this.turn,
    this.item,
    this.steps = const [],
  });

  /// Its name, as `S79`.
  final String name;
  final String title;

  /// A feature or a fix.
  final StateKind kind;

  /// The member who builds it, by its name in the team.
  final String member;

  /// The member who reviews it; null for a light unit.
  final String? reviewer;
  final UnitStatus status;

  /// The unit whose land it waits for (S407), while that one hasn't
  /// landed; null for none, or from a server before S407.
  final String? afterLand;

  /// The unit whose land ends its hold (S428), while it's held; null for a
  /// plain hold, a unit not held, or from a server before S407.
  final String? heldUntil;

  /// What it goes in with, as `the seventh part` (S1031), while it's passed
  /// and waits to land with the others of a line of units; null for one that
  /// lands by itself, or from a server before it.
  final String? goesInWith;

  /// Whether its result is a report and no patch (S794): it has nothing to
  /// review as code, and [UnitStatus.landed], it was reported. False from a
  /// server before it.
  final bool reports;

  /// Its place in its member's order: the lower first.
  final int place;

  /// Its place among all the units its team ever added, from 0, the same for
  /// its whole life, which gives it its colour (S924); null from a server
  /// before it.
  final int? turn;

  /// The id of the coordinator's item it's under; null for none.
  final String? item;

  /// Its steps, the oldest first.
  final List<UnitStep> steps;

  /// Whether it's under way: built, reviewed, fixed, or passed and waiting
  /// to land.
  bool get underWay => switch (status) {
    UnitStatus.working ||
    UnitStatus.review ||
    UnitStatus.fixing ||
    UnitStatus.passed ||
    UnitStatus.parked => true,
    _ => false,
  };

  /// Whether it's over, landed or dropped.
  bool get over => status == UnitStatus.landed || status == UnitStatus.dropped;

  /// Whether it waits its turn, queued or held.
  bool get waits => status == UnitStatus.queued || status == UnitStatus.held;

  /// When it first started; null while it hasn't.
  DateTime? get startedAt =>
      steps.where((step) => step.kind == UnitStepKind.started).firstOrNull?.at;

  @override
  bool operator ==(Object other) =>
      other is StateUnit &&
      other.name == name &&
      other.title == title &&
      other.kind == kind &&
      other.member == member &&
      other.reviewer == reviewer &&
      other.status == status &&
      other.afterLand == afterLand &&
      other.heldUntil == heldUntil &&
      other.goesInWith == goesInWith &&
      other.reports == reports &&
      other.place == place &&
      other.turn == turn &&
      other.item == item &&
      listEquals(other.steps, steps);

  @override
  int get hashCode => Object.hash(
    name,
    title,
    kind,
    member,
    reviewer,
    status,
    afterLand,
    heldUntil,
    goesInWith,
    reports,
    place,
    turn,
    item,
    Object.hashAll(steps),
  );
}

/// Where a unit stands (S79).
enum UnitStatus {
  queued,
  working,
  review,
  fixing,
  passed,
  parked,
  held,
  landed,
  dropped,

  /// One the app doesn't know yet, as from a newer server.
  other,
}

/// One step of a unit, with its time, who took it, a member's name or
/// `coordinator`, and the unit's round then; a move of its review, the
/// reviewers it moved it from and to (S395).
@immutable
class UnitStep {
  const UnitStep({
    required this.at,
    required this.kind,
    required this.by,
    this.round = 1,
    this.reviewMove,
  });

  final DateTime at;
  final UnitStepKind kind;
  final String by;
  final int round;

  /// For a [UnitStepKind.moved] step that moved its review to another
  /// reviewer, the reviewer it moved it from and the one it moved it to;
  /// null for any other step, a move to another member too.
  final ({String from, String to})? reviewMove;

  @override
  bool operator ==(Object other) =>
      other is UnitStep &&
      other.at == at &&
      other.kind == kind &&
      other.by == by &&
      other.round == round &&
      other.reviewMove == reviewMove;

  @override
  int get hashCode => Object.hash(at, kind, by, round, reviewMove);
}

/// What a unit's step is (S79).
enum UnitStepKind {
  added,
  started,
  done,
  findings,
  passed,
  parked,
  asked,
  blocked,
  answered,
  held,
  released,
  moved,
  dropped,
  stalled,
  landed,

  /// One the app doesn't know yet.
  other,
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
    this.upNext = false,
    this.waits,
    this.version = 0,
    this.news,
  });

  /// The headline's id.
  static const now = 'now';

  /// Installed's id: where each build is installed, the fact the install
  /// scripts write (S367; state.md, *What the agent writes*), a team's
  /// chat's only one at its foot (state-r3/p1 A).
  static const installed = 'installed-now';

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

  /// When it was dropped, done; null while it's open.
  final DateTime? droppedAt;

  /// Your questions on it and its agent's answers, in the order the server
  /// took them.
  final List<StateEntry> thread;

  /// What it is: a block of `ruddr state set` is a fix.
  final StateKind kind;

  /// Whether it's up next, not started yet.
  final bool upNext;

  /// The decision it waits on while that waits on you; null for none.
  final StateWait? waits;

  /// Its latest version's number, which reading it reads up to; 0 from a
  /// server that didn't send it.
  final int version;

  /// What changed on it since you read it, on any device; null for
  /// nothing.
  final StateNews? news;

  /// Whether it is the headline.
  bool get isHeadline => id == now;

  /// Where it stands: done once dropped, up next, else under way.
  Stand get stand => droppedAt != null
      ? Stand.done
      : upNext
      ? Stand.next
      : Stand.on;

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

  StateBlock copyWith({
    List<StateEntry>? thread,
    Object? news = _same,
    Object? droppedAt = _same,
    bool? upNext,
  }) => StateBlock(
    id: id,
    title: title,
    members: members,
    lines: lines,
    changedAt: changedAt,
    droppedAt: identical(droppedAt, _same)
        ? this.droppedAt
        : droppedAt as DateTime?,
    thread: thread ?? this.thread,
    kind: kind,
    upNext: upNext ?? this.upNext,
    waits: waits,
    version: version,
    news: identical(news, _same) ? this.news : news as StateNews?,
  );

  static const _same = Object();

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
      other.kind == kind &&
      other.upNext == upNext &&
      other.waits == waits &&
      other.version == version &&
      other.news == news;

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
    upNext,
    waits,
    version,
    news,
  );
}

/// Where an item of the state stands, which its marker says (design page
/// 8, *Markers*): dotted under way, empty up next, checked done.
enum Stand { on, next, done }

/// The decision an item waits on, while it waits on you (design page 8, *An
/// item that waits on you*): its row says so, and a click opens it.
@immutable
class StateWait {
  const StateWait({required this.decision, this.question});

  /// Its row, which opens it.
  final DecisionId decision;

  /// Its question; null from a server that didn't send it.
  final String? question;

  @override
  bool operator ==(Object other) =>
      other is StateWait &&
      other.decision == decision &&
      other.question == question;

  @override
  int get hashCode => Object.hash(decision, question);
}

/// What changed on an item since you read it (design page 8, *What changed
/// is marked where it stands*): whether it finished since, and its lines
/// since, the newest first.
@immutable
class StateNews {
  const StateNews({this.finished = false, this.lines = const []});

  final bool finished;
  final List<StateLine> lines;

  @override
  bool operator ==(Object other) =>
      other is StateNews &&
      other.finished == finished &&
      listEquals(other.lines, lines);

  @override
  int get hashCode => Object.hash(finished, Object.hashAll(lines));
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
    this.unit,
  });

  /// The version it's the first line of.
  final int version;

  final String text;

  /// When that version was written.
  final DateTime at;

  /// The unit whose step it tells, by its name, as `S317` (S331; state.md,
  /// *An item's history*); null for the item's own words.
  final String? unit;

  @override
  bool operator ==(Object other) =>
      other is StateLine &&
      other.version == version &&
      other.text == text &&
      other.at == at &&
      other.unit == unit;

  @override
  int get hashCode => Object.hash(version, text, at, unit);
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
    this.images = const [],
    this.chips = const [],
    required this.at,
    this.sendId,
  });

  /// Its id in its block's thread, `q1`, `q2`…, questions and answers
  /// counted together.
  final String id;

  final StateEntryKind kind;

  /// An answer's question, by its id.
  final String? question;

  /// Its Markdown, as written: a question's holds `[image 1]` where each
  /// of its [images] stood.
  final String text;

  /// The images your question carried (S192), by the ids its chat keeps
  /// them by, in order: none for an answer.
  final List<String> images;

  /// The skills and files you picked in your question, where each stands in
  /// [text] (S757): none for an answer.
  final List<MessageChip> chips;

  /// When the server took it.
  final DateTime at;

  /// The id your question was sent with (S497), which takes the place of
  /// your words on their way as it comes; null for an answer, and from a
  /// server that keeps none.
  final String? sendId;

  @override
  bool operator ==(Object other) =>
      other is StateEntry &&
      other.id == id &&
      other.kind == kind &&
      other.question == question &&
      other.text == text &&
      listEquals(other.images, images) &&
      listEquals(other.chips, chips) &&
      other.at == at &&
      other.sendId == sendId;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    question,
    text,
    Object.hashAll(images),
    Object.hashAll(chips),
    at,
    sendId,
  );
}
