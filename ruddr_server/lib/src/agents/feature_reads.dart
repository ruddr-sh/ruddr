import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/login_shell.dart';
import '../machine/programs.dart';
import 'agent_programs.dart';
import 'feature_part.dart';
import 'left_out.dart';

/// Which of the features a launch turns off each agent has, a role's and
/// Ruddr's own (L661), as its installed program itself says (S631;
/// [AgentProgram.features]): asked before a launch and a box's lists pass
/// them, since Codex refuses to start on one it doesn't know, a name
/// mistyped or a feature it dropped.
///
/// An answer holds for the program it came from, known by its file: once
/// an update puts another in its place, the next ask reads that one, in
/// the same moment.
final class FeatureReads {
  /// Asks each agent's program in [programs], by its path, through
  /// [shell], the login shell's form, bash's by default, as a launch runs
  /// it, each run killed once it has run [wait].
  FeatureReads({
    this.programs = const {},
    List<String>? shell,
    this.wait = const Duration(seconds: 10),
    void Function(String message)? log,
  }) : shell = shell ?? LoginShell.bash.exec,
       _log = log ?? ((_) {});

  /// Each agent's program, its path as the machine finds it, by its kind;
  /// one with none is asked nothing.
  final Map<AgentKind, String> programs;

  /// The command a program runs through, the program and its arguments
  /// after it.
  final List<String> shell;

  /// How long a run may take before it's killed.
  final Duration wait;

  final void Function(String message) _log;

  /// What each agent's program said of the names it was asked, or is being
  /// asked, by its kind: those it doesn't know, by the names, and the file
  /// that says so.
  final _said =
      <AgentKind, ({String file, Map<String, Future<List<String>?>> of})>{};

  /// [leftOut] without the features [kind]'s installed program doesn't
  /// have ([LeftOut.unknown], for its role's, and out of
  /// [LeftOut.byRuddr]). As it is for an agent that starts on any
  /// name, and where its program can't say, which is logged.
  Future<LeftOut> known(AgentKind kind, LeftOut leftOut) async {
    final part = programOf(kind)?.features;
    final path = programs[kind];
    final named = part?.namesIn(leftOut) ?? const <String>[];
    final names = {...named, ...leftOut.byRuddr}.toList();
    if (part == null || path == null || names.isEmpty) return leftOut;
    final file = await _fileAt(path);
    var said = _said[kind];
    if (said == null || said.file != file) {
      said = _said[kind] = (file: file, of: {});
    }
    final asked = names.join(',');
    final unknown = await (said.of[asked] ??= _ask(part, path, names));
    if (unknown == null) {
      // Asked again at the next launch.
      unawaited(said.of.remove(asked));
      return leftOut;
    }
    return leftOut.without(unknown, named: named);
  }

  /// The program's file at [path], through its links, as an update leaves
  /// another there: where it is, and when and how large it was put there.
  static Future<String> _fileAt(String path) async {
    try {
      final file = await File(path).resolveSymbolicLinks();
      final stat = await FileStat.stat(file);
      return '$file ${stat.changed.microsecondsSinceEpoch} ${stat.size}';
    } on FileSystemException {
      return path;
    }
  }

  /// Those of [names] the program at [path] doesn't know, asked through
  /// [part] again without each name it refuses until it takes the rest;
  /// null when it can't say.
  Future<List<String>?> _ask(
    FeaturePart part,
    String path,
    List<String> names,
  ) async {
    final left = [...names];
    final unknown = <String>[];
    while (left.isNotEmpty) {
      final command = [...shell, path, ...part.flagsFor(left)];
      final ProgramRun? ran;
      try {
        ran = await runWithin(
          command.first,
          command.sublist(1),
          timeout: wait,
        );
      } on ProcessException catch (error) {
        _log('could not ask $path for its features: ${error.message}');
        return null;
      }
      if (ran == null) {
        _log('$path didn\'t say its features within ${wait.inSeconds} s');
        return null;
      }
      if (ran.code == 0) break;
      final name = part.unknownIn(ran.err);
      if (name == null || !left.remove(name)) {
        // Never its words: they may quote a line of your settings.
        _log('$path didn\'t say its features: exit ${ran.code}, naming none');
        return null;
      }
      unknown.add(name);
    }
    return unknown;
  }
}
