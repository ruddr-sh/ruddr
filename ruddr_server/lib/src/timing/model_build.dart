import 'dart:async';

import '../transcripts/chat_map.dart' show MapRead;

/// What a chat's model, built for a device's stream, spent its time on
/// (S342), each part timed apart. [ready], [tail] and [queue] come one
/// after another; then its reads, at once (S352): [turn] then [records],
/// beside [map], [state], [threads], [screen] and [history], each from
/// its own start, so the model's whole is the slowest of them, not their
/// sum, and [records] takes the recorded lines read beside it too. [lock]
/// is of [records].
enum BuildPart {
  /// Its stream's wait, as it opened, for the server to read its agents and
  /// its chats' rows: only the models a stream builds as it opens wait so.
  ready,

  /// Its wait for its chat's live tail to open, which reads its open turn
  /// back (S301): none for a chat whose tail was open, or that has none.
  tail,

  /// Its wait in its stream behind its chat's steps before it, the changes
  /// told of it then: never another chat's model (S347).
  queue,

  /// Its turn's read, but the recorded lines its pages take ([records]).
  turn,

  /// The records it reads: the lines its turn's pages and its map take
  /// from the decisions, the pages and the server's other records
  /// ([BuildTiming]), its map's read beside it (S352), and the decisions
  /// and pages it holds, with their threads. A read
  /// another build began, which served it, counts for that build: its time
  /// stays in the part that waited for it.
  records,

  /// Of [records], the wait on the decisions' lock, which the decisions
  /// and pages it holds no longer take: they're read beside the writes
  /// (S352).
  lock,

  /// Its map's own read, kept, extended or cut anew ([ModelBuild.map]), but
  /// the recorded lines it takes ([records]).
  map,

  /// Its wait for the reads of the same map before its own, as the start's
  /// warming's or another device's.
  mapWait,

  /// Its state's read, beside the state's writes (S349), its blocks within
  /// the server's bound on reads at once (S352).
  state,

  /// Its threads' read.
  threads,

  /// Its agent's screen's read, while it shows one.
  screen,

  /// Its history's date's read (§9.1).
  history,
}

/// One chat's model built for a device's stream (S342), as the call times
/// keep it ([CallTimes.recordBuild]): its whole time, from when its stream
/// wanted it to its model told, and each part's; how its map's read went;
/// and what it holds, counted. Times, counts and ids alone: nothing of a
/// transcript or a record.
final class ModelBuild {
  const ModelBuild({
    required this.chatId,
    required this.device,
    required this.stream,
    required this.place,
    required this.took,
    required this.parts,
    required this.map,
    required this.items,
    required this.decisions,
    required this.pages,
    required this.stretches,
  });

  /// The chat whose model it is.
  final int chatId;

  /// Its device's form, `desktop` or `phone`, as its stream's view told it;
  /// null for a stream that told none, or another ([deviceOf]).
  final String? device;

  /// Its device's stream, numbered as the streams opened since the server
  /// started, the first 1.
  final int stream;

  /// Its place among the models its stream told, the first 1.
  final int place;

  /// Its whole time.
  final Duration took;

  /// Each part's time, every part named; [BuildPart.lock] is of
  /// [BuildPart.records].
  final Map<BuildPart, Duration> parts;

  /// How its map's read went.
  final MapRead map;

  /// Its turn's items, the decisions and pages it holds, and its map's
  /// stretches.
  final int items;
  final int decisions;
  final int pages;
  final int stretches;

  /// As its line holds it, but its time: `{"model":26,"device":"desktop",
  /// "stream":1,"place":12,"ms":4321.5,"map":"kept","parts":{"tail":0,…},
  /// "items":78,"decisions":2,"pages":1,"stretches":52}`.
  Map<String, Object?> toJson() => {
    'model': chatId,
    'device': device,
    'stream': stream,
    'place': place,
    'ms': _ms(took),
    'map': map.name,
    'parts': {for (final part in BuildPart.values) part.name: _ms(of(part))},
    'items': items,
    'decisions': decisions,
    'pages': pages,
    'stretches': stretches,
  };

  /// What [part] took; none for one it never met.
  Duration of(BuildPart part) => parts[part] ?? Duration.zero;

  /// The build [json], a line [toJson] wrote, holds; null for any other
  /// line, as a call's.
  static ModelBuild? fromJson(Object? json) {
    if (json case {
      'model': final int chatId,
      'device': final String? device,
      'stream': final int stream,
      'place': final int place,
      'ms': final num ms,
      'map': final String map,
      'parts': final Map<String, Object?> parts,
      'items': final int items,
      'decisions': final int decisions,
      'pages': final int pages,
      'stretches': final int stretches,
    }) {
      final read = MapRead.values.asNameMap()[map];
      if (read == null) return null;
      return ModelBuild(
        chatId: chatId,
        device: device,
        stream: stream,
        place: place,
        took: _duration(ms),
        parts: {
          for (final part in BuildPart.values)
            if (parts[part.name] case final num ms) part: _duration(ms),
        },
        map: read,
        items: items,
        decisions: decisions,
        pages: pages,
        stretches: stretches,
      );
    }
    return null;
  }

  /// The forms a device's line names, as its view tells them; any other
  /// is none, so the line holds only what the server knows.
  static const forms = {'desktop', 'phone'};

  /// The device [form] names, as [device] holds it.
  static String? deviceOf(String? form) => forms.contains(form) ? form : null;

  static double _ms(Duration duration) => duration.inMicroseconds / 1000;

  static Duration _duration(num ms) =>
      Duration(microseconds: (ms * 1000).round());
}

/// The recorded lines' reads of the model build running now (S342), as
/// [CallTiming] times a call's waits: each read runs in its zone, so a
/// read of a chat's recorded lines, deep in its turn's or its map's,
/// counts for the build that asked for it ([BuildPart.records]). Apart
/// from [CallTiming], whose parts are each call's, as its session's log
/// says them: these are a build's alone.
final class BuildTiming {
  static const _key = #ruddr.buildTiming;

  var _lines = Duration.zero;

  /// The timing of the build running now; null outside one.
  static BuildTiming? get current => Zone.current[_key] as BuildTiming?;

  /// Runs [build] as this timing's: the recorded lines it reads count here.
  R run<R>(R Function() build) => runZoned(build, zoneValues: {_key: this});

  /// What reading recorded lines took of this build so far, summed.
  Duration get lines => _lines;

  /// [read], a read of recorded lines, its time counted for the build
  /// running now, if any.
  static Future<T> timedLines<T>(Future<T> Function() read) async {
    final timing = current;
    if (timing == null) return read();
    final watch = Stopwatch()..start();
    try {
      return await read();
    } finally {
      timing._lines += watch.elapsed;
    }
  }
}
