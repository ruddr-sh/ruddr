import 'dart:io';

import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../transcripts/support/fixtures.dart';

/// A land's files brought to a folder that holds a submodule (S883): git's own
/// fast-forward moves its entry alone, never what's checked out in it.
void main() {
  group(
    'Given a folder with the submodule vendor checked out at its commit "One", and a commit on main that moves vendor to "Two",',
    () {
      late _Vendored it;

      setUp(() async {
        it = await _Vendored.make();
      });

      test(
        'when that commit\'s files are brought to the folder, '
        'then vendor is at "Two", and nothing is told of it.',
        () async {
          final brought = await it.bring();

          expect(
            [await it.vendorAt(), brought.stay, brought.behind],
            ['Two', isEmpty, isEmpty],
          );
        },
      );

      test(
        'when you changed a file in vendor, and that commit\'s files are brought to the folder, '
        'then vendor stays at "One" with your change, told as yours.',
        () async {
          final note = File('${it.folder}/vendor/note.txt');
          await note.writeAsString('mine\n');

          final brought = await it.bring();

          expect(
            [
              await it.vendorAt(),
              await note.readAsString(),
              brought.stay,
              brought.behind,
            ],
            [
              'One',
              'mine\n',
              ['vendor'],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when vendor doesn\'t hold "Two" yet, and that commit\'s files are brought to the folder, '
        'then vendor stays at "One", told as behind.',
        () async {
          await it.vendorForgetsTwo();

          final brought = await it.bring();

          expect(
            [await it.vendorAt(), brought.stay, brought.behind],
            [
              'One',
              isEmpty,
              ['vendor'],
            ],
          );
        },
      );
    },
  );
}

/// A folder on main whose branch moved on by one commit, its own files and its
/// index left as before it: its submodule `vendor` checked out at "One", which
/// that commit moves to "Two" (mechanics only).
final class _Vendored {
  _Vendored._(this.folder, this._from, this._to);

  static Future<_Vendored> make() async {
    final vendor = (await scratchFolder()).path;
    await _git(vendor, ['init', '-q', '-b', 'main']);
    for (final name in ['One', 'Two']) {
      await File('$vendor/note.txt').writeAsString('$name\n');
      await _git(vendor, ['add', '-A']);
      await _git(vendor, ['commit', '-q', '-m', name]);
    }
    final folder = (await scratchFolder()).path;
    await _git(folder, ['init', '-q', '-b', 'main']);
    await _git(folder, [
      '-c',
      'protocol.file.allow=always',
      'submodule',
      '--quiet',
      'add',
      vendor,
      'vendor',
    ]);
    final checkout = '$folder/vendor';
    await _git(checkout, ['checkout', '-q', 'HEAD~1']);
    await _git(folder, ['add', '-A']);
    await _git(folder, ['commit', '-q', '-m', 'Before']);
    final from = await _git(folder, ['rev-parse', 'HEAD']);
    await _git(checkout, ['checkout', '-q', 'main']);
    await _git(folder, ['commit', '-q', '-a', '-m', 'Moves vendor']);
    final to = await _git(folder, ['rev-parse', 'HEAD']);
    await _git(checkout, ['checkout', '-q', 'HEAD~1']);
    await _git(folder, ['read-tree', from]);
    return _Vendored._(folder, from, to);
  }

  final String folder;
  final String _from;
  final String _to;

  /// Has `vendor` hold "One" alone, as one never fetched since.
  Future<void> vendorForgetsTwo() async {
    final vendor = '$folder/vendor';
    await _git(vendor, ['remote', 'remove', 'origin']);
    await _git(vendor, ['branch', '-q', '-D', 'main']);
    await _git(vendor, ['reflog', 'expire', '--expire=now', '--all']);
    await _git(vendor, ['gc', '-q', '--prune=now']);
  }

  /// Brings the commit's files to the folder, as a land does.
  Future<Brought> bring() async {
    final landing = Landing(environment: scratchGit);
    final index = await landing.indexOf(folder);
    await landing.takeIndex(index, 'ruddr land 1 0');
    return landing.syncTree(
      folder,
      index,
      from: _from,
      to: _to,
      keeping: (_) async {},
    );
  }

  /// The message of the commit `vendor` is at.
  Future<String> vendorAt() =>
      _git('$folder/vendor', ['log', '-1', '--format=%s']);

  static Future<String> _git(String folder, List<String> arguments) async {
    final ran = await Process.run('git', [
      '-C',
      folder,
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      ...arguments,
    ], environment: scratchGit);
    if (ran.exitCode != 0) throw StateError('git $arguments: ${ran.stderr}');
    return '${ran.stdout}'.trim();
  }
}
