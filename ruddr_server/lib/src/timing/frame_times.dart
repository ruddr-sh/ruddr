import 'dart:async';

import '../agents/agent_service.dart' show WithSession;
import '../agents/owner_voice.dart' show OwnerVoice;
import '../generated/protocol.dart';
import 'call_times.dart' show CallSpread, spreadOf;
import 'hour_files.dart';

/// What each paired device counted of its frames as you scrolled (S965;
/// A746), a week of it, to know on which device, and in which view, it's
/// slow: a line per stretch in the hour's file of its folder
/// ([HourFiles]), `{"at":…,"device":7,"model":"Pixel 9","system":"android",
/// "version":"1.1.0-49","view":"chat","frames":210,"late":14,…}`. It holds no
/// chat, project or word of yours, and never leaves this PC. Read back by
/// [read], and by device and view by [framesBy] (`tool/frame_times.dart`).
final class FrameTimes {
  FrameTimes({
    required String folder,
    required this.withSession,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {}),
       _files = HourFiles(
         folder: folder,
         kept: kept,
         most: most,
         what: 'the devices\' frames',
         now: now,
         log: log,
       );

  /// How long a stretch is kept.
  static const kept = Duration(days: 7);

  /// How many bytes they take together, at most, and an hour of them an eighth
  /// of it ([HourFiles.most]).
  static const most = 8 << 20;

  /// How many stretches one call tells, at most: the rest are dropped. An app
  /// tells once a minute.
  static const mostTold = 120;

  /// How many calls' stretches wait for their device's row, at most: another's
  /// are dropped.
  static const mostWaiting = 8;

  final WithSession withSession;
  final void Function(String message) _log;
  final HourFiles _files;
  Future<void> _keeping = Future.value();
  var _waiting = 0;

  /// Has what's older than [kept] deleted now, and [every] so long from then
  /// on, whether a device tells more or not.
  void start({Duration every = const Duration(hours: 1)}) =>
      _files.start(every: every);

  /// Keeps [stretches], as the app paired as [app] tells them, of Ruddr's
  /// [version], once its row says what the device is: read after the call's
  /// reply, and nobody waits for it, so what fails is logged. A stretch whose
  /// numbers can't be is dropped, and a version not written as one of ours.
  void keep(int app, List<ScrollStretch> stretches, {String? version}) {
    final told = [...stretches.take(mostTold).where(_canBe)];
    if (told.isEmpty || _waiting >= mostWaiting) return;
    _waiting++;
    final release = version != null && _release.hasMatch(version)
        ? version
        : null;
    // Handed on and not waited for there: what else runs after a reply
    // waits for no read of this.
    OwnerVoice.afterReply(() {
      _keeping = _keeping.then((_) => _keep(app, told, release));
    }).ignore();
  }

  Future<void> _keep(int app, List<ScrollStretch> told, String? version) async {
    try {
      final device = await withSession(
        (session) => PairedDevice.db.findById(session, app),
      );
      if (device == null) return;
      for (final stretch in told) {
        _files.keep({
          'device': app,
          'model': ?device.model,
          'system': device.platform.name,
          'version': ?version,
          ...stretch.toJson()..remove('__className__'),
        });
      }
    } on Object catch (error) {
      _log('could not keep a device\'s frames: $error');
    } finally {
      _waiting--;
    }
  }

  /// Writes what the rows read so far, or being read, were read for.
  Future<void> flush() async {
    await _keeping;
    await _files.flush();
  }

  /// Writes what a device's row was read for by now: it waits for no other
  /// row, and what that one was for is dropped.
  Future<void> close() => _files.close();

  /// A version of Ruddr's, as `1.1.0` or `1.1.0-49`.
  static final _release = RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}(-\d{1,6})?$');

  static const _longest = Duration(hours: 1);

  /// Whether a device can have counted [stretch]: it drew a frame, no more
  /// were late than were drawn, and nothing took over an hour.
  static bool _canBe(ScrollStretch stretch) {
    bool within(double? ms) =>
        ms == null || (ms >= 0 && ms <= _longest.inMilliseconds);
    return stretch.took > Duration.zero &&
        stretch.took <= _longest &&
        stretch.refreshRate > 0 &&
        stretch.refreshRate <= 1000 &&
        stretch.frames > 0 &&
        stretch.frames <= stretch.refreshRate * _longest.inSeconds &&
        stretch.late >= 0 &&
        stretch.late <= stretch.frames &&
        within(stretch.longestBuildMs) &&
        within(stretch.longestRasterMs) &&
        within(stretch.longestFrameMs);
  }

  /// The stretches kept in [folder] since [since], in the order they came.
  static Future<List<KeptStretch>> read(
    String folder, {
    required DateTime since,
  }) async => [
    for (final (:at, :json) in await HourFiles.read(folder, since: since))
      if (json case {'device': final int device, 'system': final String system})
        (
          at: at,
          device: device,
          model: json['model'] as String?,
          system: DevicePlatform.fromJson(system),
          version: json['version'] as String?,
          stretch: ScrollStretch.fromJson(json),
        ),
  ];
}

/// A stretch of scrolling as [FrameTimes] kept it: when it was told, by which
/// paired app, what its device is, and the Ruddr it ran.
typedef KeptStretch = ({
  DateTime at,
  int device,
  String? model,
  DevicePlatform system,
  String? version,
  ScrollStretch stretch,
});

/// What a device's stretches of one view say: how many, their frames, how many
/// of those were late, and the spread of each stretch's longest frame, build
/// and raster, null where none told one.
typedef ViewFrames = ({
  int device,
  String? model,
  DevicePlatform system,
  ScrolledView view,
  SheetOver? sheet,
  int stretches,
  int frames,
  int late,
  CallSpread? frame,
  CallSpread? build,
  CallSpread? raster,
});

/// [stretches] by device, then by view and where a sheet stood, the view with
/// the most of its frames late first.
List<ViewFrames> framesBy(Iterable<KeptStretch> stretches) {
  final groups = <(int, ScrolledView, SheetOver?), List<KeptStretch>>{};
  for (final kept in stretches) {
    final key = (kept.device, kept.stretch.view, kept.stretch.sheet);
    (groups[key] ??= []).add(kept);
  }
  int sum(List<KeptStretch> each, int Function(ScrollStretch) of) =>
      each.fold(0, (all, kept) => all + of(kept.stretch));
  CallSpread? spread(
    List<KeptStretch> each,
    double? Function(ScrollStretch) of,
  ) => spreadOf([for (final kept in each) ?of(kept.stretch)]);
  double share(ViewFrames each) => each.late / each.frames;
  return [
    for (final MapEntry(key: (device, view, sheet), value: each)
        in groups.entries)
      (
        device: device,
        model: each.last.model,
        system: each.last.system,
        view: view,
        sheet: sheet,
        stretches: each.length,
        frames: sum(each, (stretch) => stretch.frames),
        late: sum(each, (stretch) => stretch.late),
        frame: spread(each, (stretch) => stretch.longestFrameMs),
        build: spread(each, (stretch) => stretch.longestBuildMs),
        raster: spread(each, (stretch) => stretch.longestRasterMs),
      ),
  ]..sort(
    (a, b) => a.device != b.device
        ? a.device.compareTo(b.device)
        : share(b).compareTo(share(a)),
  );
}
