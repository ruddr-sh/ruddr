import 'dart:convert';
import 'dart:io';

import 'package:toml/toml.dart';

import '../agents/launch_recipe.dart' show tomlString;
import '../generated/protocol.dart';
import '../projects/agent_keeps.dart';
import '../projects/folder_moves.dart';
import '../reads_aside.dart' show readUntilStop;
import '../refusals.dart';
import '../transcripts/packed_transcript.dart';
import 'codex_sessions.dart';

/// Codex's home, as Codex finds it in [environment], the server's, and
/// [home], the user's: `CODEX_HOME`, one exported empty as none, else
/// `~/.codex`; null with neither (CodexProgram.homeIn).
String? codexHomeIn(Map<String, String> environment, String? home) =>
    switch (environment['CODEX_HOME']) {
      final folder? when folder.isNotEmpty => folder,
      _ => home == null ? null : '$home/.codex',
    };

/// What Codex keeps by a folder's path (S129, S144; agents.md, Rename),
/// as Codex 0.169 keeps it: its trust of a folder, in its `config.toml`'s
/// `[projects."…"]`. Resumed by its id from a new path it doesn't trust,
/// Codex asks "Trust this folder?" under an approval policy, as Ruddr
/// launches it, so each table of a folder inside the old one is added for
/// its new path, as text at the file's end, the rest of the file left
/// byte for byte. It keeps its sessions by date and resumes one by its id
/// from any folder; its own picker's list of them by folder is its
/// state's, left as it is.
final class CodexKeeps extends FolderKeeps {
  CodexKeeps({this.home, super.log});

  /// The server's, as Codex finds its home in [environment], the server's
  /// [home] for none ([codexHomeIn]).
  factory CodexKeeps.of(
    Map<String, String> environment,
    String? home, {
    void Function(String message)? log,
  }) => CodexKeeps(home: codexHomeIn(environment, home), log: log);

  /// Codex's home, whose `config.toml` keeps each folder's trust and whose
  /// `sessions/` holds its rollouts; none, and nothing there is carried or
  /// measured.
  final String? home;

  @override
  AgentKind get kind => AgentKind.codex;

  @override
  Future<List<FolderMove>> movesFor(
    String from,
    String to,
    Iterable<String> folders, {
    bool joins = false,
  }) async => const [];

  /// Codex's trust in its `config.toml`.
  @override
  Future<void> carry(String from, String to, Undos undos) async {
    if (home case final home?) {
      await _carryCodex('$home/config.toml', from, to, undos);
    }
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
  ) => FolderKeeps.writing(config, () async {
    final file = File(config);
    if (!await file.exists()) return;
    final text = await file.readAsString();
    final tables = _tablesIn(config, text);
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
    log('carried Codex\'s folder tables under $to');
    undos.add(
      'Codex\'s tables under $to',
      () => FolderKeeps.writing(config, () async {
        final now = await file.readAsString();
        final at = now.lastIndexOf(block);
        if (at < 0) {
          log('Codex\'s tables under $to are no longer as they were added');
          return;
        }
        await file.writeAsString(
          '${now.substring(0, at)}${now.substring(at + block.length)}',
          flush: true,
        );
      }),
    );
  });

  /// [savedAt]'s `[projects."…"]` table in its `config.toml`, `trust_level
  /// = "trusted"`, as its trust question's Yes saves it, one of the
  /// server's writes of it at a time ([FolderKeeps.writing]), the rest byte
  /// for byte ([_trusting]). The file, and its home, are made when they
  /// aren't there yet, as before Codex's first run. A `trust_level` of
  /// [folder], which Codex reads first, or of [savedAt] is left as it is,
  /// an `untrusted` one refused still; a table with none says nothing, and
  /// Codex asks (S604's probe).
  ///
  /// Throws [AgentException] `failed` for a file that isn't TOML, or with no
  /// place for the trust in it.
  @override
  Future<void> trust(String folder, {required String savedAt}) async {
    final home = this.home;
    if (home == null) return;
    final config = '$home/config.toml';
    await FolderKeeps.writing(
      config,
      () => _trust(File(config), folder, savedAt),
    );
  }

  Future<void> _trust(File file, String folder, String savedAt) async {
    final config = file.path;
    if (!await file.exists()) {
      await FolderKeeps.make(file, '');
      log('made Codex\'s config at $config, to trust $savedAt in');
    }
    final text = await file.readAsString();
    final tables = _tablesIn(config, text);
    for (final path in {folder, savedAt}) {
      if (tables[path] case {'trust_level': final level?}) {
        if (level != 'trusted') {
          log('Codex\'s table of $path says $level: left as it is');
        }
        return;
      }
    }
    final trusting = _trusting(config, text, savedAt);
    if (trusting.startsWith(text)) {
      await file.writeAsString(
        trusting.substring(text.length),
        mode: FileMode.append,
        flush: true,
      );
    } else {
      await replaceFile(file, trusting);
    }
    log('trusted $savedAt in Codex\'s config');
  }

  /// [text], [config]'s, trusting [path], all else as it's written: at the
  /// first place where TOML then reads that trust, and the rest as before.
  /// That's a table of its own at the end, as [carry] adds one; for one
  /// there with no `trust_level`, under its head; for `projects` written on
  /// one line, which takes no table after it, inside its braces.
  ///
  /// Throws [AgentException] `failed` when none is.
  static String _trusting(String config, String text, String path) {
    const trusted = 'trust_level = "trusted"';
    final before = _tablesIn(config, text);
    final kept = switch (before[path]) {
      final Map<String, Object?> kept => kept,
      _ => null,
    };
    final meant = _read({
      ...TomlDocument.parse(text).toMap(),
      'projects': {
        ...before,
        path: {...?kept, 'trust_level': 'trusted'},
      },
    });

    Iterable<String> places() sync* {
      final gap = text.isEmpty || text.endsWith('\n') ? '' : '\n';
      yield '$text$gap\n${_projectTable(path, const {'trust_level': 'trusted'})}';
      final inline = kept == null
          ? '${tomlString(path)} = { $trusted }'
          : trusted;
      var start = 0;
      for (final line in text.split('\n')) {
        final end = start + line.length;
        final head = line.trimLeft();
        if (head.startsWith('[') && line.contains(path)) {
          yield text.replaceRange(end, end, '\n$trusted');
        } else if (line.contains('projects') || line.contains(path)) {
          for (final brace in '}'.allMatches(line).toList().reversed) {
            final inside = line.substring(0, brace.start).trimRight();
            final at = start + inside.length;
            yield text.replaceRange(at, at, inline);
            yield text.replaceRange(at, at, ', $inline');
          }
        }
        start = end + 1;
      }
    }

    for (final place in places()) {
      try {
        if (_read(TomlDocument.parse(place).toMap()) == meant) return place;
      } on TomlException {
        continue;
      }
    }
    throw refusal(
      AgentErrorKind.failed,
      '$config has no place for the trust of $path',
      says:
          'Codex\'s config.toml couldn\'t be changed, so the project keeps its name.',
    );
  }

  /// [toml], a config as TOML reads it, to compare with another.
  static String _read(Map<String, Object?> toml) =>
      jsonEncode(toml, toEncodable: (value) => '$value');

  /// The `[projects."…"]` tables of [text], [config]'s, by their folders,
  /// as TOML reads them (the toml package, as the server reads Codex's
  /// config); none for no `projects`.
  ///
  /// Throws [AgentException] `failed` for a file that isn't TOML.
  static Map<String, Object?> _tablesIn(String config, String text) {
    final Map<String, Object?> read;
    try {
      read = TomlDocument.parse(text).toMap();
    } on TomlException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        '$config isn\'t TOML as it is now: $error',
        says:
            'Codex\'s config.toml has a mistake in it, so the project keeps its name.',
      );
    }
    return switch (read['projects']) {
      final Map<String, Object?> projects => projects,
      _ => const <String, Object?>{},
    };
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

  /// The folder each rollout ran in, by its path, kept once read: one
  /// whose first line isn't there yet is read again by the next walk.
  final _rolloutFolders = <String, String>{};

  /// Its rollouts now, each with the folder it ran in: those not read yet are
  /// read together, apart from the server's loop ([_foldersApart]).
  @override
  Future<SessionsOnDisk> onDisk() async {
    final home = this.home;
    if (home == null) return _CodexOnDisk(null);
    final files = await CodexSessions.rolloutsIn(home).toList();
    final unread = [
      for (final file in files)
        if (!_rolloutFolders.containsKey(file.path)) file.path,
    ];
    if (unread.isNotEmpty) _rolloutFolders.addAll(await _foldersApart(unread));
    return _CodexOnDisk([
      for (final file in files)
        (
          file: file,
          folder: switch (_rolloutFolders[file.path]) {
            final folder? => _bare(folder),
            null => null,
          },
        ),
    ]);
  }

  /// The folder each of the rollouts at [paths] ran in, by its path, those that
  /// name none yet left out: in an isolate of its own, as Codex packs those it
  /// hasn't written in a week, and each is unpacked to be read (S1004).
  static Future<Map<String, String>> _foldersApart(List<String> paths) =>
      readUntilStop(
        () async => {
          for (final path in paths)
            path: ?await CodexSessions.rolloutFolder(transcriptAt(path)),
        },
      );

  /// [folder] without a trailing separator, `/` itself aside.
  static String _bare(String folder) =>
      folder.length > 1 && folder.endsWith('/')
      ? folder.replaceFirst(RegExp(r'/+$'), '')
      : folder;
}

/// Codex's rollouts as one walk of the disk read them (S144); none for no
/// home.
final class _CodexOnDisk implements SessionsOnDisk {
  _CodexOnDisk(this.rollouts);

  final List<({File file, String? folder})>? rollouts;

  final _ranIn = RanIn();

  /// Its rollouts whose folder, as their first line names it, is one of
  /// [folders] or inside one, through a rename's link too ([RanIn];
  /// S388).
  @override
  Future<int?> bytesFor(List<String> folders, SizeOf sizeOf) async {
    final rollouts = this.rollouts;
    if (rollouts == null) return null;
    var codex = 0;
    for (final rollout in rollouts) {
      final ran = rollout.folder;
      if (ran == null || !_ranIn.heldBy(folders, ran)) continue;
      try {
        codex += await (await fileHolding(rollout.file.path)).length();
      } on FileSystemException {
        // A rollout gone since the listing holds nothing.
      }
    }
    return codex;
  }

  @override
  Future<({int size, int count})?> scratchpadsFor(
    List<String> folders,
    SizeOf sizeOf,
  ) async => null;
}
