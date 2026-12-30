import 'fake_github.dart';

/// A PR's parts in GitHub's shapes (S258), with made-up content, as a
/// public PR's read through REST answered them (the timeline, review
/// comments and reviews of a serverpod PR, read-only, 2026-11-30), and its
/// force pushes' events and compares (S374's probe, read-only, 2026-12-07,
/// docs/probes/s374-probe.md): each builder takes the values a scenario
/// names, the rest GitHub's.

/// A GitHub account, [login], with its face.
Map<String, Object?> gitHubUser(String login) => {
  'login': login,
  'id': login.hashCode & 0xfffffff,
  'avatar_url': 'https://avatars.example/$login',
  'type': 'User',
};

/// PR [number] of [repository], as `acme/rocket-sled`: [title] and its
/// description [body] by [author], who is [association] there, opened [at], its
/// head [head] on [headRef], in [headRepository], [repository] unless given,
/// over [baseRef], whose tip is [base], both in [cloneUrl].
Map<String, Object?> pullShape({
  required String repository,
  required int number,
  required String title,
  required String author,
  required DateTime at,
  required String? body,
  required String head,
  required String headRef,
  required String base,
  required String baseRef,
  required String cloneUrl,
  required String association,
  String? headRepository,
}) => {
  'number': number,
  'title': title,
  'user': gitHubUser(author),
  'author_association': association,
  'body': body,
  'created_at': gitHubTime(at),
  'html_url': 'https://github.com/$repository/pull/$number',
  'head': {
    'sha': head,
    'ref': headRef,
    'repo': {
      'full_name': headRepository ?? repository,
      'fork': headRepository != null && headRepository != repository,
      'clone_url': cloneUrl,
    },
  },
  'base': {
    'sha': base,
    'ref': baseRef,
    'repo': {'full_name': repository, 'fork': false, 'clone_url': cloneUrl},
  },
};

/// A commit of a PR's list or of a compare's: [sha] over [parent],
/// [message] by [author], whose email is [email], else their name's at
/// example.com, at [at].
Map<String, Object?> pullCommitShape(
  String sha, {
  required String parent,
  required String message,
  required String author,
  String? email,
  required DateTime at,
}) => {
  'sha': sha,
  'parents': [
    {'sha': parent},
  ],
  'commit': {
    'message': message,
    'author': {
      'name': author,
      'email':
          email ?? '${author.toLowerCase().replaceAll(' ', '.')}@example.com',
      'date': gitHubTime(at),
    },
  },
};

/// GitHub's compare of [base] with [head] (S374): [commits], those [head]
/// holds that [base] doesn't, oldest first, each a [pullCommitShape], and
/// how far each is past the other.
Map<String, Object?> compareShape({
  required String base,
  required String head,
  required List<Map<String, Object?>> commits,
  required int behind,
}) => {
  'status': behind == 0 ? 'ahead' : 'diverged',
  'ahead_by': commits.length,
  'behind_by': behind,
  'total_commits': commits.length,
  'base_commit': {'sha': base},
  'commits': commits,
  'files': const <Object?>[],
};

/// A timeline's commit pushed: [sha], by [author] as git names them,
/// committed [at].
Map<String, Object?> committedEvent(
  String sha, {
  required String author,
  required DateTime at,
  required String message,
}) => {
  'sha': sha,
  'author': {
    'name': author,
    'email': '${author.toLowerCase()}@example.com',
    'date': gitHubTime(at),
  },
  'committer': {
    'name': author,
    'email': '${author.toLowerCase()}@example.com',
    'date': gitHubTime(at),
  },
  'message': message,
  'event': 'committed',
};

/// A timeline's comment [id] on a PR's Conversation, [body] by [who] at
/// [at].
Map<String, Object?> commentedEvent({
  required int id,
  required String who,
  required DateTime at,
  required String body,
  required String repository,
  required int number,
}) => {
  'id': id,
  'event': 'commented',
  'user': gitHubUser(who),
  'body': body,
  'created_at': gitHubTime(at),
  'updated_at': gitHubTime(at),
  'html_url': 'https://github.com/$repository/pull/$number#issuecomment-$id',
  'author_association': 'CONTRIBUTOR',
};

/// A timeline's review [id] submitted [at] by [who], its [state] as
/// GitHub writes it (`approved`, `changes_requested`, `commented`), with
/// its [body], on [commit].
Map<String, Object?> reviewedEvent({
  required int id,
  required String who,
  required DateTime at,
  required String state,
  required String body,
  required String commit,
  required String repository,
  required int number,
}) => {
  'id': id,
  'event': 'reviewed',
  'user': gitHubUser(who),
  'body': body,
  'commit_id': commit,
  'state': state,
  'submitted_at': gitHubTime(at),
  'html_url':
      'https://github.com/$repository/pull/$number#pullrequestreview-$id',
  'author_association': 'MEMBER',
};

/// A timeline's force push of a PR's branch to [sha] by [who] at [at],
/// its event's node id [nodeId], GraphQL's id of it (S374).
Map<String, Object?> forcePushedEvent({
  required String sha,
  required String who,
  required DateTime at,
  String? nodeId,
}) => {
  'id': at.millisecondsSinceEpoch,
  'node_id': nodeId ?? 'HRFPE_${at.millisecondsSinceEpoch}',
  'event': 'head_ref_force_pushed',
  'actor': gitHubUser(who),
  'commit_id': sha,
  'created_at': gitHubTime(at),
  'performed_via_github_app': null,
};

/// A review comment [id] of review [review] by [who] at [at], [body] on
/// [path]'s [line] (and from [startLine]) at the head, written on
/// [commit]; a reply to [inReplyTo] when given. With [outdated], the head
/// no longer has its lines: GitHub's `line` is null, its `original_line`
/// [line]. With [onFile], it's on the whole file, with no lines. Its
/// [hunk] is GitHub's `diff_hunk`, the diff it was written on, ending on
/// its last line.
Map<String, Object?> reviewCommentShape({
  required int id,
  required int review,
  required String who,
  required DateTime at,
  required String body,
  required String path,
  int? line,
  int? startLine,
  String side = 'RIGHT',
  required String commit,
  int? inReplyTo,
  bool outdated = false,
  bool onFile = false,
  String? hunk,
  required String repository,
  required int number,
}) => {
  'id': id,
  'pull_request_review_id': review,
  'user': gitHubUser(who),
  'body': body,
  'path': path,
  'commit_id': commit,
  'original_commit_id': commit,
  'created_at': gitHubTime(at),
  'updated_at': gitHubTime(at),
  'html_url': 'https://github.com/$repository/pull/$number#discussion_r$id',
  'line': outdated ? null : line,
  'original_line': line,
  'start_line': outdated ? null : startLine,
  'original_start_line': startLine,
  'side': side,
  'start_side': startLine == null ? null : side,
  'subject_type': onFile ? 'file' : 'line',
  'in_reply_to_id': ?inReplyTo,
  'diff_hunk': ?hunk,
};

/// A review [id] of a PR's list of reviews, by [who], in [state] as GitHub
/// writes it (`PENDING` for one begun and not submitted), on [commit],
/// with its [body].
Map<String, Object?> reviewShape({
  required int id,
  required String who,
  required String state,
  required String commit,
  String body = '',
}) => {
  'id': id,
  'user': gitHubUser(who),
  'body': body,
  'state': state,
  'commit_id': commit,
  'submitted_at': state == 'PENDING' ? null : '2026-11-29T10:00:00Z',
};

/// A timeline's request for a review (S556), of [login] or of the team
/// [team], its slug, by [by] at [at].
Map<String, Object?> requestedEvent({
  String? login,
  String? team,
  required String by,
  required DateTime at,
}) => {
  'id': at.millisecondsSinceEpoch,
  'event': 'review_requested',
  'actor': gitHubUser(by),
  'review_requester': gitHubUser(by),
  'requested_reviewer': login == null ? null : gitHubUser(login),
  'requested_team': team == null
      ? null
      : {'name': team, 'slug': team, 'id': team.hashCode & 0xffff},
  'created_at': gitHubTime(at),
};

/// A timeline's opening again of a closed PR (S876), by [by] at [at].
Map<String, Object?> reopenedEvent({
  required String by,
  required DateTime at,
}) => {
  'id': at.millisecondsSinceEpoch,
  'event': 'reopened',
  'actor': gitHubUser(by),
  'state_reason': null,
  'created_at': gitHubTime(at),
};

/// An open PR of [repository]'s list (`pulls?state=open`; S556), as the
/// PRs view reads it: [number] and [title] by [author], whose association
/// with the repository is [association], its branch in [headRepository], the
/// repository itself unless given, opened [at] and last updated
/// [updated], a [draft] or not, asking [requested] and [teams] to review
/// it, its description [body], its head [head] on [headRef] over
/// [baseRef], whose tip is [base], both in [cloneUrl].
Map<String, Object?> listedPullShape({
  required String repository,
  required int number,
  required String title,
  required String author,
  required String association,
  required DateTime at,
  required DateTime updated,
  bool draft = false,
  List<String> requested = const [],
  List<String> teams = const [],
  String? body,
  required String head,
  required String headRef,
  required String base,
  required String baseRef,
  required String cloneUrl,
  String? headRepository,
}) => {
  ...pullShape(
    repository: repository,
    number: number,
    title: title,
    author: author,
    at: at,
    body: body,
    head: head,
    headRef: headRef,
    base: base,
    baseRef: baseRef,
    cloneUrl: cloneUrl,
    association: association,
    headRepository: headRepository,
  ),
  'state': 'open',
  'draft': draft,
  'updated_at': gitHubTime(updated),
  'requested_reviewers': [for (final login in requested) gitHubUser(login)],
  'requested_teams': [
    for (final team in teams)
      {'name': team, 'slug': team, 'id': team.hashCode & 0xffff},
  ],
};

/// A file of a PR's list of files (`pulls/{n}/files`; S556): [path], its
/// lines [added] and [removed], with its patch; with [uncounted], as
/// GitHub gives one past its diff's limit, with neither.
Map<String, Object?> pullFileShape(
  String path, {
  int added = 0,
  int removed = 0,
  String status = 'modified',
  bool uncounted = false,
}) => {
  'sha': '${path.hashCode.toRadixString(16)}0000',
  'filename': path,
  'status': status,
  'additions': uncounted ? 0 : added,
  'deletions': uncounted ? 0 : removed,
  'changes': uncounted ? 0 : added + removed,
  if (!uncounted) 'patch': '@@ -1 +1 @@\n-old\n+new',
};

/// A check run of a head (`commits/{sha}/check-runs`; S556): [name], in
/// [status], its [conclusion] once completed, from [started] to
/// [completed], under [id], a number of its name's unless given, of the app
/// [app], Actions unless given, its page [url] (S698).
Map<String, Object?> checkRunShape(
  String name, {
  int? id,
  String status = 'completed',
  String? conclusion,
  DateTime? started,
  DateTime? completed,
  String app = 'github-actions',
  String? url,
}) => {
  'id': id ?? name.hashCode & 0xfffffff,
  'name': name,
  'status': status,
  'conclusion': conclusion,
  'started_at': gitHubTime(started ?? DateTime.utc(2026, 12, 10, 8)),
  'completed_at': completed == null ? null : gitHubTime(completed),
  'html_url': url,
  'app': {'slug': app},
};

/// A job of Actions (`actions/jobs/{id}`; S698): [id] and its [steps]'
/// conclusions, by their names, in order.
Map<String, Object?> jobShape(int id, Map<String, String> steps) => {
  'id': id,
  'status': 'completed',
  'steps': [
    for (final (at, MapEntry(key: name, value: conclusion))
        in steps.entries.indexed)
      {
        'name': name,
        'status': 'completed',
        'conclusion': conclusion,
        'number': at + 1,
      },
  ],
};

/// A job of Actions as GitHub gives one with its times (`actions/jobs/{id}`;
/// S970): [id], its [name], the commit [head] it ran on, how it goes and
/// ended, and its [steps] ([stepShape]).
Map<String, Object?> timedJobShape(
  int id, {
  required String name,
  String? head,
  String status = 'completed',
  required String? conclusion,
  required List<Map<String, Object?>> steps,
}) => {
  'id': id,
  'head_sha': head,
  'name': name,
  'status': status,
  'conclusion': conclusion,
  'steps': steps,
};

/// A step of a job of Actions (S970): its [number] and its [name], begun and
/// ended, in whole seconds, as GitHub gives them, at [started] and
/// [completed], and how it ended, [conclusion]: one with no end runs, and one
/// with no beginning waits its turn.
Map<String, Object?> stepShape(
  int number,
  String name, {
  DateTime? started,
  DateTime? completed,
  String? conclusion,
}) => {
  'number': number,
  'name': name,
  'status': completed != null
      ? 'completed'
      : started != null
      ? 'in_progress'
      : 'queued',
  'conclusion': conclusion,
  'started_at': started == null ? null : gitHubTime(started),
  'completed_at': completed == null ? null : gitHubTime(completed),
};

/// An issue of [repository] (`issues/{n}`; S556): [number] and [title],
/// open or closed by [state], with [comments] and [labels], opened [at] by
/// [author], standing in the repository as [association], with [body] as
/// its opening post (S569), last updated at [updated], else [at], assigned
/// to [assignees] (S579).
Map<String, Object?> issueShape({
  required String repository,
  required int number,
  required String title,
  String state = 'open',
  int comments = 0,
  List<String> labels = const [],
  required DateTime at,
  DateTime? updated,
  String author = 'harbor-bot-free',
  String association = 'NONE',
  String body = '',
  List<String> assignees = const [],
}) => {
  'id': 7000000 + number,
  'number': number,
  'title': title,
  'state': state,
  'comments': comments,
  'labels': [
    for (final label in labels) {'name': label, 'color': 'ededed'},
  ],
  'created_at': gitHubTime(at),
  'updated_at': gitHubTime(updated ?? at),
  'user': gitHubUser(author),
  'assignees': [for (final login in assignees) gitHubUser(login)],
  'author_association': association,
  'body': body,
  'html_url': 'https://github.com/$repository/issues/$number',
};

/// A comment of issue [number] of [repository] (`issues/{n}/comments`;
/// S569): its [id], written by [author], standing in the repository as
/// [association], at [at], its words [body], last edited at [updated],
/// else [at] (S579).
Map<String, Object?> issueCommentShape({
  required String repository,
  required int number,
  required int id,
  required String author,
  String association = 'NONE',
  required DateTime at,
  DateTime? updated,
  required String body,
}) => {
  'id': id,
  'user': gitHubUser(author),
  'author_association': association,
  'created_at': gitHubTime(at),
  'updated_at': gitHubTime(updated ?? at),
  'body': body,
  'html_url': 'https://github.com/$repository/issues/$number#issuecomment-$id',
};
