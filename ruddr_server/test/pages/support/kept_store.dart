import 'dart:io';

import 'package:ruddr_server/src/machine/libc.dart';
import 'package:ruddr_server/src/serial.dart';

import '../../hc/support/waits.dart';

/// Writes [files] in the pages' folder [pages], each by its path there with
/// its text, a file of its own, as a server from before S788 kept them.
void writeKept(String pages, Map<String, String> files) {
  for (final MapEntry(key: path, value: text) in files.entries) {
    File('$pages/$path')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);
  }
}

/// The text of each of [paths] in the folder [pages], in their order.
List<String> textsIn(String pages, List<String> paths) => [
  for (final path in paths) File('$pages/$path').readAsStringSync(),
];

/// How many files on disk [paths] in the folder [pages] are, those that are
/// one counted once.
int filesOnDisk(String pages, List<String> paths) {
  final apart = <String>[];
  for (final path in paths) {
    final name = '$pages/$path';
    if (!apart.any((file) => FileSystemEntity.identicalSync(file, name))) {
      apart.add(name);
    }
  }
  return apart.length;
}

/// A disk that takes no links, as exFAT.
void noLinks(String path, String name) => throw FileSystemException(
  'link',
  name,
  const OSError('Operation not permitted', 1),
);

/// Links as the disk does, once the file `go` is in the folder [gate]: until
/// then a link waits, the file `waits` there saying so.
LinkFile linksWaitingIn(String gate) => (path, name) {
  File('$gate/waits').createSync();
  while (!File('$gate/go').existsSync()) {
    sleep(const Duration(milliseconds: 1));
  }
  hardLink(path, name);
};

/// What [keep] does, given once the turn for the size [size] in [turns] is
/// taken, and it waits behind the one that has it.
Future<({Future<void> done})> oneMoreWaits(
  KeyedSerial<int> turns,
  int size,
  Future<void> Function() keep,
) async {
  final last = turns.idleOf(size);
  final done = keep();
  await until(
    () => !identical(turns.idleOf(size), last),
    what: 'the version to wait its turn',
  );
  return (done: done);
}
