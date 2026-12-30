// A machine of GitHub's that runs a share of the CI's tests, as a hunt for
// flaky tests deals them (L525; tool/ci_flakes.dart) and a member's try
// (S675; try_deal.dart): what it runs, and what its setup takes, as the
// checks' workflow gives it to its part's job. It imports nothing of the
// server's, so the tools that deal start in seconds.
import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'test_names.dart';

/// The workflow whose jobs the hunt's machines are set up as.
const ciWorkflow = '.github/workflows/ci.yml';

/// What the hunt can't deal, in words for whoever started it.
final class FlakesException implements Exception {
  FlakesException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One machine of the hunt: its [part], its [place] among its part's, from
/// 1, the package's folder the part's tests run [from], what its setup
/// takes, as the part's job in [ciWorkflow] gives it ([needs] and
/// [packages]), and its [runs], in order, each a word of
/// tool/ci/flakes.sh's.
typedef FlakeJob = ({
  String part,
  int place,
  String from,
  String needs,
  String packages,
  List<String> runs,
});

/// A [job]'s folder in the hunt's reports, and its artifact's name.
String flakeFolder(FlakeJob job) => '${job.part}-${job.place}';

/// [files], each from [root], by the part that runs it, as [partOf] names
/// it, each from its package's folder.
///
/// Throws [FlakesException] for one that's no test file of a part's.
Map<String, List<String>> ciFilesByPart(
  String root,
  Iterable<String> files, {
  required String? Function(String file) partOf,
}) {
  final ofPart = <String, List<String>>{};
  for (final file in {...files}) {
    final part = partOf(file);
    if (part == null ||
        !isNamedAsTest(file) ||
        !File('$root/$file').existsSync()) {
      throw FlakesException(
        'no part runs $file: give a test file of a part\'s from the '
        'repository\'s root, as ruddr_server/test/chats/a_test.dart',
      );
    }
    ofPart
        .putIfAbsent(part, () => [])
        .add(file.substring(file.indexOf('/') + 1));
  }
  return ofPart;
}

/// What each job of [ciWorkflow] in the repository at [root] gives its
/// setup, by the job's name, so the hunt's machines are the check's.
Map<String, ({String needs, String packages})> ciSetupsIn(String root) {
  final workflow =
      loadYaml(File('$root/$ciWorkflow').readAsStringSync()) as YamlMap;
  return {
    for (final MapEntry(:key, :value) in (workflow['jobs'] as YamlMap).entries)
      for (final step in value['steps'] as YamlList)
        if (step case {
          'uses': './.github/actions/setup',
          'with': final YamlMap given,
        })
          '$key': (
            needs: '${given['needs'] ?? ''}',
            packages: '${given['packages'] ?? ''}',
          ),
  };
}

/// [jobs] as the workflow's matrix takes them, on one line: each its
/// [FlakeJob]'s fields, its runs apart by a space, with its folder.
String flakeMatrix(List<FlakeJob> jobs) => jsonEncode([
  for (final job in jobs)
    {
      'name': '${job.part} ${job.place}',
      'folder': flakeFolder(job),
      'part': job.part,
      'from': job.from,
      'needs': job.needs,
      'packages': job.packages,
      'runs': job.runs.join(' '),
    },
]);

/// The jobs [matrix], [flakeMatrix]'s, gives.
List<FlakeJob> flakeJobsOf(String matrix) => [
  for (final job in jsonDecode(matrix) as List<Object?>)
    if (job case {
      'folder': final String folder,
      'part': final String part,
      'from': final String from,
      'needs': final String needs,
      'packages': final String packages,
      'runs': final String runs,
    })
      (
        part: part,
        place: int.parse(folder.substring(part.length + 1)),
        from: from,
        needs: needs,
        packages: packages,
        runs: runs.split(' '),
      ),
];
