import 'dart:async';
import 'dart:io';

import '../said_duration.dart';
import '../server_clock.dart';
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
/// The wait is the machine's time up as the server starts, then its time
/// awake: a machine that sleeps in its first minutes waits the rest once it
/// wakes, or until an app connects.
final class LateStart {
  LateStart({
    required this.waits,
    required this.boot,
    required this.record,
    this.wait = defaultWait,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// The late start of a server [installed] or not, in WSL or not, which
  /// keeps its boots in [dataFolder]: this machine's [boot], read as its OS
  /// gives it unless another is given ([bootOf]).
  factory LateStart.of({
    required bool installed,
    required bool onWsl,
    required String dataFolder,
    Future<Boot?> Function() boot = bootOf,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) => LateStart(
    waits: installed && !onWsl,
    boot: boot,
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

  /// The file that keeps the boot of the server's last start.
  final String record;
  final Duration wait;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;
  final _ready = Completer<void>();
  Timer? _waiting;

  /// Whether the server may reach for hc.
  bool get isReady => _ready.isCompleted;

  /// Once the server may reach for hc.
  Future<void> get ready => _ready.future;

  /// Decides, at the server's start, whether its work waits, and for how
  /// long: the rest of [wait] on its first start since a boot.
  Future<void> begin() async {
    if (!waits) return _go(null);
    final Boot? now;
    try {
      now = await boot();
    } on Object catch (error) {
      _log("the machine's boot couldn't be read, so nothing waits: $error");
      return _go(null);
    }
    if (now == null) return _go(null);
    final last = await _lastBoot();
    // Kept whatever comes, so that a crash's start in this boot never waits.
    await _keep(now.id);
    if (isReady || last == now.id) return _go(null);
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

  Future<String?> _lastBoot() async {
    try {
      return (await File(record).readAsString()).trim();
    } on FileSystemException {
      return null;
    }
  }

  /// Keeps [boot] as the boot of this start, whole or not at all.
  Future<void> _keep(String boot) async {
    final part = File('$record.part');
    try {
      await part.writeAsString('$boot\n', flush: true);
      await part.rename(record);
    } on FileSystemException catch (error) {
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
