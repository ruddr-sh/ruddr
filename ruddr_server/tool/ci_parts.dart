// The CI's parts (S399; docs/features/lands.md, The checks on GitHub): the
// parts stay one list, team.yaml's, which the server's own parser reads
// here as the lands do, and a pull request runs the jobs of the parts it
// touches, as a land runs their checks, by the land system's own reading of
// what it changes (Landing.changed) and of a part's paths (partHas).
//
//   dart run tool/ci_parts.dart [--team <file>] [--out <file>]
//   dart run tool/ci_parts.dart touched <from> <to>
//   dart run tool/ci_parts.dart touched --all
//
// Run it from ruddr_server. The first writes each part of the ruddr
// project, with its paths, in the order team.yaml gives them, into <file>,
// tool/ci/parts.txt at the repository's root unless given, from <file>,
// the server's team.yaml, its data folder's (installedDataFolder) unless
// given: run it once the parts change. A test of the land system's
// (test/units/ci_parts_test.dart) fails while the file isn't what this
// machine's team.yaml gives.
//
// `touched` prints `<part>=true` or `<part>=false`, a line each, in
// tool/ci/parts.txt's order, as GitHub's step outputs take them: whether
// what <from> to <to> changes in the repository touches the part, or, with
// --all, every part as touched, as a run by hand takes them. It exits 1,
// saying why, when the file or the change can't be read.
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/team_settings.dart';

/// The project whose parts the CI runs: this repository's, in team.yaml.
const ciProject = 'ruddr';

/// The filters' file, from the repository's root.
const ciPartsFile = 'tool/ci/parts.txt';

/// The server's team.yaml on this machine, in its data folder; null with
/// no home to find it from.
String? teamYamlHere() => switch (installedDataFolder(Platform.environment)) {
  final folder? => '$folder/team.yaml',
  null => null,
};

/// The parts of [ciProject] as [teamYaml], a team.yaml's text, gives them;
/// null when it names no such project.
///
/// Throws [TeamSettingsException] when the server would refuse the text.
List<LandPartSetting>? ciPartsOf(String teamYaml) =>
    parseTeamWorkflow(teamYaml).projects[ciProject]?.parts;

/// The filters' file for [parts]: a line each, its name, then its paths,
/// each a file or a folder from the repository's root, as team.yaml gives
/// them, apart by a space.
String ciPartsText(List<LandPartSetting> parts) => [
  '# Each part of team.yaml\'s (projects: $ciProject: parts), its paths after',
  '# its name. Written from them by ruddr_server/tool/ci_parts.dart: run it',
  '# there once they change, never edit this file. A part\'s jobs run when a',
  '# pull request changes that file, or one under that folder (S227).',
  for (final part in parts) [part.name, ...part.paths].join(' '),
  '',
].join('\n');

/// Each part [root]'s repository's filters' file holds, in its order, with
/// whether what [from] to [to] changes there touches it; each touched when
/// both are null, as a run by hand takes them.
///
/// Throws [FileSystemException] when the file can't be read, and
/// [LandException] when the change can't.
Future<List<(String, bool)>> ciPartsTouched(
  String root, {
  String? from,
  String? to,
}) async {
  final parts = [
    for (final line in File('$root/$ciPartsFile').readAsLinesSync())
      if (line.trim().isNotEmpty && !line.startsWith('#'))
        line.trim().split(RegExp(r'\s+')),
  ];
  final changed = from == null || to == null
      ? null
      : await Landing().changed(root, from, to);
  return [
    for (final [name, ...paths] in parts)
      (name, changed?.any((path) => partHas(paths, path)) ?? true),
  ];
}

Future<void> main(List<String> args) async {
  final root = Directory.current.parent.path;
  if (args.firstOrNull == 'touched') {
    final all = args.length == 2 && args[1] == '--all';
    if (!all && args.length != 3) {
      stderr.writeln('usage: ci_parts.dart touched <from> <to> | --all');
      exit(64);
    }
    final List<(String, bool)> touched;
    try {
      touched = await ciPartsTouched(
        root,
        from: all ? null : args[1],
        to: all ? null : args[2],
      );
    } on FileSystemException catch (error) {
      stderr.writeln('ci_parts: $ciPartsFile can\'t be read: ${error.message}');
      exit(1);
    } on LandException catch (error) {
      stderr.writeln(
        'ci_parts: what the change touches can\'t be read: $error',
      );
      exit(1);
    }
    for (final (name, touches) in touched) {
      stdout.writeln('$name=$touches');
    }
    return;
  }
  String? option(String name) => switch (args.indexOf(name)) {
    final at when at >= 0 && at + 1 < args.length => args[at + 1],
    _ => null,
  };
  final team = option('--team') ?? teamYamlHere();
  if (team == null || !File(team).existsSync()) {
    stderr.writeln('ci_parts: no team.yaml at ${team ?? 'no home'}');
    exit(64);
  }
  final parts = ciPartsOf(File(team).readAsStringSync());
  if (parts == null) {
    stderr.writeln('ci_parts: $team names no project $ciProject');
    exit(1);
  }
  final out = option('--out') ?? '$root/$ciPartsFile';
  File(out).writeAsStringSync(ciPartsText(parts));
  stdout.writeln('$out: ${parts.length} parts, from $team');
}
