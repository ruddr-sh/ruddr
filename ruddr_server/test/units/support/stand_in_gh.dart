import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/starts/starts.dart';

import '../../hc/support/waits.dart' show until;
import '../../projects/support/folders.dart';
import '../../support/put_executables.dart' show putExecutable;

// GitHub's pull requests, stood in for on this machine (S425; mechanics
// only): a stand-in `gh` that keeps each pull request in a folder of its
// own, reads its branch's head from the repository's `origin`, a bare one
// here, answers its checks as the test writes them for that head, and
// merges one squashed there, as GitHub merges into the base branch: its
// changes onto the base's tip, whether or not it's on that tip. It
// runs in the Linux tests alone, as a stand-in for a system tool does
// (AGENTS.md).

/// The stand-in `gh`: each call's arguments noted, NUL-separated, in a
/// file of its own under `calls/`, numbered in their order, one call at a
/// time under a lock; its pull requests under `prs/<number>/`; its answers
/// to `pr checks` in `checks/<head>.json`, to `run view --json`, its jobs,
/// its attempt and how it ended, in `runs/<run>.json`, and to
/// `run view --log-failed` in `runs/<run>.log`, none until the run ended;
/// a run's artifacts the folders of `artifacts/<run>/`, which `api` lists
/// and `run download` copies (S619), unless `artifacts-fail-once` makes
/// the first list fail, each of 1000 bytes unless `sizes/<run>/` says, made
/// when its folder was; a download waits while `downloads-held` is there,
/// and fails while `downloads-fail` is, its unfinished zip's path noted in
/// `zips` (L590); `run rerun` and `run cancel` only noted; `read-fails-once` making
/// the first read of a merged pull request fail, as GitHub briefly
/// unreachable; a pull request's `shown` holding the head GitHub
/// shows for it yet, as just after a push; `merge-hangs` making a
/// merge answer never; `merge-runs/<number>.before` and `.after`, scripts
/// a merge of that pull request runs just before and just after GitHub
/// merges it, before its answer (S687); `view-runs/<number>`, a script its
/// `pr view` runs first, once as many came as its `.left` says (S806); and
/// `checks-held/<number>`, a
/// script the next `pr checks` of that pull request runs first, its lock
/// let go, as GitHub slow to answer. The runs a push of a commit started
/// are in `started/<commit>.json`, none until it's there (S679); the run
/// `workflow run` starts of a workflow is the one `workflows/<workflow>`
/// names (S635), and none once `actions-disabled` is there; `rebase-off` turns
/// off the repository's setting that lets a pull request merge with its commits
/// kept (S806); the statuses it's told of
/// commits are the lines of `statuses`, each the commit, its state, its
/// context and its words (S885); `protected` has a branch take a merge only
/// once its head's `checks` passed, as told of `any` source, or, of `actions`,
/// by GitHub Actions alone, which none told is; a status told waits while
/// `statuses-held` is there, the other calls going on; and `offline` makes each
/// call fail, as with the connection lost.
const _standInGh = r'''#!/bin/bash
here=$(cd "$(dirname "$0")" && pwd)
exec 9> "$here/lock"
flock 9
mkdir -p "$here/calls" "$here/prs" "$here/checks" "$here/runs"
count=$(find "$here/calls" -type f | wc -l)
printf '%s\0' "$@" > "$here/calls/$(printf '%06d' "$count")"
origin=$(git remote get-url origin) || exit 1
call=$2
if [[ -f $here/offline ]]; then
  echo 'error connecting to api.github.com' >&2
  echo 'check your internet connection or https://githubstatus.com' >&2
  exit 1
fi

# The value after option $1 among the arguments after it.
option() {
  local name=$1
  shift
  while (( $# > 0 )); do
    if [[ $1 == "$name" ]]; then printf '%s' "$2"; return; fi
    shift
  done
}

# The pull request of $1, its number or its branch: an open one first,
# else the last.
find_pr() {
  if [[ $1 =~ ^[0-9]+$ ]]; then
    [[ -d $here/prs/$1 ]] && echo "$1"
    return
  fi
  local last= number
  for number in $(ls "$here/prs" | sort -n); do
    [[ $(cat "$here/prs/$number/branch") == "$1" ]] || continue
    last=$number
    [[ $(cat "$here/prs/$number/state") == OPEN ]] && open=$number
  done
  echo "${open:-$last}"
}

# The head of pull request $1: its branch's on origin while it's open,
# unless GitHub shows another yet, as its `shown` says.
head_of() {
  if [[ -f $here/prs/$1/head ]]; then cat "$here/prs/$1/head"; return; fi
  if [[ -f $here/prs/$1/shown ]]; then cat "$here/prs/$1/shown"; return; fi
  git -C "$origin" rev-parse --verify -q "refs/heads/$(cat "$here/prs/$1/branch")"
}

# Whether the branch's protection keeps out a pull request at head $1.
blocked() {
  [[ -f $here/protected ]] || return 1
  [[ $(cat "$here/protected") == any ]] || return 0
  [[ $(grep "^$1 " "$here/statuses" 2> /dev/null | tail -n 1) != "$1 success checks "* ]]
}

case "$1 $2" in
  'pr view')
    number=$(find_pr "$3")
    if [[ -z $number ]]; then
      echo "no pull requests found for branch \"$3\"" >&2
      exit 1
    fi
    if [[ $3 == "$number" && -f $here/view-runs/$number ]]; then
      left=$(cat "$here/view-runs/$number.left")
      if (( left > 0 )); then
        echo $(( left - 1 )) > "$here/view-runs/$number.left"
      else
        mv "$here/view-runs/$number" "$here/view-runs/$number.ran"
        bash "$here/view-runs/$number.ran" || exit 1
      fi
    fi
    if [[ -f $here/prs/$number/merged && -f $here/read-fails-once ]]; then
      rm "$here/read-fails-once"
      echo 'HTTP 502: Bad Gateway (https://api.github.com/graphql)' >&2
      exit 1
    fi
    merged=null
    if [[ -f $here/prs/$number/merged ]]; then
      merged="{\"oid\":\"$(cat "$here/prs/$number/merged")\"}"
    fi
    merges=CLEAN
    if blocked "$(head_of "$number")"; then merges=BLOCKED; fi
    printf '{"number":%s,"state":"%s","headRefOid":"%s","mergeCommit":%s,"mergeStateStatus":"%s","url":"https://github.com/owner/app/pull/%s"}\n' \
      "$number" "$(cat "$here/prs/$number/state")" "$(head_of "$number")" \
      "$merged" "$merges" "$number"
    ;;
  'pr create')
    shift 2
    number=$(( $(ls "$here/prs" | wc -l) + 1 ))
    mkdir "$here/prs/$number"
    option --base "$@" > "$here/prs/$number/base"
    option --head "$@" > "$here/prs/$number/branch"
    option --title "$@" > "$here/prs/$number/title"
    option --body "$@" > "$here/prs/$number/body"
    echo OPEN > "$here/prs/$number/state"
    echo "https://github.com/owner/app/pull/$number"
    ;;
  'pr edit')
    number=$3
    shift 3
    option --title "$@" > "$here/prs/$number/title"
    option --body "$@" > "$here/prs/$number/body"
    ;;
  'pr checks')
    held=$here/checks-held/$3
    if [[ -f $held ]]; then
      # Once: the calls after it go on as it waits, and its answer follows
      # once the script passed, run in a process group of its own, as a
      # gate's check is, which its test may stop whole.
      mv "$held" "$held.ran"
      flock -u 9
      setsid -w bash "$held.ran" > /dev/null || exit 1
    fi
    head=$(head_of "$3")
    if [[ ! -f $here/checks/$head.json ]]; then
      echo "no checks reported on the '$(cat "$here/prs/$3/branch")' branch" >&2
      exit 1
    fi
    cat "$here/checks/$head.json"
    ;;
  'run view')
    if [[ $4 == --json ]]; then
      if [[ ! -f $here/runs/$3.json ]]; then
        echo "could not find any workflow run with ID $3" >&2
        exit 1
      fi
      cat "$here/runs/$3.json"
      exit 0
    fi
    # GitHub gives a run's log once the run ended.
    if [[ ! -f $here/runs/$3.log ]]; then
      echo "run $3 is still in progress; logs will be available when it is complete" >&2
      exit 1
    fi
    cat "$here/runs/$3.log"
    ;;
  'workflow run')
    if [[ -f $here/actions-disabled ]]; then
      echo "could not create workflow dispatch event: HTTP 422: Actions has been disabled for this repository. (https://api.github.com/repos/owner/app/actions/workflows/7/dispatches)" >&2
      exit 1
    fi
    if [[ ! -f $here/workflows/$3 ]]; then
      echo "HTTP 404: workflow $3 not found on the default branch" >&2
      exit 1
    fi
    echo "https://github.com/owner/app/actions/runs/$(cat "$here/workflows/$3")"
    ;;
  'run rerun')
    if [[ -f $here/reruns-refused ]]; then
      echo "run $3 cannot be rerun; This workflow run cannot be retried" >&2
      exit 1
    fi
    ;;
  'run cancel') ;;
  'run download')
    # One by its name straight into the folder, those of a pattern each in
    # a folder of its own there, as gh lays them.
    name=$(option --name "$@")
    pattern=$(option --pattern "$@")
    folder=$(option --dir "$@")
    mkdir -p "$folder"
    # What came of it so far, as gh keeps it: left there when it's killed.
    zip=${TMPDIR:-/tmp}/gh-artifact.$$.zip
    echo 'what came so far' > "$zip"
    echo "$zip" >> "$here/zips"
    # The calls after it go on as it comes.
    flock -u 9
    while [[ -f $here/downloads-held ]]; do sleep 0.05; done
    if [[ -f $here/downloads-fail ]]; then
      rm "$zip"
      echo 'error downloading try-result: unexpected EOF' >&2
      exit 1
    fi
    rm "$zip"
    if [[ -n $name ]]; then
      cp -R "$here/artifacts/$3/$name/." "$folder/"
    else
      for artifact in "$here/artifacts/$3"/$pattern; do
        cp -R "$artifact" "$folder/"
      done
    fi
    ;;
  'api repos/{owner}/{repo}/actions/runs/'*'/artifacts?'*)
    if [[ -f $here/artifacts-fail-once ]]; then
      rm "$here/artifacts-fail-once"
      echo 'HTTP 502: Bad Gateway (https://api.github.com/)' >&2
      exit 1
    fi
    run=${2#*/runs/}
    run=${run%%/*}
    name=
    [[ $2 == *'?name='* ]] && name=${2##*'?name='}
    listed=
    for artifact in "$here/artifacts/$run"/*; do
      [[ -d $artifact ]] || continue
      [[ -z $name || ${artifact##*/} == "$name" ]] || continue
      bytes=$(cat "$here/sizes/$run/${artifact##*/}" 2> /dev/null || echo 1000)
      made=$(date -u -r "$artifact" +%FT%TZ)
      listed+="${listed:+,}{\"name\":\"${artifact##*/}\",\"expired\":false"
      listed+=",\"size_in_bytes\":$bytes,\"created_at\":\"$made\"}"
    done
    printf '{"artifacts":[%s]}\n' "$listed"
    ;;
  'api repos/{owner}/{repo}/actions/runs?head_sha='*'&per_page=100')
    commit=${2#*head_sha=}
    commit=${commit%%&*}
    if [[ -f $here/started/$commit.json ]]; then
      cat "$here/started/$commit.json"
    else
      echo '{"workflow_runs":[]}'
    fi
    ;;
  'pr merge')
    number=$3
    shift 3
    if [[ -f $here/merge-hangs ]]; then
      # It answers never, as a stalled call, its lock held till it's killed.
      exec sleep 600
    fi
    if [[ $(cat "$here/prs/$number/state") != OPEN ]]; then
      echo "GraphQL: Pull request #$number is not open." >&2
      exit 1
    fi
    head=$(head_of "$number")
    if [[ $head != "$(option --match-head-commit "$@")" ]]; then
      echo 'GraphQL: Head branch was modified. Review and try the merge again.' >&2
      exit 1
    fi
    if blocked "$head"; then
      echo "X Pull request owner/app#$number is not mergeable: the base branch policy prohibits the merge." >&2
      exit 1
    fi
    if [[ -f $here/merge-runs/$number.before ]]; then
      bash "$here/merge-runs/$number.before" || exit 1
    fi
    base=refs/heads/$(cat "$here/prs/$number/base")
    parent=$(git -C "$origin" rev-parse "$base")
    if [[ " $* " == *' --rebase '* ]]; then
      # Its commits kept, as GitHub's rebase merging does (S806): each made
      # again on the base's tip, by GitHub as its committer, so with an id of
      # its own though nothing moved, and one that changes nothing left out.
      if [[ -f $here/rebase-off ]]; then
        echo 'GraphQL: Rebase merges are not allowed on this repository.' >&2
        exit 1
      fi
      on=$parent
      for each in $(git -C "$origin" rev-list --reverse "$parent..$head"); do
        if ! tree=$(git -C "$origin" merge-tree --write-tree --no-messages \
          --merge-base="$each^" "$on" "$each"); then
          echo "GraphQL: Pull Request is not mergeable" >&2
          exit 1
        fi
        [[ $tree == "$(git -C "$origin" rev-parse "$on^{tree}")" ]] && continue
        on=$(git -C "$origin" log -1 --format=%B "$each" |
          GIT_COMMITTER_NAME=GitHub GIT_COMMITTER_EMAIL=noreply@github.com \
            git -C "$origin" commit-tree "$tree" -p "$on") || exit 1
      done
      git -C "$origin" update-ref "$base" "$on" "$parent" || exit 1
      echo "$head" > "$here/prs/$number/head"
      echo "$on" > "$here/prs/$number/merged"
      echo MERGED > "$here/prs/$number/state"
      if [[ -f $here/merge-runs/$number.after ]]; then
        flock -u 9
        bash "$here/merge-runs/$number.after" || exit 1
      fi
      exit 0
    fi
    subject=$(option --subject "$@")
    body=$(option --body "$@")
    # Squashed as GitHub squashes: its changes merged onto the base's tip,
    # three-way from where they meet, a conflict refused (S620).
    if ! tree=$(git -C "$origin" merge-tree --write-tree --no-messages \
      "$parent" "$head"); then
      echo "GraphQL: Pull Request is not mergeable" >&2
      exit 1
    fi
    commit=$(git -C "$origin" commit-tree "$tree" -p "$parent" \
      -m "$subject" ${body:+-m "$body"}) || exit 1
    git -C "$origin" update-ref "$base" "$commit" "$parent" || exit 1
    echo "$head" > "$here/prs/$number/head"
    echo "$commit" > "$here/prs/$number/merged"
    echo MERGED > "$here/prs/$number/state"
    if [[ -f $here/merge-runs/$number.after ]]; then
      # The calls after it go on as it waits.
      flock -u 9
      bash "$here/merge-runs/$number.after" || exit 1
    fi
    ;;
  'api repos/{owner}/{repo}/statuses/'*)
    fields=()
    while (( $# > 0 )); do
      [[ $1 == -f ]] && fields+=("$2")
      shift
    done
    told=${call##*/}
    for name in state context description; do
      for field in "${fields[@]}"; do
        [[ $field == "$name="* ]] && told+=" ${field#*=}"
      done
    done
    # The calls after it go on as GitHub is slow to take it.
    flock -u 9
    while [[ -f $here/statuses-held ]]; do sleep 0.05; done
    echo "$told" >> "$here/statuses"
    ;;
  'api repos/{owner}/{repo}')
    allowed=true
    [[ -f $here/rebase-off ]] && allowed=false
    printf '{"allow_squash_merge":true,"allow_rebase_merge":%s}\n' "$allowed"
    ;;
  'pr close')
    echo CLOSED > "$here/prs/$3/state"
    ;;
  *)
    echo "stand-in gh: $*" >&2
    exit 2
    ;;
esac
''';

/// A pull request the stand-in `gh` keeps (mechanics only): its branch,
/// the branch it goes to, its title, its body and its state, `OPEN`,
/// `CLOSED` or `MERGED`.
typedef StandInPull = ({
  String branch,
  String base,
  String title,
  String body,
  String state,
});

/// The stand-in `gh` and what it keeps, in a scratch folder of their own
/// (mechanics only).
final class StandInGh {
  StandInGh._(this.folder);

  final String folder;

  /// Makes the stand-in `gh` and its scratch folder.
  static Future<StandInGh> make() async {
    final folder = await scratchFolder('gh');
    await putExecutable('$folder/gh', _standInGh);
    return StandInGh._(folder);
  }

  /// The stand-in's path, a land's `gh`.
  String get gh => '$folder/gh';

  /// The arguments of each call made of it, in their order.
  List<List<String>> get calls {
    final calls = Directory('$folder/calls');
    if (!calls.existsSync()) return const [];
    final files = calls.listSync().whereType<File>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    return [
      for (final file in files)
        (file.readAsStringSync().split('\u0000')..removeLast()),
    ];
  }

  /// The calls made of it whose first two arguments are [command], as
  /// `pr merge`, in their order.
  List<List<String>> callsOf(String command) => [
    for (final call in calls)
      if (call.take(2).join(' ') == command) call,
  ];

  /// Pull request [number] as the stand-in keeps it.
  StandInPull pull(int number) {
    String read(String name) =>
        File('$folder/prs/$number/$name').readAsStringSync().trim();
    return (
      branch: read('branch'),
      base: read('base'),
      title: read('title'),
      body: read('body'),
      state: read('state'),
    );
  }

  /// The commit pull request [number] merged as.
  String mergeOf(int number) =>
      File('$folder/prs/$number/merged').readAsStringSync().trim();

  /// Answers `pr checks` for a pull request whose head is [head] with a
  /// check of each of [jobs], by its name, of run [run]: `pass`, `fail`,
  /// `cancel` or `skipping`, `running` for one under way, or `queued` for
  /// one not started; and `run view [run] --json` with them, as [jobsOf]
  /// does, its [conclusion], its [attempt], its [failedSteps] and whether
  /// it [ended] too; and with [statuses], another app's checks, of no run,
  /// in the same words.
  Future<void> checksOn(
    String head,
    Map<String, String> jobs, {
    String run = '7',
    String? conclusion,
    int attempt = 1,
    Map<String, String?> failedSteps = const {},
    bool? ended,
    Map<String, String> statuses = const {},
  }) async {
    await jobsOf(
      run,
      jobs,
      conclusion: conclusion,
      attempt: attempt,
      failedSteps: failedSteps,
      ended: ended,
    );
    await Directory('$folder/checks').create(recursive: true);
    await File('$folder/checks/$head.json').writeAsString(
      jsonEncode([
        for (final (at, MapEntry(key: name, value: state)) in [
          ...jobs.entries,
          ...statuses.entries,
        ].indexed)
          {
            'name': name,
            'bucket': switch (state) {
              'running' || 'queued' => 'pending',
              final bucket => bucket,
            },
            'state': switch (state) {
              'pass' => 'SUCCESS',
              'fail' => 'FAILURE',
              'cancel' => 'CANCELLED',
              'skipping' => 'SKIPPED',
              'running' => 'IN_PROGRESS',
              _ => 'QUEUED',
            },
            'link': at < jobs.length
                ? 'https://github.com/owner/app/actions/runs/$run/job/${at + 1}'
                : 'https://previews.example.com/${at + 1}',
            'startedAt': state == 'queued'
                ? '0001-01-01T00:00:00Z'
                : '2026-12-10T10:00:00Z',
          },
      ]),
    );
  }

  /// Has GitHub show pull request [number] at [head] yet, whatever its
  /// branch was pushed as since, as just after a push.
  Future<void> showsAt(int number, String head) =>
      File('$folder/prs/$number/shown').writeAsString('$head\n');

  /// Has GitHub show pull request [number] at its branch's head again.
  Future<void> catchesUp(int number) =>
      File('$folder/prs/$number/shown').delete();

  /// Has the next read of a merged pull request fail once, as GitHub
  /// briefly unreachable just after it merged.
  Future<void> readFailsOnceMerged() =>
      File('$folder/read-fails-once').create();

  /// Opens a pull request from [branch] to [base], as someone else's,
  /// none of Ruddr's lands.
  Future<void> openedByOthers(
    String repository, {
    required String branch,
    required String base,
  }) async {
    final opened = await Starts.here.run(gh, [
      'pr',
      'create',
      '--base',
      base,
      '--head',
      branch,
      '--title',
      'Another team\'s',
      '--body',
      '',
    ], workingDirectory: repository);
    if (opened.exitCode != 0) throw StateError('${opened.stderr}');
  }

  /// The statuses it was told of commits, in their order, each the commit,
  /// its state, its context and its words (S885).
  List<String> get statuses {
    final told = File('$folder/statuses');
    return told.existsSync() ? told.readAsLinesSync() : const [];
  }

  /// Has each status it's told from now on wait till [takesStatuses], as
  /// GitHub slow to answer (S885).
  Future<void> holdsStatuses() => File('$folder/statuses-held').create();

  /// Has it take the statuses it's told again, those it held first.
  Future<void> takesStatuses() => File('$folder/statuses-held').delete();

  /// Has the branches' protection take a merge only once its head's `checks`
  /// passed, told by any source, or with [actionsAlone] by GitHub Actions
  /// alone, from now on (S885).
  Future<void> protects({bool actionsAlone = false}) => File(
    '$folder/protected',
  ).writeAsString(actionsAlone ? 'actions' : 'any');

  /// Has each merge asked from now on answer never, as a stalled call.
  Future<void> mergesHang() => File('$folder/merge-hangs').create();

  /// Has the next `pr checks` of pull request [number] run [script] first,
  /// as GitHub slow to answer: the other calls go on meanwhile, and its
  /// answer follows once the script passed, else it fails.
  Future<void> checksWaitFor(int number, String script) async {
    await Directory('$folder/checks-held').create();
    await File('$folder/checks-held/$number').writeAsString('$script\n');
  }

  /// Has a `pr view` of pull request [number], by its number, run [script]
  /// before it answers, the first after [after] others from now (S806).
  Future<void> viewRuns(
    int number,
    String script, {
    required int after,
  }) async {
    await Directory('$folder/view-runs').create();
    await File('$folder/view-runs/$number.left').writeAsString('$after\n');
    await File('$folder/view-runs/$number').writeAsString('$script\n');
  }

  /// Has the merge of pull request [number] run [before] just before
  /// GitHub merges it, as what comes to its branch meanwhile, and [after]
  /// once it merged, its answer after that script, the other calls going on
  /// (S687).
  Future<void> mergeRuns(int number, {String? before, String? after}) async {
    await Directory('$folder/merge-runs').create();
    for (final (name, script) in [('before', before), ('after', after)]) {
      if (script == null) continue;
      await File(
        '$folder/merge-runs/$number.$name',
      ).writeAsString('$script\n');
    }
  }

  /// Answers `run view [run] --json jobs` with each of [jobs], by its
  /// name, in their order, as it ended: `pass`, `fail`, `cancel`,
  /// `timeout` or `skipping`; `running` for one under way, or `queued` for
  /// one not started. Its `--json conclusion` is [conclusion], else as
  /// GitHub ends a run of such jobs: none while one runs or waits,
  /// `failure` once one failed, else `cancelled` once one was cancelled,
  /// else `success`. It's the run's attempt [attempt]. A job that failed
  /// did in the step [failedSteps] gives for it, none for a job GitHub
  /// lost, else in its step `Its tests`, the steps before it passed. The
  /// run [ended] once none of its jobs runs or waits, unless given, as one
  /// that hasn't yet while GitHub lists no more of its jobs.
  Future<void> jobsOf(
    String run,
    Map<String, String> jobs, {
    String? conclusion,
    int attempt = 1,
    Map<String, String?> failedSteps = const {},
    bool? ended,
  }) async {
    final states = jobs.values.toSet();
    final over =
        ended ?? !states.contains('running') && !states.contains('queued');
    await Directory('$folder/runs').create(recursive: true);
    await File('$folder/runs/$run.json').writeAsString(
      jsonEncode({
        'attempt': attempt,
        'status': over ? 'completed' : 'in_progress',
        'conclusion':
            conclusion ??
            switch (states) {
              _ when !over => '',
              _ when states.contains('fail') || states.contains('timeout') =>
                'failure',
              _ when states.contains('cancel') => 'cancelled',
              _ => 'success',
            },
        'jobs': [
          for (final MapEntry(key: name, value: state) in jobs.entries)
            {
              'name': name,
              'status': switch (state) {
                'running' => 'in_progress',
                'queued' => 'queued',
                _ => 'completed',
              },
              'conclusion': switch (state) {
                'pass' => 'success',
                'fail' => 'failure',
                'cancel' => 'cancelled',
                'timeout' => 'timed_out',
                'skipping' => 'skipped',
                _ => '',
              },
              'steps': [
                {'name': 'Set up job', 'conclusion': 'success'},
                if (state == 'fail')
                  if (failedSteps.containsKey(name)
                          ? failedSteps[name]
                          : 'Its tests'
                      case final step?)
                    {'name': step, 'conclusion': 'failure'},
              ],
            },
        ],
      }),
    );
  }

  /// Has `workflow run [workflow]` start run [run], which has ended as
  /// [conclusion], its artifact `finding` holding [finding] as its
  /// finding.json, or, with none, no artifact.
  Future<void> startsRun(
    String workflow, {
    required String run,
    required String conclusion,
    Object? finding,
  }) async {
    for (final MapEntry(key: path, value: text) in {
      'workflows/$workflow': run,
      'runs/$run.json': jsonEncode({
        'status': 'completed',
        'conclusion': conclusion,
      }),
    }.entries) {
      await File('$folder/$path').create(recursive: true);
      await File('$folder/$path').writeAsString(text);
    }
    if (finding != null) {
      await artifactOf(run, 'finding', {'finding.json': jsonEncode(finding)});
    }
  }

  /// Has GitHub refuse to start any run, as it does once Actions are
  /// disabled for the repository.
  Future<void> disablesActions() => File('$folder/actions-disabled').create();

  /// A repository whose `origin` is a GitHub repository's, where the
  /// stand-in reads a run, as gh reads one of the repository it runs in.
  static Future<String> repository() async {
    final repository = await scratchFolder('app');
    final made = await Starts.here.run('git', ['init', '-q', repository]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
    await onGitHub(repository);
    return repository;
  }

  /// Makes [repository]'s `origin` that GitHub repository.
  static Future<void> onGitHub(String repository) async {
    final done = await Starts.here.run('git', [
      '-C',
      repository,
      'remote',
      'add',
      'origin',
      'https://github.com/owner/app.git',
    ]);
    if (done.exitCode != 0) throw StateError('${done.stderr}');
  }

  /// A line of job [job]'s log, of its step [step], as `run view
  /// --log-failed` prints it: its job, its step, then [text] after the
  /// time GitHub stamped it with, a byte-order mark before it when it's
  /// its step's [first].
  static String logLine(
    String job,
    String step,
    String text, {
    bool first = false,
  }) =>
      '$job\t$step\t${first ? '\uFEFF' : ''}2026-12-11T13:38:48.0608508Z $text';

  /// Has run [run] hold the artifact [name], of the files [files] gives,
  /// each its name and its text (S619).
  Future<void> artifactOf(
    String run,
    String name,
    Map<String, String> files,
  ) async {
    for (final MapEntry(key: file, value: text) in files.entries) {
      final kept = File('$folder/artifacts/$run/$name/$file');
      await kept.create(recursive: true);
      await kept.writeAsString(text);
    }
  }

  /// Has GitHub say that artifact [name] of run [run] is [bytes] to fetch
  /// (L590).
  Future<void> sizeOf(String run, String name, int bytes) async {
    final kept = File('$folder/sizes/$run/$name');
    await kept.create(recursive: true);
    await kept.writeAsString('$bytes\n');
  }

  /// Has each download asked from now on not come until [downloadsCome], as
  /// on a slow connection (L590).
  Future<void> downloadsWait() => File('$folder/downloads-held').create();

  /// Has the downloads that wait come.
  Future<void> downloadsCome() => File('$folder/downloads-held').delete();

  /// Has each download fail as it comes, until [downloadsPass] (L590).
  Future<void> downloadsFail() => File('$folder/downloads-fail').create();

  /// Has the downloads pass again.
  Future<void> downloadsPass() => File('$folder/downloads-fail').delete();

  /// The files where gh kept what came of each download so far that are
  /// there still.
  List<String> get unfinishedZips {
    final zips = File('$folder/zips');
    if (!zips.existsSync()) return const [];
    return [
      for (final zip in zips.readAsLinesSync())
        if (File(zip).existsSync()) zip,
    ];
  }

  /// Waits until [count] downloads were asked for and started (mechanics
  /// only).
  Future<void> downloadsStarted(int count) => until(() {
    final zips = File('$folder/zips');
    return zips.existsSync() && zips.readAsLinesSync().length >= count;
  }, what: '$count downloads to start');

  /// Has a push of [commit] have started run [run] of the workflow
  /// [workflow], a file in `.github/workflows/` (S679).
  Future<void> startedBy(
    String commit, {
    required String run,
    required String workflow,
  }) async {
    await Directory('$folder/started').create(recursive: true);
    await File('$folder/started/$commit.json').writeAsString(
      jsonEncode({
        'workflow_runs': [
          {
            'id': int.parse(run),
            'path': '.github/workflows/$workflow',
            'html_url': 'https://github.com/owner/app/actions/runs/$run',
          },
        ],
      }),
    );
  }

  /// Loses the connection to GitHub (S679): each call fails until [online].
  Future<void> offline() => File('$folder/offline').create();

  /// Finds the connection to GitHub again, if it was lost.
  Future<void> online() async {
    final lost = File('$folder/offline');
    if (await lost.exists()) await lost.delete();
  }

  /// Has the next list of a run's artifacts fail once, as GitHub briefly
  /// unreachable.
  Future<void> artifactsFailOnce() =>
      File('$folder/artifacts-fail-once').create();

  /// Has GitHub merge no pull request with its commits kept, as its setting
  /// `allow_rebase_merge` off (S806).
  Future<void> keepsNoCommits() => File('$folder/rebase-off').create();

  /// Has GitHub refuse to run a run's jobs again.
  Future<void> refusesReruns() => File('$folder/reruns-refused').create();

  /// Answers `run view <run> --log-failed` with [log].
  Future<void> failedLogOf(String run, String log) async {
    await Directory('$folder/runs').create(recursive: true);
    await File('$folder/runs/$run.log').writeAsString(log);
  }
}
