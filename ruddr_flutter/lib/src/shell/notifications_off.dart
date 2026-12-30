import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart' show Chat, ChatId;
import '../model/notifying_device.dart';
import '../model/phone_platform.dart';
import '../phone/push.dart' show pushProvider;
import 'calls.dart' show appInSightProvider;
import 'news.dart' show calledBetween;
import 'system_notifications.dart' show systemNotificationsProvider;
import 'system_settings.dart';
import 'time.dart' show clockProvider;
import 'window_frame.dart' show windowFrameProvider;
import 'window_place.dart' show KeptWhole, keptFileHere, writeWhole;

// A device whose notifications are off (A599): Machine has a row while they
// are, and the foot says it once, as you open Ruddr after something called
// you there and the device couldn't show it. Each has Open Settings.

/// What this device tells of its own notifications: the phone's push, or the
/// computer's notifications; none where neither does, as on Linux, and none
/// in the demo, which nothing calls from.
final notifyingDeviceProvider = Provider<NotifyingDevice?>(
  (ref) =>
      ref.watch(pushProvider) ??
      switch (ref.watch(systemNotificationsProvider)) {
        final NotifyingDevice device => device,
        _ => null,
      },
);

/// What Ruddr calls the device it runs on: this phone, this Mac or this PC.
String get thisDevice => switch (defaultTargetPlatform) {
  final platform when isPhone(platform) => 'this phone',
  TargetPlatform.macOS => 'this Mac',
  _ => 'this PC',
};

/// The words of Machine's row, and of the foot's line.
String get notificationsOffWords => 'Notifications are off on $thisDevice';
const calledWhileOffWords = 'Notifications are off: what waited is here';

/// What both offer.
const openSettingsWords = 'Open Settings';

/// Where the foot's line stands: not said yet, said and still there, or
/// closed by you, which it stays until they're on.
enum OffLine { unsaid, said, closed }

/// What this device keeps of it, through a restart: how the foot's [line]
/// stands, and since when Ruddr is [away], none while you're in front.
@immutable
class OffKept {
  const OffKept({this.line = OffLine.unsaid, this.away});

  final OffLine line;
  final DateTime? away;
}

/// The file this device keeps [OffKept] in, beside the window's other files
/// ([keptFileHere]).
class OffKeptFile with KeptWhole<OffKept> {
  OffKeptFile(this.file);

  final File file;

  /// `notifications_off.json` where the app keeps its files on this device.
  /// None without a folder for it.
  static OffKeptFile? here() =>
      switch (keptFileHere('notifications_off.json')) {
        final file? => OffKeptFile(file),
        null => null,
      };

  /// What's kept; nothing said while nothing is, or it can't be read as it.
  @override
  Future<OffKept> read() async {
    try {
      if (jsonDecode(await file.readAsString())
          case final Map<String, Object?> kept) {
        return OffKept(
          line: OffLine.values.asNameMap()[kept['line']] ?? OffLine.unsaid,
          away: switch (kept['away']) {
            final String at => DateTime.tryParse(at),
            _ => null,
          },
        );
      }
    } on FileSystemException {
      // None kept yet.
    } on FormatException {
      // Not what was kept.
    }
    return const OffKept();
  }

  @override
  Future<void> write(OffKept value) => writeWhole(
    file,
    jsonEncode({
      'line': value.line.name,
      'away': ?value.away?.toUtc().toIso8601String(),
    }),
  );
}

/// Where this device keeps it, which `main` sets; none in the demo, and in
/// tests, unless one gives it.
final offKeptFileProvider = Provider<OffKeptFile?>((ref) => null);

/// What it had kept as Ruddr started.
final offKeptAtStartProvider = Provider<OffKept>((ref) => const OffKept());

/// Whether this device's notifications are [off], as its row in Machine
/// says, and whether the foot's line has [said] so.
typedef NotificationsOffState = ({bool off, bool said});

/// Whether this device's notifications are off, and what Ruddr says of it.
final notificationsOffProvider =
    NotifierProvider<NotificationsOff, NotificationsOffState>(
      NotificationsOff.new,
    );

/// Whether Home's foot on a phone says that something called you with them
/// off. On a computer the window's start line does, wherever you are in it,
/// as it says what's wrong (StartLine, startup.dart).
final phoneCalledWhileOffProvider = Provider<bool>(
  (ref) =>
      ref.watch(windowFrameProvider) == null &&
      ref.watch(notificationsOffProvider.select((now) => now.said)),
);

/// Reads whether the device notifies as Ruddr starts and each time you come
/// to it, so that turning them on needs nothing pressed here, and says so on
/// the foot once something called you while you were away from Ruddr
/// ([calledBetween]) with them off. The line stands until you close it, or
/// they're on; closed, it comes again only once they were on and went off.
class NotificationsOff extends Notifier<NotificationsOffState> {
  late OffKept _kept;

  /// Whether the device notifies, as last read; null while it doesn't say.
  bool? _notifies;

  /// How many times it was asked.
  var _reading = 0;

  /// From when to when you were away from Ruddr, the last time; no end
  /// while you are, and no start where none is known, as at its first run.
  DateTime? _from;
  DateTime? _to;

  /// When you had last seen each chat by [_to], on any device, as far as the
  /// server told. What you see from then on moves none of it: it waited for
  /// you all the same, as the chat that shows as you come.
  final _seen = <ChatId, DateTime>{};

  /// Whether the server told of the chats since you came: until it does,
  /// what called you with them off may not be here, so that leaving before
  /// it does goes on with the same time away.
  var _told = false;

  @override
  NotificationsOffState build() {
    _kept = ref.read(offKeptAtStartProvider);
    _from = _kept.away;
    ref
      ..listen(notifyingDeviceProvider, (_, _) => unawaited(readAgain()))
      ..listen(appInSightProvider, (_, inSight) {
        inSight ? _came() : _left();
      })
      ..listen(chatsProvider, (_, chats) {
        // As the phone kept them, they tell nothing of what called since
        // (A674).
        if (chats is! AsyncData ||
            !ref.read(serverToldProvider(KeptList.chats))) {
          return;
        }
        _told = true;
        _noteSeen();
        _weigh();
      })
      ..listen(decisionsProvider, (_, _) => _weigh());
    // What it reads at once changes no state before this returns. Started
    // behind, as a new version that takes a closed window's place, it goes
    // on with the time away the last one kept.
    if (ref.read(appInSightProvider)) {
      scheduleMicrotask(_came);
    } else {
      scheduleMicrotask(() => _left(since: _from));
    }
    return (off: false, said: false);
  }

  DateTime get _now => ref.read(clockProvider).now();

  void _came() {
    if (!ref.mounted) return;
    _to = _now;
    _told = false;
    _noteSeen();
    _keep(OffKept(line: _kept.line));
    unawaited(readAgain());
  }

  void _noteSeen() {
    final to = _to;
    if (to == null) return;
    for (final chat in ref.read(chatsProvider).value ?? const <Chat>[]) {
      if (chat.seenAt case final at? when !at.isAfter(to)) _seen[chat.id] = at;
    }
  }

  void _left({DateTime? since}) {
    if (!ref.mounted) return;
    final from =
        since ??
        switch (_from) {
          final from? when !_told && _notifies == false => from,
          _ => _now,
        };
    _from = from;
    _to = null;
    _keep(OffKept(line: _kept.line, away: from));
  }

  /// Reads whether the device notifies now, as once it asked you: the last
  /// reading asked for stands.
  Future<void> readAgain() async {
    if (!ref.mounted) return;
    final reading = ++_reading;
    final notifies = await ref.read(notifyingDeviceProvider)?.notifies();
    if (!ref.mounted || reading != _reading) return;
    _notifies = notifies;
    if (notifies == true && _kept.line != OffLine.unsaid) {
      _keep(OffKept(away: _kept.away));
    }
    _weigh();
  }

  /// Says it on the foot where something called you while you were away and
  /// it isn't said yet, then tells what stands.
  void _weigh() {
    if (!ref.mounted) return;
    final off = _notifies == false;
    if (off && _kept.line == OffLine.unsaid) {
      if ((_from, _to, ref.read(chatsProvider).value) case (
        final from?,
        final to?,
        final chats?,
      )) {
        if (calledBetween(
          from,
          to,
          chats,
          ref.read(decisionsProvider).value,
          seenOf: (chat) => _seen[chat.id],
        )) {
          _keep(OffKept(line: OffLine.said, away: _kept.away));
        }
      }
    }
    state = (off: off, said: off && _kept.line == OffLine.said);
  }

  void _keep(OffKept kept) {
    if (kept.line == _kept.line && kept.away == _kept.away) return;
    _kept = kept;
    ref.read(offKeptFileProvider)?.keep(kept);
  }

  /// Takes the foot's line away, until they were on and go off again.
  void close() {
    _keep(OffKept(line: OffLine.closed, away: _kept.away));
    _weigh();
  }

  /// What Open Settings does: the device asks you again where it still
  /// does, else Ruddr's page of them opens in its settings, and coming back
  /// reads them again.
  Future<void> open() async {
    if (await ref.read(notifyingDeviceProvider)?.askAgain() ?? false) {
      return readAgain();
    }
    if (!ref.mounted) return;
    await ref.read(openSettingsProvider)(SettingsPart.notifications);
  }
}
