import 'dart:async';

import 'package:clock/clock.dart' as time;
import 'package:flutter/foundation.dart';

import '../model/asleep.dart';

/// Whether the server answers, as the app's streams tell it (loading.md,
/// *Out of reach*): reached, or lost [since] a time, its next try at
/// [nextTry].
@immutable
class ServerReach {
  const ServerReach.reached() : since = null, nextTry = null, asleep = null;

  const ServerReach.lost({
    required DateTime this.since,
    this.nextTry,
    this.asleep,
  });

  /// When it was lost; null while the server answers.
  final DateTime? since;

  /// When the next of the app's streams tries again; null while none waits
  /// to, as while one tries.
  final DateTime? nextTry;

  /// Its computer's own word that it sleeps, which is why it's lost
  /// ([Reach.sleeps]); null with no such word.
  final ComputerAsleep? asleep;

  /// Whether the server can't be reached.
  bool get lost => since != null;

  @override
  bool operator ==(Object other) =>
      other is ServerReach &&
      other.since == since &&
      other.nextTry == nextTry &&
      other.asleep == asleep;

  @override
  int get hashCode => Object.hash(since, nextTry, asleep);
}

/// The app's one reach of its server (loading.md, *Out of reach*), fed by
/// every stream [reconnecting] opens. Three things lose it, and never how many
/// of them failed (A597):
/// - its PC says at once that it isn't there, as one that refuses the
///   connection of a stream that opens, with no stream hearing the server
///   since that one dropped: it's lost since that drop;
/// - nothing is heard of it for [lostAfter] while Ruddr is in front
///   ([inFront]), as on a network that takes all and answers nothing, where
///   nothing drops, and whichever of its ways are still tried by then, the
///   look as the app opens included ([looks]). What the streams bring by
///   themselves says it's there, the machine's reading every 5 s among it,
///   and on the phone each byte of what isn't whole yet ([hears]); only once
///   none came for [askAfter] does it ask ([asks]). It listens and asks at
///   no other time, so a phone in a pocket spends nothing on it. The streams
///   that were open end then ([cuts]), and open again wherever the server is
///   by now;
/// - the phone has no network, which reaches nothing whatever its streams have
///   noticed: it's lost at once ([offline]), until there's one again
///   ([online]; L673).
///
/// A connection of the streams that brought nothing for [lostAfter] since it
/// opened ([opens]), or since the phone's network changed under it ([online]),
/// ends the same way ([cuts]), whether the server is lost or not: each
/// stream's first event comes at once from a server that's there, and the
/// machine's reading every 5 s.
///
/// It's reached again as soon as any stream hears the server, and every
/// stream still waiting to open again opens at once, as after a drop too
/// short to lose it: once, at the first heard on a connection that opened
/// after the one before it went. While one stands, each keeps its own wait,
/// so that one that fails by itself pulls no other along (A778). [tryNow]
/// cuts every stream's wait short, as you ask, and says so first ([asked]);
/// [tryAnew] does as the phone is back, their waits beginning anew. A stop the
/// server said it makes, as it restarts, is no loss for [restartWithin]
/// ([restarting]). Its computer's word that it goes to sleep loses nothing by
/// itself: it says why the server is lost, once it is ([sleeps]), until it's
/// heard again ([awake]).
///
/// It tells what makes the app's calls of the connections they go on too
/// (A638), as a call that a quiet one left behind hears nothing by itself: that
/// those there are may be gone ([leaves]), and that the server is heard again
/// on another ([returns]).
///
/// It tells time by its own clock, when given one, else by the zone's.
class Reach extends ValueNotifier<ServerReach> {
  Reach({this.clock, this.asks, this.cuts, this.leaves, this.returns})
    : super(const ServerReach.reached());

  /// How long a server in front of you may go unheard before it's lost.
  static const lostAfter = Duration(seconds: 10);

  /// How long none of the streams brings anything before it asks the server
  /// itself: past the machine's reading, which comes every 5 s, and with
  /// time left for an answer on a slow network, whose connection, TLS and
  /// answer take three round trips.
  static const askAfter = Duration(seconds: 6);

  /// Asks the server whether it's there: whether it answered within the
  /// time given. With none, as in the demo, a silence says nothing.
  final Future<bool> Function(Duration within)? asks;

  /// Ends the connection the streams are open on, which each hears as a
  /// drop.
  final VoidCallback? cuts;

  /// Told as the connections there are may be gone: each time a stream drops,
  /// or fails to open, while none hears the server, and as the phone's network
  /// goes or changes. A call goes on a new one from then on.
  final VoidCallback? leaves;

  /// Told as a stream that opened since hears the server after a gap, ahead of
  /// [gaps]: what still waits on a connection left before that never will.
  final VoidCallback? returns;

  /// How long a restart the server said it makes may keep it away before
  /// it's lost, as a stop it didn't say is (startup.md, *A planned stop
  /// says so*).
  static const restartWithin = Duration(seconds: 60);

  /// What it tells time by; null for the zone's clock.
  final time.Clock? clock;

  /// When the server last said it's restarting, until a stream that
  /// dropped since hears it again; and the end of its time.
  DateTime? _restarting;
  Timer? _restartEnds;

  DateTime get _now => (clock ?? time.clock).now();

  /// When each stream that dropped did, until it hears the server again.
  final _dropped = <Object, DateTime>{};

  /// The streams waiting to open again, by what each is known by: when they
  /// try, what opens them now, and whether each failed by itself.
  final _waiting =
      <Object, ({DateTime next, VoidCallback now, bool byItself})>{};

  /// When a stream last heard the server.
  DateTime? _heard;

  /// The streams there are, open or not; and those that heard the server
  /// since they last opened.
  final _streams = <Object>{};
  final _hearing = <Object>{};

  /// Whether one dropped, the server not heard since: by one that still hears
  /// it, that one failed alone, and by any other, the gap ends ([gaps]).
  var _gap = false;

  /// Until it asks, then until the server is lost, while it listens; and
  /// since when, as the ten seconds run.
  Timer? _silence;
  late DateTime _from;

  /// Whether the app opens on a look for its server ([looks]), with nothing
  /// heard since: the ten seconds run from that look.
  var _opening = false;

  /// Whether the streams' connection has yet to bring anything; and until
  /// it ends for that, while Ruddr is in front.
  var _wordless = false;
  Timer? _word;

  /// Since when it heard nothing, once that lost the server, until a stream
  /// hears it again.
  DateTime? _silentSince;

  /// Whether Ruddr is in front of you: only then does it listen for a
  /// silence, each time from its start, as a phone hears nothing behind.
  bool get inFront => _inFront;
  var _inFront = false;
  set inFront(bool inFront) {
    if (inFront == _inFront) return;
    _inFront = inFront;
    if (!inFront) _opening = false;
    if (_opening) {
      _listenOn();
    } else {
      _listen();
    }
    _awaitWord();
  }

  /// The app opens, and looks for its server at each way there is before any
  /// stream opens: the ten seconds you wait for the word run from now, not
  /// from the first of its streams.
  void looks() {
    _opening = true;
    _from = _now;
  }

  /// Listens from now on for a silence, the server heard just now or about
  /// to be.
  void _listen() {
    _opening = false;
    _from = _now;
    _listenOn();
  }

  /// Listens on for a silence that runs [_from] when it did.
  void _listenOn() {
    _silence?.cancel();
    final listens =
        asks != null && _inFront && _streams.isNotEmpty && !value.lost;
    _silence = listens ? Timer(_left(askAfter), _ask) : null;
  }

  /// What's left of [within] since [_from].
  Duration _left(Duration within) {
    final left = within - _now.difference(_from);
    return left.isNegative ? Duration.zero : left;
  }

  /// Bytes of the server's came, of an event or an answer that isn't whole
  /// yet, as a picture's over a slow network, which holds up all that comes
  /// behind it: the server is there; and so is the [streams]' connection,
  /// when they came on it. One that's lost is reached again only as a stream
  /// hears it.
  void hears({required bool streams}) {
    if (_silence != null) _listen();
    if (streams && _word != null) _awaitWord();
  }

  /// Nothing came for [askAfter]: it asks, and the server is lost unless its
  /// answer, or anything else of it, comes in the time left.
  Future<void> _ask() async {
    final left = _left(lostAfter);
    final silence = _silence = Timer(left, _fallsSilent);
    if (await asks!(left) && identical(_silence, silence)) _listen();
  }

  /// The streams' connection opens: told as the first of them opens
  /// ([connects]), and again as it goes to the server, once the look that it
  /// may wait for has ended ([ServerApi.opening]).
  void opens() {
    if (_streams.isEmpty) return;
    _wordless = true;
    _awaitWord();
  }

  /// Waits from now on for the first the streams' connection brings, while
  /// it has brought nothing and Ruddr is in front, then ends it: a server
  /// that's there says something on it at once.
  void _awaitWord() {
    _word?.cancel();
    final waits = cuts != null && _inFront && _wordless;
    _word = waits ? Timer(lostAfter, _cutWordless) : null;
  }

  void _cutWordless() {
    _endWord();
    cuts!();
  }

  /// The streams' connection brought its first, or ended.
  void _endWord() {
    _wordless = false;
    _word?.cancel();
    _word = null;
  }

  /// Nothing came for [lostAfter]: the server is lost since the last that
  /// did, unless it's restarting. The streams that were open end, to open
  /// again; a connection that has yet to bring anything has a time of its
  /// own ([opens]). With none open, those that failed by themselves, whose
  /// waits may be a minute long, look for it from now on, as often as one
  /// that dropped (A778).
  void _fallsSilent() {
    if (_quiet) return _listen();
    _silentSince = _from;
    _tell();
    if (_hearing.isEmpty) {
      for (final waiting in [..._waiting.values]) {
        if (waiting.byItself) waiting.now();
      }
      return;
    }
    _endWord();
    cuts?.call();
  }

  /// [stream] dropped, or failed to open, and opens again [after] a wait,
  /// through [now] if asked sooner. Only a PC that said at once that its
  /// server isn't there, [gone], is lost by it: a drop alone may be the
  /// server's own end of a watch, and a try that ran out of its time tells
  /// no more than the silence does, as one that a phone's sleep cut through
  /// (A597). One that failed [byItself] did with its server there (A778).
  void waits(
    Object stream, {
    required Duration after,
    required bool gone,
    required VoidCallback now,
    bool byItself = false,
  }) {
    _hearing.remove(stream);
    if (_hearing.isEmpty) leaves?.call();
    final at = _now;
    if (!_dropped.containsKey(stream)) _gap = true;
    final since = _dropped[stream] ??= at;
    _waiting[stream] = (next: at.add(after), now: now, byItself: byItself);
    if (_streams.every(_waiting.containsKey)) _endWord();
    // Heard by another stream since it dropped, the server answers: this
    // one fails alone.
    final heard = _heard;
    final alone = heard != null && !heard.isBefore(since);
    if ((gone && !alone) || value.lost) _tell();
  }

  /// [stream] opens again: it waits no more, and the next try is its own.
  void connects(Object stream) {
    _hearing.remove(stream);
    if (_streams.add(stream) && _streams.length == 1) {
      if (_opening) {
        _listenOn();
      } else {
        _listen();
      }
    }
    if (_hearing.isEmpty && !_wordless) opens();
    if (_waiting.remove(stream) != null && value.lost) _tell();
  }

  /// How many times a stream that dropped heard the server again, as each
  /// does once the server is back from a restart, such as its update's:
  /// what a watch a server from before it ended opens again by.
  final heardAgain = ValueNotifier(0);

  /// How many gaps ended: the server heard again after it was lost, or after
  /// a drop, by the first stream to open since, one new to it too, however
  /// short the gap. What waits for the server goes on by this (A517); a call
  /// that went into the connection before has ended by then ([returns]).
  final gaps = ValueNotifier(0);

  /// How many times you asked it to try now ([tryNow]), told before any
  /// stream opens: a phone's ways in then dial Anywhere whatever they waited
  /// for (A441).
  final asked = ValueNotifier(0);

  /// The server said it's restarting, as it stops (S301): its streams'
  /// drops say nothing for [restartWithin], the app keeping all it shows;
  /// past it, the server still away, it's lost since they dropped, as for
  /// a stop it didn't say.
  void restarting() {
    _restarting = _now;
    _restartEnds?.cancel();
    _restartEnds = Timer(restartWithin, () {
      _restartEnds = null;
      _tell();
    });
  }

  /// Its computer's word that it sleeps, the last that stands.
  ComputerAsleep? _asleep;

  /// Until when those words are over, by the server's clock as each of them is,
  /// never by this device's: the server was heard since, so one said no later,
  /// as by a push that comes late, says nothing.
  ValueListenable<DateTime?> get wordsOver => _wordsOver;
  final _wordsOver = ValueNotifier<DateTime?>(null);

  /// The server's computer said that it goes to sleep, [word], in its stream or
  /// by a push, just now or while Ruddr was away (loading.md, *Your computer
  /// asleep*): a server lost is lost for that, from now until it's heard.
  void sleeps(ComputerAsleep word) {
    final over = _wordsOver.value;
    if (over != null && !word.since.isAfter(over)) return;
    if (_asleep case final before? when !word.follows(before)) return;
    _stands(word);
  }

  /// The server's computer is awake, as a reading of its machine says, or
  /// anything heard of a server that was lost: its words so far are over, and
  /// so is any said by [since], when the reading says it last woke.
  void awake([DateTime? since]) {
    if (_asleep case final word?) wordsOverBy(word.since);
    if (since != null) wordsOverBy(since);
  }

  /// Its computer's words said by [until] are over, as this device kept it from
  /// when it last heard the server; one said since stands.
  void wordsOverBy(DateTime until) {
    if (_wordsOver.value case final over? when !until.isAfter(over)) return;
    _wordsOver.value = until;
    if (_asleep case final word? when !word.since.isAfter(until)) _stands(null);
  }

  /// The phone pairs anew: what the computer before said, and until when, says
  /// nothing of this one, whose clock may be behind.
  void pairedAnew() {
    _wordsOver.value = null;
    _stands(null);
  }

  void _stands(ComputerAsleep? word) {
    _asleep = word;
    if (value case ServerReach(:final since?, :final nextTry)) {
      value = ServerReach.lost(since: since, nextTry: nextTry, asleep: word);
    }
  }

  /// Whether a restart the server said it makes is in its time.
  bool get _quiet =>
      _restarting != null && _now.difference(_restarting!) < restartWithin;

  /// [stream] heard the server: it is reached. Where it was lost, or this is
  /// the first heard on a connection ([opens]), the one before it gone, every
  /// stream still waiting opens again at once. One that dropped, hearing it
  /// again, ends the restart it said it made.
  void answered(Object stream) {
    final dropped = _dropped.remove(stream) != null;
    final first = _wordless;
    _heard = _now;
    _silentSince = null;
    final heardAll = !_hearing.add(stream);
    final gapEnds = value.lost || _gap && !heardAll;
    _gap = false;
    _endWord();
    if (dropped) {
      _restarting = null;
      _restartEnds?.cancel();
      _restartEnds = null;
    }
    _waiting.remove(stream);
    final lost = value.lost;
    if (lost) {
      value = const ServerReach.reached();
      awake();
    }
    if (gapEnds) {
      // One open all along says nothing of a gone connection.
      if (!heardAll) returns?.call();
      gaps.value++;
    }
    if (lost || first) _openWaiting();
    _listen();
    if (dropped) heardAgain.value++;
  }

  var _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _restartEnds?.cancel();
    _silence?.cancel();
    _silence = null;
    _endWord();
    heardAgain.dispose();
    gaps.dispose();
    asked.dispose();
    _wordsOver.dispose();
    super.dispose();
  }

  /// [stream] ended, waiting no more. It ends as the view that watched it
  /// goes, while no provider may change (A515), so the next try it leaves
  /// is told right after.
  void forget(Object stream) {
    _hearing.remove(stream);
    if (_streams.remove(stream) && _streams.isEmpty) {
      _listen();
      _endWord();
    }
    _dropped.remove(stream);
    if (_waiting.remove(stream) == null || !value.lost) return;
    scheduleMicrotask(() {
      if (!_disposed && value.lost) _tell();
    });
  }

  /// Opens every stream waiting to open again, at once, as you ask it to.
  void tryNow() {
    asked.value++;
    _openWaiting();
  }

  /// How many times their waits began anew ([tryAnew]), for each stream to
  /// know whether they did since its last.
  int get anew => _anew;
  var _anew = 0;

  /// The phone is back in sight, or its network is (A566): every stream
  /// waiting to open again opens at once, and the waits of each, one that
  /// tries as it's told included, begin anew at the shortest.
  void tryAnew() {
    _anew++;
    _openWaiting();
  }

  /// The phone has no network (L673): the server is lost from now, unless it
  /// was already, before any stream drops, as one at rest may only notice
  /// minutes later. A stream that hears the server still says it's reached.
  void offline() {
    leaves?.call();
    if (!value.lost) value = ServerReach.lost(since: _now, asleep: _asleep);
  }

  /// The phone has a network again: with no stream that dropped meanwhile,
  /// the server is reached as it was, and has its ten seconds from now to be
  /// heard; else it is once one hears it. It ends a gap ([gaps]), so that what
  /// you sent meanwhile goes. A network it changes to with none lost between is
  /// told alike: what's opened from then on goes over it. What was open may
  /// stand there still, or be gone with nothing said, which the streams' own
  /// connection tells ([opens]).
  void online() {
    leaves?.call();
    if (value.lost && _dropped.isEmpty) {
      _silentSince = null;
      value = const ServerReach.reached();
      gaps.value++;
      _listen();
    }
    if (_hearing.isNotEmpty) opens();
  }

  /// Opens every stream waiting to open again, at once.
  void _openWaiting() {
    for (final waiting in [..._waiting.values]) {
      waiting.now();
    }
  }

  /// Says the server is lost since the earliest drop of those that dropped,
  /// or since it fell silent, its next try the soonest of those waiting;
  /// none while each tries, or while a restart it said it makes is in its
  /// time.
  void _tell() {
    if (_quiet) return;
    // One the server was heard since failed alone, however long it waits (A778).
    final heard = _heard;
    final gone = [
      for (final at in _dropped.values)
        if (heard == null || !at.isBefore(heard)) at,
      ?_silentSince,
      ?value.since,
    ];
    if (gone.isEmpty) return;
    // The streams' own tries say the rest.
    _silence?.cancel();
    _silence = null;
    final since = gone.reduce((a, b) => a.isBefore(b) ? a : b);
    final next = _waiting.isEmpty
        ? null
        : _waiting.values
              .map((waiting) => waiting.next)
              .reduce((a, b) => a.isBefore(b) ? a : b);
    value = ServerReach.lost(since: since, nextTry: next, asleep: _asleep);
  }
}
