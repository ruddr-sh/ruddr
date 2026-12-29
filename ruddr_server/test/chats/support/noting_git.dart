import 'dart:io';

import 'package:test/test.dart';

import '../../support/executables.dart';
import '../../support/scratch_files.dart' show takeAway;

/// A git that notes each call's arguments in its [calls] file, one call a
/// line, then runs git with them (S352): a read of the commits linked to
/// decisions is known by its command and its arguments. It notes too the
/// process that started each call, with its arguments, in [started]
/// (S546), as a run through the server's spawner is known. Not the one Bring
/// in's test notes with, which keeps a call's folder and command alone
/// (`found_at_once_test`). A call naming the commit [hold] names waits,
/// once noted, till [open], and is noted again as it goes on ([letGo]); one
/// that waits as its world stops goes on then ([letGoAs]).
/// Gone after the test or group that made it.
final class NotingGit {
  NotingGit._(this._folder)
    : calls = File('${_folder.path}/calls'),
      _starts = File('${_folder.path}/starts'),
      _letGo = File('${_folder.path}/let-go');

  final Directory _folder;

  /// Each call's arguments, a line each, in order.
  final File calls;

  /// Each call's parent's pid, then its arguments, a line each, in order.
  final File _starts;

  final File _letGo;

  /// The git to run in its place: a script that notes, holds, then runs
  /// git.
  String get path => '${_folder.path}/git';

  /// Makes one, its folder of its own.
  static Future<NotingGit> make() async {
    final folder = await Directory.systemTemp.createTemp('git.');
    addTearDown(() => takeAway(folder));
    final git = NotingGit._(folder);
    final held = '${folder.path}/held';
    final opened = '${folder.path}/open';
    final waiting = '${folder.path}/$_waiting';
    await Directory(waiting).create();
    // A held call waits for the open file a minute at most, so none
    // outlives a test that failed before it opened.
    writeExecutable(
      git.path,
      '#!/bin/sh\n'
      'printf \'%s\\n\' "\$*" >> \'${git.calls.path}\'\n'
      'printf \'%s %s\\n\' "\$PPID" "\$*" >> \'${git._starts.path}\'\n'
      'held=\$(cat \'$held\' 2>/dev/null)\n'
      'if [ -n "\$held" ]; then\n'
      '  case "\$*" in\n'
      '    *"\$held"*)\n'
      '      tries=0\n'
      '      : > \'$waiting\'/\$\$\n'
      '      while [ ! -e \'$opened\' ] && [ -e \'$waiting\'/\$\$ ] &&\n'
      '          [ \$tries -lt 3000 ]; do\n'
      '        sleep 0.02\n'
      '        tries=\$((tries + 1))\n'
      '      done\n'
      '      rm -f \'$waiting\'/\$\$\n'
      '      printf \'%s\\n\' "\$*" >> \'${git._letGo.path}\'\n'
      '      ;;\n'
      '  esac\n'
      'fi\n'
      'exec git "\$@"\n',
    );
    return git;
  }

  /// Holds each call naming [sha] from now on, once noted, till [open].
  Future<void> hold(String sha) =>
      File('${_folder.path}/held').writeAsString(sha);

  /// Lets every call held go on, those waiting and those to come.
  Future<void> open() => File('${_folder.path}/open').writeAsString('');

  /// Waits for [stopping], a world's stop, letting each call of its [git] that
  /// waits go on meanwhile, if it's one of these: a world waits as it stops
  /// for what it asked git, which else goes on only once its minute is over.
  /// What's held stays held for the world after it.
  static Future<void> letGoAs(
    Future<void> stopping, {
    required String git,
  }) async {
    final waiting = Directory('${File(git).parent.path}/$_waiting');
    var stopped = !waiting.existsSync();
    final stop = stopping.whenComplete(() => stopped = true);
    while (!stopped) {
      for (final call in waiting.listSync()) {
        try {
          call.deleteSync();
        } on PathNotFoundException {
          // It went on by itself meanwhile.
        }
      }
      await Future.any([
        stop,
        Future<void>.delayed(const Duration(milliseconds: 20)),
      ]);
    }
    await stop;
  }

  /// The folder in which each call that waits has a file, by its pid, gone as
  /// it goes on.
  static const _waiting = 'waiting';

  /// Whether a call waits now. One noted just before [hold] may wait too, as
  /// it looks for what's held once it's noted.
  bool get holds =>
      Directory('${_folder.path}/$_waiting').listSync().isNotEmpty;

  /// The calls noted so far, each one's arguments.
  List<String> get noted =>
      calls.existsSync() ? calls.readAsLinesSync() : const [];

  /// The calls noted so far, each one's arguments and the pid of the
  /// process that started it.
  List<({int parent, String call})> get started => [
    if (_starts.existsSync())
      for (final line in _starts.readAsLinesSync())
        if (line.indexOf(' ') case final space when space > 0)
          (
            parent: int.parse(line.substring(0, space)),
            call: line.substring(space + 1),
          ),
  ];

  /// The calls held so far that went on, each one's arguments, as they
  /// went.
  List<String> get letGo =>
      _letGo.existsSync() ? _letGo.readAsLinesSync() : const [];
}
