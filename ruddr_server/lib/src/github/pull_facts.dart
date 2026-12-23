/// What a project's PRs view reads of each pull request beside whose move
/// it is (S556; github.md, *PR lanes and a project's PRs*): its lane, its
/// CI, the issues it closes and its review load, each from what GitHub
/// gives, with nothing read here.
library;

import '../generated/protocol.dart';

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
/// many failed, and the first that failed, by its name.
typedef PullChecks = ({int checks, int done, int failed, String? failing});

/// The conclusions of a check run that fail it.
const _failing = {'failure', 'timed_out', 'startup_failure'};

/// The CI of a head, from its check runs as GitHub lists them
/// (`commits/{sha}/check-runs`, the latest of each) and its commit
/// statuses (`commits/{sha}/status`'s `statuses`): each one check, done
/// once completed (a status once not `pending`), failed for a failure, a
/// time out or a start that failed (a status's `failure` or `error`). The
/// first that failed is the one that finished first.
PullChecks checksOf(List<Object?> runs, List<Object?> statuses) {
  final checks = <({bool done, bool failed, String name, DateTime? at})>[
    for (final run in runs)
      if (run case {'name': final String name})
        (
          done: run['status'] == 'completed',
          failed: _failing.contains(run['conclusion']),
          name: name,
          at: switch (run['completed_at']) {
            final String at => DateTime.tryParse(at),
            _ => null,
          },
        ),
    for (final status in statuses)
      if (status case {'context': final String name})
        (
          done: status['state'] != 'pending',
          failed: status['state'] == 'failure' || status['state'] == 'error',
          name: name,
          at: switch (status['updated_at']) {
            final String at => DateTime.tryParse(at),
            _ => null,
          },
        ),
  ];
  final failed = [
    for (final check in checks)
      if (check.failed) check,
  ];
  final first = failed.isEmpty
      ? null
      : failed.reduce(
          (first, check) =>
              (check.at != null &&
                  (first.at == null || check.at!.isBefore(first.at!)))
              ? check
              : first,
        );
  return (
    checks: checks.length,
    done: checks.where((check) => check.done).length,
    failed: failed.length,
    failing: first?.name,
  );
}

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
