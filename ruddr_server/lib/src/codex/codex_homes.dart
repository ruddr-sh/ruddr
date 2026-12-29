import 'dart:io';

import 'package:toml/toml.dart';

import '../agents/launch_recipe.dart' show tomlString;

/// A Codex subscription's own home (S572; subscriptions.md, *Codex's
/// subscriptions*; L491, 1.1 and 4): a folder its process names with
/// `CODEX_HOME`, which holds its own `auth.json` and links each other
/// entry of Main's home, `~/.codex`, so your config, sessions, skills,
/// memories and rules stay one for all. Its databases stay Main's by
/// `CODEX_SQLITE_HOME`, never by a link.
abstract final class CodexHomes {
  /// What of Main's home a subscription's never links (L491's table): the
  /// login and its locks, which are each subscription's own; the
  /// databases with their journals and their maintenance lock, which
  /// `CODEX_SQLITE_HOME` shares; and the app server's folders, where a
  /// daemon runs with its home's login.
  static final _neverLinked = RegExp(
    r'^(auth\.json|auth\.lock|auth\.json\.lock|app-server-control|'
    r'app-server-daemon)$|'
    r'\.sqlite(-wal|-shm|-journal|-maintenance\.lock)?$',
  );

  /// Whether a subscription's home links Main's entry [name].
  static bool links(String name) => !_neverLinked.hasMatch(name);

  /// Links each entry of [main], Main's home, that [links] names into
  /// [home], a subscription's, as each process about to start on it has
  /// them made again: an entry a newer Codex added since is linked too, a
  /// link that names another place is made to name Main's entry, and a
  /// link to one Main no longer has goes. What [home] holds of its own,
  /// its login and whatever its Codex wrote there, stays as it is. Of
  /// [main], only its sessions' folder is made, where Codex hasn't made it
  /// yet, as for a Main signed in and never run ([_madeInMain]); nothing
  /// else of it changes. Nothing for a [main] that isn't a folder.
  ///
  /// Each entry is its own (S572's round 1): one that can't be linked or
  /// swept is [log]ged, and the others still are. Two readies of one home
  /// at once, as two chats moving to it at a limit, each put the same link
  /// in place at once, so neither stops at the other's. A [home] that's
  /// gone, as a restore that left Codex's login folders out brings its
  /// subscription back with none (S572's round 2), is logged, and none is
  /// made: its process fails on its own, as with no login.
  static Future<void> link(
    String home,
    String main, {
    void Function(String message)? log,
  }) async {
    final from = _trimmed(main);
    if (!await FileSystemEntity.isDirectory(from)) return;
    if (!await FileSystemEntity.isDirectory(home)) {
      log?.call('$home is gone: none of Main\'s home is linked in it');
      return;
    }
    try {
      for (final name in _madeInMain) {
        await Directory('$from/$name').create();
      }
      final named = <String>{};
      await for (final entry in Directory(from).list(followLinks: false)) {
        final name = entry.path.substring(from.length + 1);
        if (!links(name)) continue;
        named.add(name);
        try {
          await _linkAt('$home/$name', '$from/$name');
        } on FileSystemException catch (error) {
          log?.call('$home couldn\'t link $name: ${error.message}');
        }
      }
      await for (final entry in Directory(home).list(followLinks: false)) {
        if (entry is! Link) continue;
        final name = entry.path.substring(home.length + 1);
        if (named.contains(name)) continue;
        try {
          if (await entry.target() == '$from/$name') await entry.delete();
        } on PathNotFoundException {
          // Swept by another ready of the same home.
        } on FileSystemException catch (error) {
          log?.call('$home couldn\'t sweep $name: ${error.message}');
        }
      }
    } on FileSystemException catch (error) {
      // Its home or Main's gone while it went, as a remove under way.
      log?.call('$home couldn\'t be linked: ${error.message}');
    }
  }

  /// What of Main's home [link] makes there when Codex hasn't yet, before
  /// it links it (S572's round 2): its sessions' folder, where Ruddr reads
  /// every rollout from (CodexRollouts), so a session started on a
  /// subscription is Main's from its first line and outlives its home
  /// ([mainPathOf]), though Main's Codex never ran before it.
  static const _madeInMain = ['sessions'];

  /// Makes [at] a link to [to], unless it's one already or something of
  /// the home's own: made beside it under a name no other ready takes,
  /// then renamed into its place, which puts it there at once, over a link
  /// that named another place, or one another ready put there meanwhile.
  static Future<void> _linkAt(String at, String to) async {
    switch (await FileSystemEntity.type(at, followLinks: false)) {
      case FileSystemEntityType.notFound:
        break;
      case FileSystemEntityType.link:
        if (await Link(at).target() == to) return;
      default:
        // Its own, as its Codex wrote it here: it stays.
        return;
    }
    final beside = Link('$at.ruddr-$pid-${_made++}');
    await beside.create(to);
    try {
      await beside.rename(at);
    } on FileSystemException {
      await beside.delete();
      rethrow;
    }
  }

  /// How many links this process made beside their places, which names
  /// each apart.
  static var _made = 0;

  /// [path] at Main's own place (S572's round 1): one under a
  /// subscription's home in [logins], Codex's login folders, through one
  /// of the links [link] makes, as a session's rollout Codex names under
  /// the home it runs in, `<home>/sessions/…`, is that entry's in [main];
  /// any other is itself, one through an entry the home holds of its own,
  /// or a link to another place, among them (S572's round 2). A home goes
  /// when its subscription is removed, and Main's sessions stay.
  static String mainPathOf(
    String path, {
    required String logins,
    required String main,
  }) {
    final to = _trimmed(main);
    for (final root in {_trimmed(logins), _resolved(logins)}) {
      if (!path.startsWith('$root/')) continue;
      final parts = path.substring(root.length + 1).split('/');
      // Its home's folder, then the entry it names in it.
      if (parts.length < 3 || !links(parts[1])) return path;
      final own = _holdsOwn('$root/${parts[0]}/${parts[1]}', '$to/${parts[1]}');
      return own ? path : [to, ...parts.skip(1)].join('/');
    }
    return path;
  }

  /// Whether [folder], a path with its links resolved, is one of Codex's homes
  /// (S786): [main], Main's, or a subscription's own in [logins], Codex's login
  /// folders. What a home holds of its own, as the goals' files its Codex made
  /// before Main had any, stands there however its chat moves on after.
  static bool isHome(String folder, {String? main, String? logins}) =>
      (main != null && folder == _resolved(main)) ||
      (logins != null && Directory(folder).parent.path == _resolved(logins));

  /// Whether a home's [entry] is its own, not [link]'s link to Main's
  /// [to]: a folder or file its Codex made there, or a link to another
  /// place. One gone, its home's with it as after its subscription's
  /// remove, was that link.
  static bool _holdsOwn(String entry, String to) {
    try {
      return switch (FileSystemEntity.typeSync(entry, followLinks: false)) {
        FileSystemEntityType.notFound => false,
        FileSystemEntityType.link => Link(entry).targetSync() != to,
        _ => true,
      };
    } on FileSystemException {
      // Gone as it was read.
      return false;
    }
  }

  /// The flags that give [home]'s hooks the state Main's have (L491, 1.2):
  /// Codex keys a hook's trust and its on or off by its file's path,
  /// `<home>/hooks.json:<event>:<group>:<handler>`, so each of Main's own,
  /// from `hooks.json` or `config.toml` in [main], is given again under
  /// [home]'s path, as `-c hooks.state={…}`, which Codex reads beside your
  /// `config.toml`, key by key (`hook_states_from_stack`, 0.180), and
  /// `config.toml` is never written. A hook you trusted runs there, and
  /// one you turned off stays off. Every other hook's state, a project's
  /// or a plugin's, is keyed the same in every home. None for no state of
  /// Main's own; none, logged, for a `config.toml` that couldn't be read.
  static Future<List<String>> hookStates(
    String home,
    String main, {
    void Function(String message)? log,
  }) async {
    final from = _trimmed(main);
    final Map<String, dynamic> config;
    try {
      final file = File('$from/config.toml');
      if (!await file.exists()) return const [];
      config = TomlDocument.parse(await file.readAsString()).toMap();
    } on Object catch (error) {
      log?.call('Codex\'s hooks\' state couldn\'t be read: $error');
      return const [];
    }
    final states = switch (config) {
      {'hooks': {'state': final Map<String, dynamic> states}} => states,
      _ => const <String, dynamic>{},
    };
    final mains = {from, _resolved(from)};
    final here = _resolved(home);
    final given = <String, Map<String, dynamic>>{};
    for (final MapEntry(:key, :value) in states.entries) {
      if (value is! Map<String, dynamic>) continue;
      for (final own in mains) {
        if (!key.startsWith('$own/')) continue;
        given['$here/${key.substring(own.length + 1)}'] = value;
        break;
      }
    }
    if (given.isEmpty) return const [];
    final table = [
      for (final MapEntry(:key, :value) in given.entries)
        '${tomlString(key)}=${_inline(value)}',
    ].join(',');
    return ['-c', 'hooks.state={$table}'];
  }

  /// [state], a hook's, as a TOML inline table: its strings, booleans and
  /// numbers, as Codex keeps a hook's state.
  static String _inline(Map<String, dynamic> state) =>
      '{${[
        for (final MapEntry(:key, :value) in state.entries)
          if (switch (value) {
            final String text => tomlString(text),
            final bool flag => '$flag',
            final num number => '$number',
            _ => null,
          } case final written?) '${tomlString(key)}=$written',
      ].join(',')}}';

  /// [path] with no trailing `/`.
  static String _trimmed(String path) => path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;

  /// [path] as Codex names a home, its links resolved
  /// (`find_codex_home`); itself where it can't be resolved.
  static String _resolved(String path) {
    try {
      return Directory(path).resolveSymbolicLinksSync();
    } on FileSystemException {
      return _trimmed(path);
    }
  }
}
