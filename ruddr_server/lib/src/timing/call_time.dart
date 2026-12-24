import 'call_timing.dart';

/// One call's time and where it went (S629), as the call times keep it
/// ([CallTimes.record]) and its session's log says it ([words]): its waits
/// for each lock by its name, its wait for a long read's turn, its files,
/// its wait for the database's one writer and who held it (L598), its own
/// statements, and how long the event loop was held meanwhile. Names, times and a chat's number
/// alone: nothing else of what the call was given.
///
/// The parts are summed over the call, so ones that overlap, as two reads
/// at once, may add up to more than it took. The loop's hold overlaps them
/// all: a lock's wait goes on while the loop is held, as its holder can't
/// go on either.
final class CallTime {
  const CallTime(
    this.call,
    this.took, {
    this.chat,
    this.locks = const {},
    this.parts = const {},
    this.holds = const {},
    this.loop = Duration.zero,
  });

  /// [call]'s, of chat [chat], when given, which took [took], from its
  /// [timing]; the event loop held for [loop] of it.
  factory CallTime.of(
    String call,
    Duration took,
    CallTiming timing, {
    int? chat,
    Duration loop = Duration.zero,
  }) => CallTime(
    call,
    took,
    chat: chat,
    locks: timing.locks,
    parts: {for (final part in CallPart.values) part: timing.of(part)},
    holds: timing.holds,
    loop: loop,
  );

  /// The call, by its endpoint's name and its own, as `decisions.answer`.
  final String call;

  final Duration took;

  /// The chat's id a call of the chat's endpoint was for (L589), as
  /// `chat.links`; null for any other's.
  final int? chat;

  /// Its wait for each lock, by the lock's name ([Serial.name]).
  final Map<String, Duration> locks;

  final Map<CallPart, Duration> parts;

  /// Who held the database's writer in its waits of 100 ms or more
  /// (WriterTurns), by name: a call's, as `chats.seen`, or the one the server's own
  /// work has, as `threads`.
  final Map<String, WriterHold> holds;

  /// How long the event loop was held as it ran ([LoopWatch.late]).
  final Duration loop;

  /// What [part] took; none for one it never met.
  Duration of(CallPart part) => parts[part] ?? Duration.zero;

  /// What no part took, as hc's typing, git, or an agent's program; none
  /// where parts that overlap add up to more.
  Duration get rest {
    final left = [
      ...locks.values,
      ...parts.values,
    ].fold(took, (left, part) => left - part);
    return left.isNegative ? Duration.zero : left;
  }

  /// What a part must take to be told: a shorter one says nothing of a slow
  /// call, and leaves a quick one's line as short as it was.
  static const told = Duration(milliseconds: 1);

  /// As its line holds it, but its time: `{"call":"units.done","ms":5012.3,
  /// "locks":{"units":380.2},"writer":312.1,"database":3.4,
  /// "holds":{"chats.seen":{"ms":311.8,"loop":290.4}},"loop":4602.8}`, each
  /// part of [told] or more.
  Map<String, Object?> toJson() => {
    'call': call,
    'chat': ?chat,
    'ms': _ms(took),
    if (locks.values.any((wait) => wait >= told))
      'locks': {
        for (final MapEntry(key: name, value: wait) in locks.entries)
          if (wait >= told) name: _ms(wait),
      },
    for (final part in CallPart.values)
      if (of(part) >= told) part.name: _ms(of(part)),
    if (_heldLongest.isNotEmpty)
      'holds': {
        for (final (name, hold) in _heldLongest)
          name: {
            'ms': _ms(hold.held),
            if (hold.loop >= told) 'loop': _ms(hold.loop),
          },
      },
    if (loop >= told) 'loop': _ms(loop),
  };

  /// The call [json], a line [toJson] wrote, holds, one from before its
  /// parts were kept too; null for any other line, as a model's build.
  static CallTime? fromJson(Object? json) {
    if (json case {'call': final String call, 'ms': final num ms}) {
      return CallTime(
        call,
        _duration(ms),
        chat: switch (json['chat']) {
          final int chat => chat,
          _ => null,
        },
        locks: {
          if (json['locks'] case final Map<String, Object?> locks)
            for (final MapEntry(key: name, value: wait) in locks.entries)
              if (wait case final num ms) name: _duration(ms),
        },
        parts: {
          for (final part in CallPart.values)
            if (json[part.name] case final num ms) part: _duration(ms),
        },
        holds: {
          if (json['holds'] case final Map<String, Object?> holds)
            for (final MapEntry(key: name, value: hold) in holds.entries)
              if (hold case {'ms': final num ms})
                name: WriterHold(
                  _duration(ms),
                  loop: switch (hold['loop']) {
                    final num ms => _duration(ms),
                    _ => Duration.zero,
                  },
                ),
        },
        loop: switch (json['loop']) {
          final num ms => _duration(ms),
          _ => Duration.zero,
        },
      );
    }
    return null;
  }

  /// [holds] of [told] or more, the longest first.
  List<(String, WriterHold)> get _heldLongest => [
    for (final MapEntry(key: name, value: hold) in holds.entries)
      if (hold.held >= told) (name, hold),
  ]..sort((a, b) => b.$2.held.compareTo(a.$2.held));

  /// Where it went, as its session's log says: `lock units 380 ms · files
  /// 12 ms · writer 305 ms · database 5 ms · the rest 14 ms · the loop held
  /// 40 ms of it · chats.seen held the writer 300 ms, the loop 40 ms of it`,
  /// each part of [told] or more.
  String get words => [
    for (final MapEntry(key: name, value: wait) in locks.entries)
      if (wait >= told) 'lock $name ${wait.inMilliseconds} ms',
    for (final part in CallPart.values)
      if (of(part) >= told) '${part.label} ${of(part).inMilliseconds} ms',
    'the rest ${rest.inMilliseconds} ms',
    if (loop >= told) 'the loop held ${loop.inMilliseconds} ms of it',
    for (final (name, hold) in _heldLongest)
      '$name held the writer ${hold.held.inMilliseconds} ms'
          '${hold.loop >= told ? ', the loop ${hold.loop.inMilliseconds} ms of it' : ''}',
  ].join(' · ');

  static double _ms(Duration duration) => duration.inMicroseconds / 1000;

  static Duration _duration(num ms) =>
      Duration(microseconds: (ms * 1000).round());
}
