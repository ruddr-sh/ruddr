import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:hc_client/hc_client.dart' show HcTerminal;

import '../agents/credential_files.dart' show onlyYours;
import '../generated/protocol.dart';

/// The folders each subscription's login file is kept in (S351;
/// subscriptions.md, One machine for every agent), for an agent whose
/// subscriptions are login files (AgentProgram.credentialIsFile), as
/// Grok's and Codex's: under [root], the server's own, a folder per agent
/// by its name, and in it one per subscription, named by 16 random hex
/// digits, each readable by you alone. Its login writes its file there,
/// with its locks and its sign-in page beside it (grok/c3), where no
/// other's meet them; Codex's folder is the home its login runs in
/// (S572), its other entries links to Main's, which [drop] removes and
/// never follows.
///
/// Until its subscription is kept, a sign-in's folder holds the record of
/// the terminal it runs in ([record]): hc's address for it, and when hc
/// made it, so a start after a stop closes that terminal alone
/// ([recorded]).
final class LoginFolders {
  LoginFolders(this.root);

  /// The folder the agents' folders are in.
  final String root;

  final _secure = Random.secure();

  /// The name of the record of a sign-in's terminal, in its folder.
  static const recordName = 'ruddr-terminal.json';

  /// A subscription's folder's name: 16 hex digits.
  static final _named = RegExp(r'^[0-9a-f]{16}$');

  /// [kind]'s folder, which its subscriptions' folders are in.
  String of(AgentKind kind) => '$root/${kind.name}';

  /// Makes a new folder of [kind]'s, readable by you alone, as are the
  /// folders it's in; its path.
  ///
  /// Throws [FileSystemException] for one it couldn't make, or make yours
  /// alone, which goes.
  Future<String> make(AgentKind kind) async {
    final agent = of(kind);
    await Directory(agent).create(recursive: true);
    await onlyYours('700', root);
    await onlyYours('700', agent);
    while (true) {
      final name = [
        for (var i = 0; i < 8; i++)
          _secure.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ].join();
      final folder = '$agent/$name';
      if (await FileSystemEntity.type(folder, followLinks: false) !=
          FileSystemEntityType.notFound) {
        continue;
      }
      await Directory(folder).create();
      try {
        await onlyYours('700', folder);
      } on Object {
        await drop(folder);
        rethrow;
      }
      return folder;
    }
  }

  /// The folder of [kind]'s, one of [make]'s, that [file] is in; null for
  /// a file in any other.
  String? holding(AgentKind kind, String file) {
    final folder = File(file).parent;
    return folder.parent.path == of(kind) && _ours(folder.path)
        ? folder.path
        : null;
  }

  /// Where [file], [kind]'s login as its subscription keeps it, is now: one in
  /// a folder of [make]'s is named by that folder, and read in [root], wherever
  /// it was kept, as a backup brought back under another name or on another PC
  /// left it (S802). Any other as it is.
  String here(AgentKind kind, String file) {
    final parts = file.split('/');
    if (parts.length < 4) return file;
    final [agents, agent, folder, name] = parts.sublist(parts.length - 4);
    return agents == root.split('/').last &&
            agent == kind.name &&
            _named.hasMatch(folder)
        ? '${of(kind)}/$folder/$name'
        : file;
  }

  /// Removes [folder], one of [make]'s, and all it holds: a link in it
  /// goes, never what it names. Nothing for none, a link, or a folder that
  /// isn't one of [make]'s.
  ///
  /// Throws [FileSystemException] for one that couldn't be removed.
  Future<void> drop(String folder) async {
    if (!_ours(folder) || !_isFolder(folder)) return;
    try {
      await Directory(folder).delete(recursive: true);
    } on PathNotFoundException {
      // Gone already.
    }
  }

  /// Keeps in [folder] the record of [terminal], the sign-in's that runs
  /// there: its address, and when hc made it, readable by you alone.
  ///
  /// Throws [FileSystemException] for one it couldn't write.
  Future<void> record(String folder, HcTerminal terminal) async {
    final file = File('$folder/$recordName');
    await file.writeAsString(
      jsonEncode({
        'address': terminal.address,
        'createdMs': terminal.createdMs,
      }),
      flush: true,
    );
    await onlyYours('600', file.path);
  }

  /// Removes [folder]'s record, as its subscription is kept.
  ///
  /// Throws [FileSystemException] for one that couldn't be removed.
  Future<void> forget(String folder) async {
    try {
      await File('$folder/$recordName').delete();
    } on PathNotFoundException {
      // None was kept.
    }
  }

  /// The terminal [folder]'s record names; null for none, or one that
  /// doesn't read as a record.
  Future<({String address, int createdMs})?> recorded(String folder) async {
    final file = '$folder/$recordName';
    if (await FileSystemEntity.type(file, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    try {
      return switch (jsonDecode(await File(file).readAsString())) {
        {'address': final String address, 'createdMs': final int createdMs} => (
          address: address,
          createdMs: createdMs,
        ),
        _ => null,
      };
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  /// [kind]'s folders, [make]'s, that none of [kept] is: each a folder of
  /// its own, never a link, nor one in a link. None while [kind]'s folder,
  /// or [root], is a link.
  Future<List<String>> left(AgentKind kind, Set<String> kept) async {
    final agent = of(kind);
    if (!_isFolder(root) || !_isFolder(agent)) return const [];
    return [
      await for (final entry in Directory(agent).list(followLinks: false))
        if (entry is Directory &&
            _ours(entry.path) &&
            !kept.contains(entry.path))
          entry.path,
    ]..sort();
  }

  /// Whether [folder] is named as [make] names one, in an agent's folder of
  /// [root]'s.
  bool _ours(String folder) {
    final agent = Directory(folder).parent;
    return agent.parent.path == root &&
        _named.hasMatch(folder.substring(agent.path.length + 1));
  }

  /// Whether [path] is a folder, not a link to one.
  static bool _isFolder(String path) =>
      FileSystemEntity.typeSync(path, followLinks: false) ==
      FileSystemEntityType.directory;
}
