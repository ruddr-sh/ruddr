import 'dart:io';

import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/folders.dart';
import 'land_pool.dart';
import 'unit_world.dart' show briefOf;

/// A generator's line of shell (S759; mechanics only): it writes index.txt,
/// what each file in words/ says, one a line in their names' order, and out/,
/// a file of the same name for each, one that has no word there no more.
const words =
    'rm -rf out && mkdir -p out && cat words/*.txt > index.txt && '
    'cp words/*.txt out/';

/// The settings of a project app that lands on main, and whose generator
/// words, [run], writes index.txt and out/ (mechanics only), to go on with
/// more of app's own.
String generatorsOf(String run) =>
    'projects:\n'
    '  app:\n'
    '    branch: main\n'
    '    generators:\n'
    '      words:\n'
    '        paths: [index.txt, out/]\n'
    '        run: |-\n'
    '          $run\n';

/// The files of a repository whose words/ holds [held], as [words] writes
/// the rest (mechanics only).
Map<String, String> holding(List<String> held) => {
  for (final word in held) ...{
    'words/$word.txt': '$word\n',
    'out/$word.txt': '$word\n',
  },
  'index.txt': (held.toList()..sort()).map((word) => '$word\n').join(),
};

/// The files a unit writes that adds [word] where words/ holds [to]
/// (mechanics only).
Map<String, String> adds(String word, {required List<String> to}) => {
  'words/$word.txt': '$word\n',
  'out/$word.txt': '$word\n',
  'index.txt': holding([...to, word])['index.txt']!,
};

/// A team whose project app lands on main, main holding what [holding]
/// gives for [committed], and whose generator [generates] writes index.txt
/// and out/; its lands checked by [check], none unless given; and each of
/// [passed] passed (mechanics only).
Future<LandPool> generatedPool(
  TestSessionBuilder sessionBuilder, {
  required String generates,
  required List<String> committed,
  required Map<String, Map<String, String>> passed,
  String Function(String scripts)? check,
}) => LandPool.start(
  sessionBuilder,
  projects: (scripts) =>
      '${generatorsOf(generates)}'
      '${check == null ? '' : '    check: \'${check(scripts)}\'\n'}',
  committed: holding(committed),
  passed: passed,
);

/// Lands unit [name] of [pool], and waits for its members to rest from what
/// its land asked them to remove (mechanics only).
Future<void> landed(LandPool pool, String name) async {
  await pool.land(name);
  await restedFrom(pool, name);
}

/// Waits for unit [name] of [pool] to land, and for its members to rest from
/// what its land asked them to remove (mechanics only).
Future<void> restedFrom(LandPool pool, String name) async {
  await pool.untilLanded(name);
  await pool.world.units.lands;
  for (final member in [pool.implementer, pool.reviewer]) {
    await pool.world.watchWith(member, '$name landed as');
    await pool.world.endTurn(member);
  }
}

/// Gives unit [name] to [pool]'s server-implementer, which starts it, over
/// [over] when given (mechanics only).
Future<void> starts(LandPool pool, String name, {String? over}) async {
  await pool.world.units.add(
    pool.coordinator.token,
    member: 'server-implementer',
    brief: briefOf(name, 'Reviewed'),
    over: over,
  );
  await pool.world.watchWith(pool.implementer, 'unit $name is yours');
}

/// Commits [files] on main in [pool]'s repository, as your own commit,
/// outside the land queue (mechanics only).
Future<void> commits(LandPool pool, Map<String, String> files) async {
  for (final MapEntry(key: path, value: text) in files.entries) {
    await File('${pool.repository}/$path').create(recursive: true);
    await File('${pool.repository}/$path').writeAsString(text);
  }
  await pool.world.git(pool.repository, ['add', ...files.keys]);
  await pool.world.git(pool.repository, ['commit', '-q', '-m', 'Your own']);
}

/// main of [pool]'s repository, as it is, in a folder of its own: its own
/// checkout stays where its coordinator left it (mechanics only).
Future<String> mainOf(LandPool pool) async {
  final folder = '${await scratchFolder('main')}/app';
  await pool.world.git(pool.repository, [
    'clone',
    '-q',
    '--branch=main',
    pool.repository,
    folder,
  ]);
  return folder;
}

/// The words the generator's files in [folder] hold: index.txt's lines,
/// once out/ holds a file for each and no other, and nothing else otherwise
/// (mechanics only).
Future<List<String>> wordsIn(String folder) async {
  final index = await File('$folder/index.txt').readAsLines();
  final out = [
    await for (final entry in Directory('$folder/out').list())
      entry.uri.pathSegments.last,
  ]..sort();
  final named = [for (final word in index) '$word.txt'];
  if (out.join('\n') != named.join('\n')) {
    throw StateError('index.txt has $index, out/ $out');
  }
  return index;
}
