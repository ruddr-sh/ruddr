import 'package:flutter/foundation.dart';

/// A chat's map, as the server keeps it (S119; scroll.md, *Build notes*):
/// its history in stretches of about a page, the oldest first, each with
/// what the thread draws of it, and where each of its days starts. The
/// thread's scrollbar measures the whole chat by it before the history is
/// read (A105), and the label beside its thumb tells the time you'd land on
/// with it (A107).
@immutable
class ChatMap {
  const ChatMap({this.stretches = const [], this.days = const []});

  /// The oldest first; the last the newest.
  final List<MapStretch> stretches;

  /// Where each day starts, the oldest first.
  final List<MapDay> days;

  /// This map with what changed from stretch [first] on: those stretches,
  /// and the days that start in them, in place of its own.
  ChatMap changedFrom(int first, ChatMap change) => ChatMap(
    stretches: List.unmodifiable([
      ...stretches.take(first),
      ...change.stretches,
    ]),
    days: List.unmodifiable([
      for (final day in days)
        if (day.stretch < first) day,
      ...change.days,
    ]),
  );

  @override
  bool operator ==(Object other) =>
      other is ChatMap &&
      listEquals(other.stretches, stretches) &&
      listEquals(other.days, days);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(stretches), Object.hashAll(days));
}

/// A stretch of a chat's history, about a page (S119): the page that holds
/// it, when it ran, and what the thread draws of it: its bubbles, its
/// folded runs and its lines that stand alone.
@immutable
class MapStretch {
  const MapStretch({
    this.cursor,
    required this.from,
    required this.to,
    this.messages = 0,
    this.runs = 0,
    this.lines = 0,
  });

  /// The cursor of the page that holds it, as `chat.page` takes it
  /// (SPEC §12.1), for the thread to open there; null for the newest.
  final String? cursor;

  /// Its oldest item's time, and its newest's.
  final DateTime from;
  final DateTime to;

  final int messages;
  final int runs;
  final int lines;

  @override
  bool operator ==(Object other) =>
      other is MapStretch &&
      other.cursor == cursor &&
      other.from == from &&
      other.to == to &&
      other.messages == messages &&
      other.runs == runs &&
      other.lines == lines;

  @override
  int get hashCode => Object.hash(cursor, from, to, messages, runs, lines);
}

/// Where a day of a chat starts (S119): the day, by the server's clock, the
/// stretch it starts in, and its first item the thread draws, and when.
@immutable
class MapDay {
  const MapDay({
    required this.day,
    required this.stretch,
    required this.itemId,
    required this.at,
  });

  /// As 2026-11-16.
  final String day;
  final int stretch;
  final String itemId;
  final DateTime at;

  /// Its date, with no time of day.
  DateTime get date => DateTime.parse(day);

  @override
  bool operator ==(Object other) =>
      other is MapDay &&
      other.day == day &&
      other.stretch == stretch &&
      other.itemId == itemId &&
      other.at == at;

  @override
  int get hashCode => Object.hash(day, stretch, itemId, at);
}

/// What changed in a chat's map, as its stream brings it (S119): its
/// stretches from [first] on, and the days that start in them.
@immutable
class ChatMapChange {
  const ChatMapChange({required this.first, required this.map});

  final int first;
  final ChatMap map;
}
