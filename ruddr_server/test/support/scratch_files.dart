/// Files written and read for a test, in scratch folders of its own.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:test/test.dart';

/// A new scratch folder, named for [prefix], in [parent], the system's temp
/// folder unless given, gone after the test or group that made it.
Future<String> newScratch(String prefix, {Directory? parent}) async {
  final folder = await (parent ?? Directory.systemTemp).createTemp('$prefix.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// Takes [folder] away, renamed first, then deleted (L528): a program a
/// test started, a stand-in that writes beside itself as a server's git,
/// may still run as the test ends. Once renamed, nothing is made in it any
/// more by its old path, so a late write fails in its writer, never the
/// delete.
Future<void> takeAway(Directory folder) async {
  final gone = await folder.parent.createTemp('gone.');
  await folder.rename('${gone.path}/folder');
  await gone.delete(recursive: true);
}

/// Writes each of [files], by its path in [folder], making its folders;
/// those [runnable] names as their owner may run them.
Future<void> writeFiles(
  String folder,
  Map<String, String> files, {
  Set<String> runnable = const {},
}) async {
  for (final MapEntry(key: path, value: text) in files.entries) {
    final file = File('$folder/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
    if (runnable.contains(path)) {
      await Process.run('chmod', ['755', file.path]);
    }
  }
}

/// The build's `config/changes.json`, naming [build], as build_bundle.sh
/// bakes it.
String changesOf(String build) =>
    jsonEncode({'build': build, 'changes': <Object>[]});

/// npm's lock of Cursor's SDK, `@cursor/sdk`, and of zod, which it needs, as
/// Grok's reader's names them (S575).
String get sdkLock => jsonEncode({
  'lockfileVersion': 3,
  'packages': {
    '': {'name': 'grok-reader'},
    for (final name in ['@cursor/sdk', 'zod'])
      'node_modules/$name': {
        'version': '1.0.0',
        'resolved': 'https://registry.npmjs.org/$name',
        'integrity': 'sha512-none',
      },
  },
});

/// [text]'s SHA-256, as roles.shipped records a role's.
String hashOf(String text) => sha256.convert(utf8.encode(text)).toString();

/// What [path] holds; null where there's no file.
String? textAt(String path) {
  try {
    return File(path).readAsStringSync();
  } on FileSystemException {
    return null;
  }
}

/// Whether [path]'s owner may run it.
bool runnableAt(String path) => File(path).statSync().mode & 0x40 != 0;
