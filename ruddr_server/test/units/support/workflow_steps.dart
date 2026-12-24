import 'dart:io';

import 'package:yaml/yaml.dart';

// The CI's workflows, .github/workflows/, read and their steps run on this
// machine (mechanics only).

/// The workflow in the file at [path].
YamlMap workflowAt(String path) =>
    loadYaml(File(path).readAsStringSync()) as YamlMap;

/// The step with the id [id] of job [job] of [workflow], run in [folder] as
/// GitHub runs a bash step, with the folder's `bin` first on its PATH and
/// [environment]: its exit, what it gave as outputs, and what it wrote in
/// its run's summary.
Future<({int exit, String outputs, String summary})> stepRun(
  YamlMap workflow,
  String job,
  String id, {
  required String folder,
  Map<String, String> environment = const {},
}) async {
  final step = (workflow['jobs'][job]['steps'] as YamlList).singleWhere(
    (step) => (step as YamlMap)['id'] == id,
  );
  final script = File('$folder/step.sh')
    ..writeAsStringSync(step['run'] as String);
  final outputs = File('$folder/outputs')..createSync();
  final summary = File('$folder/summary')..createSync();
  final ran = await Process.run(
    'bash',
    ['--noprofile', '--norc', '-eo', 'pipefail', script.path],
    workingDirectory: folder,
    environment: {
      'PATH': '$folder/bin:${Platform.environment['PATH']}',
      'GITHUB_REPOSITORY': 'atlas/harbor',
      'GITHUB_OUTPUT': outputs.path,
      'GITHUB_STEP_SUMMARY': summary.path,
      ...environment,
    },
  );
  return (
    exit: ran.exitCode,
    outputs: outputs.readAsStringSync(),
    summary: summary.readAsStringSync(),
  );
}
