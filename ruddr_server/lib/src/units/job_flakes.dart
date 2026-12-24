import 'dart:convert';

// A part's flakes on GitHub (S619; SPEC §19, *A check that fails on tests
// alone*): what a job of its tests keeps of each test that failed, then
// passed as it ran once more in its company, and what a land reads of it.
// The job writes a folder, GitHub keeps it as the run's artifact, and the
// land that waits on the run reads it there. It imports nothing of the
// server's, as the job's tool starts at once (tool/ci_tests.dart).

/// The variable naming the folder a job's flakes go in, which its
/// workflow keeps.
const jobFlakesVariable = 'FLAKES_DIR';

/// The variable naming where GitHub reads a job's step's summary.
const jobSummaryVariable = 'GITHUB_STEP_SUMMARY';

/// The environment a part's script runs in under the land's steps, in a
/// job whose own is [job] (tool/ci_tests.dart): all of it but where the
/// job's flakes and its summary go, which stay the job's, whatever its
/// tests run, and with GITHUB_ACTIONS false, so the steps read the failing
/// tests as a run writes them, never as GitHub's reporter does. The tests
/// of the job's scripts run them in it, as a job does (L547).
Map<String, String> jobStepsEnvironment(Map<String, String> job) => {
  for (final MapEntry(:key, :value) in job.entries)
    if (key != jobFlakesVariable && key != jobSummaryVariable) key: value,
  'GITHUB_ACTIONS': 'false',
};

/// What the name of each job's artifact of its flakes starts with: its
/// part and its shard come after it, as `flakes-app-8`.
const jobFlakesPrefix = 'flakes-';

/// The file of a job's flakes in its folder ([jobFlakesText]).
const jobFlakesFile = 'flakes.json';

/// The file of the output of a job's first run of its tests, whole, in the
/// folder of its flakes.
const jobFirstRunFile = 'first-run.log';

/// A flake of a job's: its [part], its test's own [file], as its output
/// names it, from the repository's root where that's in its checkout, its
/// [name] within it, none for a file that failed to load, and what its
/// first run said as it failed, [lines].
typedef JobFlake = ({String part, String file, String name, String lines});

/// [flakes] as [jobFlakesFile] holds them.
String jobFlakesText(List<JobFlake> flakes) =>
    const JsonEncoder.withIndent('  ').convert([
      for (final (:part, :file, :name, :lines) in flakes)
        {'part': part, 'file': file, 'name': name, 'lines': lines},
    ]);

/// The flakes [text], a [jobFlakesFile]'s, holds.
///
/// Throws [FormatException] for a text that's no such file's, or whose
/// part is no name of one, as a land names a file by it.
List<JobFlake> jobFlakesIn(String text) {
  if (jsonDecode(text) case final List<Object?> each) {
    return [
      for (final flake in each)
        if (flake case {
          'part': final String part,
          'file': final String file,
          'name': final String name,
          'lines': final String lines,
        } when _partName.hasMatch(part))
          (part: part, file: file, name: name, lines: lines)
        else
          throw const FormatException('no flake of a job\'s'),
    ];
  }
  throw const FormatException('no list of a job\'s flakes');
}

final _partName = RegExp(r'^[A-Za-z0-9_-]+$');
