import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/code_grammar.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeTokens;

import '../support/gone.dart';
import '../support/reviews.dart' show roomForColours;

// Every file's colours at once (A129; review/p1 A): VS Code's grammars read
// each file by its name, each scope taking the kind Dark+ and Light+ colour
// it by; a language server's tokens refine them.

/// What [tokens] give [text]'s lines, each token as `word=kind`, a line's
/// tokens apart by spaces, lines with none left out, the others apart by
/// ` / `.
String kindsIn(String text, CodeTokens tokens) {
  final lines = text.split('\n');
  return [
    for (final (at, line) in lines.indexed)
      if (tokens[at + 1] case final read?)
        read
            .map(
              (token) =>
                  '${line.substring(token.start, token.end)}='
                  '${token.kind.name}',
            )
            .join(' '),
  ].join(' / ');
}

/// What the grammar of the file at [path] reads of [text], as [kindsIn]
/// writes it.
String readOf(String path, String text) =>
    kindsIn(text, CodeGrammar.shared.read(text, grammarOf(path)));

/// Each extension the server's registry names a language by, as
/// `ruddr_server/lib/src/languages/languages.dart`'s `Languages.usual` lists
/// them, which the app can't reach: kept with it, so that each of its files
/// is coloured in its first frame (L448).
const registryExtensions = [
  '.dart',
  '.spy.yaml',
  '.spy.yml',
  '.spy',
  '.yaml',
  '.yml',
  '.json',
  '.jsonc',
  '.ts',
  '.tsx',
  '.mts',
  '.cts',
  '.js',
  '.jsx',
  '.mjs',
  '.cjs',
  '.py',
  '.pyi',
  '.go',
  '.rs',
  '.c',
  '.h',
  '.cc',
  '.cpp',
  '.cxx',
  '.hh',
  '.hpp',
  '.hxx',
  '.m',
  '.mm',
  '.swift',
  '.sh',
  '.bash',
];

/// How many of [_longDart]'s files were made: none is one read before.
var _files = 0;

/// A Dart file of 800 lines, longer than the window reads on its own
/// thread, none of its words another's.
String _longDart() {
  final file = _files++;
  return [
    for (var line = 1; line <= 800; line++)
      "  final value${file}_$line = 'line $line'; // Its line $line.",
  ].join('\n');
}

/// A Dart file of 800 lines, each as [lineOf] has it by its number.
String _longOf(String Function(int line) lineOf) =>
    [for (var line = 1; line <= 800; line++) lineOf(line)].join('\n');

/// Reads [text], Dart, and waits until nothing holds the tokens it gave
/// ([untilGone]): what they were ([kindsIn]).
Future<String> _kindsOnceGone(String text) async {
  final (kinds, held) = () {
    final tokens = CodeGrammar.shared.read(text, 'dart');
    return (kindsIn(text, tokens), WeakReference<Object>(tokens));
  }();
  await untilGone(held);
  return kinds;
}

void main() {
  test(
    "Given pubspec.yaml's name, a comment, its version, a flag and a count, "
    'when its grammar reads it, '
    'then its keys read as tags, its values as values of data, its comment as a comment, its flag as a keyword and its count as a number.',
    () {
      final read = readOf(
        'ruddr_flutter/pubspec.yaml',
        'name: ruddr_flutter\n'
            '# A comment.\n'
            'version: 1.0.0+1\n'
            'flag: true\n'
            'count: 3\n',
      );

      expect(
        read,
        'name=tag ruddr_flutter=value / # A comment.=comment / '
        'version=tag 1.0.0+1=value / flag=tag true=keyword / '
        'count=tag 3=number',
      );
    },
  );

  test(
    'Given a Dart method with a doc comment, an if, a return and a string holding a name and an escape, '
    'when its grammar reads it, '
    'then its keywords, control flow, types, functions, strings, escape, number and comment read as their kinds, and the name its comment brackets as a variable.',
    () {
      final read = readOf(
        'lib/greeter.dart',
        '/// Says [name] back.\n'
            'Widget build(BuildContext context) {\n'
            '  if (name.isEmpty) return const SizedBox.shrink();\n'
            "  final said = 'Hello, \$name\\n';\n"
            '  return Text(said.trim(), maxLines: 1);\n'
            '}\n',
      );

      expect(
        read,
        '/// Says =comment [name]=variable  back.=comment / '
        'Widget=type build=method BuildContext=type / '
        'if=control return=control const=keyword SizedBox=type '
        'shrink=method / '
        "final=keyword 'Hello, =string name=variable \\n=escape '=string / "
        'return=control Text=type trim=method 1=number',
      );
    },
  );

  test(
    'Given a Markdown page with a heading, bold, italic and inline code, a list and a fenced Dart line, '
    'when its grammar reads it, '
    'then each reads as its kind, and the fenced line as Dart does.',
    () {
      final read = readOf(
        'docs/features/review.md',
        '# A heading\n'
            '\n'
            'Some **bold** and *italic* text with `code`.\n'
            '\n'
            '- a list item\n'
            '\n'
            '```dart\n'
            'final a = 1;\n'
            '```\n',
      );

      expect(
        read,
        '# A heading=heading / '
        '**bold**=strong *italic*=emphasis `code`=string / -=keyword / '
        'final=keyword 1=number',
      );
    },
  );

  test(
    "Given a Serverpod protocol file's class and its fields, "
    "when Serverpod's grammar reads it, "
    'then its keys read as tags, its fields as variables and their types as types.',
    () {
      final read = readOf(
        'ruddr_server/lib/src/files/files_entry.spy.yaml',
        'class: FilesEntry\n'
            'fields:\n'
            '  name: String\n'
            '  folder: bool\n',
      );

      expect(
        read,
        'class=tag FilesEntry=type / fields=tag / name=variable String=type / '
        'folder=variable bool=type',
      );
    },
  );

  test(
    "Given a Serverpod model's class and its field, written as a model file and as a YAML file, "
    'when each one is read by the grammar its name picks, '
    "then the model file's class and type read as types and its field as a variable, where YAML's read them as values.",
    () {
      const text = 'class: FilesEntry\nfields:\n  name: String\n';

      final read = (
        model: readOf('ruddr_server/lib/src/files/files_entry.spy.yaml', text),
        yaml: readOf('ruddr_server/lib/src/files/files_entry.yaml', text),
      );

      expect(read, (
        model:
            'class=tag FilesEntry=type / fields=tag / '
            'name=variable String=type',
        yaml:
            'class=tag FilesEntry=value / fields=tag / '
            'name=tag String=value',
      ));
    },
  );

  test('Given model files named files_entry.spy.yml and files_entry.spy, '
      'when their grammars are picked by their names, '
      "then each takes Serverpod's.", () {
    expect(
      [
        grammarOf('ruddr_server/lib/src/files/files_entry.spy.yml'),
        grammarOf('ruddr_server/lib/src/files/files_entry.spy'),
      ],
      ['serverpod', 'serverpod'],
    );
  });

  test(
    "Given a JSON object's keys and values, "
    'when its grammar reads it, '
    'then its keys read as keys, its string a string, its number a number and its flag a keyword.',
    () {
      final read = readOf(
        'ruddr_server/hooks/claude-settings.json',
        '{"type": "command", "n": 3, "ok": true}\n',
      );

      expect(
        read,
        '"type"=key "command"=string "n"=key 3=number "ok"=key true=keyword',
      );
    },
  );

  test(
    'Given a shell script with a for loop over its arguments, '
    'when its grammar reads it, '
    'then its loop reads as control flow, its commands as functions and its variables as variables.',
    () {
      final read = readOf(
        'tool/run.sh',
        'for f in "\$@"; do echo "\$f"; done\n',
      );

      expect(
        read,
        'for=control f=variable in=control "=string \$@=variable "=string '
        'do=control echo=method "=string \$f=variable "=string done=control',
      );
    },
  );

  test(
    "Given a file named by each extension the server's registry names a language by, "
    'when their grammars are picked by their names, '
    "then each takes its language's grammar.",
    () {
      final picked = {
        for (final extension in registryExtensions)
          extension: grammarOf('src/file$extension'),
      };

      expect(picked, {
        '.dart': 'dart',
        '.spy.yaml': 'serverpod',
        '.spy.yml': 'serverpod',
        '.spy': 'serverpod',
        '.yaml': 'yaml',
        '.yml': 'yaml',
        '.json': 'json',
        '.jsonc': 'jsonc',
        '.ts': 'typescript',
        '.tsx': 'tsx',
        '.mts': 'typescript',
        '.cts': 'typescript',
        '.js': 'javascript',
        '.jsx': 'jsx',
        '.mjs': 'javascript',
        '.cjs': 'javascript',
        '.py': 'python',
        '.pyi': 'python',
        '.go': 'go',
        '.rs': 'rust',
        '.c': 'c',
        '.h': 'cpp',
        '.cc': 'cpp',
        '.cpp': 'cpp',
        '.cxx': 'cpp',
        '.hh': 'cpp',
        '.hpp': 'cpp',
        '.hxx': 'cpp',
        '.m': 'objective-c',
        '.mm': 'objective-cpp',
        '.swift': 'swift',
        '.sh': 'shellscript',
        '.bash': 'shellscript',
      });
    },
  );

  test(
    "Given a file named by each extension the server's registry names a language by, "
    'when their grammars are picked by their names, '
    'then none names a grammar the app has none of.',
    () {
      final lacking = [
        for (final extension in registryExtensions)
          if (grammarOf('src/file$extension') case final grammar
              when grammar == null || grammarOfFence(grammar) != grammar)
            extension,
      ];

      expect(lacking, isEmpty);
    },
  );

  test(
    'Given a Python function returning a string and a name, with a comment, '
    'when its grammar reads it, '
    'then its def reads as a keyword, its name a function, its return control flow, its string a string and its comment a comment.',
    () {
      final read = readOf(
        'tool/build.py',
        'def build(name):\n    return "x" + name  # done\n',
      );

      expect(
        read,
        'def=keyword build=method name=variable / '
        'return=control "x"=string # done=comment',
      );
    },
  );

  test(
    'Given a protocol file, a Dockerfile, a script and a licence, '
    'when their grammars are picked by their names, '
    "then the protocol file takes Serverpod's, the Dockerfile Docker's, the script the shell's, and the licence none.",
    () {
      expect(
        [
          grammarOf('ruddr_server/lib/src/files/files_file.spy.yaml'),
          grammarOf('tool/Dockerfile'),
          grammarOf('tool/run.sh'),
          grammarOf('LICENSE'),
        ],
        ['serverpod', 'docker', 'shellscript', null],
      );
    },
  );

  test(
    "Given a Dart line `if (ok) return picked;` as its grammar reads it, and its language's server reading its return as a keyword and picked as a variable, "
    "when the server's tokens refine the grammar's, "
    'then picked takes the variable, and the return stays control flow.',
    () {
      const line = 'if (ok) return picked;';
      final grammar = CodeGrammar.shared.read(line, 'dart')[1]!;
      const server = [
        CodeToken(8, 6, CodeKind.keyword),
        CodeToken(15, 6, CodeKind.variable),
      ];

      final refined = refinedBy(grammar, server);

      expect(
        kindsIn(line, {1: refined}),
        'if=control return=control picked=variable',
      );
    },
  );

  test('Given a Dart file longer than the window reads on its own thread, '
      'when it is read soon, '
      'then each of its lines reads as it does alone, now.', () async {
    final text = [
      for (var line = 1; line <= 800; line++)
        "  final value$line = 'line $line'; // Its line $line.",
    ].join('\n');

    final soon = await CodeGrammar.shared.readSoon(text, 'dart');

    expect(soon, {
      for (var line = 1; line <= 800; line++)
        line: CodeGrammar.shared.read(
          "  final value$line = 'line $line'; // Its line $line.",
          'dart',
        )[1],
    });
  });

  group('Given a long Dart file whose own thread ended as it read it,', () {
    late String text;
    late Object? failed;

    setUp(() async {
      // Its thread stands before the file is asked for.
      await CodeGrammar.shared.readSoon(_longDart(), 'dart');
      text = _longDart();
      final reading = CodeGrammar.shared
          .readSoon(text, 'dart')
          .then<Object?>((_) => null, onError: (Object error) => error);
      CodeGrammar.shared.endReading();
      failed = await reading;
    });

    test('when it is waited for, '
        'then it fails, and holds nobody (A604).', () {
      expect(failed, isA<StateError>());
    });

    test('when it is read again, '
        'then each of its lines is read, on another thread (A604).', () async {
      final again = await CodeGrammar.shared.readSoon(text, 'dart');

      expect(again, hasLength(800));
    });
  });

  test(
    'Given two Dart texts of 10 KB each, 20 KB in all, more than the window reads at once, '
    'when they are read soon together, '
    'then each line of each reads as it does alone, now.',
    () async {
      final texts = [
        for (final name in ['first', 'second'])
          [
            for (var line = 1; line <= 240; line++)
              "  final $name$line = 'line $line'; // Its line.",
          ].join('\n'),
      ];

      final soon = await CodeGrammar.shared.readAllSoon([
        (texts[0], 'dart'),
        (texts[1], 'dart'),
      ]);

      expect(soon, [
        for (final name in ['first', 'second'])
          {
            for (var line = 1; line <= 240; line++)
              line: CodeGrammar.shared.read(
                "  final $name$line = 'line $line'; // Its line.",
                'dart',
              )[1],
          },
      ]);
    },
  );

  group(
    'Given room for the colours of two files of 800 Dart lines, and one read, then another,',
    () {
      late String first;
      late String second;

      setUp(() {
        // Each takes some 100 KB, its text two bytes a character.
        roomForColours(250 * 1024);
        first = _longDart();
        second = _longDart();
        CodeGrammar.shared
          ..read(first, 'dart')
          ..read(second, 'dart');
      });

      test('when a third is read, '
          'then the first is to be read again (A729).', () {
        CodeGrammar.shared.read(_longDart(), 'dart');

        expect(CodeGrammar.shared.readNow(first, 'dart'), isNull);
      });

      test('when a third is read, '
          'then the second is still at hand (A729).', () {
        CodeGrammar.shared.read(_longDart(), 'dart');

        expect(CodeGrammar.shared.readNow(second, 'dart'), hasLength(800));
      });

      test('when the first is asked for again and a third is read, '
          'then the first is still at hand (A729).', () {
        CodeGrammar.shared
          ..read(first, 'dart')
          ..read(_longDart(), 'dart');

        expect(CodeGrammar.shared.readNow(first, 'dart'), hasLength(800));
      });
    },
  );

  test('Given Dart you type in, read once, '
      'when a word of its second line becomes another, '
      'then its colours are those of the text read whole.', () {
    const was = 'final day = 1;\nint tide() => day;\nfinal low = tide();';
    const now = 'final day = 1;\nvar tide() => day;\nfinal low = tide();';
    final typed = TypedColours()..read(was, 'dart');

    final tokens = typed.read(now, 'dart');

    expect(
      kindsIn(now, tokens),
      kindsIn(now, CodeGrammar.shared.read(now, 'dart')),
    );
  });

  test('Given Dart you type in, read once, '
      'when a comment is opened on its first line, '
      'then every line under it is coloured as one.', () {
    const was = 'final day = 1;\nint tide() => day;';
    final typed = TypedColours()..read(was, 'dart');

    final tokens = typed.read('/* $was', 'dart');

    expect(
      [
        for (final MapEntry(:key, :value) in tokens.entries)
          (key, value.single.kind),
      ],
      [(1, CodeKind.comment), (2, CodeKind.comment)],
    );
  });

  test('Given Dart you type in, read once, whose colours the app had already, '
      'when a letter is typed on its last line, '
      'then the lines over it are read no more.', () {
    const was = 'final day = 1;\nint tide() => day;\nfinal low = tide();';
    CodeGrammar.shared.read(was, 'dart');
    final typed = TypedColours();
    final before = typed.read(was, 'dart');

    final after = typed.read('$was;', 'dart');

    // A reading makes each line's anew.
    expect([after[1], after[2]], [same(before[1]), same(before[2])]);
  });

  test('Given room for 250 KB of colours, '
      'when two files of 40,000 characters are read, each a comment a line, '
      'then the first is still at hand (A729).', () {
    roomForColours(250 * 1024);
    final first = _longOf((line) => '// Its berth $line.'.padRight(49, '.'));

    CodeGrammar.shared
      ..read(first, 'dart')
      ..read(_longOf((line) => '// Its quay $line.'.padRight(49, '.')), 'dart');

    expect(CodeGrammar.shared.readNow(first, 'dart'), hasLength(800));
  });

  test('Given room for 250 KB of colours, '
      'when two files of 40,000 characters are read, each 24 numbers a line, '
      'then the first is to be read again (A729).', () {
    roomForColours(250 * 1024);
    final first = _longOf((_) => '1,' * 24);

    CodeGrammar.shared
      ..read(first, 'dart')
      ..read(_longOf((_) => '2,' * 24), 'dart');

    expect(CodeGrammar.shared.readNow(first, 'dart'), isNull);
  });

  test('Given 800 lines of Dart read once, what drew their colours gone since, '
      'when they are asked for again, '
      'then each line has the colours it had (A729).', () async {
    final text = _longDart();
    final before = await _kindsOnceGone(text);

    final again = CodeGrammar.shared.readNow(text, 'dart')!;

    expect(kindsIn(text, again), before);
  });

  group('Given the app, which reads code on other threads,', () {
    setUp(() => CodeGrammar.shared.readsHere = false);

    tearDown(() => CodeGrammar.shared.readsHere = true);

    test('when a Dart text of 10 KB is read soon, '
        'then each of its lines reads as it does alone, now.', () async {
      final text = [
        for (var line = 1; line <= 240; line++)
          "  final short$line = 'line $line'; // Its line.",
      ].join('\n');

      final soon = await CodeGrammar.shared.readSoon(text, 'dart');

      expect(soon, {
        for (var line = 1; line <= 240; line++)
          line: CodeGrammar.shared.read(
            "  final short$line = 'line $line'; // Its line.",
            'dart',
          )[1],
      });
    });

    test(
      'when the last of five long Dart texts asked for in turn is waited for, '
      'then it comes before the second (A691).',
      () async {
        final texts = [for (var text = 1; text <= 5; text++) _longDart()];
        final came = <int>[];

        await Future.wait([
          for (final (at, text) in texts.indexed)
            CodeGrammar.shared
                .readAllSoon([(text, 'dart')])
                .then((_) => came.add(at + 1)),
          CodeGrammar.shared.readSoon(texts.last, 'dart'),
        ]);

        expect(came.indexOf(5), lessThan(came.indexOf(2)));
      },
    );

    test(
      'when the last two of five long Dart texts asked for in turn are to go next, '
      'then they come before the second, in their order (A732).',
      () async {
        final texts = [for (var text = 1; text <= 5; text++) _longDart()];
        final came = <int>[];

        final reading = Future.wait([
          for (final (at, text) in texts.indexed)
            CodeGrammar.shared
                .readAllSoon([(text, 'dart')])
                .then((_) => came.add(at + 1)),
        ]);
        CodeGrammar.shared.goNext([(texts[3], 'dart'), (texts[4], 'dart')]);
        await reading;

        expect(came.where((text) => text != 1), [4, 5, 2, 3]);
      },
    );

    test(
      'when the last of three Dart texts of 10 KB is to go next, the first being read, '
      'then it comes before the second (A732).',
      () async {
        final texts = [
          for (var text = 1; text <= 3; text++)
            '// Short text ${_files++}.\n${_longDart().substring(0, 10 * 1024)}',
        ];
        await CodeGrammar.shared.readSoon("final before = 'three';", 'dart');
        final goesOn = CodeGrammar.shared.holdReading(short: true);
        final came = <int>[];
        Future<void> read(int text) => CodeGrammar.shared
            .readSoon(texts[text - 1], 'dart')
            .then((_) => came.add(text));
        final first = read(1);
        // The thread has the first, and no room for another beside it.
        await pumpEventQueue();
        final others = [read(2), read(3)];
        await pumpEventQueue();

        CodeGrammar.shared.goNext([(texts.last, 'dart')]);
        goesOn();
        await Future.wait([first, ...others]);

        expect(came, [1, 3, 2]);
      },
    );

    test('when the system ends the thread that reads a short Dart text, '
        'then its colours still come (A691).', () async {
      // Its thread stands before the text is asked for.
      await CodeGrammar.shared.readSoon("final before = 'it';", 'dart');
      final reading = CodeGrammar.shared.readSoon(
        [
          for (var line = 1; line <= 240; line++) 'final ended$line = 1;',
        ].join('\n'),
        'dart',
      );
      CodeGrammar.shared.endReading();

      expect(await reading, hasLength(240));
    });
  });

  group(
    'Given the thread of the long Dart texts held at one, and a short text among those that wait their turn there,',
    () {
      late String short;
      late void Function() goesOn;
      late Future<List<CodeTokens>> among;

      setUp(() async {
        CodeGrammar.shared.readsHere = false;
        await CodeGrammar.shared.readSoon(_longDart(), 'dart');
        goesOn = CodeGrammar.shared.holdReading();
        short = "final waits${_files++} = 'its turn';";
        among = CodeGrammar.shared.readAllSoon([
          (_longDart(), 'dart'),
          (short, 'dart'),
        ]);
        await pumpEventQueue();
      });

      tearDown(() async {
        goesOn();
        await among;
        CodeGrammar.shared.readsHere = true;
      });

      test('when the short one is waited for, '
          'then it comes while the long one is still read (A691).', () async {
        final soon = await CodeGrammar.shared.readSoon(short, 'dart');

        expect(soon, hasLength(1));
      });

      test('when the short one is waited for, and the others come, '
          'then it was read once, for both (A691).', () async {
        final soon = await CodeGrammar.shared.readSoon(short, 'dart');
        goesOn();

        expect(identical((await among).last, soon), isTrue);
      });
    },
  );

  test(
    'Given a short Dart text that the thread of the long ones was sent among others, '
    'when it is waited for, and the system ends that thread, '
    'then its colours still come (A691).',
    () async {
      CodeGrammar.shared.readsHere = false;
      addTearDown(() => CodeGrammar.shared.readsHere = true);
      await CodeGrammar.shared.readSoon(_longDart(), 'dart');
      CodeGrammar.shared.holdReading();
      final text = "final sent = 'among others';";
      final among = CodeGrammar.shared
          .readAllSoon([(text, 'dart'), (_longDart(), 'dart')])
          .then<Object?>((_) => null, onError: (Object error) => error);
      await pumpEventQueue();

      final soon = CodeGrammar.shared.readSoon(text, 'dart');
      CodeGrammar.shared.endReading();

      expect(
        (lines: (await soon).length, amongFailed: await among is StateError),
        (lines: 1, amongFailed: true),
      );
    },
  );
}
