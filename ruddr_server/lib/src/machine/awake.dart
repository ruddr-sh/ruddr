import 'dart:async';
import 'dart:convert';

import '../generated/protocol.dart';
import '../refusals.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import 'app_holder.dart';
import 'awake_holder.dart';
import 'this_machine.dart' show MachineException, ThisMachine;

/// What one agent holds the computer awake by, as the server knows it now
/// (S892; machine.md, *Awake while your agents work*): whether it [works], in
/// a turn, with a command left running, a message on its way or what Ruddr
/// runs for it; since when it [waits] for you; and when it goes on by itself
/// ([resumes]). One that's [paused] holds by none of them.
typedef AwakeFacts = ({
  bool works,
  DateTime? waits,
  DateTime? resumes,
  bool paused,
});

/// Whether this computer is to be kept awake, and why (S892; machine.md,
/// *Awake while your agents work*): one place that knows, for every device.
///
/// It's worked out of [facts], what the server knows of each chat's agent as
/// it is, each time something of it moved ([moved]), and asked for by no
/// poll. An agent holds by the first of these that fits:
///
/// - it's at work;
/// - it waits for you, for [longest] at most from when it began to;
/// - it goes on by itself within [longest].
///
/// One whose hold ended keeps it for [gap], so a team between two messages
/// lets go of nothing, and a figure that comes back tells once; a paused one
/// holds nothing at once. A start holds for [gap] too, as what it left at
/// work comes back.
///
/// Its [pick] is yours, kept in [settingsFile] as `awake`: while an agent
/// works or waits for you, where it starts; always; or never. [holder] keeps
/// the computer awake as its system has it, and [now] is what each device is
/// told of it all ([tell]).
///
/// It says when the computer goes to sleep ([goesToSleep]), to each app that
/// watches, by [sleeps], and to each phone, by [push], in what little time the
/// system gives; and that it woke, by [woke], as its system says so
/// ([wokeUp]), or by what the server itself sees of it ([Sleeps]).
final class Awake {
  Awake({
    required this.facts,
    required this.holder,
    required this.tell,
    this.sleeps,
    this.woke,
    this.push,
    this._pick = AwakePick.working,
    this.settingsFile,
    Sleeps? sleepsOf,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() then)? timer,
    Timer Function(Duration after, void Function() then)? wait,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timerAt = timer ?? serverTimer,
       _wait = wait ?? Timer.new,
       _log = log ?? ((_) {}) {
    _started = _awakeSince = _now().toUtc();
    _changes = holder.changes.listen((_) => _tellNow());
    _slept = (sleepsOf ?? Sleeps.here).slept.listen((slept) {
      // One its system told the end of already only passed the times of [look].
      _sleepsAt == null && _awakeSince.isAfter(slept.from)
          ? look()
          : _wokeAt(slept.to);
    });
    // Told to nobody yet: a device that comes reads [now] itself.
    _look();
    _told = _said;
  }

  /// Each chat's agent that may hold the computer, by its chat, as the server
  /// knows it now.
  final Map<int, AwakeFacts> Function() facts;

  /// What keeps the computer awake here.
  final AwakeHolder holder;

  /// Tells every device [now], as it changed.
  final void Function() tell;

  /// Tells every app that watches that the computer goes to sleep at the time
  /// given, and that it's awake again.
  final void Function(DateTime at)? sleeps;
  final void Function()? woke;

  /// Tells every phone so by a push, whether or not its app watches.
  final Future<void> Function(DateTime at)? push;

  /// The settings file your pick is kept in; none where it's kept nowhere, as
  /// in a test.
  final String? settingsFile;

  final DateTime Function() _now;

  /// A timer of a time to come, gone past in a sleep or not ([serverTimer]).
  final Timer Function(Duration after, void Function() then) _timerAt;

  /// A wait of the server's own running time.
  final Timer Function(Duration after, void Function() then) _wait;
  final void Function(String message) _log;

  /// How long an agent holds the computer that waits for you, or for its own
  /// time to go on.
  static const longest = Duration(hours: 12);

  /// How long a hold outlives what it was taken for.
  static const gap = Duration(minutes: 2);

  /// The most a computer that goes to sleep waits for its word to leave.
  static const wordWait = Duration(seconds: 2);

  /// How long after its word the computer counts as awake where nothing says
  /// that it woke, of the server's own running time: a system that calls a
  /// sleep off, or an app that fell. Some sleeps leave WSL running a while.
  static const wakesWithin = Duration(seconds: 60);

  /// How long what moved waits for what moves with it.
  static const _together = Duration(milliseconds: 250);

  AwakePick _pick;
  late final DateTime _started;
  late DateTime _awakeSince;
  DateTime? _sleepsAt;
  String? _told;

  /// What each agent holds by, and since when no more; those that hold
  /// nothing aren't here.
  final _holds = <int, ({_By by, DateTime? resumes, DateTime? ended})>{};

  late final StreamSubscription<void> _changes;
  late final StreamSubscription<Slept> _slept;
  Timer? _looks;
  Timer? _next;
  Timer? _wakes;
  var _closed = false;

  /// Your pick for this computer.
  AwakePick get pick => _pick;

  /// Whether it's to be held awake, by the pick and the work.
  bool get wanted => switch (_pick) {
    AwakePick.always => true,
    AwakePick.never => false,
    AwakePick.working || AwakePick.unknown =>
      _holds.isNotEmpty || _now().isBefore(_started.add(gap)),
  };

  /// What every device is told of it.
  MachineAwake get now {
    int count(_By by) => _holds.values.where((hold) => hold.by == by).length;
    final resumes = [
      for (final hold in _holds.values)
        if (hold.by == _By.resuming) ?hold.resumes,
    ]..sort();
    return MachineAwake(
      pick: _pick,
      wanted: wanted,
      held: holder.held,
      onBattery: holder.onBattery,
      working: count(_By.working),
      waiting: count(_By.waiting),
      resuming: count(_By.resuming),
      resumesAt: resumes.firstOrNull,
      awakeSince: _awakeSince,
    );
  }

  /// Keeps [pick] as yours for this computer.
  ///
  /// Throws [AgentException] `invalid` for one this server doesn't know, and
  /// `unavailable` when the settings file can't keep it, and nothing changes.
  Future<void> setPick(AwakePick pick) async {
    if (pick == AwakePick.unknown) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a computer is kept awake while agents work, always or never',
      );
    }
    if (settingsFile case final file?) {
      try {
        await ThisMachine.writeSetting(
          file,
          ThisMachine.awakeSetting,
          pick == AwakePick.working ? null : pick.name,
        );
      } on MachineException catch (error) {
        throw refusal(
          AgentErrorKind.unavailable,
          'the pick isn\'t kept: $error',
          says: 'That couldn\'t be saved. Try again.',
        );
      }
    }
    _pick = pick;
    look();
  }

  /// What this computer's own app says of its hold, for as long as [says]
  /// goes on ([AppHolder.heldBy]).
  ///
  /// Throws [AgentException] `invalid` where the server itself holds it, or
  /// nothing does.
  Stream<bool> heldBy(Stream<AwakeHeld> says) => switch (holder) {
    final AppHolder holder => holder.heldBy(says),
    _ => throw AgentException(
      kind: AgentErrorKind.invalid,
      message: 'no app holds this computer awake',
    ),
  };

  /// Something of what [facts] tells moved: it's read again, once for all that
  /// moves together.
  void moved() {
    if (_closed || _looks != null) return;
    _looks = _wait(_together, () {
      _looks = null;
      look();
    });
  }

  /// Reads [facts] now, takes the hold or lets it go, and tells it, once it
  /// changed.
  void look() {
    if (_closed) return;
    _look();
    _tellNow();
  }

  void _look() {
    final now = _now().toUtc();
    // When a time alone changes what holds next.
    final times = <DateTime>[_started.add(gap)];
    final all = facts();
    for (final MapEntry(key: chatId, value: facts) in all.entries) {
      if (facts.paused) {
        _holds.remove(chatId);
        continue;
      }
      final waitsTill = facts.waits?.add(longest);
      final holdsFrom = facts.resumes?.subtract(longest);
      final goesOnTill = facts.resumes?.add(gap);
      final by = facts.works
          ? _By.working
          : waitsTill != null && now.isBefore(waitsTill)
          ? _By.waiting
          : holdsFrom != null &&
                !now.isBefore(holdsFrom) &&
                now.isBefore(goesOnTill!)
          ? _By.resuming
          : null;
      if (by != null) {
        _holds[chatId] = (by: by, resumes: facts.resumes, ended: null);
        if (by == _By.waiting) times.add(waitsTill!);
        if (by == _By.resuming) times.add(goesOnTill!);
      } else if (holdsFrom != null) {
        times.add(holdsFrom);
      }
      if (by == null) _ends(chatId, now);
    }
    for (final chatId in _holds.keys.toList()) {
      if (!all.containsKey(chatId)) _ends(chatId, now);
    }
    times.addAll([
      for (final hold in _holds.values)
        if (hold.ended case final ended?) ended.add(gap),
    ]);
    final next = (times..sort()).where((at) => at.isAfter(now)).firstOrNull;
    _next?.cancel();
    _next = next == null ? null : _timerAt(next.difference(now), look);
    holder.want(wanted);
  }

  /// [now], as it's compared.
  String get _said => jsonEncode(now.toJson());

  /// Tells [now], unless it's as it was last told: a team at work moves many
  /// times a second.
  void _tellNow() {
    final said = _said;
    if (said == _told) return;
    _told = said;
    tell();
  }

  /// Agent [chatId]'s hold ended: it stands for [gap] more.
  void _ends(int chatId, DateTime now) {
    final hold = _holds[chatId];
    if (hold == null) return;
    final ended = hold.ended ?? now;
    if (now.isBefore(ended.add(gap))) {
      _holds[chatId] = (by: hold.by, resumes: hold.resumes, ended: ended);
    } else {
      _holds.remove(chatId);
    }
  }

  /// The computer goes to sleep now, as its system says: every app that
  /// watches hears it at once, and every phone by a push. Returns once that's
  /// out, or [wordWait] on. One that says so twice says it once.
  Future<void> goesToSleep() async {
    if (_closed || _sleepsAt != null) return;
    final at = _sleepsAt = _now().toUtc();
    _wakes = _wait(wakesWithin, wokeUp);
    sleeps?.call(at);
    final out = push?.call(at);
    if (out == null) return;
    try {
      await out.timeout(wordWait);
    } on TimeoutException {
      _log('the computer sleeps before each phone was told so');
    } on Object catch (error) {
      _log('a phone couldn\'t be told that the computer sleeps: $error');
    }
  }

  /// The computer woke, or never slept after [goesToSleep].
  void wokeUp() => _wokeAt(_now());

  void _wokeAt(DateTime at) {
    if (_closed) return;
    _wakes?.cancel();
    _wakes = null;
    final slept = _sleepsAt;
    _sleepsAt = null;
    final now = at.toUtc();
    // After its word, though a clock that comes back late says otherwise.
    _awakeSince = slept == null || now.isAfter(slept)
        ? now
        : slept.add(const Duration(milliseconds: 1));
    if (slept != null) woke?.call();
    look();
  }

  /// Lets go, and looks no more.
  Future<void> close() async {
    _closed = true;
    _looks?.cancel();
    _next?.cancel();
    _wakes?.cancel();
    await _changes.cancel();
    await _slept.cancel();
    await holder.close();
  }
}

/// What an agent holds the computer awake by.
enum _By { working, waiting, resuming }
