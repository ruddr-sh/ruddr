import 'dart:async';
import 'dart:io';

import '../said_duration.dart';
import '../server_clock.dart';
import 'disk_writes.dart';
import 'mac_reader.dart';

/// A machine's boot: an id that tells one boot from another, and how long
/// the machine has been up since it.
typedef Boot = ({String id, Duration uptime});

/// The late start after a boot (S278; platform.md, The app sets up its own
/// server, *A late start*; the owner, n7: "delay the start of the WSL/ruddr
/// server upon login by 3-5 minutes to allow the machine to initialize
/// properly").
///
/// On a Mac and on Linux, the server answers at once, but its reach for hc
/// waits on its first start since a boot until the machine has been up
/// [wait], or until an app connects, since opening the app asks for it
/// ([appConnected]): hc's core, started when none answers, then the
/// gateway's connection to it, and with it all that follows hc's first
/// snapshot, the pauses' resumes, the agents' resume and the relaunches
/// ([reachHc]). A core you start yourself meanwhile, as Herdr starts one,
/// waits too. A later start in that boot never waits, a crash's or an
/// install's: each start keeps its boot in [record]. A development run
/// never waits, nor a server in WSL, where Windows' sign-in start waited
/// already ([waits]), nor one whose boot it can't read.
///
/// That one record tells the machine's restart from the server's own too
/// (S700; startup.md, The agents after a restart), in WSL as elsewhere,
/// where the boot is WSL's: [restartedAt] is when the machine restarted,
/// from the server's first start since until what goes by it is done
/// ([restartOver]), however often the server starts meanwhile, as after a
/// crash. The first start that keeps a boot tells of no restart, nor does a
/// development run's, which reads none.
///
/// The wait is the machine's time up as the server starts, then its time
/// awake: a machine that sleeps in its first minutes waits the rest once it
/// wakes, or until an app connects.
final class LateStart {
  LateStart({
    required this.waits,
    required this.boot,
    required this.record,
    this.wait = defaultWait,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// The late start of a server [installed] or not, in WSL or not, which
  /// keeps its boots in [dataFolder]: this machine's [boot], read as its OS
  /// gives it unless another is given ([bootOf]), and none for a
  /// development run.
  factory LateStart.of({
    required bool installed,
    required bool onWsl,
    required String dataFolder,
    Future<Boot?> Function() boot = bootOf,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) => LateStart(
    waits: installed && !onWsl,
    boot: installed ? boot : () async => null,
    record: '$dataFolder/boot',
    timer: timer,
    log: log,
  );

  /// How long a machine has been up before the work after its boot starts:
  /// 3 minutes.
  static const defaultWait = Duration(minutes: 3);

  /// Whether its server's work may wait at all: an installed server's
  /// outside WSL.
  final bool waits;

  /// The machine's boot, as it's read at the server's start.
  final Future<Boot?> Function() boot;

  /// The file that keeps the boot of the server's last start, and, on a
  /// line of its own until it's over, when the machine restarted into it
  /// ([restartedAt]).
  final String record;
  final Duration wait;
  final DateTime Function() _now;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;
  final _ready = Completer<void>();
  Timer? _waiting;
  Boot? _boot;
  DateTime? _restartedAt;

  /// When the machine restarted, in UTC, until what goes by it is done
  /// ([restartOver]; S700): null before [begin], and with no restart since.
  DateTime? get restartedAt => _restartedAt;

  /// When the machine booted, in UTC, for as long as this server runs: null
  /// before [begin], and where its boot isn't read.
  DateTime? get bootedAt => _bootedAt;
  DateTime? _bootedAt;

  /// Whether the server may reach for hc.
  bool get isReady => _ready.isCompleted;

  /// Once the server may reach for hc.
  Future<void> get ready => _ready.future;

  /// Decides, at the server's start, whether its work waits, and for how
  /// long: the rest of [wait] on its first start since a boot. Reads
  /// whether the machine restarted since its last start ([restartedAt]).
  Future<void> begin() async {
    final Boot? now;
    try {
      now = await boot();
    } on Object catch (error) {
      _log("the machine's boot couldn't be read, so nothing waits: $error");
      return _go(null);
    }
    if (now == null) return _go(null);
    _boot = now;
    final bootedAt = _bootedAt = _now().subtract(now.uptime).toUtc();
    final last = await _lastStart();
    final again = last?.boot == now.id;
    _restartedAt = switch (last) {
      null => null,
      _ when again => last.restartedAt,
      _ => bootedAt,
    };
    // Kept whatever comes, so that a crash's start in this boot never waits.
    await _keep(now.id);
    if (!waits || isReady || again) return _go(null);
    final left = wait - now.uptime;
    if (left <= Duration.zero) return _go(null);
    _log(
      'the machine has been up ${saidDuration(now.uptime)} since its boot: hc and '
      'the agents\' resume wait ${saidDuration(left)} more, or for an app',
    );
    _waiting = _timer(
      left,
      () => _go('the machine has been up ${saidDuration(wait)}'),
    );
  }

  /// An app connected: the server reaches for hc at once.
  void appConnected() => _go('an app connected');

  /// Decides whether the server's reach for hc waits ([begin]), then
  /// reaches: [startCore], hc's core when none answers, then [connect],
  /// the gateway's connection, whose first try then finds the core it
  /// started. At once, awaited, when nothing waits; else once the wait
  /// ends, not awaited.
  ///
  /// The log says when hc is asked, and when that first try [answered]
  /// (S723): what the services read before it is the rest of a start's
  /// wait, so the two tell one from the other.
  Future<void> reachHc({
    required Future<void> Function() startCore,
    required void Function() connect,
    Future<bool> Function()? answered,
  }) async {
    await begin();
    Future<void> reach() async {
      _log('asking hc for its terminals');
      final asked = Stopwatch()..start();
      await startCore();
      connect();
      unawaited(
        answered?.call().then((didAnswer) {
          if (didAnswer) _log('hc answered in ${asked.elapsedMilliseconds} ms');
        }),
      );
    }

    if (isReady) return reach();
    unawaited(ready.then((_) => reach()));
  }

  void _go(String? why) {
    if (isReady) return;
    // One nothing waited for yet, as its services still start, starts
    // nothing: [reachHc] says when hc is asked.
    if (why != null && _waiting != null) {
      _log('$why: hc and the agents\' resume start now');
    }
    _waiting?.cancel();
    _ready.complete();
  }

  /// What goes by the machine's restart is done: no later start in this
  /// boot tells of it ([restartedAt]). Done once that's kept.
  Future<void> restartOver() async {
    final boot = _boot;
    if (boot == null || _restartedAt == null) return;
    _restartedAt = null;
    await _keep(boot.id);
  }

  /// Drops the record, for a server that leaves with its app (A554): it goes
  /// by no restart that comes before Ruddr is put in again, whose first start
  /// keeps a boot anew. What Pause all holds then stays held.
  Future<void> forget() async {
    _boot = null;
    _restartedAt = null;
    final kept = File(record);
    if (await kept.exists()) await kept.delete();
  }

  /// The boot the server last started in, and when the machine restarted
  /// into it, while that isn't over; null for none kept.
  Future<({String boot, DateTime? restartedAt})?> _lastStart() async {
    try {
      final [boot, ...rest] = (await File(
        record,
      ).readAsString()).trim().split('\n');
      if (boot.isEmpty) return null;
      return (
        boot: boot.trim(),
        restartedAt: DateTime.tryParse(rest.firstOrNull?.trim() ?? ''),
      );
    } on FileSystemException {
      return null;
    }
  }

  /// Keeps [boot] as the boot of this start, with [restartedAt], whole or
  /// not at all.
  Future<void> _keep(String boot) async {
    final part = File('$record.part');
    try {
      await part.writeAsString(
        [boot, ?_restartedAt?.toIso8601String(), ''].join('\n'),
        flush: true,
      );
      await part.rename(record);
    } on FileSystemException catch (error) {
      DiskWrites.heard(error);
      _log("this start's boot couldn't be kept: ${error.message}");
    }
  }
}

/// This machine's boot, as its OS gives it: Linux's ([linuxBoot]) or
/// macOS's ([macBoot]); none elsewhere.
Future<Boot?> bootOf() async {
  if (Platform.isLinux) return linuxBoot();
  if (Platform.isMacOS) return macBoot();
  return null;
}

/// Linux's boot: its id, `/proc/sys/kernel/random/boot_id`, new at each
/// boot, and its uptime, `/proc/uptime`'s first number, from [proc].
Future<Boot> linuxBoot({String proc = '/proc'}) async {
  final id = await File('$proc/sys/kernel/random/boot_id').readAsString();
  final uptime = await File('$proc/uptime').readAsString();
  final seconds = double.parse(uptime.trim().split(RegExp(r'\s+')).first);
  return (
    id: id.trim(),
    uptime: Duration(milliseconds: (seconds * 1000).round()),
  );
}

/// macOS's boot: its id, `kern.bootsessionuuid`, new at each boot, which a
/// step of the clock leaves as it is; and the time since the second it
/// booted, `kern.boottime`, by [now]. Null where the Mac gives either none.
Boot? macBoot({MacReader? reader, DateTime Function()? now}) {
  final mac = reader ?? MacReader();
  final session = mac.bootSession();
  final seconds = mac.bootSeconds();
  if (session == null || seconds == null) return null;
  final booted = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  return (id: session, uptime: (now ?? serverNow)().difference(booted));
}
