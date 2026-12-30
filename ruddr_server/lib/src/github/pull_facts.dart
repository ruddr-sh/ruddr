/// What a project's PRs view reads of each pull request beside whose move
/// it is (S556; github.md, *PR lanes and a project's PRs*): its lane, its
/// CI, the issues it closes and its review load, each from what GitHub
/// gives, with nothing read here.
library;

import '../generated/protocol.dart';
import 'check_end.dart';

/// dependabot's login, which starts on every Collaborators list (github.md,
/// *Bots follow their association, except dependabot*).
const dependabot = 'dependabot[bot]';

/// The author associations that stand in Collaborators.
const _members = {'MEMBER', 'OWNER', 'COLLABORATOR'};

/// Whether [association], a PR author's, is a member's of the repository,
/// MEMBER, OWNER or COLLABORATOR, which GitHub's side of the Collaborators
/// list names.
bool isMember(String? association) => _members.contains(association);

/// The lane [login]'s PRs stand in, by its author [association] and
/// your Collaborators list: [added] the logins you added, and [community]
/// those you moved to Community, a member or dependabot taken off. A
/// login moved to Community stands there; one you added, dependabot, and
/// a MEMBER, OWNER or COLLABORATOR stand in Collaborators; everyone else,
/// other bots and Copilot among them, as their association has it, in
/// Community.
PullRequestLane laneOf(
  String login,
  String? association, {
  required Set<String> added,
  required Set<String> community,
}) {
  if (community.contains(login)) return PullRequestLane.community;
  if (added.contains(login) ||
      login == dependabot ||
      _members.contains(association)) {
    return PullRequestLane.collaborators;
  }
  return PullRequestLane.community;
}

/// A head's CI: how many checks it has, how many of them are done, how
/// many failed, how many were cancelled (S897), and the first that failed,
/// else the first cancelled, by its name.
typedef PullChecks = ({
  int checks,
  int done,
  int failed,
  int cancelled,
  String? failing,
});

/// The CI of a head, counted from its [rows] ([checkRowsOf]): done once one
/// no longer runs. The first that failed is the first of [failedFirst], and
/// the first cancelled is told so.
PullChecks checksOf(List<ReviewChecksRow> rows) {
  final failed = failedFirst(rows);
  final cancelled = _endedFirst(rows, ReviewChecksState.cancelled);
  return (
    checks: rows.length,
    done: rows.where((row) => row.state != ReviewChecksState.running).length,
    failed: failed.length,
    cancelled: cancelled.length,
    failing: (failed.firstOrNull ?? cancelled.firstOrNull)?.name,
  );
}

/// Those of [rows] that failed, the one that finished first before the
/// others, then by their names; those whose end GitHub doesn't tell last.
List<ReviewChecksRow> failedFirst(List<ReviewChecksRow> rows) =>
    _endedFirst(rows, ReviewChecksState.failed);

/// Those of [rows] that ended as [state], in [failedFirst]'s order.
List<ReviewChecksRow> _endedFirst(
  List<ReviewChecksRow> rows,
  ReviewChecksState state,
) =>
    [
      for (final row in rows)
        if (row.state == state) row,
    ]..sort(
      (a, b) => switch ((a.endedAt, b.endedAt)) {
        (final at?, final other?) when !at.isAtSameMomentAs(other) =>
          at.compareTo(other),
        (null, _?) => 1,
        (_?, null) => -1,
        _ => a.name.compareTo(b.name),
      },
    );

/// A head's checks, from its check runs as GitHub lists them
/// (`commits/{sha}/check-runs`, the latest of each) and its commit
/// statuses (`commits/{sha}/status`'s `statuses`): each one check, a run
/// while it isn't completed, or a status while it's `pending`, running, and
/// each that ended as [CheckEnd] has it; neutral where GitHub's word for it
/// isn't known.
List<ReviewChecksRow> checkRowsOf(
  List<Object?> runs,
  List<Object?> statuses,
) => [
  for (final run in runs)
    if (run case {'name': final String name})
      ReviewChecksRow(
        id: 'run/${run['id'] ?? name}',
        name: name,
        state: run['status'] == 'completed'
            ? _standsBy(run['conclusion'])
            : ReviewChecksState.running,
        // GitHub dates a run that waits its turn too, as it was asked for.
        startedAt: switch (run['status']) {
          'completed' || 'in_progress' => _timeOf(run['started_at']),
          _ => null,
        },
        endedAt: run['status'] == 'completed'
            ? _timeOf(run['completed_at'])
            : null,
        url: run['html_url'] as String?,
      ),
  for (final status in statuses)
    if (status case {'context': final String name})
      ReviewChecksRow(
        id: 'status/$name',
        name: name,
        state: status['state'] == 'pending'
            ? ReviewChecksState.running
            : _standsBy(status['state']),
        startedAt: status['state'] == 'pending'
            ? _timeOf(status['created_at'])
            : null,
        endedAt: status['state'] == 'pending'
            ? null
            : _timeOf(status['updated_at']),
        url: status['target_url'] as String?,
      ),
];

/// How the checks of [rows], a branch's commit's, ended, by their names (S970):
/// one that neither passed nor failed, as one skipped, says as little of the
/// branch as one that isn't there. Null for a name that several have which ended
/// apart, as two workflows' jobs may: GitHub names a check by its job alone.
Map<String, ReviewCheckOnBase?> endsByName(List<ReviewChecksRow> rows) {
  final ends = <String, ReviewCheckOnBase?>{};
  for (final row in rows) {
    final end = switch (row.state) {
      ReviewChecksState.passed => ReviewCheckOnBase.passed,
      ReviewChecksState.failed => ReviewCheckOnBase.failed,
      _ => ReviewCheckOnBase.notThere,
    };
    ends[row.name] = !ends.containsKey(row.name) || ends[row.name] == end
        ? end
        : null;
  }
  return ends;
}

/// How a check GitHub ended by [word] stands.
ReviewChecksState _standsBy(Object? word) =>
    CheckEnd.of(word)?.stands ?? ReviewChecksState.neutral;

/// [at], a time in GitHub's shape, in UTC; null for none.
DateTime? _timeOf(Object? at) =>
    at is String ? DateTime.tryParse(at)?.toUtc() : null;

/// The jobs of Actions among [runs], a head's check runs: each one's id,
/// which is its job's too, by its row's ([checkRowsOf]).
Map<String, int> jobsOf(List<Object?> runs) => {
  for (final run in runs)
    if (run case {'id': final int id, 'app': {'slug': 'github-actions'}})
      'run/$id': id,
};

/// The step [job], a job of Actions as GitHub gives it
/// (`actions/jobs/{id}`), failed at: the first that failed, by its name;
/// null for none.
String? failedStepOf(Object? job) => switch (job) {
  {'steps': final List<Object?> steps} => [
    for (final step in steps)
      if (step case {
        'name': final String name,
        'conclusion': final ended,
      } when _standsBy(ended) == ReviewChecksState.failed)
        name,
  ].firstOrNull,
  _ => null,
};

/// The words GitHub reads in a PR's body as closing an issue.
final _closing = RegExp(
  r'\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\b:?\s+'
  r'(?:(?:https?://github\.com/)?([\w.-]+)/([\w.-]+)(?:#|/issues/))?#?(\d+)\b',
  caseSensitive: false,
);

/// The issues [body], a PR's description, closes in [repository], as
/// `owner/name`: each `Closes #N`, or a closing word with that
/// repository's `owner/name#N` or issue's address, GitHub's closing words
/// any of them, in the order it names them, each once.
List<int> closedBy(String? body, String repository) {
  if (body == null) return const [];
  final named = <int>{};
  for (final match in _closing.allMatches(body)) {
    final owner = match[1];
    if (owner != null &&
        '$owner/${match[2]}'.toLowerCase() != repository.toLowerCase()) {
      continue;
    }
    // `#` comes before the number unless an issue's address names it.
    final whole = match[0]!;
    if (owner == null && !whole.contains('#')) continue;
    named.add(int.parse(match[3]!));
  }
  return named.toList();
}

/// A PR's file as its review load counts it: its path, its path before a
/// rename, and its lines added and removed as GitHub counted them, with
/// whether GitHub left them uncounted, past its diff's limit.
typedef PullFile = ({
  String path,
  String? from,
  int lines,
  bool uncounted,
});

/// The files GitHub lists of a PR (`pulls/{n}/files`): a file GitHub gave
/// no diff and counted no line of, other than a rename, a removal or an
/// empty file, as one past its diff's limit gives, is left uncounted.
List<PullFile> filesOf(List<Object?> listed) => [
  for (final file in listed)
    if (file case {'filename': final String path})
      (
        path: path,
        from: file['previous_filename'] as String?,
        lines:
            (file['additions'] as int? ?? 0) + (file['deletions'] as int? ?? 0),
        uncounted:
            file['patch'] == null &&
            (file['changes'] as int? ?? 0) == 0 &&
            file['status'] != 'renamed' &&
            file['status'] != 'removed',
      ),
];

/// GitHub lists a PR's first 3000 files at most.
const filesListedAtMost = 3000;

/// A PR's review load ([PullRequestRow.lines] and the rest): the lines and
/// files written by hand, the lines of [generated] files apart, and
/// whether GitHub left some uncounted, which git's [counted] lines, by
/// their path, stand for.
({int lines, int files, int generatedLines, bool uncounted}) loadOf(
  List<PullFile> files, {
  required Set<String> generated,
  required Map<String, int> counted,
}) {
  var lines = 0;
  var written = 0;
  var generatedLines = 0;
  var uncounted = false;
  for (final file in files) {
    final count = file.uncounted ? counted[file.path] : file.lines;
    if (file.uncounted && (count ?? 1) > 0) uncounted = true;
    if (generated.contains(file.path)) {
      generatedLines += count ?? 0;
    } else {
      written++;
      lines += count ?? 0;
    }
  }
  return (
    lines: lines,
    files: written,
    generatedLines: generatedLines,
    uncounted: uncounted,
  );
}
