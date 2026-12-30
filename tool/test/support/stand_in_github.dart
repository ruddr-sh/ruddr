import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The stand-in `gh` (S586): GitHub's runs and releases as the release's
/// scripts read and write them, kept in files beside it, each call answered
/// as `gh` answers it with the `--jq` those scripts give.
///
/// `runs/<id>/run.json` is a run as `gh run view --json` gives it, which jq
/// reads as `gh` does, and `runs/<id>/<artifact>/` holds what it kept.
/// `logs/<id>` is what a job said. `workflows` lists runs by what `gh run
/// list` finds them by, a line each: the id, the workflow, the commit, the
/// event and the status. `compared/<commit>.json` is how `main` stands from a
/// commit, and `statuses/<commit>.json` what a commit was told, each as
/// GitHub's API gives it; `statuses/<commit>.refused` has it refused. `releases/<tag>/` holds a release: `draft`,
/// `target`, `title`, `notes` and its `files/`; and `latest`, the tag of the
/// one marked so.
const _standInGh = r'''#!/bin/bash
set -eu
here=$(cd "$(dirname "$0")" && pwd)
if [[ ${GH_REPO:-} != ruddr-sh/ruddr ]]; then
  echo 'stand-in gh: GH_REPO names no ruddr-sh/ruddr' >&2
  exit 1
fi
call="$1 $2"
shift 2
target='' title='' notes='' name='' dir='' pattern='' output='' draft=false latest=''
workflow='' commit='' event='' status='' jq=''
words=()
while (( $# > 0 )); do
  case $1 in
    --draft) draft=true ;;
    --draft=false) draft=false ;;
    --latest) latest=true ;;
    --target) target=$2; shift ;;
    --title) title=$2; shift ;;
    --notes-file) notes=$2; shift ;;
    --name) name=$2; shift ;;
    --dir) dir=$2; shift ;;
    --pattern) pattern=$2; shift ;;
    --output) output=$2; shift ;;
    --workflow) workflow=$2; shift ;;
    --commit) commit=$2; shift ;;
    --event) event=$2; shift ;;
    --status) status=$2; shift ;;
    --jq) jq=$2; shift ;;
    --json | --limit) shift ;;
    --) ;;
    -*) echo "stand-in gh: no option $1" >&2; exit 2 ;;
    *) words+=("$1") ;;
  esac
  shift
done
case $call in
  'run view')
    jq -r "$jq" "$here/runs/${words[0]}/run.json" ;;
  api\ repos/ruddr-sh/ruddr/actions/jobs/*/logs)
    job=${call%/logs}
    cat "$here/logs/${job##*/}" ;;
  api\ repos/ruddr-sh/ruddr/compare/*...main?per_page=1)
    commit=${call##*/compare/}
    commit=${commit%%...*}
    if [[ ! -f $here/compared/$commit.json ]]; then
      echo 'gh: Not Found (HTTP 404)' >&2
      exit 1
    fi
    jq -r "$jq" "$here/compared/$commit.json" ;;
  api\ repos/ruddr-sh/ruddr/commits/*/status)
    commit=${call%/status}
    told=$here/statuses/${commit##*/}
    if [[ -f $told.refused ]]; then
      echo 'gh: Resource not accessible by integration (HTTP 403)' >&2
      exit 1
    fi
    if [[ -f $told.json ]]; then jq -r "$jq" "$told.json"; fi ;;
  'run download')
    if [[ ! -d $here/runs/${words[0]}/$name ]]; then
      echo 'no artifact matches any of the names or patterns provided' >&2
      exit 1
    fi
    mkdir -p "$dir"
    cp -R "$here/runs/${words[0]}/$name/." "$dir/" ;;
  'run list')
    while read -r id of at by ended; do
      if [[ $of == "$workflow" && $at == "$commit" && $by == "$event" && $ended == "$status" ]]; then
        echo "$id"
      fi
    done < "$here/workflows" ;;
  'release list')
    for release in "$here"/releases/*/; do
      if [[ -d $release ]]; then echo "$(basename "$release") $(cat "$release/draft")"; fi
    done ;;
  'release create')
    release=$here/releases/${words[0]}
    mkdir -p "$release/files"
    cp -- "${words[@]:1}" "$release/files/"
    cp "$notes" "$release/notes"
    printf '%s' "$target" > "$release/target"
    printf '%s' "$title" > "$release/title"
    printf '%s' "$draft" > "$release/draft"
    echo "https://github.com/ruddr-sh/ruddr/releases/tag/${words[0]}" ;;
  'release view')
    cd "$here/releases/${words[0]}/files"
    sha256sum -- * | sed 's/^\([0-9a-f]*\)  /sha256:\1 /' ;;
  'release download')
    cp "$here/releases/${words[0]}/files/$pattern" "$output" ;;
  'release edit')
    printf '%s' "$draft" > "$here/releases/${words[0]}/draft"
    if [[ -n $latest ]]; then printf '%s' "${words[0]}" > "$here/latest"; fi ;;
  *)
    echo "stand-in gh: no call $call" >&2
    exit 2 ;;
esac
''';

/// A job of a run: its [name], how it ended, each step it ran with how that
/// ended, and what it said; null when GitHub has no [log] of it to give.
typedef StandInJob = ({
  String name,
  String conclusion,
  List<(String, String)> steps,
  String? log,
});

/// A release the stand-in keeps.
typedef StandInRelease = ({
  bool isDraft,
  String target,
  String title,
  String notes,
});

/// GitHub, stood in for on this machine, in a scratch folder of its own
/// that goes after the test or group that made it.
final class StandInGitHub {
  StandInGitHub._(this.folder);

  /// The folder of its `gh`, for PATH.
  final String folder;

  static Future<StandInGitHub> make() async {
    final folder = await Directory.systemTemp.createTemp('github-');
    addTearDown(() => folder.delete(recursive: true));
    final github = StandInGitHub._(folder.path)
      .._write('gh', _standInGh)
      .._write('workflows', '');
    await Process.run('chmod', ['755', '${folder.path}/gh']);
    return github;
  }

  /// Keeps the run [id], titled [title] and ended as [conclusion] says, with
  /// [jobs] and no files yet.
  void keepRun(
    String id, {
    required String title,
    required String conclusion,
    List<StandInJob> jobs = const [],
  }) {
    _write(
      'runs/$id/run.json',
      jsonEncode({
        'displayTitle': title,
        'conclusion': conclusion,
        'jobs': [
          for (final (index, job) in jobs.indexed)
            {
              'databaseId': 100 + index,
              'name': job.name,
              'conclusion': job.conclusion,
              'steps': [
                for (final (name, ended) in job.steps)
                  {'name': name, 'conclusion': ended},
              ],
            },
        ],
      }),
    );
    for (final (index, job) in jobs.indexed) {
      if (job.log case final log?) _write('logs/${100 + index}', log);
    }
  }

  /// The folder of what the run [id] kept as [artifact], made here.
  Directory artifact(String id, String artifact) =>
      Directory('$folder/runs/$id/$artifact')..createSync(recursive: true);

  /// Lists a run of [workflow] on [commit], started by [event], that ended
  /// as [status] says.
  void listRun(
    String id, {
    required String workflow,
    required String commit,
    required String event,
    required String status,
  }) => _write('workflows', '$id $workflow $commit $event $status\n');

  /// Has `main` stand from [commit] as [status] says: `identical`, `ahead`
  /// of it, or, from a commit that isn't its own, `behind` or `diverged`.
  void compareMain(String commit, {required String status}) =>
      _write('compared/$commit.json', jsonEncode({'status': status}));

  /// Tells [commit] the status [context], of [state], with [description].
  void tellStatus(
    String commit, {
    required String context,
    required String state,
    required String description,
  }) => _write(
    'statuses/$commit.json',
    jsonEncode({
      'state': state,
      'statuses': [
        {'context': context, 'state': state, 'description': description},
      ],
    }),
  );

  /// Has GitHub refuse to say what [commit] was told, with a 403.
  void refuseStatus(String commit) => _write('statuses/$commit.refused', '');

  /// Each release's tag, sorted.
  List<String> get tags => _names('releases');

  /// The release of [tag]; null when there's none.
  StandInRelease? release(String tag) => tags.contains(tag)
      ? (
          isDraft: read('releases/$tag/draft') == 'true',
          target: read('releases/$tag/target'),
          title: read('releases/$tag/title'),
          notes: read('releases/$tag/notes'),
        )
      : null;

  /// The names of [tag]'s files, sorted.
  List<String> filesOf(String tag) => _names('releases/$tag/files');

  /// The tag `…/releases/latest` leads to; null while none does.
  String? get latest =>
      File('$folder/latest').existsSync() ? read('latest') : null;

  String read(String path) => File('$folder/$path').readAsStringSync();

  void _write(String path, String text) => File('$folder/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  List<String> _names(String path) {
    final kept = Directory('$folder/$path');
    return [
      if (kept.existsSync())
        for (final entity in kept.listSync()) entity.path.split('/').last,
    ]..sort();
  }
}
