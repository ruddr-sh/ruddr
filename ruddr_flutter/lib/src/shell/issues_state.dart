import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/issues.dart';
import '../model/project.dart';
import 'kept_follow.dart';

// A project's Issues view's state (A400; github.md, *Issues*, *The list*):
// its open issues as the server's copy tells them, the tab it shows, and
// each tab as you opened it, whose rows stay where they stand while it's
// open, what came in meanwhile waiting for the next look.

/// What project [ProjectId]'s issues last told, for the window's life,
/// which its Issues view opens on ([KeptFollow]): those of repository
/// [String], as a project reads another one by your pick of your fork's
/// source or your fork (S673; A493).
final projectIssuesKeptProvider =
    Provider.family<Map<ProjectId, ProjectIssues>, String?>((_, _) => {});

/// Project [ProjectId]'s open issues, as the server tells them, read while
/// its Issues view shows (github.md, *Reads and refresh*), what it last
/// told standing from its first frame: those of the repository the project
/// reads now alone, as its pull requests are.
final projectIssuesProvider = NotifierProvider.autoDispose
    .family<ProjectIssuesFollow, AsyncValue<ProjectIssues>, ProjectId>(
      ProjectIssuesFollow.new,
    );

/// Follows project [key]'s issues while something reads them, from what
/// they last told ([projectIssuesKeptProvider]), as its pull requests are.
class ProjectIssuesFollow extends KeptFollow<ProjectId, ProjectIssues> {
  ProjectIssuesFollow(super.key);

  @override
  Map<ProjectId, ProjectIssues> get kept =>
      ref.read(projectIssuesKeptProvider(of));

  @override
  String? get of => ref.watch(projectGitHubProvider(key));

  /// Opened again as the project reads another repository. The project and
  /// its issues come each on its own, in either order, so those told of
  /// another than it reads now are none of its ([ProjectIssues.areOf]).
  @override
  Stream<ProjectIssues> follow() {
    final repository = of;
    return ref
        .watch(backendProvider)
        .watchIssues(key)
        .where((issues) => issues.areOf(repository));
  }

  /// Its reading ends once the server says its first read of GitHub ended,
  /// but one that knows nothing of them yet: the server's refusal after it
  /// says why.
  @override
  bool ended(ProjectIssues value) => value.read && !value.neverRead;
}

/// The issues of [all] in [tab], the latest first ([ProjectIssue.at]).
List<ProjectIssue> issuesIn(List<ProjectIssue> all, IssueTab tab) =>
    [
      for (final row in all)
        if (row.inTab(tab)) row,
    ]..sort((a, b) {
      final byAt = b.at.compareTo(a.at);
      return byAt != 0 ? byAt : b.number.compareTo(a.number);
    });

/// A tab's rows under its sections: New since you last looked, With your agents
/// and Earlier.
typedef IssueRows = ({
  List<ProjectIssue> fresh,
  List<ProjectIssue> withAgents,
  List<ProjectIssue> earlier,
});

/// A tab of a project's Issues view as you opened it: its rows, by their
/// numbers, in the order it showed them, those under New since you last
/// looked first ([fresh]), then those under With your agents, which one of your
/// chats was on ([withAgents]; issue-agents/p1 A), the rest under Earlier; the
/// look it opened on;
/// [upTo], the latest [ProjectIssue.othersAt] among them, where its look
/// moves as you leave it, or at a first look where every word is yours,
/// the latest you opened, so that the first reply is new to you; every
/// issue the project held then, in any tab, by its number ([held]); and
/// [since], the latest [ProjectIssue.othersAt] among those, what came in is
/// newer than. Its rows stay where they stand while it's open: what came in
/// since waits for the next look ([cameIn]), and one an agent comes on shows it
/// where it stands, until the next look puts it with the others.
@immutable
class IssuesLook {
  const IssuesLook({
    required this.tab,
    required this.order,
    this.fresh = const {},
    this.withAgents = const {},
    this.look,
    this.upTo,
    this.held = const {},
    this.since,
  });

  /// [tab] of [issues] as you open it now.
  factory IssuesLook.of(ProjectIssues issues, IssueTab tab) {
    final look = issues.looks.of(tab);
    final rows = issuesIn(issues.rows, tab);
    final fresh = [
      for (final row in rows)
        if (row.newSince(look)) row,
    ];
    final seen = [
      for (final row in rows)
        if (!row.newSince(look)) row,
    ];
    final withAgents = [
      for (final row in seen)
        if (row.withAgents) row,
    ];
    return IssuesLook(
      tab: tab,
      order: List.unmodifiable([
        for (final row in [
          ...fresh,
          ...withAgents,
          ...seen.where((row) => !row.withAgents),
        ])
          row.number,
      ]),
      fresh: Set.unmodifiable({for (final row in fresh) row.number}),
      withAgents: Set.unmodifiable({for (final row in withAgents) row.number}),
      look: look,
      upTo: _latestOf(rows) ?? (look == null ? rows.firstOrNull?.at : null),
      held: Set.unmodifiable({for (final row in issues.rows) row.number}),
      since: _latestOf(issues.rows),
    );
  }

  /// The latest [ProjectIssue.othersAt] among [rows]; null where every
  /// word in them is yours.
  static DateTime? _latestOf(Iterable<ProjectIssue> rows) {
    DateTime? latest;
    for (final row in rows) {
      final at = row.othersAt;
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    return latest;
  }

  final IssueTab tab;
  final List<int> order;
  final Set<int> fresh;
  final Set<int> withAgents;
  final DateTime? look;
  final DateTime? upTo;
  final Set<int> held;
  final DateTime? since;

  /// Its rows as [issues] tell them now, in its order: what changed in each
  /// shows where it stands, one that closed leaves, and one that came in
  /// since waits ([cameIn]).
  IssueRows rowsOf(ProjectIssues issues) {
    final byNumber = {
      for (final row in issues.rows)
        if (row.inTab(tab)) row.number: row,
    };
    List<ProjectIssue> those(bool Function(int number) held) => [
      for (final number in order)
        if (held(number)) ?byNumber[number],
    ];
    return (
      fresh: those(fresh.contains),
      withAgents: those(withAgents.contains),
      earlier: those(
        (number) => !fresh.contains(number) && !withAgents.contains(number),
      ),
    );
  }

  /// How many of [tab]'s issues came in since it opened, for the line that
  /// says so: one the project didn't hold then, yours too, and one somebody
  /// other than you wrote in after every word its issues held then
  /// ([since]). Your own words in one it held never count (github.md), nor
  /// does one that moves into the tab, as Collaborators changes.
  int cameIn(ProjectIssues issues) => [
    for (final row in issues.rows)
      if (row.inTab(tab) && (!held.contains(row.number) || _wroteSince(row)))
        row,
  ].length;

  /// Whether it takes the next look by itself, as [issues] stand now: it
  /// lists none of the tab's, so no row has to stay where it stands, and
  /// nobody other than you wrote in what came into it, as an issue of your
  /// own opened on GitHub.
  bool takesNext(ProjectIssues issues) {
    final rows = [
      for (final row in issues.rows)
        if (row.inTab(tab)) row,
    ];
    return rows.isNotEmpty &&
        !rows.any((row) => order.contains(row.number) || _wroteSince(row));
  }

  /// Whether somebody other than you wrote in [row] after [since].
  bool _wroteSince(ProjectIssue row) => switch (row.othersAt) {
    final at? => since == null || at.isAfter(since!),
    null => false,
  };

  @override
  bool operator ==(Object other) =>
      other is IssuesLook &&
      other.tab == tab &&
      listEquals(other.order, order) &&
      setEquals(other.fresh, fresh) &&
      setEquals(other.withAgents, withAgents) &&
      other.look == look &&
      other.upTo == upTo &&
      setEquals(other.held, held) &&
      other.since == since;

  @override
  int get hashCode => Object.hash(
    tab,
    Object.hashAll(order),
    Object.hashAll(fresh),
    Object.hashAllUnordered(withAgents),
    look,
    upTo,
    Object.hashAllUnordered(held),
    since,
  );
}

/// Project [ProjectId]'s Issues view's tab as you opened it ([IssuesLook]),
/// while it's open; null until its issues come. As the project reads
/// another repository, that one's tab takes a look of its own.
final issuesLookProvider =
    NotifierProvider.family<IssuesLooking, IssuesLook?, ProjectId>(
      IssuesLooking.new,
    );

class IssuesLooking extends Notifier<IssuesLook?> {
  IssuesLooking(this.project);

  final ProjectId project;

  @override
  IssuesLook? build() => null;

  /// You look at [tab] of [issues] now: the one you looked at before, left,
  /// moves its look ([leave]). It's the look the tab's list holds until
  /// it takes the next.
  IssuesLook open(ProjectIssues issues, IssueTab tab) {
    if (state case final was? when was.tab != tab) leave();
    _left = false;
    _of = ref.read(projectGitHubProvider(project));
    return state = IssuesLook.of(issues, tab);
  }

  /// Whether you left the tab it last opened ([leave]).
  var _left = false;

  /// The repository the tab it last opened is of.
  String? _of;

  /// You left the tab you looked at: its look moves to what it showed, for
  /// every device (S579), never back. What it holds stays as it was, as
  /// the list that left it is gone, and the next [open] replaces it: a
  /// store doesn't move as the list it was read for is taken down. Once
  /// the project reads another repository, the look at the one it left
  /// stays as it was: the server would move the other's (A493).
  void leave() {
    final was = state;
    if (was == null || _left) return;
    _left = true;
    if (_of != ref.read(projectGitHubProvider(project))) return;
    final upTo = was.upTo;
    if (upTo == null) return;
    if (was.look != null && !upTo.isAfter(was.look!)) return;
    unawaited(
      ref
          .read(backendProvider)
          .lookedAtIssues(project, was.tab, upTo)
          .catchError((_) {}),
    );
  }
}
