import 'dart:convert';
import 'dart:io';

import 'executables.dart' show writeExecutable;
import 'scratch_files.dart' show newScratch;

/// A program of a test's own, at [path], that notes the pid of each of its
/// runs, in a folder gone after the test or group that made it (mechanics
/// only).
final class NotedProgram {
  NotedProgram._(this.path, this._runs);

  /// What a program that never answers does, a shell's line: nothing, for
  /// longer than any test waits.
  static const neverAnswers = 'exec sleep 600';

  /// Makes one named [name], in [folder] or in one of its own, that does what
  /// [script], a shell's, says.
  static Future<NotedProgram> make(
    String name,
    String script, {
    String? folder,
  }) async {
    final notes = await newScratch('program');
    final runs = File('$notes/runs');
    final program = writeExecutable(
      '${folder ?? notes}/$name',
      '#!/bin/sh\necho \$\$ >> ${runs.path}\n$script\n',
    );
    return NotedProgram._(program.path, runs);
  }

  final String path;

  final File _runs;

  /// The folder it's in, for a PATH.
  String get folder => File(path).parent.path;

  /// Its runs so far, each its pid.
  List<int> get runs => [
    if (_runs.existsSync())
      for (final line in const LineSplitter().convert(
        _runs.readAsStringSync(),
      ))
        int.parse(line),
  ];
}
