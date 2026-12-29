import 'dart:io';

import '../../projects/support/folders.dart' show scratchFolder;
import 'unit_world.dart';

/// A line of units as its team lays it (S806; mechanics only): a clone of
/// their repository, with no remote, whose commits are the line's, by an
/// author of its own.
final class LaidLine {
  LaidLine._(this._world, this.folder);

  final UnitWorld _world;

  /// The clone, which a line is landed from.
  final String folder;

  /// Lays one on [repository]'s main as it is now.
  static Future<LaidLine> on(UnitWorld world, String repository) async {
    final folder = '${await scratchFolder('line')}/app';
    await world.git(repository, ['clone', '-q', '--no-local', '.', folder]);
    final line = LaidLine._(world, folder);
    for (final (key, value) in [
      ('user.name', 'Line'),
      ('user.email', 'line@example.com'),
    ]) {
      await line._git(['config', key, value]);
    }
    await line._git(['remote', 'remove', 'origin']);
    await line._git(['checkout', '-q', '--detach']);
    return line;
  }

  /// Lays a commit [subject] on the line, writing [files], each path's text
  /// whole, and removing [removing]; returns it.
  Future<String> commit(
    String subject,
    Map<String, String> files, {
    Set<String> removing = const {},
  }) async {
    for (final MapEntry(key: path, value: text) in files.entries) {
      await File('$folder/$path').create(recursive: true);
      await File('$folder/$path').writeAsString(text);
    }
    for (final path in removing) {
      await File('$folder/$path').delete();
    }
    await _git(['add', '-A']);
    await _git(['commit', '-q', '--allow-empty', '-m', subject]);
    return _git(['rev-parse', 'HEAD']);
  }

  /// The commit [named] is there, as `HEAD^`.
  Future<String> commitAt(String named) => _git(['rev-parse', named]);

  /// Lays the line again on main as the repository [remote] has it.
  Future<void> ontoMainOf(String remote) async {
    await _git(['fetch', '-q', remote, 'main']);
    await backTo('FETCH_HEAD');
  }

  /// Lays the line again on [commit], without what stood after it.
  Future<void> backTo(String commit) => _git(['reset', '-q', '--hard', commit]);

  /// What `git patch-id --stable` gives [commit]'s patch, as whoever read it
  /// notes it.
  Future<String> patchIdOf(String commit) async {
    final said = await Process.run('sh', [
      '-c',
      'git show "\$1" | git patch-id --stable',
      'sh',
      commit,
    ], workingDirectory: folder);
    if (said.exitCode != 0) throw StateError('${said.stderr}');
    return '${said.stdout}'.split(' ').first;
  }

  Future<String> _git(List<String> args) => _world.git(folder, args);
}
