import 'call_time.dart';
import 'hour_files.dart';
import 'model_build.dart';

/// Every call's time (S155), the one thing Serverpod's session log can't
/// keep on SQLite: one line per call in the hour's file of its folder
/// ([HourFiles]), `{"at":…,"call":"decisions.answer","ms":412}`, with where
/// that time went (S629; [CallTime]), kept a day. Read back by [read], for
/// each call's median, 95th percentile and slowest (`tool/call_times.dart`),
/// and by [readCalls], for where each one's went.
/// Each chat's model a device's stream builds keeps its time in the same
/// files, a line of its own ([recordBuild]; S342), read back by
/// [readBuilds]; and so does each time the event loop was held
/// ([recordStall]; S629), read back by [readStalls].
final class CallTimes {
  CallTimes({
    required String folder,
    Duration kept = const Duration(hours: 24),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _files = HourFiles(
         folder: folder,
         kept: kept,
         what: 'the calls\' times',
         now: now,
         log: log,
       );

  final HourFiles _files;

  /// Keeps [time], a call's, ending now, and where it went.
  void record(CallTime time) => _files.keep(time.toJson());

  /// Keeps that the event loop was held for [took], ending now (S629;
  /// [LoopWatch]): `{"at":…,"loop":5123.4}`. A call that came meanwhile
  /// began only then, so its own line doesn't hold what it waited.
  void recordStall(Duration took) =>
      _files.keep({'loop': took.inMicroseconds / 1000});

  /// Keeps [build], a chat's model built for a device's stream, ending now
  /// (S342): `{"at":…,"model":26,"device":"desktop",…}`
  /// ([ModelBuild.toJson]).
  void recordBuild(ModelBuild build) => _files.keep(build.toJson());

  /// Writes what waits now.
  Future<void> flush() => _files.flush();

  Future<void> close() => _files.close();

  /// The calls kept in [folder] since [since], by call, each's times in
  /// milliseconds, in the order they came.
  static Future<Map<String, List<double>>> read(
    String folder, {
    required DateTime since,
  }) async {
    final times = <String, List<double>>{};
    for (final (at: _, :call) in await readCalls(folder, since: since)) {
      (times[call.call] ??= []).add(call.took.inMicroseconds / 1000);
    }
    return times;
  }

  /// The calls kept in [folder] since [since], each with when it ended and
  /// where its time went (S629), in the order they came.
  static Future<List<({DateTime at, CallTime call})>> readCalls(
    String folder, {
    required DateTime since,
  }) async => [
    for (final (:at, :json) in await HourFiles.read(folder, since: since))
      if (CallTime.fromJson(json) case final call?) (at: at, call: call),
  ];

  /// How long the event loop was held each time, kept in [folder] since
  /// [since] (S629), each with when it ended, in the order they came.
  static Future<List<({DateTime at, Duration took})>> readStalls(
    String folder, {
    required DateTime since,
  }) async => [
    for (final (:at, :json) in await HourFiles.read(folder, since: since))
      if (json case {'loop': final num ms} when !json.containsKey('call'))
        (at: at, took: Duration(microseconds: (ms * 1000).round())),
  ];

  /// The chats' models built kept in [folder] since [since] (S342), each
  /// with when it ended, in the order they came.
  static Future<List<({DateTime at, ModelBuild build})>> readBuilds(
    String folder, {
    required DateTime since,
  }) async => [
    for (final (:at, :json) in await HourFiles.read(folder, since: since))
      if (ModelBuild.fromJson(json) case final build?) (at: at, build: build),
  ];
}

/// What a call's times say (S155): how many, the median, the 95th
/// percentile and the slowest, in milliseconds, nearest rank.
typedef CallSpread = ({int count, double median, double p95, double slowest});

/// [times]' spread; null for none.
CallSpread? spreadOf(List<double> times) {
  if (times.isEmpty) return null;
  final sorted = [...times]..sort();
  double rank(double share) =>
      sorted[((share * sorted.length).ceil() - 1).clamp(0, sorted.length - 1)];
  return (
    count: sorted.length,
    median: rank(0.5),
    p95: rank(0.95),
    slowest: sorted.last,
  );
}
