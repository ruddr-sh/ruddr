import 'dart:io';

import '../../support/executables.dart';
import '../../tool/support/build_project.dart';

/// A machine of a land's run (S735): [project] with tool/ci/programs.sh, and
/// a `gh` of its own that gives what the run's jobs left, its artifacts, as
/// GitHub does, the newest first (mechanics only).
final class HandedPrograms {
  HandedPrograms._(this.project);

  static Future<HandedPrograms> create() async {
    final project = await BuildProject.create();
    final machine = HandedPrograms._(project);
    copyExecutable(
      '${Directory.current.parent.path}/tool/ci/programs.sh',
      '${machine._root}/tool/ci/programs.sh',
    );
    await project
        .file('test/fixtures/with_a_project.dart')
        .create(
          recursive: true,
        );
    await Directory(machine._artifacts).create();
    writeExecutable(project.file('tools/gh').path, _gh);
    writeExecutable(project.file('tools/sleep').path, _sleep);
    writeExecutable(project.file('tools/timeout').path, _timeout);
    return machine;
  }

  final BuildProject project;

  String get _root => project.directory.parent.path;

  String get _artifacts => '$_root/artifacts';

  /// Runs tool/ci/programs.sh with [arguments], its run's parts what
  /// [parts] prints.
  Future<ProcessResult> programs(
    List<String> arguments, {
    String parts = '',
  }) async {
    writeExecutable(
      '$_root/tool/ci/parts.sh',
      '#!/bin/sh\necho "$parts"\n',
    );
    return Process.run(
      '$_root/tool/ci/programs.sh',
      arguments,
      environment: {...project.environment(), 'GITHUB_EVENT_NAME': 'push'},
    );
  }

  /// Has the programs job leave its builds of [source], as its last push of
  /// them, and this machine hold none of its own.
  Future<void> leaves(String source) async {
    await project.source(source);
    final built = await Directory('$_root/built').create();
    final ran = await programs(['build', built.path], parts: 'server=true');
    if (ran.exitCode != 0) throw StateError('${ran.stderr}');
    for (final folder in built.listSync()) {
      await folder.rename(
        '$_artifacts/${folder.uri.pathSegments.where((it) => it.isNotEmpty).last}',
      );
    }
    await Directory(
      '${project.directory.path}/.dart_tool',
    ).delete(recursive: true);
    await project.file('builds').delete();
  }

  /// Has the programs job end, whatever it left.
  Future<void> ends() => Directory('$_artifacts/programs-over').create();

  /// Holds back what the programs job left, till this machine waits before
  /// it looks again.
  Future<void> leavesAtTheNextLook() =>
      Directory(_artifacts).rename('$_root/artifacts-to-come');

  /// Has each archive the programs job left hold [content] instead.
  Future<void> archivesHold(String content) async {
    for (final left in Directory(_artifacts).listSync()) {
      final archive = File('${left.path}/build.tar.gz');
      if (archive.existsSync()) await archive.writeAsString(content);
    }
  }

  /// GitHub takes longer from now on than this machine waits for an archive.
  Future<void> stalls() => File('$_root/stalls').create();

  /// GitHub refuses each call from now on.
  Future<void> refuses() => File('$_root/refuses').create();

  /// The server's executable, as a test here asks for it, its run handing it
  /// over what the sources it checked out, now, name.
  Future<String> asked({int? by}) async => project.build(
    given: {
      'RUDDR_HANDED_OVER': '${(await programs(['names'])).stdout}'.trim(),
      'RUDDR_PROGRAMS_TOKEN': 'a-token',
      'RUDDR_PROGRAMS_BY':
          '${by ?? DateTime.now().add(const Duration(minutes: 2)).millisecondsSinceEpoch ~/ 1000}',
      'RUDDR_BUILDS_LOG': '$_root/log',
      'GITHUB_REPOSITORY': 'atlas/harbor',
      'GITHUB_RUN_ID': '7',
    },
  );

  /// Where each program came from, as its machine noted it, with no times.
  List<String> cameFrom() => [
    for (final line in File('$_root/log').readAsLinesSync())
      line.replaceFirst(RegExp(r' in \d+ s'), ''),
  ];

  /// How many archives it fetched.
  int fetched() {
    final asked = File('$_root/asked');
    return !asked.existsSync()
        ? 0
        : asked.readAsLinesSync().where((it) => it.endsWith('/zip')).length;
  }
}

/// `gh api <path> [--jq <filter>]`, of run 7's artifacts and each one's zip.
const _gh = r'''#!/bin/bash
root=$(cd "$(dirname "$0")/../.." && pwd)
echo "$2" >> "$root/asked"
if [ -e "$root/refuses" ] || [ "${GH_TOKEN:-}" != a-token ]; then
  echo 'HTTP 403: API rate limit exceeded' >&2
  exit 1
fi
mapfile -t names < <(ls -t "$root/artifacts" 2> /dev/null)
case $2 in
  'repos/atlas/harbor/actions/runs/7/artifacts?per_page=100')
    for at in "${!names[@]}"; do
      printf '{"id": %d, "name": "%s"}\n' "$at" "${names[$at]}"
    done | jq -s '{artifacts: .}' | jq -r "$4"
    ;;
  repos/atlas/harbor/actions/artifacts/*/zip)
    at=${2%/zip}
    cd "$root/artifacts/${names[${at##*/}]}" && zip -q - build.tar.gz
    ;;
  *) exit 1 ;;
esac
''';

/// A wait that ends at once, what the programs job had yet to leave there by
/// then.
const _sleep = r'''#!/bin/bash
root=$(cd "$(dirname "$0")/../.." && pwd)
if [ -d "$root/artifacts-to-come" ]; then
  mv "$root/artifacts-to-come" "$root/artifacts"
fi
''';

/// A time limit that is past at once for an archive GitHub stalls on, and
/// that nothing else reaches.
const _timeout = r'''#!/bin/bash
root=$(cd "$(dirname "$0")/../.." && pwd)
if [ -e "$root/stalls" ] && [[ "$*" == */zip ]]; then exit 124; fi
shift
exec "$@"
''';
