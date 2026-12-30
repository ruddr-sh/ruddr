import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// This repository's Dart program [script], compiled to kernel once for every
/// run of the tests, not once a file or a start (L717): its path, held in
/// [folder], which `Platform.resolvedExecutable` runs as it runs the script,
/// given `--packages=<packages>` where the program asks for a package's folder.
/// A script a test writes for itself is `kernelProgram`'s, gone with its test.
///
/// It's held by what it was made of: the bytes of the script, of each file it
/// imports and of its package config, and the Dart that compiled it. So it's
/// compiled again once any of them changes, and by no other time. It's put in
/// place whole, by a rename: of two runs that compile it at once, both have
/// it, and one cut half way leaves nothing another takes. What nobody asked
/// for in a day goes at the next compile.
Future<String> heldProgram(
  String script, {
  String packages = '.dart_tool/package_config.json',
  String folder = _folder,
}) async {
  final held = _Held(script, packages, folder);
  return held.now ??
      held.place(
        (arguments) => Process.run(Platform.resolvedExecutable, arguments),
      );
}

/// [heldProgram], found or compiled before this returns, for a command line
/// that's made where nothing can be waited for, as a kit's player's: the
/// first to ask waits a second for a small program.
String heldProgramNow(
  String script, {
  String packages = '.dart_tool/package_config.json',
  String folder = _folder,
}) {
  final held = _Held(script, packages, folder);
  if (held.now case final program?) return program;
  for (;;) {
    final making = held.making();
    final compiled = Process.runSync(
      Platform.resolvedExecutable,
      making.arguments,
    );
    if (held.put(making, compiled) case final program?) return program;
  }
}

/// The Dart program [source], named [name], as [heldProgram] holds a
/// script's: one a test's support holds as its words, on this package's
/// packages, started again and again.
Future<String> heldSource(String source, {required String name}) {
  final script = File(
    '$_folder/written/${_Held._short(utf8.encode(source))}/$name.dart',
  );
  if (!script.existsSync()) {
    script.parent.createSync(recursive: true);
    // Whole in its place, for a run beside this one.
    final written = script.parent.createTempSync('writing.');
    File('${written.path}/$name.dart')
      ..writeAsStringSync(source)
      ..renameSync(script.path);
    written.deleteSync();
  }
  return heldProgram(script.path);
}

const _folder = '.dart_tool/test_programs';

/// A compile under way: where it's made, when it began, and what `dart` is
/// given.
typedef _Making = ({Directory place, DateTime began, List<String> arguments});

/// Where [script]'s compiled programs are held: `<name>-<id>/<key>/<name>.dill`
/// in the folder, beside `sources`, the files the last one was made of.
final class _Held {
  _Held(this.script, this.packages, String folder)
    : name = script.split('/').last.replaceFirst(RegExp(r'\.dart$'), ''),
      _in = Directory(folder).absolute.path {
    final id = _short(
      utf8.encode('${File(script).absolute.path}\n${Platform.version}'),
    );
    _home = '$_in/$name-$id';
  }

  final String script;
  final String packages;
  final String name;
  final String _in;
  late final String _home;

  File get _sources => File('$_home/sources');

  /// The program of the sources as they are now; null for none yet.
  String? get now {
    try {
      final program = _programOf(_keyOf(_sources.readAsLinesSync()));
      // Asked for now, so no compile clears it as left.
      program.setLastModifiedSync(DateTime.now());
      return program.path;
    } on FileSystemException {
      return null;
    }
  }

  Future<String> place(
    Future<ProcessResult> Function(List<String> arguments) compile,
  ) async {
    for (;;) {
      final making = this.making();
      final compiled = await compile(making.arguments);
      if (put(making, compiled) case final program?) return program;
    }
  }

  _Making making() {
    Directory(_home).createSync(recursive: true);
    _clearLeft();
    final place = Directory(_home).createTempSync('making.');
    return (
      place: place,
      began: DateTime.now(),
      arguments: [
        'compile',
        'kernel',
        '--no-link-platform',
        '--packages=$packages',
        '--depfile=${place.path}/made_of',
        '--output=${place.path}/$name.dill',
        script,
      ],
    );
  }

  /// Puts what [making] made in its place, and gives its path; null where a
  /// source changed as it was compiled, which is then compiled again.
  String? put(_Making making, ProcessResult compiled) {
    final (:place, :began, arguments: _) = making;
    if (compiled.exitCode != 0) {
      place.deleteSync(recursive: true);
      throw StateError(
        'Compiling $script failed:\n${compiled.stdout}${compiled.stderr}',
      );
    }
    final madeOf = File('${place.path}/made_of');
    final sources = _named(madeOf.readAsStringSync());
    final key = _keyOf(sources);
    final now = DateTime.now();
    if (sources.any((source) {
      final changed = File(source).lastModifiedSync();
      // One dated later than now says nothing of when it changed.
      return !changed.isBefore(began) && !changed.isAfter(now);
    })) {
      place.deleteSync(recursive: true);
      return null;
    }
    madeOf.deleteSync();
    final program = _programOf(key);
    try {
      place.renameSync(program.parent.path);
    } on FileSystemException {
      // Another run's, of the same sources, came first.
      if (!program.existsSync()) rethrow;
      place.deleteSync(recursive: true);
    }
    File('$_home/sources.$key.${place.path.split('.').last}')
      ..writeAsStringSync(sources.join('\n'))
      ..renameSync(_sources.path);
    return program.path;
  }

  File _programOf(String key) => File('$_home/$key/$name.dill');

  /// The key of [sources] as they are now, by their paths and their bytes.
  static String _keyOf(List<String> sources) => _short([
    for (final source in sources) ...[
      ...utf8.encode('$source\n'),
      ...sha256.convert(File(source).readAsBytesSync()).bytes,
    ],
  ]);

  static String _short(List<int> bytes) =>
      '${sha256.convert(bytes)}'.substring(0, 16);

  /// The files a depfile, `<program>: <file> <file>…`, names, a space in a
  /// path after a backslash.
  static List<String> _named(String depfile) => [
    for (final path
        in depfile
            .substring(depfile.indexOf(': ') + 2)
            .trim()
            .split(RegExp(r'(?<!\\)\s+')))
      path.replaceAll(r'\ ', ' '),
  ];

  /// Clears the programs, and what a run cut half way left, that nobody asked
  /// for in a day.
  void _clearLeft() {
    final since = DateTime.now().subtract(const Duration(days: 1));
    for (final folder in Directory(_home).listSync().whereType<Directory>()) {
      try {
        final program = File('${folder.path}/$name.dill');
        final asked = (program.existsSync() ? program : folder)
            .statSync()
            .modified;
        if (asked.isBefore(since)) folder.deleteSync(recursive: true);
      } on FileSystemException {
        // Another run cleared it first.
      }
    }
  }
}
