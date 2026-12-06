import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;

import '../changes/baked_changes.dart';

/// Fills the server's data folder from a build of it (S308; platform.md,
/// *The app sets up its own server at its first start*): the server the Mac
/// app carries, which fills its own data folder as it starts. This is the
/// one implementation of what a data folder takes from a build, the rules
/// install.sh kept until now:
///
/// - **The build's [parts]**, config/, migrations/, hooks/ and grok/: each
///   replaced whole by the build's, staged beside the data folder's in
///   `fill.new/` first and swapped in by a rename, so the server never
///   reads half of one. A part the build lacks stays as it is, but for a
///   [retired] one, which goes.
/// - **The agents' CLI**, the build's `ruddr`, at [cli], replaced whole.
/// - **The roles**, roles/*.md, which are yours to change (SPEC §19): one
///   the build ships that the data folder hasn't is copied in, and one you
///   haven't edited since it was shipped is updated, as roles.shipped in
///   the data folder records what each was shipped as. One you have edited
///   stays as it is, and so does one from before that record, unless it's
///   the build's; a link stays too. The record holds an update beside what
///   the role was until the role has changed, so a role that fails to copy,
///   or a fill cut short, leaves it for the next fill to take up, never for
///   yours. It's install.sh's record, line for line.
/// - **The team's workflow**, team.yaml (S79), copied in only when the data
///   folder has none.
///
/// It fills only when the build, as its `config/changes.json` names it
/// (BakedChanges), differs from the one the data folder was last filled
/// from, which [record] names: the fill takes it away before it changes
/// anything and writes it last, so a fill cut short or failed is done again
/// at the next start, whichever build that is. A build that names none,
/// built from a checkout that isn't a repository, fills at every start.
/// Each copy goes in whole or not at all.
///
/// install.sh, on Linux and in WSL, swaps the build's parts and the agents'
/// CLI in itself, around its stop and start of the service, and takes the
/// roles and team.yaml from here ([fillRolesArgument]; [fillRoles]), so
/// their rules live once (S282).
final class DataFill {
  DataFill({
    required this.from,
    required this.to,
    required this.cli,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The parts a build's own replace whole.
  static const parts = ['config', 'migrations', 'hooks', 'grok'];

  /// The parts no build has any more, which a fill takes out of the data
  /// folder, as install.sh takes them out of the service's folder: cursor/,
  /// Cursor's reader, gone with Cursor (S316).
  static const retired = ['cursor'];

  /// The file in the data folder that names the build it was last filled
  /// from.
  static const recordName = 'filled';

  /// The file in the data folder that records what each role was shipped
  /// as: a line each, its SHA-256 hash, two spaces, its file's name.
  static const rolesRecordName = 'roles.shipped';

  /// The build: the folder build_bundle.sh makes.
  final String from;

  /// The data folder.
  final String to;

  /// Where the agents' CLI goes.
  final String cli;

  final void Function(String message) _log;

  /// The file that names the build the data folder was last filled from.
  String get record => '$to/$recordName';

  /// Fills the data folder from the build, unless it was last filled from
  /// this build. Returns whether the data folder holds the build whole.
  Future<bool> fill() async {
    final build = (await BakedChanges(
      path: '$from/config/changes.json',
      log: _log,
    ).read()).build;
    if (build.isNotEmpty && _readOrNull(record)?.trim() == build) return true;
    try {
      await Directory(to).create(recursive: true);
      // Until this fill is whole, the data folder holds no build whole.
      await _deleteIfThere(record);
      for (final part in parts) {
        await _replace(part);
      }
      for (final part in retired) {
        await _deleteIfThere('$to/$part');
      }
      await _deleteIfThere('$to/fill.new');
      await _deleteIfThere('$to/fill.old');
      await _replaceCli();
      final rolesWhole = await copyRoles();
      await copyTeam();
      if (!rolesWhole) {
        _log(
          'copying the roles into $to/roles failed; the server runs without '
          'the missing ones, and its next start copies them',
        );
        return false;
      }
    } on FileSystemException catch (error) {
      _log(
        'filling $to from the build failed: ${error.message} '
        '(${error.path}); the server starts with what is there, and its next '
        'start fills it again',
      );
      return false;
    }
    if (build.isNotEmpty) await _writeWhole(record, '$build\n');
    _log(
      'filled $to from the build ${build.isEmpty ? 'that names none' : build}',
    );
    return true;
  }

  /// The data folder's [part], replaced whole by the build's.
  Future<void> _replace(String part) async {
    final source = Directory('$from/$part');
    if (!await source.exists()) return;
    final staged = '$to/fill.new/$part';
    final old = '$to/fill.old/$part';
    await _deleteIfThere(staged);
    await _deleteIfThere(old);
    await _copyTree(source, Directory(staged));
    final current = '$to/$part';
    if (await _there(current)) {
      await Directory('$to/fill.old').create(recursive: true);
      await _entity(current).rename(old);
    }
    await Directory(staged).rename(current);
    await _deleteIfThere(old);
  }

  /// The agents' CLI at [cli], replaced whole by the build's.
  Future<void> _replaceCli() async {
    final source = File('$from/ruddr');
    if (!await source.exists()) return;
    final folder = File(cli).parent;
    await folder.create(recursive: true);
    final part = '${folder.path}/.ruddr.part';
    await _deleteIfThere(part);
    await source.copy(part);
    await File(part).rename(cli);
  }

  /// The build's roles, in three passes: the record first, so it never
  /// takes a role it ships for yours; then each role; then the record as
  /// each role now is. Returns whether each role that should be copied
  /// was. A record that can't be written changes no role.
  Future<bool> copyRoles() async {
    final folder = Directory('$from/roles');
    if (!await folder.exists()) return true;
    final roles = [
      for (final entity in await folder.list().toList())
        if (entity is File && entity.path.endsWith('.md')) entity,
    ]..sort((a, b) => a.path.compareTo(b.path));
    if (roles.isEmpty) return true;
    await Directory('$to/roles').create(recursive: true);
    final recordPath = '$to/$rolesRecordName';
    final was = _recordOf(_readOrNull(recordPath) ?? '');

    // Each update recorded beside what the role was, before any changes.
    final kept = <String, List<String>>{};
    for (final role in roles) {
      final name = _nameOf(role.path);
      final target = '$to/roles/$name';
      final before = was[name] ?? const <String>[];
      final shipped = await _hashOf(role.path);
      final type = await _typeOf(target);
      if (type == FileSystemEntityType.link) {
        kept[name] = before;
      } else if (type == FileSystemEntityType.notFound) {
        kept[name] = [shipped];
      } else {
        kept[name] = switch (await _hashOrNull(target)) {
          final now? when now == shipped => [shipped],
          final now? when before.contains(now) => [...before, shipped],
          _ => before,
        };
      }
    }
    await _writeWhole(recordPath, _recordText(roles, kept));

    var whole = true;
    for (final role in roles) {
      final name = _nameOf(role.path);
      final target = '$to/roles/$name';
      final part = '$to/roles/.$name.part';
      final shipped = await _hashOf(role.path);
      final type = await _typeOf(target);
      try {
        if (type == FileSystemEntityType.link) continue;
        if (type == FileSystemEntityType.notFound) {
          await role.copy(part);
          // Left only when one of yours took that name meanwhile: it stays.
          if (await _there(target)) {
            await File(part).delete();
          } else {
            await File(part).rename(target);
          }
          continue;
        }
        final now = await _hashOrNull(target);
        if (now != null && now != shipped && kept[name]!.contains(now)) {
          await role.copy(part);
          await File(part).rename(target);
        }
      } on FileSystemException {
        await _deleteIfThere(part);
        whole = false;
      }
    }

    // Each role is read once here: an edit of yours after that read leaves
    // it recorded as it was read, so it stays yours.
    final now = <String, List<String>>{};
    for (final role in roles) {
      final name = _nameOf(role.path);
      final target = '$to/roles/$name';
      final read = await _typeOf(target) == FileSystemEntityType.file
          ? await _hashOrNull(target)
          : null;
      now[name] = read != null && kept[name]!.contains(read)
          ? [read]
          : kept[name]!;
    }
    await _writeWhole(recordPath, _recordText(roles, now));
    return whole;
  }

  /// The build's team.yaml, when the data folder has none: yours stays as
  /// it is.
  Future<void> copyTeam() async {
    final source = File('$from/team.yaml');
    if (!await source.exists()) return;
    final target = '$to/team.yaml';
    if (await _there(target)) return;
    final part = '$to/.team.yaml.part';
    await source.copy(part);
    if (await _there(target)) {
      await File(part).delete();
    } else {
      await File(part).rename(target);
    }
  }

  /// The hashes roles.shipped's [text] records, by the role's name, in
  /// their order.
  static Map<String, List<String>> _recordOf(String text) {
    final record = <String, List<String>>{};
    for (final line in const LineSplitter().convert(text)) {
      final fields = line.trim().split(RegExp(r'\s+'));
      if (fields.length < 2) continue;
      (record[fields[1]] ??= []).add(fields[0]);
    }
    return record;
  }

  static String _recordText(
    List<File> roles,
    Map<String, List<String>> record,
  ) => [
    for (final role in roles)
      for (final hash in record[_nameOf(role.path)]!)
        '$hash  ${_nameOf(role.path)}\n',
  ].join();

  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  static Future<String> _hashOf(String path) async =>
      sha256.convert(await File(path).readAsBytes()).toString();

  /// [path]'s hash; null where it can't be read as a file.
  static Future<String?> _hashOrNull(String path) async {
    try {
      return await _hashOf(path);
    } on FileSystemException {
      return null;
    }
  }

  static Future<FileSystemEntityType> _typeOf(String path) =>
      FileSystemEntity.type(path, followLinks: false);

  static Future<bool> _there(String path) async =>
      await _typeOf(path) != FileSystemEntityType.notFound;

  static FileSystemEntity _entity(String path) {
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type == FileSystemEntityType.link) return Link(path);
    if (type == FileSystemEntityType.directory) return Directory(path);
    return File(path);
  }

  static Future<void> _deleteIfThere(String path) async {
    if (await _there(path)) await _entity(path).delete(recursive: true);
  }

  static String? _readOrNull(String path) {
    try {
      return File(path).readAsStringSync();
    } on FileSystemException {
      return null;
    }
  }

  /// Writes [text] at [path] whole: beside it first, then moved into place.
  static Future<void> _writeWhole(String path, String text) async {
    final part = File('$path.part');
    await part.writeAsString(text, flush: true);
    await part.rename(path);
  }

  /// Copies [source] into [target], which it makes: each file with its
  /// mode, each link as a link.
  static Future<void> _copyTree(Directory source, Directory target) async {
    await target.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      final into = '${target.path}/${_nameOf(entity.path)}';
      switch (entity) {
        case Link():
          await Link(into).create(await entity.target());
        case Directory():
          await _copyTree(entity, Directory(into));
        case File():
          await entity.copy(into);
      }
    }
  }
}

/// The argument that runs the server's binary as install.sh's fill of the
/// roles and team.yaml (S282): `bundle/bin/main --fill-roles <data folder>`,
/// run in the build's folder, as the check is.
const fillRolesArgument = '--fill-roles';

/// Fills the data folder [to]'s roles and team.yaml from the build in
/// [from], by [DataFill]'s rules, as install.sh asks once its new server
/// runs. Returns what it couldn't copy whole, a line each for install.sh to
/// say: `roles`, `team.yaml`; none when both went in. [log] says why.
Future<List<String>> fillRoles({
  required String from,
  required String to,
  void Function(String message)? log,
}) async {
  // The agents' CLI is install.sh's to put in: this copies none.
  final fill = DataFill(from: from, to: to, cli: '', log: log);
  final failed = <String>[];
  try {
    if (!await fill.copyRoles()) failed.add('roles');
  } on FileSystemException catch (error) {
    log?.call('the roles: ${error.message} (${error.path})');
    failed.add('roles');
  }
  try {
    await fill.copyTeam();
  } on FileSystemException catch (error) {
    log?.call('team.yaml: ${error.message} (${error.path})');
    failed.add('team.yaml');
  }
  return failed;
}
