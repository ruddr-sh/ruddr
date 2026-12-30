import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:test/test.dart';

import '../../reviews/support/review_repos.dart' show gitIn;

// Scratch folders for the disk's walk (S144): projects, worktrees, Claude's
// and Codex's folders and Ruddr's data, each made for the test and removed
// when it ends. No walk here ever reaches a folder of the owner's.

const kib = 1024;
const mib = 1024 * kib;

/// A scratch folder named after [name], removed when the test or group
/// that made it ends.
Future<String> scratchFolder(String name) async {
  final folder = await Directory.systemTemp.createTemp('$name.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.resolveSymbolicLinksSync();
}

/// A file of [bytes] bytes at [path], its folders made.
void fileOf(String path, int bytes) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(Uint8List(bytes));
}

/// A link at [path] to [target].
void linkOf(String path, String target) => Link(path).createSync(target);

/// A worktree of [main]'s at [path]: on a new [branch], or detached.
Future<void> worktreeAt(String main, String path, {String? branch}) => gitIn(
  main,
  [
    'worktree',
    'add',
    '-q',
    if (branch != null) ...['-b', branch] else '--detach',
    path,
  ],
);

/// Where Codex keeps its rollout [id] under [codexHome].
String rolloutPathOf(String codexHome, String id) =>
    '$codexHome/sessions/2026/11/20/rollout-2026-11-20T10-00-00-$id.jsonl';

/// Codex's rollout [id] under [codexHome], of [bytes] bytes, whose first
/// line, its `session_meta`, says it ran in [folder]; its path.
String rolloutAt(
  String codexHome, {
  required String id,
  required String folder,
  required int bytes,
}) {
  final path = rolloutPathOf(codexHome, id);
  final first =
      '{"timestamp":"2026-11-20T10:00:00Z","type":"session_meta",'
      '"payload":{"id":"$id","cwd":"$folder"}}\n';
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync('$first${' ' * (bytes - first.length - 1)}\n');
  return path;
}

/// What a folder holds as the tests measure it: du's apparent size in
/// bytes, so a file counts as the bytes written in it.
final apparentSize = Du(
  command: ['du', '-sx', '--apparent-size', '-B1'],
  unit: 1,
).sizeOf;

/// The du the parts' tests measure with (S163): its apparent sizes in
/// bytes, so a file counts as the bytes written in it, and a folder's own
/// entry as none, as du's apparent size counts it.
final apparentDu = Du(
  command: ['du', '-sx', '--apparent-size', '-B1'],
  unit: 1,
  block: 0,
);

/// Sets when everything in [folder], and [folder] itself, last changed to
/// [at], links' own times too.
Future<void> touchAll(String folder, DateTime at) async {
  final stamp = '@${at.millisecondsSinceEpoch ~/ 1000}';
  final touched = await Process.run('find', [
    folder,
    '-exec',
    'touch',
    '-h',
    '-d',
    stamp,
    '{}',
    '+',
  ]);
  if (touched.exitCode != 0) throw StateError('${touched.stderr}');
}

/// [bytes] and what the folders and git's own files around them add.
Matcher about(int bytes) => inInclusiveRange(bytes, bytes + 256 * kib);

/// The first event [watch] sends with a reading, a walk's or the last
/// one's: before the first walk's, a disk never measured tells only that a
/// walk runs (S363).
Future<DiskEvent> firstReadingOf(Stream<DiskEvent> watch) =>
    watch.firstWhere((event) => event.disk != null);

/// [event] as the app reads it off the wire: encoded as the server's
/// stream sends it, then decoded by the app's client.
wire.DiskEvent eventOnTheWire(DiskEvent event) =>
    wire.Protocol().decodeWithType(Protocol().encodeWithTypeForProtocol(event))
        as wire.DiskEvent;

/// [event]'s reading as the app reads it off the wire ([eventOnTheWire]).
wire.DiskReading onTheWire(DiskEvent event) => eventOnTheWire(event).disk!;

/// A machine with its main disk, named [diskName], Windows' own drive beside
/// it, and WSL's disk image as the loop reads them, in bytes; null for what
/// it has none of.
Machine machineWith({
  String? diskName,
  int? diskTotal,
  int? diskFree,
  int? wslDiskHolds,
  MachineDrive? windowsDrive,
}) => Machine(
  diskName: diskName,
  diskTotal: diskTotal,
  diskFree: diskFree,
  wslDiskHolds: wslDiskHolds,
  windowsDrive: windowsDrive,
  remaining: [],
  missing: [],
);
