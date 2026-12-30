import 'dart:io';

import '../generated/protocol.dart';
import '../process_tree.dart';
import '../refusals.dart';
import '../starts/limits.dart';

/// The steps a project's rename has taken so far (S129; agents.md,
/// Rename), each with how it's taken back: a step that fails takes back
/// the ones before it, the last first.
final class Undos {
  final _steps = <({String what, Future<void> Function() undo})>[];

  /// Keeps [undo], which takes back [what].
  void add(String what, Future<void> Function() undo) =>
      _steps.add((what: what, undo: undo));

  /// Takes back every step kept, the last first. One that fails is logged,
  /// and the ones before it are still taken back.
  Future<void> run(void Function(String message) log) async {
    final steps = _steps.reversed.toList();
    _steps.clear();
    for (final step in steps) {
      try {
        await step.undo();
      } on Object catch (error) {
        log('could not take back ${step.what}: $error');
      }
    }
  }
}

/// Whether [to] is free for [from] to move to: nothing there, or a link
/// to [from] itself, such as an earlier rename's.
Future<bool> freeFor(String to, String from) async {
  final there = await FileSystemEntity.type(to, followLinks: false);
  if (there == FileSystemEntityType.notFound) return true;
  if (there != FileSystemEntityType.link) return false;
  try {
    return await Link(to).resolveSymbolicLinks() ==
        await Directory(from).resolveSymbolicLinks();
  } on FileSystemException {
    return false;
  }
}

/// Moves the folder [from] to [to], in the same parent, and leaves [from]
/// a link to [to], so what names [from] still reaches it; a link at [to]
/// to [from] goes first, and any other at [to] stops it, as anything
/// else there does ([freeFor]). Each step is kept in [undos].
///
/// Throws [AgentException] `invalid` when [to] isn't free for [from].
Future<void> moveLinked(String from, String to, Undos undos) async {
  if (!await freeFor(to, from)) {
    throw refusal(
      AgentErrorKind.invalid,
      '$to is there already',
      says: 'A folder of that name is there already. Pick another name.',
    );
  }
  if (await FileSystemEntity.type(to, followLinks: false) ==
      FileSystemEntityType.link) {
    final target = await Link(to).target();
    await Link(to).delete();
    undos.add('the removal of the link $to', () async {
      await Link(to).create(target);
    });
  }
  await Directory(from).rename(to);
  undos.add('the move of $from to $to', () async {
    await Directory(to).rename(from);
  });
  await Link(from).create(to);
  undos.add('the link $from', () => Link(from).delete());
}

/// Moves what the folder [from] holds into [to], a folder that's there
/// already, and leaves [from] a link to it (S837). What [to] has by the same
/// name stays as it is, and [from] then stays too, with its own. Each step is
/// kept in [undos].
Future<void> joinLinked(String from, String to, Undos undos) async {
  var all = true;
  for (final entry in await Directory(from).list(followLinks: false).toList()) {
    final source = entry.path;
    final target = '$to/${source.substring(source.lastIndexOf('/') + 1)}';
    if (await FileSystemEntity.type(target, followLinks: false) !=
        FileSystemEntityType.notFound) {
      all = false;
      continue;
    }
    await entry.rename(target);
    undos.add('the move of $source to $target', () async {
      await switch (entry) {
        Directory() => Directory(target).rename(source),
        Link() => Link(target).rename(source),
        _ => File(target).rename(source),
      };
    });
  }
  if (!all) return;
  await Directory(from).delete();
  undos.add('the removal of $from', () => Directory(from).create());
  await Link(from).create(to);
  undos.add('the link $from', () => Link(from).delete());
}

/// Whether [outer] is [inner] or holds it.
bool holds(String outer, String inner) =>
    inner == outer || inner.startsWith(outer == '/' ? '/' : '$outer/');

/// [path], inside [from], at its place under [to].
String movedTo(String path, String from, String to) =>
    '$to${path.substring(from.length)}';

/// How many files [replaceFile] wrote beside theirs, so that each write
/// has a name of its own, two renames at once too.
var _replaced = 0;

/// Puts [text] in [file]'s place at once: written beside it, under a
/// name no other write takes, its mode given, then renamed over it, a
/// link's target's place for a link.
///
/// Throws [AgentException] `failed` when the file beside it can't take
/// its mode.
Future<void> replaceFile(File file, String text) async {
  final target = File(await file.resolveSymbolicLinks());
  final mode = (await target.stat()).mode & 0x1ff;
  final beside = File('${target.path}.ruddr-$pid-${_replaced++}');
  await beside.writeAsString('');
  final its = [mode.toRadixString(8), beside.path];
  final chmod = await ranWithin(
    await Process.start('chmod', its),
    answersWithin,
    executable: 'chmod',
    arguments: its,
  );
  if (chmod.exitCode != 0) {
    await beside.delete();
    throw refusal(
      AgentErrorKind.failed,
      'could not give ${beside.path} its mode: ${chmod.stderr}',
      says: 'One of its agents\' own files couldn\'t be written.',
    );
  }
  await beside.writeAsString(text, flush: true);
  await beside.rename(target.path);
}
