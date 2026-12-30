import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../projects/agent_keeps.dart';
import '../projects/folder_moves.dart';
import '../refusals.dart';
import 'claude_sessions.dart';

/// The folder `CLAUDE_CONFIG_DIR` names in [environment], one exported
/// empty as none.
String? claudeConfigDirIn(Map<String, String> environment) =>
    switch (environment['CLAUDE_CONFIG_DIR']) {
      final folder? when folder.isNotEmpty => folder,
      _ => null,
    };

/// Claude's home, as Claude finds it in [environment], the server's, and
/// [home], the user's: `CLAUDE_CONFIG_DIR` ([claudeConfigDirIn]), else
/// `~/.claude`; null with neither (ClaudeProgram.homeIn).
String? claudeHomeIn(Map<String, String> environment, String? home) =>
    claudeConfigDirIn(environment) ?? (home == null ? null : '$home/.claude');

/// Claude's config, `.claude.json`, as Claude finds it in [environment]
/// and [home], the user's: in `CLAUDE_CONFIG_DIR` ([claudeConfigDirIn]),
/// else in the home; null with neither.
String? claudeConfigIn(Map<String, String> environment, String? home) =>
    switch (claudeConfigDirIn(environment)) {
      final folder? => '$folder/.claude.json',
      null => home == null ? null : '$home/.claude.json',
    };

/// What Claude keeps by a folder's path (S129, S144; agents.md, Rename),
/// as Claude 2.1.328 keeps it: a folder of its own for each folder it
/// runs in, named after it (ClaudeSessions.projectOf), under `projects/`
/// in its [home], its sessions' transcripts and its memories, and under
/// its temporary folder, [temp], `claude-<uid>`, its sessions'
/// scratchpads; and its trust of a folder, and that folder's own
/// settings, in its [config]'s `projects`, by the folder's path. A rename
/// moves each folder to the new folder's name, its old name left a link,
/// and carries each entry of a folder inside the old one to its new path.
final class ClaudeKeeps extends FolderKeeps {
  ClaudeKeeps({this.home, this.config, this.temp, super.log});

  /// The server's, as Claude finds them in [environment], the server's
  /// [home] for none: its home ([claudeHomeIn]) `CLAUDE_CONFIG_DIR` or
  /// `~/.claude`, its config `.claude.json` in `CLAUDE_CONFIG_DIR` or the
  /// home, its temporary folder `claude-<uid>` in `CLAUDE_CODE_TMPDIR` or
  /// `TMPDIR` or `/tmp`, for the user of id [userId]; none without one.
  factory ClaudeKeeps.of(
    Map<String, String> environment,
    String? home, {
    int? userId,
    void Function(String message)? log,
  }) {
    final uid = userId;
    final temp =
        environment['CLAUDE_CODE_TMPDIR'] ?? environment['TMPDIR'] ?? '/tmp';
    return ClaudeKeeps(
      home: claudeHomeIn(environment, home),
      config: claudeConfigIn(environment, home),
      temp: uid == null ? null : '$temp/claude-$uid',
      log: log,
    );
  }

  /// Claude's home, whose `projects/` holds a folder for each folder it
  /// ran in; none, and nothing there moves.
  final String? home;

  /// Claude's config, `.claude.json`, whose `projects` keeps each
  /// folder's trust; none, and nothing there is carried.
  final String? config;

  /// Claude's temporary folder, `claude-<uid>`, which holds a folder of
  /// scratchpads for each folder it ran in; none, and nothing there moves.
  final String? temp;

  @override
  AgentKind get kind => AgentKind.claude;

  /// How much of a transcript's start is read for the folder it ran in.
  static const _headBytes = 64 * 1024;

  /// Claude's folders for each of [folders], those inside [from] its
  /// agents ran in, [from] included, and for each other folder inside
  /// [from] one of Claude's transcripts says it ran in.
  @override
  Future<List<FolderMove>> movesFor(
    String from,
    String to,
    Iterable<String> folders, {
    bool joins = false,
  }) async {
    final inside = {
      from,
      for (final folder in folders)
        if (holds(from, folder)) folder,
    };
    final keys = <String, String>{};
    void keep(String folder) {
      final key = ClaudeSessions.projectOf(folder);
      final moved = ClaudeSessions.projectOf(movedTo(folder, from, to));
      if (key != moved) keys.putIfAbsent(key, () => moved);
    }

    inside.forEach(keep);
    if (home case final home?) {
      for (final folder in await _ranInside(from, home, keys.keys.toSet())) {
        keep(folder);
      }
    }
    final moves = <FolderMove>[];
    for (final base in [
      if (home case final home?) '$home/projects',
      ?temp,
    ]) {
      for (final MapEntry(:key, :value) in keys.entries) {
        final source = '$base/$key';
        final type = await FileSystemEntity.type(source, followLinks: false);
        if (type != FileSystemEntityType.directory) continue;
        final target = '$base/$value';
        final free = await freeFor(target, source);
        if (!free &&
            joins &&
            await FileSystemEntity.type(target, followLinks: false) ==
                FileSystemEntityType.directory) {
          moves.add((from: source, to: target, joins: true));
          continue;
        }
        if (!free) {
          throw refusal(
            AgentErrorKind.invalid,
            'nothing moved: $target, Claude\'s folder for a path under '
            '$to, is there already',
            says:
                'Claude Code already keeps a folder for that name, so the project keeps its own.',
          );
        }
        moves.add((from: source, to: target, joins: false));
      }
    }
    return moves;
  }

  /// Claude's trust in its config.
  @override
  Future<void> carry(String from, String to, Undos undos) async {
    if (config case final config?) {
      await _carryClaude(config, from, to, undos);
    }
  }

  /// Claude takes a trusted folder's trust for each folder inside it that's
  /// in no repository (S604's probe).
  @override
  bool get trustsInside => true;

  /// [savedAt]'s entry in its config's `projects`, `hasTrustDialogAccepted`
  /// true, as its trust dialog's Yes saves it and as Claude 2.1.337 tells
  /// you to set it by hand; the entry's other keys and the file's kept,
  /// one of the server's writes of it at a time ([FolderKeeps.writing]).
  /// A config that isn't there yet, as before Claude's first run, is made
  /// holding that entry alone, Claude taking its defaults for the rest; one
  /// that trusts it or [folder] already is left as it is. False is no
  /// refusal: Claude writes it itself before it asks, and its No, exit saves
  /// nothing (S604's probe).
  ///
  /// Throws [AgentException] `failed` for a config that isn't a JSON
  /// object, or whose `projects` isn't one.
  @override
  Future<void> trust(String folder, {required String savedAt}) async {
    final config = this.config;
    if (config == null) return;
    await FolderKeeps.writing(
      config,
      () => _trust(File(config), folder, savedAt),
    );
  }

  Future<void> _trust(File file, String folder, String savedAt) async {
    final config = file.path;
    if (!await file.exists()) {
      await FolderKeeps.make(
        file,
        _encodeLike({
          'projects': {
            savedAt: {'hasTrustDialogAccepted': true},
          },
        }, ''),
      );
      log('made Claude\'s config at $config, trusting $savedAt');
      return;
    }
    final read = await _readJson(file);
    final projects = switch (read.json['projects']) {
      final Map<String, Object?> projects => projects,
      null => <String, Object?>{},
      _ => throw refusal(
        AgentErrorKind.failed,
        'the projects of $config aren\'t a JSON object',
        says:
            'One of Claude Code\'s own files has a mistake in it, so the project keeps its name.',
      ),
    };
    Map<String, Object?> entryOf(String path) => switch (projects[path]) {
      final Map<String, Object?> entry => entry,
      _ => const {},
    };
    bool trusts(String path) => entryOf(path)['hasTrustDialogAccepted'] == true;
    if (trusts(savedAt) || trusts(folder)) return;
    projects[savedAt] = {...entryOf(savedAt), 'hasTrustDialogAccepted': true};
    read.json['projects'] = projects;
    await replaceFile(file, _encodeLike(read.json, read.text));
    log('trusted $savedAt in Claude\'s config');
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
    final prefix = ClaudeSessions.projectOf(from);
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
  /// replaces the file at once, one of the server's writes of it at a
  /// time ([FolderKeeps.writing]). Taken back by removing those keys from
  /// the file as it is then.
  Future<void> _carryClaude(
    String config,
    String from,
    String to,
    Undos undos,
  ) => FolderKeeps.writing(config, () async {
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
    log('carried Claude\'s ${added.length} folder entries under $to');
    undos.add(
      'Claude\'s entries under $to',
      () => FolderKeeps.writing(config, () async {
        final now = await _readJson(file);
        final kept = now.json['projects'];
        if (kept is! Map<String, Object?>) return;
        added.keys.forEach(kept.remove);
        await replaceFile(file, _encodeLike(now.json, now.text));
      }),
    );
  });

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
      throw refusal(
        AgentErrorKind.failed,
        '${file.path} isn\'t JSON as it is now: ${error.message}',
        says:
            'One of Claude Code\'s own files has a mistake in it, so the project keeps its name.',
      );
    }
    if (json is! Map<String, Object?>) {
      throw refusal(
        AgentErrorKind.failed,
        '${file.path} holds no JSON object',
        says:
            'One of Claude Code\'s own files has a mistake in it, so the project keeps its name.',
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

  /// Its transcripts under `projects/` for each of [folders], together.
  @override
  Future<SessionsOnDisk> onDisk() async => _ClaudeOnDisk(home, temp);
}

/// What Claude keeps on the disk for a project's folders, read for one
/// walk of the disk (S144).
final class _ClaudeOnDisk implements SessionsOnDisk {
  _ClaudeOnDisk(this.home, this.temp);

  final String? home;
  final String? temp;

  @override
  Future<int?> bytesFor(List<String> folders, SizeOf sizeOf) async =>
      (await _folders(
        home == null ? null : '$home/projects',
        folders,
        sizeOf,
      ))?.size;

  @override
  Future<({int size, int count})?> scratchpadsFor(
    List<String> folders,
    SizeOf sizeOf,
  ) => _folders(temp, folders, sizeOf);

  /// What Claude keeps in [base] for each of [folders], its folder there
  /// named after each (ClaudeSessions.projectOf), together, and how many
  /// such folders there are; a link there, as a rename leaves one, isn't
  /// one. Null for no [base].
  static Future<({int size, int count})?> _folders(
    String? base,
    List<String> folders,
    SizeOf sizeOf,
  ) async {
    if (base == null) return null;
    final kept = {
      for (final folder in folders) '$base/${ClaudeSessions.projectOf(folder)}',
    };
    var size = 0;
    var count = 0;
    for (final path in kept) {
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type != FileSystemEntityType.directory) continue;
      count++;
      size += await sizeOf(path) ?? 0;
    }
    return (size: size, count: count);
  }
}
