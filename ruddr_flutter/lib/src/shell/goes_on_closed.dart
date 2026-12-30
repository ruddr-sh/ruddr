import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart' show actsProvider;
import '../backend/backend.dart';
import '../model/chat.dart' show ChatId;
import '../widgets/held_here.dart';
import 'changes_state.dart';
import 'clock_icon.dart';
import 'draft_sync.dart';
import 'pause_all.dart';
import 'reopen.dart';
import 'system_hours.dart';
import 'time.dart' show clockProvider;
import 'window_frame.dart';
import 'window_place.dart' show keptFileHere, writeWhole;

/// Windows' or Linux's own notification that says, the first time you close
/// the window, that Ruddr goes on by the clock (platform.md, *With its window
/// closed*; design page 129).
abstract interface class ClosedNote {
  /// What it says over its line, which each system has its own of.
  static const title = 'Ruddr still calls you';

  /// Shows it, with Quit Ruddr.
  Future<void> showClosed();

  /// Takes it down, if it's still there.
  Future<void> takeClosedDown();

  /// Says, in one of its own, that [version] didn't start while the window was
  /// closed, and that this one goes on ([NotStarted]; A665).
  Future<void> showNotStarted(String? version);

  /// Takes that one down, as Ruddr tries a new version again.
  Future<void> takeNotStartedDown();

  /// What you pick on either: Quit Ruddr, or a click on it, which opens Ruddr.
  Stream<ClockPick> get closedPicked;
}

/// The notification, which `main` sets on Windows and on Linux.
final closedNoteProvider = Provider<ClosedNote?>((ref) => null);

/// The file this device keeps in that the notification was shown, once.
class ClosedToldFile {
  ClosedToldFile(this.file);

  final File file;

  /// `closed.json` where the app keeps its files on this device. None without
  /// a folder for it.
  static ClosedToldFile? here() => switch (keptFileHere('closed.json')) {
    final file? => ClosedToldFile(file),
    null => null,
  };

  /// Whether it was shown here.
  Future<bool> read() async {
    try {
      final kept = jsonDecode(await file.readAsString());
      return kept is Map && kept['told'] == true;
    } on FileSystemException {
      return false;
    } on FormatException {
      return false;
    }
  }

  /// Keeps that it was, whole or not at all ([writeWhole]).
  Future<void> write() => writeWhole(file, jsonEncode({'told': true}));
}

/// Where this device keeps it, which `main` sets on a desktop.
final closedToldFileProvider = Provider<ClosedToldFile?>((ref) => null);

/// How long the window stands closed before Ruddr takes a new version by
/// itself, so that one you open again at once is as you left it.
const renewsAfter = Duration(minutes: 1);

/// Ruddr with its window closed, over [child] (platform.md, *With its window
/// closed*; A546): ✕ closes the window and Ruddr goes on calling you, with its
/// icon by the clock, once this device has reached a server of Ruddr's and
/// where the desktop shows such icons. Anywhere else, ✕ ends it. In the demo,
/// which nothing calls from, none of this stands, and ✕ ends it too.
class GoesOnClosed extends HookConsumerWidget {
  const GoesOnClosed({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(windowFrameProvider);
    final icon = ref.watch(clockIconProvider);
    useEffect(() {
      if (frame == null || icon == null) return null;
      return _Closed(ref, frame, icon).dispose;
    }, [frame, icon]);
    return child;
  }
}

/// The window as it closes and opens again. It hears what it goes by as it
/// changes, never from a build: a closed window draws none.
class _Closed {
  _Closed(this._ref, this._frame, this._icon)
    : _note = _ref.read(closedNoteProvider) {
    _icon.shows.addListener(_showed);
    _frame.closed.addListener(_moved);
    _heard = [
      _ref.listenManual(changesProvider, (_, _) => _tell()).close,
      _ref.listenManual(chatsProvider, (_, _) => _read()).close,
      _ref.listenManual(pauseAllToldProvider, (_, _) => _read()).close,
      _ref.listenManual(pauseAllAsksProvider, (_, _) => _read()).close,
      // Each new version by its name, so that one after another is heard too.
      // It's what [_renewLater] asks: a state worked out from the same build may
      // still hold what it was as this is told.
      _ref.listenManual(nextBuildProvider, (_, _) => _renewLater()).close,
      _icon.picked.listen(_does).cancel,
      ?_note?.closedPicked.listen(_does).cancel,
    ];
    _tell();
    // One started closed is so already.
    if (_frame.closed.value) {
      _startedClosed = true;
      _moved();
    }
  }

  final WidgetRef _ref;
  final WindowFrame _frame;
  final ClockIcon _icon;
  final ClosedNote? _note;
  late final List<void Function()> _heard;

  var _gone = false;

  /// Whether it started closed, in the place of one that waited by the clock,
  /// and hasn't been opened since.
  var _startedClosed = false;

  /// What the menu's second row reads; null while the icon isn't there.
  String? _reads;

  /// Until Ruddr takes the new version it found.
  Timer? _renewing;

  void dispose() {
    _gone = true;
    _renewing?.cancel();
    _icon.shows.removeListener(_showed);
    _frame.closed.removeListener(_moved);
    for (final stop in _heard) {
      stop();
    }
    // What stands in its place, the demo, isn't gone on from.
    _frame.goesOn = false;
  }

  void _tell() => _frame.goesOn =
      _icon.shows.value && !_ref.read(changesProvider).awaitsServer;

  /// The desktop shows icons, or no more, as where a locked screen puts its
  /// bar away: one closed with no icon out has it as they show again.
  void _showed() {
    _tell();
    if (_icon.shows.value && _frame.closed.value && _reads == null) {
      unawaited(_wait());
    }
  }

  void _moved() {
    if (_frame.closed.value) {
      unawaited(_wait());
      _renewLater();
    } else {
      _startedClosed = false;
      _renewing?.cancel();
      _reads = null;
      unawaited(_icon.take());
      unawaited(_note?.takeClosedDown());
    }
  }

  /// Waits by the clock, which it says the first time on this device. A
  /// desktop that takes no icon after all ends it, so that nothing runs
  /// unseen; but one that started closed waits for the icons to show, as its
  /// screen may be locked, and it calls you meanwhile.
  Future<void> _wait() async {
    if (!await _icon.put(pause: _reads = _pauseRow)) {
      _reads = null;
      if (_gone || !_frame.closed.value || _startedClosed) return;
      _frame.quit();
      return;
    }
    final file = _gone ? null : _ref.read(closedToldFileProvider);
    if (_note == null || file == null || await file.read()) return;
    if (_gone || !_frame.closed.value) return;
    await _note.showClosed();
    await file.write();
  }

  /// The menu's second row: what a pull would do, or how far the last is, in
  /// the status bar's words.
  String get _pauseRow {
    final all = _ref.read(pauseAllProvider);
    return switch (all.step) {
      PauseAllStep.none => 'Pause all',
      PauseAllStep.paused => 'Resume all',
      PauseAllStep.pausing || PauseAllStep.resuming => pauseAllWords(
        all,
        _ref.read(clockProvider).now(),
        SystemHours.now,
      )!,
    };
  }

  void _read() {
    if (_reads == null) return;
    final row = _pauseRow;
    if (row == _reads) return;
    unawaited(_icon.put(pause: _reads = row));
  }

  void _does(ClockPick pick) {
    switch (pick) {
      case ClockPick.open:
        unawaited(_frame.bringForward());
      case ClockPick.quit:
        unawaited(_note?.takeClosedDown());
        unawaited(_icon.take());
        _frame.quit();
      case ClockPick.pause:
        final all = _ref.read(pauseAllProvider);
        if (all.step == PauseAllStep.paused) {
          unawaited(_resume([for (final chat in all.held) chat.id]));
          return;
        }
        // Pause all is hard to pull by accident (shell.md, *A handbrake, not a
        // button*): its sheet asks, in the window.
        unawaited(_frame.bringForward());
        _ref.read(pauseAllShownProvider.notifier).show();
    }
  }

  /// Resume all, of the chats [held]: its window stays closed, unless it
  /// didn't go, which the window's toast says, so it opens for you to read it
  /// (A685).
  Future<void> _resume(List<ChatId> held) async {
    final taken = await _ref
        .read(pauseAllAsksProvider.notifier)
        .resumeAll(held);
    if (!taken && !_gone && _frame.closed.value) await _frame.bringForward();
  }

  void _renewLater() {
    _renewing?.cancel();
    if (!_frame.closed.value || _ref.read(nextBuildProvider) == null) return;
    _renewing = Timer(renewsAfter, _renew);
  }

  /// Takes the new version, which comes back closed: never while this window
  /// alone holds something you began, or did, which waits for your Reopen, or
  /// for when it no longer does.
  Future<void> _renew() async {
    final build = _ref.read(nextBuildProvider);
    final reopener = _ref.read(reopenProvider.notifier);
    if (build == null || !reopener.takes(build)) return;
    if (HeldHere.any ||
        _ref.read(draftSyncProvider).holdsYours ||
        _ref.read(actsProvider).any((act) => !act.answered)) {
      return _renewLater();
    }
    await reopener.reopen(closed: true);
  }
}
