import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../support/executables.dart' show writeExecutable;
import '../../support/held_programs.dart';
import 'kit.dart';
import 'player.dart';

/// A copy of the kits in a scratch folder, gone after the test or group,
/// beside a `bin` whose claude says it's [version], and does nothing
/// else.
Future<Directory> kitsWith({required String version}) async {
  final scratch = await Directory.systemTemp.createTemp('live.');
  addTearDown(() => scratch.delete(recursive: true));
  final copied = await Process.run('cp', [
    '-r',
    Kit.kits,
    '${scratch.path}/kits',
  ]);
  if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
  writeExecutable(
    '${scratch.path}/bin/claude',
    '#!/bin/sh\n'
        '[ "\$1" = --version ] && echo "$version (Claude Code)" && exit 0\n'
        'exit 1\n',
  );
  return Directory('${scratch.path}/kits');
}

/// Gives the claude beside [kits] an account: it answers for its login as its
/// kit recorded it in `login/<login>.jsonl`, and for its limits as in
/// `usage/<usage>.jsonl`, its week [used] percent used until 2100, where given.
Future<void> accountOf(
  Directory kits, {
  required String login,
  required String usage,
  int? used,
}) async {
  final claude = Kit.read(Directory('${kits.path}/claude'));
  final limits = File('${kits.parent.path}/usage.jsonl');
  final recorded = await File(claude.path('usage/$usage.jsonl')).readAsString();
  await limits.writeAsString(
    used == null
        ? recorded
        : recorded.replaceFirstMapped(
            RegExp(
              r'(\\"seven_day\\":\{\\"utilization\\":)\d+(,\\"resets_at\\":\\")[^\\]*',
            ),
            (match) => '${match[1]}$used${match[2]}2100-01-01T00:00:00+00:00',
          ),
  );
  final played =
      "exec '${Platform.resolvedExecutable}' '${Player.processProgram}'";
  writeExecutable(
    '${kits.parent.path}/bin/claude',
    '#!/bin/sh\n'
        'case "\$1" in\n'
        '  --version) echo "${_versionOf(kits)} (Claude Code)" ;;\n'
        "  auth) $played '${claude.path('login/$login.jsonl')}' --argv \"\$@\" ;;\n"
        "  *) $played '${limits.path}' --argv \"\$@\" ;;\n"
        'esac\n',
  );
}

/// The version the claude beside [kits] says.
String _versionOf(Directory kits) => Kit.versionIn(
  '${Process.runSync('${kits.parent.path}/bin/claude', ['--version']).stdout}',
)!;

/// [folder] as a path relative to this test's own folder, the runner's.
String _relative(String folder) {
  final here = Directory.current.absolute.uri.pathSegments
      .where((part) => part.isNotEmpty)
      .toList();
  final there = Directory(
    folder,
  ).absolute.uri.pathSegments.where((part) => part.isNotEmpty).toList();
  var common = 0;
  while (common < here.length &&
      common < there.length &&
      here[common] == there[common]) {
    common++;
  }
  return [
    for (var up = common; up < here.length; up++) '..',
    ...there.skip(common),
  ].join('/');
}

/// A live run's recordings beside [kits], as Claude's kit there holds
/// them, each line of its first turn's transcript as [line] makes it.
Future<Directory> runOf(
  Directory kits, {
  required Map<String, Object?> Function(Map<String, Object?> line) line,
}) async {
  final run = '${kits.parent.path}/run';
  final copied = await Process.run('cp', ['-r', '${kits.path}/claude', run]);
  if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
  final turn = File('$run/transcripts/turn.jsonl');
  await turn.writeAsString(
    [
      for (final text in await turn.readAsLines())
        if (text.isNotEmpty)
          '${jsonEncode(line((jsonDecode(text) as Map).cast()))}\n',
    ].join(),
  );
  return Directory(run);
}

/// What `dart` is given to run the live run's program, tool/contract_live.dart,
/// before what it's given itself (mechanics only).
Future<List<String>> liveRun() async => [
  '--packages=.dart_tool/package_config.json',
  await heldProgram('tool/contract_live.dart'),
];

/// What the runner made of the live run [arguments] name, its agents and
/// options, on [kits]: its exit code and what it said. Its PATH starts
/// with the `bin` beside [kits], as a folder relative to the runner's own.
Future<({int code, List<String> said})> runner(
  Directory kits,
  List<String> arguments,
) async {
  final ran = await Process.run(
    Platform.resolvedExecutable,
    [
      ...await liveRun(),
      ...arguments,
      '--kits',
      kits.path,
    ],
    environment: {
      'PATH':
          '${_relative('${kits.parent.path}/bin')}:'
          '${Platform.environment['PATH']}',
    },
  );
  return (
    code: ran.exitCode,
    said: const LineSplitter().convert('${ran.stdout}${ran.stderr}'),
  );
}

/// The line at which [recording], Claude's in [kits], says its first
/// turn ended, from 1.
int turnEndIn(Directory folder, String recording) =>
    File('${folder.path}/$recording').readAsLinesSync().indexWhere(
      (line) => line.contains('"subtype":"turn_duration"'),
    ) +
    1;
