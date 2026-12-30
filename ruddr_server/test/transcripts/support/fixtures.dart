import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../../contract/support/kit.dart';

/// The path of the probe fixture [name], such as `claude/main.jsonl`: a
/// recorded transcript of that agent's kit, once its bytes are as recorded
/// (S179; test/contract/kits/README.md).
String fixture(String name) {
  final slash = name.indexOf('/');
  return Kit.named(
    name.substring(0, slash),
  ).path('transcripts/${name.substring(slash + 1)}');
}

/// The line of the Codex probe's session index in which Codex, or a
/// `/rename`, named a thread [name] (S197; test/contract/kits/README.md),
/// naming [thread] in its place: each scenario's thread is its own, as the
/// tests share one database, whose chats hold their sessions.
String codexIndexLine(String name, {required String thread}) {
  final line = Kit.named('codex')
      .lines('session_index.jsonl')
      .singleWhere((line) => line.contains('"thread_name":"$name"'));
  final probe = RegExp(r'"id":"([^"]+)"').firstMatch(line)![1]!;
  return line.replaceFirst('"id":"$probe"', '"id":"$thread"');
}

/// The lines of the probe fixture [name].
List<String> fixtureLines(String name) => File(fixture(name)).readAsLinesSync();

/// [line] with each of [swaps]' keys replaced by its value.
String swapped(String line, Map<String, String> swaps) => swaps.entries.fold(
  line,
  (line, swap) => line.replaceAll(swap.key, swap.value),
);

/// The lines of the probe fixture [name] through the [nth] that holds
/// [marker].
List<String> linesThrough(String name, String marker, {int nth = 1}) =>
    linesOf(fixtureLines(name), marker, nth: nth);

/// [lines] through the [nth] that holds [marker].
List<String> linesOf(List<String> lines, String marker, {int nth = 1}) {
  var seen = 0;
  for (final (index, line) in lines.indexed) {
    if (line.contains(marker) && ++seen == nth) {
      return lines.sublist(0, index + 1);
    }
  }
  throw StateError('no line $nth holds $marker');
}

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

/// The [line] of a text of as many x's as makes it [bytes] long, its
/// newline among them.
String lineOf(int bytes, String Function(String text) line) =>
    line('x' * (bytes - 1 - utf8.encode(line('')).length));

/// [tail]'s events as they come, from its read back on; the tail closes
/// after the test or group that made it.
List<TailEvent> tailEventsOf(ChatTail tail) {
  final events = <TailEvent>[];
  final subscription = tail.events.listen(events.add);
  addTearDown(() async {
    await subscription.cancel();
    await tail.close();
  });
  return events;
}

/// The calls a tail of [adapter] finds running in the transcript at
/// [path], named [key] in its items' ids, as it starts on it at its end,
/// as a chat reopened does ([TailCallsRunning], S279): its read back's
/// (mechanics only).
Future<List<ChatItem>> callsRunningAtStart(
  TranscriptAdapter adapter,
  String path, {
  String key = 'running',
}) async {
  final tail = ChatTail(adapter: adapter, key: key, path: path);
  final events = <TailEvent>[];
  final subscription = tail.events.listen(events.add);
  try {
    await tail.ready;
  } finally {
    await subscription.cancel();
    await tail.close();
  }
  return [
    for (final event in events)
      if (event case TailCallsRunning(:final calls)) ...calls,
  ];
}

/// Appends [lines] to [path], each ended by a newline.
Future<File> appendLines(String path, Iterable<String> lines) => File(
  path,
).writeAsString(lines.map((line) => '$line\n').join(), mode: FileMode.append);

/// Ruddr's typings as a tail asks of them (S220; ChatTail.typedByRuddr),
/// when Ruddr typed each message queued: as the probes typed theirs,
/// through hc, the server's way.
bool typedThroughHc(
  String words,
  DateTime at,
  TranscriptPlace place, {
  bool asWritten = false,
}) => true;

/// Ruddr's typings as a tail asks of them (S220; ChatTail.typedByRuddr),
/// when Ruddr typed [typed] alone, each by its words as Claude's queue
/// records them.
TypedByRuddr typedByRuddr(Set<String> typed) =>
    (words, at, place, {asWritten = false}) => typed.contains(words);

/// Ruddr's typings as the transcript service asks of them (S220;
/// TranscriptService.typedByRuddr), when Ruddr typed each message queued in
/// every chat: as these tests' messages of yours went in through hc, the
/// server's way, though the test wrote their lines itself.
bool typedThroughHcIn(
  int chatId,
  String words,
  DateTime at,
  TranscriptPlace place, {
  bool asWritten = false,
}) => true;

/// Ruddr's typings as the transcript service asks of them (S220;
/// TranscriptService.typedByRuddr), when Ruddr typed [typed] alone, in any
/// chat, each by its words as Claude's queue records them.
bool Function(
  int chatId,
  String words,
  DateTime at,
  TranscriptPlace place, {
  bool asWritten,
})
typedByRuddrIn(Set<String> typed) =>
    (chatId, words, at, place, {asWritten = false}) => typed.contains(words);
