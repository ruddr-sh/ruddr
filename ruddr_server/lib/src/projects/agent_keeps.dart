import 'dart:convert';
import 'dart:io';

import '../agents/launch_recipe.dart' show tomlString;
import '../agents/outside_sessions.dart';
import 'package:toml/toml.dart';

import '../generated/protocol.dart';
import 'folder_moves.dart';

/// What a rename of [from] to [to] moves of the agents' (S129): each of
/// Claude's folders for a folder inside [from], its sessions' and
/// memories' under its `projects/`, and its scratchpads' under its
/// temporary folder, each from where it is to where it goes.
typedef KeepsPlan = ({
  String from,
  String to,
  List<({String from, String to})> moves,
});

/// What Claude and Codex keep by a folder's path, which a project's rename
/// moves with its folder (S129; agents.md, Rename), as Claude 2.1.328 and
/// Codex 0.169 keep them:
///
/// - Claude, a folder of its own for each folder it runs in, named after
///   it (`OutsideSessions.claudeProjectOf`): under `projects/` in its
///   home, its sessions' transcripts and its memories; under its
///   temporary folder, `claude-<uid>`, its sessions' scratchpads. Each
///   moves to the new folder's name, and its old name is left a link.
/// - Claude's trust of a folder, and that folder's own settings, in its
///   config's `projects`, by the folder's path: in a repository it looks
///   for trust from the folder up to the repository's top only, so a new
///   path is untrusted, and its dialog reports nothing (SPEC §8.3). Each
///   entry of a folder inside the old one is carried to its new path, the
///   old one left, on a copy of the file read just before, which then
///   takes its place at once.
/// - Codex's trust of a folder, in its `config.toml`'s `[projects."…"]`:
///   resumed by its id from a new path it doesn't trust, Codex asks "Trust
///   this folder?" under an approval policy, as Ruddr launches it. Each
///   table of a folder inside the old one is added for its new path, as
///   text at the file's end, the rest of the file left byte for byte.
///
/// Codex keeps its sessions by date and resumes one by its id from any
/// folder; its own picker's list of them by folder is its state's, left
/// as it is.
final class AgentKeeps {
  AgentKeeps({
    this.claudeHome,
    this.claudeConfig,
    this.claudeTemp,
    this.codexHome,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The server's, as Claude and Codex find them in [environment], the
  /// server's [home] for none: Claude's home `CLAUDE_CONFIG_DIR` or
  /// `~/.claude`, its config `.claude.json` in `CLAUDE_CONFIG_DIR` or the
  /// home, its temporary folder `claude-<uid>` in `CLAUDE_CODE_TMPDIR` or
  /// `TMPDIR` or `/tmp`; Codex's home `CODEX_HOME` or `~/.codex`.
  factory AgentKeeps.of(
    Map<String, String> environment,
    String? home, {
    void Function(String message)? log,
  }) {
    final configDir = environment['CLAUDE_CONFIG_DIR'];
    final uid = _uid();
    final temp =
        environment['CLAUDE_CODE_TMPDIR'] ?? environment['TMPDIR'] ?? '/tmp';
    return AgentKeeps(
      claudeHome: configDir ?? (home == null ? null : '$home/.claude'),
      claudeConfig: configDir != null
          ? '$configDir/.claude.json'
          : home == null
          ? null
          : '$home/.claude.json',
      claudeTemp: uid == null ? null : '$temp/claude-$uid',
      codexHome:
          environment['CODEX_HOME'] ?? (home == null ? null : '$home/.codex'),
      log: log,
    );
  }

  /// Claude's home, whose `projects/` holds a folder for each folder it
  /// ran in; none, and nothing there moves.
  final String? claudeHome;

  /// Claude's config, `.claude.json`, whose `projects` keeps each
  /// folder's trust; none, and nothing there is carried.
  final String? claudeConfig;

  /// Claude's temporary folder, `claude-<uid>`, which holds a folder of
  /// scratchpads for each folder it ran in; none, and nothing there moves.
  final String? claudeTemp;

  /// Codex's home, whose `config.toml` keeps each folder's trust; none,
  /// and nothing there is carried.
  final String? codexHome;

  final void Function(String message) _log;

  /// How much of a transcript's start is read for the folder it ran in.
  static const _headBytes = 64 * 1024;

  /// What a rename of [from] to [to] moves: Claude's folders for each of
  /// [folders], those inside [from] its agents ran in, [from] included,
  /// and for each other folder inside [from] one of Claude's transcripts
  /// says it ran in. Nothing moves yet.
  ///
  /// Throws [AgentException] `invalid` when what it would move to is
  /// taken: Claude's folder for a new path is there already.
  Future<KeepsPlan> plan(
    String from,
    String to,
    Iterable<String> folders,
  ) async {
    final inside = {
      from,
      for (final folder in folders)
        if (holds(from, folder)) folder,
    };
    final keys = <String, String>{};
    void keep(String folder) {
      final key = OutsideSessions.claudeProjectOf(folder);
      final moved = OutsideSessions.claudeProjectOf(movedTo(folder, from, to));
      if (key != moved) keys.putIfAbsent(key, () => moved);
    }

    inside.forEach(keep);
    if (claudeHome case final home?) {
      for (final folder in await _ranInside(from, home, keys.keys.toSet())) {
        keep(folder);
      }
    }
    final moves = <({String from, String to})>[];
    for (final base in [
      if (claudeHome case final home?) '$home/projects',
      ?claudeTemp,
    ]) {
      for (final MapEntry(:key, :value) in keys.entries) {
        final source = '$base/$key';
        final type = await FileSystemEntity.type(source, followLinks: false);
        if (type != FileSystemEntityType.directory) continue;
        final target = '$base/$value';
        if (!await freeFor(target, source)) {
          throw AgentException(
            kind: AgentErrorKind.invalid,
            message:
                'nothing moved: $target, Claude\'s folder for a path under '
                '$to, is there already',
          );
        }
        moves.add((from: source, to: target));
      }
    }
    return (from: from, to: to, moves: moves);
  }

  /// Moves and carries what [plan] says, each step kept in [undos]:
  /// Claude's folders, each old name a link to the new; then Claude's
  /// trust in its config; then Codex's in its `config.toml`.
  Future<void> apply(KeepsPlan plan, Undos undos) async {
    for (final move in plan.moves) {
      await moveLinked(move.from, move.to, undos);
    }
    if (claudeConfig case final config?) {
      await _carryClaude(config, plan.from, plan.to, undos);
    }
    if (codexHome case final home?) {
      await _carryCodex('$home/config.toml', plan.from, plan.to, undos);
    }
  }

  /// The folders inside [from], beside those [known] names already, that
  /// one of Claude's transcripts in [home]'s `projects/` says it ran in:
  /// each folder there whose name starts as [from]'s does, read for its
  /// first transcript's first `cwd`.
  Future<List<String>> _ranInside(
    String from,
    String home,
    Set<String> known,
  ) async {
    final prefix = OutsideSessions.claudeProjectOf(from);
    final found = <String>[];
    final projects = Directory('$home/projects');
    if (!await projects.exists()) return found;
    await for (final entry in projects.list(followLinks: false)) {
      if (entry is! Directory) continue;
      final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
      if (known.contains(name) || !name.startsWith('$prefix-')) continue;
      final cwd = await _cwdIn(entry);
      if (cwd != null && holds(from, cwd)) found.add(cwd);
    }
    return found;
  }

  /// The folder the first transcript in [folder] says it ran in, or null.
  static Future<String?> _cwdIn(Directory folder) async {
    try {
      await for (final entry in folder.list(followLinks: false)) {
        if (entry is! File || !entry.path.endsWith('.jsonl')) continue;
        final head = await entry
            .openRead(0, _headBytes)
            .transform(utf8.decoder)
            .join()
            .catchError((Object _) => '');
        for (final line in const LineSplitter().convert(head)) {
          try {
            if (jsonDecode(line) case {'cwd': final String cwd}) return cwd;
          } on FormatException {
            continue;
          }
        }
        return null;
      }
    } on FileSystemException {
      return null;
    }
    return null;
  }

  /// Carries Claude's entry of each folder inside [from] in [config]'s
  /// `projects` to its path under [to], unless that path has one: only
  /// the keys it adds change, on a copy read just before, which then
  /// replaces the file at once. Taken back by removing those keys from the
  /// file as it is then.
  Future<void> _carryClaude(
    String config,
    String from,
    String to,
    Undos undos,
  ) async {
    final file = File(config);
    if (!await file.exists()) return;
    final read = await _readJson(file);
    final projects = read.json['projects'];
    if (projects is! Map<String, Object?>) return;
    final added = <String, Object?>{
      for (final MapEntry(:key, :value) in projects.entries)
        if (holds(from, key) && !projects.containsKey(movedTo(key, from, to)))
          movedTo(key, from, to): value,
    };
    if (added.isEmpty) return;
    projects.addAll(added);
    await replaceFile(file, _encodeLike(read.json, read.text));
    _log('carried Claude\'s ${added.length} folder entries under $to');
    undos.add('Claude\'s entries under $to', () async {
      final now = await _readJson(file);
      final kept = now.json['projects'];
      if (kept is! Map<String, Object?>) return;
      added.keys.forEach(kept.remove);
      await replaceFile(file, _encodeLike(now.json, now.text));
    });
  }

  /// Adds a table to [config], Codex's `config.toml`, for each
  /// `[projects."…"]` table of a folder inside [from], at its path under
  /// [to], with the same keys, unless that path has one: the tables as
  /// TOML reads them (the toml package, as the server reads Codex's
  /// config), and the added ones as text at its end, the rest byte for
  /// byte. Taken back by cutting that text out of the file as it is then.
  ///
  /// Throws [AgentException] `failed` for a file that isn't TOML.
  Future<void> _carryCodex(
    String config,
    String from,
    String to,
    Undos undos,
  ) async {
    final file = File(config);
    if (!await file.exists()) return;
    final text = await file.readAsString();
    final Map<String, Object?> read;
    try {
      read = TomlDocument.parse(text).toMap();
    } on TomlException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.failed,
        message: '$config isn\'t TOML as it is now: $error',
      );
    }
    final tables = switch (read['projects']) {
      final Map<String, Object?> projects => projects,
      _ => const <String, Object?>{},
    };
    final added = StringBuffer();
    for (final MapEntry(:key, :value) in tables.entries) {
      if (!holds(from, key) || value is! Map<String, Object?>) continue;
      final moved = movedTo(key, from, to);
      if (tables.containsKey(moved)) continue;
      added.write('\n${_projectTable(moved, value)}');
    }
    if (added.isEmpty) return;
    final block = '${text.isEmpty || text.endsWith('\n') ? '' : '\n'}$added';
    await file.writeAsString(block, mode: FileMode.append, flush: true);
    _log('carried Codex\'s folder tables under $to');
    undos.add('Codex\'s tables under $to', () async {
      final now = await file.readAsString();
      final at = now.lastIndexOf(block);
      if (at < 0) {
        _log('Codex\'s tables under $to are no longer as they were added');
        return;
      }
      await file.writeAsString(
        '${now.substring(0, at)}${now.substring(at + block.length)}',
        flush: true,
      );
    });
  }

  /// Codex's `[projects."<path>"]` table for [path], holding [keys]: as
  /// Codex writes its own, each string a basic one, when each key is bare
  /// and each value a string, an integer or a boolean; else as the toml
  /// package writes it.
  static String _projectTable(String path, Map<String, Object?> keys) {
    final bare = RegExp(r'^[A-Za-z0-9_-]+$');
    final plain = keys.entries.every(
      (entry) =>
          bare.hasMatch(entry.key) &&
          (entry.value is String || entry.value is int || entry.value is bool),
    );
    if (!plain) {
      return TomlDocument.fromMap({
        'projects': {path: keys},
      }).toString();
    }
    return [
      '[projects.${tomlString(path)}]\n',
      for (final MapEntry(:key, :value) in keys.entries)
        '$key = ${value is String ? tomlString(value) : '$value'}\n',
    ].join();
  }

  /// [file] as JSON, an object, and its text.
  ///
  /// Throws [AgentException] `failed` when it isn't one.
  static Future<({Map<String, Object?> json, String text})> _readJson(
    File file,
  ) async {
    final text = await file.readAsString();
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.failed,
        message: '${file.path} isn\'t JSON as it is now: ${error.message}',
      );
    }
    if (json is! Map<String, Object?>) {
      throw AgentException(
        kind: AgentErrorKind.failed,
        message: '${file.path} holds no JSON object',
      );
    }
    return (json: json, text: text);
  }

  /// [json] as Claude writes its config, two spaces deep, ending as
  /// [before] ended.
  static String _encodeLike(Map<String, Object?> json, String before) {
    final text = const JsonEncoder.withIndent('  ').convert(json);
    return before.endsWith('\n') ? '$text\n' : text;
  }

  /// The server's user id, from `/proc/self/status`; null when it can't
  /// be read.
  static int? _uid() {
    try {
      for (final line in File('/proc/self/status').readAsLinesSync()) {
        if (line.startsWith('Uid:')) {
          return int.tryParse(
            line.substring(4).trim().split(RegExp(r'\s+'))[0],
          );
        }
      }
    } on FileSystemException {
      return null;
    }
    return null;
  }
}
