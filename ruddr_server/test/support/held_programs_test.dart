import 'dart:io';

import 'package:test/test.dart';

import 'held_programs.dart';

/// The programs the tests start, compiled once for every run of them (L717;
/// held_programs.dart).
void main() {
  late String folder;
  late String held;

  setUp(() async {
    final scratch = await Directory.systemTemp.createTemp('held.');
    addTearDown(() => scratch.delete(recursive: true));
    folder = scratch.path;
    held = '$folder/held';
  });

  /// What the program at [program] prints.
  Future<String> saidBy(String program) async =>
      '${(await Process.run(Platform.resolvedExecutable, [program])).stdout}'
          .trim();

  /// Writes the program `says.dart`, which prints the word of `word.dart`
  /// beside it, [word]; its path.
  Future<String> saying(String word) async {
    await File('$folder/word.dart').writeAsString("const word = '$word';\n");
    final script = File('$folder/says.dart');
    await script.writeAsString(
      "import 'word.dart';\n\nvoid main() => print(word);\n",
    );
    return script.path;
  }

  group('Given a program that says "ebb", held compiled,', () {
    late String script;
    late String first;
    late DateTime made;

    setUp(() async {
      script = await saying('ebb');
      first = await heldProgram(script, folder: held);
      made = File(first).parent.statSync().changed;
    });

    test(
      'when it is asked for again, '
      'then the same one is given, not compiled again.',
      () async {
        final again = await heldProgram(script, folder: held);

        expect(
          [again, File(again).parent.statSync().changed],
          [first, made],
        );
      },
    );

    test(
      'when it is asked for where nothing can be waited for, '
      'then the same one is given.',
      () {
        final now = heldProgramNow(script, folder: held);

        expect(now, first);
      },
    );

    test(
      'when a file it imports says "flow" and it is asked for again, '
      'then the one given says "flow".',
      () async {
        await File('$folder/word.dart').writeAsString("const word = 'flow';\n");

        final changed = await heldProgram(script, folder: held);

        expect(await saidBy(changed), 'flow');
      },
    );
  });

  test(
    'Given a program never compiled, '
    'when two ask for it at once, '
    'then both are given the same one, which says its word, and nothing half made is left.',
    () async {
      final script = await saying('ebb');

      final given = await Future.wait([
        heldProgram(script, folder: held),
        heldProgram(script, folder: held),
      ]);

      expect(given.first, given.last);
      expect(await saidBy(given.first), 'ebb');
      expect([
        for (final entry in Directory(held).listSync(recursive: true))
          if (entry.path.contains('making.')) entry.path,
      ], isEmpty);
    },
  );

  test(
    'Given a compile of a program cut half way, its file written in part, '
    'when the program is asked for, '
    'then the one given is whole and says its word.',
    () async {
      final script = await saying('ebb');
      final whole = await heldProgram(script, folder: held);
      final home = File(whole).parent.parent;
      await File(whole).parent.rename('${home.path}/making.cut');
      await File('${home.path}/making.cut/says.dill').writeAsString('cut');

      final given = await heldProgram(script, folder: held);

      expect(await saidBy(given), 'ebb');
    },
  );
}
