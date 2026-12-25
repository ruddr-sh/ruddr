import 'package:flutter/foundation.dart';

import 'review.dart' show ReviewState;

/// What a test call is (S518): a test, a group, whose title is part of
/// each sentence under it, or a label, a call titled first that holds
/// calls but whose title isn't a clause, as a framework's wrapper is.
enum ReviewTestKind { test, group, label }

/// What a review did to a test call (S518; review.md, *Tests as
/// sentences*): a test is new, reworded (a title on its path changed),
/// regrouped (the same words in new groups), unchanged or removed; a group
/// or a label new, renamed, unchanged or removed.
enum ReviewTestStatus {
  added,
  reworded,
  regrouped,
  renamed,
  unchanged,
  removed,
}

/// What a rewording did to a word: kept, added or removed.
enum ReviewTestWordChange { kept, added, removed }

/// A word of a reworded sentence or a renamed title, from its words at the
/// base to those at the head.
typedef ReviewTestWord = ({String word, ReviewTestWordChange change});

/// The kinds of test the Tests view's filters keep (review.md, *Tests as
/// sentences*): all of them, or one.
enum ReviewTestFilter {
  all('All'),
  added('New'),
  reworded('Reworded'),
  regrouped('Regrouped'),
  removed('Removed');

  const ReviewTestFilter(this.label);

  final String label;

  /// Whether it keeps a test that the review did [status] to: every one
  /// the review changed, or those of its kind.
  bool keeps(ReviewTestStatus status) => switch (this) {
    all => status != ReviewTestStatus.unchanged,
    added => status == ReviewTestStatus.added,
    reworded => status == ReviewTestStatus.reworded,
    regrouped => status == ReviewTestStatus.regrouped,
    removed => status == ReviewTestStatus.removed,
  };
}

/// A call of a review's test file (S518; review.md, *Tests as sentences*):
/// a test, a group or a label, at the head or removed, with its sentence,
/// its kind of change, and its lines at both ends.
@immutable
class ReviewTestCall {
  const ReviewTestCall({
    required this.key,
    this.parent,
    required this.kind,
    required this.status,
    required this.title,
    required this.sentence,
    this.was,
    this.words,
    this.leaves,
    this.expects,
    this.setsUp = false,
    this.line,
    this.end,
    this.oldLine,
    this.oldEnd,
    this.added = 0,
    this.removed = 0,
    this.ownAdded = 0,
    this.ownRemoved = 0,
    this.parts = const [],
  });

  /// What its mark names it by: its kind and its titles down from its
  /// file's top.
  final String key;

  /// The index in its file's calls of the group or label that holds it;
  /// none for one at the top.
  final int? parent;
  final ReviewTestKind kind;
  final ReviewTestStatus status;

  /// Its title, at the head, a removed one's at the base.
  final String title;

  /// A test's sentence, its groups' titles down to it; a group's, the same
  /// down to its own title.
  final String sentence;

  /// A reworded or regrouped test's sentence at the base, a renamed
  /// group's title there.
  final String? was;

  /// A rewording's or a renaming's words, from [was] to now.
  final List<ReviewTestWord>? words;

  /// A removed call's sentences: its own, a test's, or those of the tests
  /// it held.
  final List<String>? leaves;

  /// A test's expects; none for a group or a label.
  final int? expects;

  /// Whether a group or a label sets anything up itself.
  final bool setsUp;

  /// Its range at the head, its title's first line to its last; none for a
  /// removed one.
  final int? line;
  final int? end;

  /// Its range at the base; none for a new one.
  final int? oldLine;
  final int? oldEnd;

  /// The lines its range adds and removes, and those its own lines do, a
  /// group's setup, the calls it holds aside.
  final int added;
  final int removed;
  final int ownAdded;
  final int ownRemoved;

  /// The parts of the review's changes that are its own: a change's id for
  /// one wholly its, `<id>@<rows>` for its rows of one that runs across
  /// calls.
  final List<String> parts;

  bool get isTest => kind == ReviewTestKind.test;

  /// Whether a Given or a when, a group whose title opens with one, sets
  /// nothing up itself (review.md: its red dot).
  bool get setsNothingUp {
    if (isTest || setsUp) return false;
    final first = title.trimLeft().split(RegExp(r'\s+')).first.toLowerCase();
    return first == 'given' || first == 'when';
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewTestCall &&
      other.key == key &&
      other.parent == parent &&
      other.kind == kind &&
      other.status == status &&
      other.title == title &&
      other.sentence == sentence &&
      other.was == was &&
      listEquals(other.words, words) &&
      listEquals(other.leaves, leaves) &&
      other.expects == expects &&
      other.setsUp == setsUp &&
      other.line == line &&
      other.end == end &&
      other.oldLine == oldLine &&
      other.oldEnd == oldEnd &&
      other.added == added &&
      other.removed == removed &&
      other.ownAdded == ownAdded &&
      other.ownRemoved == ownRemoved &&
      listEquals(other.parts, parts);

  @override
  int get hashCode => Object.hash(
    key,
    parent,
    kind,
    status,
    title,
    sentence,
    was,
    Object.hashAll(words ?? const []),
    Object.hashAll(leaves ?? const []),
    expects,
    setsUp,
    line,
    end,
    oldLine,
    oldEnd,
    added,
    removed,
    ownAdded,
    ownRemoved,
    Object.hashAll(parts),
  );
}

/// A test file of a review read as sentences (S518): its calls' tree at the
/// head, each before the calls it holds, then the calls it removed, and
/// what it adds and changes.
@immutable
class ReviewTestFile {
  const ReviewTestFile({
    required this.path,
    this.added = 0,
    this.reworded = 0,
    this.regrouped = 0,
    this.removed = 0,
    this.calls = const [],
    this.outside = const [],
  });

  /// Its path in the review ([ReviewFile.path]).
  final String path;

  /// Its tests that are new, reworded, regrouped, and those it removed.
  final int added;
  final int reworded;
  final int regrouped;
  final int removed;
  final List<ReviewTestCall> calls;

  /// Its changes' rows outside every call, which no call's mark reaches.
  final List<String> outside;

  /// How many of its tests the review changed.
  int get all => added + reworded + regrouped + removed;

  /// How many of its tests [filter] keeps.
  int countOf(ReviewTestFilter filter) => switch (filter) {
    ReviewTestFilter.all => all,
    ReviewTestFilter.added => added,
    ReviewTestFilter.reworded => reworded,
    ReviewTestFilter.regrouped => regrouped,
    ReviewTestFilter.removed => removed,
  };

  /// The indexes of the calls [parent] holds, by its index, in their
  /// order; those at the top for none.
  List<int> kidsOf(int? parent) => [
    for (final (at, call) in calls.indexed)
      if (call.parent == parent) at,
  ];

  /// Whether the call at [index] is reviewed, with the changes [marked]
  /// whole and the [parts] marked: each part of it, and of every call it
  /// holds, marked (S518; review.md, *Tests as sentences*).
  bool reviewedAt(
    int index, {
    required Set<String> marked,
    required Set<String> parts,
  }) => _partsUnder(
    index,
  ).every((part) => reviewTestPartMarked(part, marked: marked, parts: parts));

  /// Whether any part under the call at [index] is marked, as a group
  /// partly reviewed shows its dash.
  bool partlyReviewedAt(
    int index, {
    required Set<String> marked,
    required Set<String> parts,
  }) => _partsUnder(
    index,
  ).any((part) => reviewTestPartMarked(part, marked: marked, parts: parts));

  /// The parts of the call at [index] and of every call it holds.
  List<String> _partsUnder(int index) => [
    ...calls[index].parts,
    for (final kid in kidsOf(index)) ..._partsUnder(kid),
  ];

  /// What a mark on [calls], by their keys, makes of its review where it
  /// stands at [state], or with [marked] false what taking it back does, as
  /// the server works it out (S518): the changes marked or taken back
  /// whole, and every part marked after it. A part of a change that runs
  /// across calls is marked alone, the change whole once each of its parts
  /// is, those outside every call too; one taken back from a change marked
  /// whole leaves its other parts marked. Null where it has no such call.
  ({List<String> changes, Set<String> parts})? markedThrough(
    List<String> calls,
    ReviewState state, {
    required bool marked,
  }) {
    final named = <String>{};
    for (final key in calls) {
      final at = this.calls.indexWhere((call) => call.key == key);
      if (at < 0) return null;
      named.addAll(_partsUnder(at));
    }
    // Each change's parts across the file, its calls' and those outside.
    final partsOf = <String, Set<String>>{};
    for (final part in [
      for (final call in this.calls) ...call.parts,
      ...outside,
    ]) {
      if (_splitOf(part) case final change?) {
        (partsOf[change] ??= {}).add(part);
      }
    }
    final parts = {...state.parts};
    final changes = [
      for (final part in named)
        if (_splitOf(part) == null) part,
    ];
    for (final part in named) {
      final change = _splitOf(part);
      if (change == null) continue;
      if (marked) {
        parts.add(part);
      } else {
        if (state.marked.contains(change)) {
          changes.add(change);
          parts.addAll(partsOf[change]!.difference(named));
        }
        parts.remove(part);
      }
    }
    if (marked) {
      for (final MapEntry(key: change, value: all) in partsOf.entries) {
        if (all.every(parts.contains)) {
          changes.add(change);
          parts.removeAll(all);
        }
      }
    }
    return (changes: changes, parts: parts);
  }

  /// Whether a mark on [calls], by their keys, stands where its review does
  /// at [state], or with [marked] false is taken back ([markedThrough]):
  /// one of a call it no longer has does.
  bool marksStand(
    List<String> calls,
    ReviewState state, {
    required bool marked,
  }) => calls.every((key) {
    final at = this.calls.indexWhere((call) => call.key == key);
    if (at < 0) return true;
    return marked
        ? reviewedAt(at, marked: state.marked, parts: state.parts)
        : !partlyReviewedAt(at, marked: state.marked, parts: state.parts);
  });

  @override
  bool operator ==(Object other) =>
      other is ReviewTestFile &&
      other.path == path &&
      other.added == added &&
      other.reworded == reworded &&
      other.regrouped == regrouped &&
      other.removed == removed &&
      listEquals(other.calls, calls) &&
      listEquals(other.outside, outside);

  @override
  int get hashCode => Object.hash(
    path,
    added,
    reworded,
    regrouped,
    removed,
    Object.hashAll(calls),
    Object.hashAll(outside),
  );
}

/// The change [part] is a part of, `<id>@<rows>`, one that runs across
/// calls (S518); null for a change wholly its call's.
String? _splitOf(String part) => switch (part.indexOf('@')) {
  -1 => null,
  final at => part.substring(0, at),
};

/// Whether [part] of a change is marked: its change marked whole, as
/// [marked] holds it, or the part itself, as [parts] does.
bool reviewTestPartMarked(
  String part, {
  required Set<String> marked,
  required Set<String> parts,
}) => switch (part.indexOf('@')) {
  -1 => marked.contains(part),
  final at => marked.contains(part.substring(0, at)) || parts.contains(part),
};

/// A review's tests as sentences (S518; review.md, *Tests as sentences*):
/// each of its files a language's reader reads, read at its [head].
@immutable
class ReviewTests {
  const ReviewTests({required this.head, this.files = const []});

  /// The review's head it was read at.
  final String head;
  final List<ReviewTestFile> files;

  /// What its tests add and change, as the Tests row counts them.
  int get all => files.fold(0, (all, file) => all + file.all);

  /// How many of its tests [filter] keeps.
  int countOf(ReviewTestFilter filter) =>
      files.fold(0, (all, file) => all + file.countOf(filter));

  /// Its files whose paths [holds] keeps, as a review narrowed to a unit
  /// holds its own alone; itself when it keeps them all.
  ReviewTests within(bool Function(String path) holds) {
    final kept = [
      for (final file in files)
        if (holds(file.path)) file,
    ];
    return kept.length == files.length
        ? this
        : ReviewTests(head: head, files: kept);
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewTests &&
      other.head == head &&
      listEquals(other.files, files);

  @override
  int get hashCode => Object.hash(head, Object.hashAll(files));
}
