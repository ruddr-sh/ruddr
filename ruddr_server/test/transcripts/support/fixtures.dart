import 'dart:io';

import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/transcripts/adapter.dart';
import 'package:command_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

/// The path of the probe fixture [name], such as `claude/main.jsonl`
/// (fixtures/README.md).
String fixture(String name) => 'test/transcripts/fixtures/$name';

/// The lines of the probe fixture [name].
List<String> fixtureLines(String name) => File(fixture(name)).readAsLinesSync();

/// What [adapter] makes of each line of the probe fixture [name].
List<TranscriptEntry> entriesOf(TranscriptAdapter adapter, String name) => [
  for (final line in fixtureLines(name)) adapter.parse(line),
];

/// The items among [entries], in order.
List<ChatItem> itemsOf(Iterable<TranscriptEntry> entries) => [
  for (final entry in entries)
    if (entry is ItemEntry) entry.item,
];

/// A scratch folder, deleted after the test or group that made it.
Future<Directory> scratchFolder() async {
  final folder = await Directory.systemTemp.createTemp('transcripts.');
  addTearDown(() => folder.delete(recursive: true));
  return folder;
}

/// Writes [lines] to [path], each ended by a newline.
Future<File> writeLines(String path, Iterable<String> lines) =>
    File(path).writeAsString(lines.map((line) => '$line\n').join());

/// Appends [lines] to [path], each ended by a newline.
Future<File> appendLines(String path, Iterable<String> lines) => File(
  path,
).writeAsString(lines.map((line) => '$line\n').join(), mode: FileMode.append);
