import 'dart:async';

/// The chats' reads of their transcripts a start makes, in one order
/// (S520; chat.md, *The server keeps every chat's current turn in memory*:
/// "A page never waits on older ones, even after the app or the phone
/// restarts"): each live chat's tail as it opens, reading back the turn its
/// transcript holds open, and each chat's row as it reads its transcripts'
/// end; and, in an order of their own alike ([alike]), each device's
/// stream's builds of the chats' models (ChatModels). Nothing is read more
/// or less for it: only the order moves.
///
/// - **Newest first, a few at a time:** [atOnce] reads run at once,
///   [fewAtOnce] unless given, each next one the chat most recently
///   active's as [activityOf] says it then, those whose agents are at work
///   ([atWork]) before any at rest (S840).
/// - **A chat that shows goes first** ([show]): a device's showing a chat
///   (`chats.seen`) puts the chat's reads before every read not begun, the
///   chat shown latest first, and holds back every other read not begun, but
///   one something waits for ([awaited]), while one of its reads, or its own
///   ([opening]), runs or waits to be ready; until it stops showing ([hide]).
///   A read under way goes on, and
///   a shown chat's waits for none of them: it begins at once, past
///   [atOnce] when as many run (S715).
///   Each device shows one chat at a time: the start's reads go by every
///   device's, a device's stream's builds by its own ([alike]). A device
///   whose streams all ended shows none, and one whose stream opens while
///   another of its own is still open shows none till it tells again.
/// - **Its members' next** ([coordinatorOf]; S840): the thread of a team's
///   coordinator shows their lines, so while it shows, their reads go right
///   after its own. They wait for no other chat's read under way either: up to
///   [atOnce] of theirs run past it.
/// - **A chat something waits for comes after those** ([awaited]; S984), as
///   the try of an agent that stopped waits for what its own transcript says:
///   the one waited for first before the next. It waits for no other chat's
///   read, one that shows either: with fewer than [atOnce] running it begins at
///   once, and else one of theirs at a time runs past them.
/// - **A read waits to be ready** when asked so ([run]'s `ready`), as a
///   model's build waits for its chat's tail to open, and is taken only
///   once it is: none of the [atOnce] waits with it. The others go on
///   meanwhile, unless it's a shown chat's, which holds them back while it
///   shows; a chat shown in its place goes first.
/// - **What waits behind them** ([idle]), as the warming does: the reads
///   waiting and under way, each device's stream's builds among them
///   (S715), and each shown chat's own reads ([opening]).
///
/// Each read runs in the zone it was asked in. [pace], when given, is
/// waited for before each read is taken: a turn of the loop before each
/// model's build (S820), or what a test holds them by.
final class StartReads {
  StartReads({
    required DateTime? Function(int chatId) activityOf,
    bool Function(int chatId)? atWork,
    int? Function(int chatId)? coordinatorOf,
    int? atOnce,
    Future<void> Function()? pace,
  }) : this._(
         activityOf,
         atWork,
         coordinatorOf,
         atOnce,
         pace,
         _Shown(),
         false,
         null,
       );

  StartReads._(
    this.activityOf,
    this.atWork,
    this.coordinatorOf,
    int? atOnce,
    this.pace,
    this._shown,
    this._forDevice,
    this._device,
  ) : atOnce = atOnce ?? fewAtOnce {
    _shown.orders.add(this);
    if (!_forDevice) return;
    final open = _shown.streams[_device] ?? 0;
    _shown.streams[_device] = open + 1;
    // Another of its device's still open is one whose connection dropped
    // unseen, as the device's came back: what it showed then may show no
    // longer, and the device tells again what shows now (S520;
    // ServerBackend.watchModels).
    if (open > 0 && _shown.devices.remove(_device) != null) _shown.moved();
  }

  /// Another order of reads, by what [device] shows alone, the paired app
  /// whose stream it is (null for none), then by [activityOf]: its own [atOnce]
  /// at a time, [fewAtOnce] unless given, and its own [pace], as each
  /// device's stream's builds of the chats' models take theirs
  /// (ChatModels). [close] it once its reads are let go.
  StartReads alike({
    int? device,
    int? atOnce,
    Future<void> Function()? pace,
  }) => StartReads._(
    activityOf,
    null,
    coordinatorOf,
    atOnce,
    pace,
    _shown,
    true,
    device,
  );

  /// How many reads run at once unless given. One loop does their work,
  /// whatever the machine's cores: it decodes each line they read, and
  /// answers every call between them. So this is a number measured on that
  /// loop, never a count of cores, and one to measure again once that work
  /// moves off it (S715; docs/probes/s715-chat-pages.md). In a start's
  /// first 10 s, an answer took 29 to 90 ms at the median with 28 at once,
  /// and 6 to 28 ms with 4; with 1, the last chats came later.
  static const fewAtOnce = 4;

  /// How many reads run at once, but a shown chat's, which wait for none, and
  /// its team's members' and those something waits for, which wait for each
  /// other's alone.
  final int atOnce;

  /// When chat [chatId] was last active, as its row says; null for a chat
  /// it has no row of, taken last.
  final DateTime? Function(int chatId) activityOf;

  /// Whether chat [chatId]'s agent is at work, whose reads go before those of
  /// the chats at rest; without it, all go by [activityOf].
  final bool Function(int chatId)? atWork;

  /// The coordinator's chat of a team's member [chatId], whose reads go right
  /// after its coordinator's while that one shows; null for any other chat.
  final int? Function(int chatId)? coordinatorOf;

  /// Waited for before each read is taken, when given.
  final Future<void> Function()? pace;

  /// Told once a device shows a chat ([show]), as the server's start sets it on
  /// its chats' own order; none without it.
  void Function()? showed;

  final _waiting = <_Read>[];
  var _running = 0;

  /// How many of those running are still to choose the read they take
  /// ([_take]).
  var _choosing = 0;

  /// How many reads were asked, each read's place among them: of two
  /// reads alike, the one asked first goes first.
  var _asked = 0;

  /// What every device shows, shared by the orders alike.
  final _Shown _shown;

  /// Whether it goes by one device's shown chat alone, [_device]'s.
  final bool _forDevice;
  final int? _device;

  /// The chats whose reads are taken and haven't ended, by how many.
  final _runningChats = <int, int>{};

  /// The chats whose own reads ([opening]) run, by how many.
  final _openingChats = <int, int>{};

  /// The chats whose reads something waits for ([awaited]), by which was
  /// waited for first.
  final _awaited = <int, int>{};
  var _awaits = 0;

  /// [read], a read of chat [chatId]'s transcripts a start makes, once its
  /// turn comes and [ready], when given, is done, in the zone it was asked
  /// in, whichever read's end takes it: its result, or its error.
  Future<T> run<T>(
    int chatId,
    Future<T> Function() read, {
    Future<void>? ready,
  }) {
    final done = Completer<T>();
    final zone = Zone.current;
    final waiting = _Read(chatId, ++_asked, ready, () async {
      try {
        done.complete(await zone.run(read));
      } on Object catch (error, stack) {
        done.completeError(error, stack);
      }
    });
    _waiting.add(waiting);
    if (ready != null) {
      unawaited(
        waiting.ready.then((_) {
          waiting.isReady = true;
          _next();
        }),
      );
    }
    _next();
    return done.future;
  }

  /// [device] shows chat [chatId] (ChatList.seen), in place of the one it
  /// showed: its reads not begun go before every other read not begun, and
  /// before those of a chat shown before it. Which show it is, for [hide].
  int show(int chatId, {int? device}) {
    final place = ++_shown.shows;
    _shown.devices[device] = (chatId: chatId, place: place);
    _shown.moved();
    showed?.call();
    return place;
  }

  /// [device] opens on chat [chatId], as its stream says (S840): it shows as
  /// [show] has it, before it's drawn and told seen, unless the device told
  /// what shows meanwhile.
  void opensOn(int chatId, {int? device}) {
    if (!_shown.devices.containsKey(device)) show(chatId, device: device);
  }

  /// [device]'s chat [chatId] stopped showing (ChatList.seen): its reads
  /// not begun take their place among the others' again, and its reads
  /// under way hold back none. With [place], only as that one [show] had it.
  void hide(int chatId, {int? device, int? place}) {
    final shown = _shown.devices[device];
    if (shown == null || shown.chatId != chatId) return;
    if (place != null && shown.place != place) return;
    _shown.devices.remove(device);
    _shown.moved();
  }

  /// [read], a shown chat's own reads of chat [chatId], which hold back
  /// the reads not begun while it shows, and which [idle] waits for too,
  /// its chat's start reads gone first ([show]).
  Future<T> opening<T>(int chatId, Future<T> Function() read) async {
    _count(_openingChats, chatId, 1);
    try {
      return await read();
    } finally {
      _count(_openingChats, chatId, -1);
      _tellMoved();
      _next();
    }
  }

  /// Something waits for chat [chatId]'s reads until [read] is done (S984;
  /// ChatList.readOnce): those not begun go before every other's but a shown
  /// chat's and its team's, and wait for none of them to end.
  Future<void> awaited(int chatId, Future<void> read) async {
    _awaited.putIfAbsent(chatId, () => ++_awaits);
    _next();
    try {
      await read;
    } finally {
      _awaited.remove(chatId);
      _next();
    }
  }

  /// Lets go of what every device shows, its reads not begun left as they
  /// are. The last order of its device's to close lets go of the chat that
  /// device shows: a device shows none once its streams ended, as when its
  /// connection drops, and tells it again as it comes back (S520).
  void close() {
    if (!_shown.orders.remove(this) || !_forDevice) return;
    // What waits for every order's reads waits for this one's no more.
    _tellMoved();
    final left = _shown.streams[_device]! - 1;
    if (left > 0) {
      _shown.streams[_device] = left;
      return;
    }
    _shown.streams.remove(_device);
    if (_shown.devices.remove(_device) != null) _shown.moved();
  }

  /// Whether no read waits or runs, in this order nor in any alike
  /// ([alike]) not closed, and no shown chat's own reads run.
  bool get isIdle => _rests && _shown.orders.every((order) => order._rests);

  /// Whether no read of this order waits or runs, its shown chats' own
  /// among them.
  bool get _rests => _running == 0 && _waiting.isEmpty && _openingChats.isEmpty;

  /// Done once [isIdle]: what the warming waits for before each chat
  /// (ChatWarming), the start's reads and every device's stream's builds.
  Future<void> get idle async {
    while (!isIdle) {
      await (_shown.readsMoved ??= Completer<void>()).future;
    }
  }

  /// Where chat [chatId] stands among the chats that show: the later the
  /// show, the higher; 0 for one that doesn't.
  int placeOf(int chatId) {
    if (_forDevice) {
      final shown = _shown.devices[_device];
      return shown != null && shown.chatId == chatId ? shown.place : 0;
    }
    var place = 0;
    for (final shown in _shown.devices.values) {
      if (shown.chatId == chatId && shown.place > place) place = shown.place;
    }
    return place;
  }

  bool _shows(int chatId) => placeOf(chatId) > 0;

  /// The chats the devices show now, each device's.
  Iterable<int> get shown => _shown.devices.values.map((shown) => shown.chatId);

  /// Whether chat [chatId]'s read waits for none under way: a shown chat's, one
  /// of its team's, fewer than [atOnce] of which run, or one something waits for,
  /// none of which runs.
  bool _passes(int chatId) =>
      _shows(chatId) ||
      _teamPlaceOf(chatId) > 0 &&
          _runningChats.entries
                  .where((running) => _teamPlaceOf(running.key) > 0)
                  .fold(0, (sum, running) => sum + running.value) <
              atOnce ||
      _awaited.containsKey(chatId) &&
          !_runningChats.keys.any(_awaited.containsKey);

  /// Whether a shown chat's read, or its own, runs, or a shown chat's read
  /// waits to be ready: the others wait, but those something waits for.
  bool get _holding =>
      _runningChats.keys.any(_shows) ||
      _openingChats.keys.any(_shows) ||
      _waiting.any((read) => !read.isReady && _shows(read.chatId));

  /// The reads that may be taken now: those ready, only a shown chat's, or one
  /// something waits for, while one that shows holds the others back.
  Iterable<_Read> get _takeable {
    final holding = _holding;
    return _waiting.where(
      (read) =>
          read.isReady &&
          (!holding ||
              _shows(read.chatId) ||
              _awaited.containsKey(read.chatId)),
    );
  }

  /// Takes the next reads while one may be taken ([_takesNext]).
  void _next() {
    while (_takesNext) {
      _running++;
      _choosing++;
      unawaited(_take());
    }
  }

  /// Whether another read may be taken, but those that a take still
  /// choosing takes: any while fewer than [atOnce] run, and one that [_passes]
  /// however many do.
  bool get _takesNext {
    final takeable = _takeable.toList();
    if (takeable.length <= _choosing) return false;
    if (_running < atOnce) return true;
    return takeable.where((read) => _passes(read.chatId)).length > _choosing;
  }

  /// Takes the read that goes first now among those that may be taken,
  /// once [pace] says, and runs it: past [atOnce], among those that [_passes]
  /// alone, whatever goes before them (S984). None, for none.
  Future<void> _take() async {
    try {
      try {
        await pace?.call();
      } finally {
        _choosing--;
      }
      final past = _running > atOnce;
      final takeable = _takeable
          .where((read) => !past || _passes(read.chatId))
          .toList();
      if (takeable.isEmpty) return;
      final read = takeable.reduce(_first);
      _waiting.remove(read);
      _count(_runningChats, read.chatId, 1);
      try {
        await read.run();
      } finally {
        _count(_runningChats, read.chatId, -1);
      }
    } finally {
      _running--;
      _tellMoved();
      _next();
    }
  }

  /// 1 for a chat whose agent is at work ([atWork]), 0 for any other.
  int _workPlaceOf(int chatId) => (atWork?.call(chatId) ?? false) ? 1 : 0;

  /// Where the coordinator of chat [chatId]'s team stands among the chats
  /// that show ([placeOf]); 0 for a chat in none.
  int _teamPlaceOf(int chatId) => switch (coordinatorOf?.call(chatId)) {
    final coordinator? => placeOf(coordinator),
    null => 0,
  };

  /// Where chat [chatId] stands among those something waits for ([awaited]):
  /// the earlier it was waited for, the higher; 0 for one nothing does.
  int _awaitedPlaceOf(int chatId) => switch (_awaited[chatId]) {
    final place? => 1 + _awaits - place,
    null => 0,
  };

  /// Which of [a] and [b] goes first: the chat shown latest, then a member of
  /// the team whose coordinator's shows, then one something waits for, then one
  /// whose agent is at work, then the most recently active, then the one asked
  /// first.
  _Read _first(_Read a, _Read b) {
    for (final rank in [
      placeOf,
      _teamPlaceOf,
      _awaitedPlaceOf,
      _workPlaceOf,
    ]) {
      final first = rank(a.chatId).compareTo(rank(b.chatId));
      if (first != 0) return first > 0 ? a : b;
    }
    final active = switch ((activityOf(a.chatId), activityOf(b.chatId))) {
      (final at?, final bt?) => at.compareTo(bt),
      (_?, null) => 1,
      (null, _?) => -1,
      (null, null) => 0,
    };
    if (active != 0) return active > 0 ? a : b;
    return a.asked < b.asked ? a : b;
  }

  static void _count(Map<int, int> counts, int chatId, int by) {
    final now = (counts[chatId] ?? 0) + by;
    if (now == 0) {
      counts.remove(chatId);
    } else {
      counts[chatId] = now;
    }
  }

  void _tellMoved() {
    final moved = _shown.readsMoved;
    _shown.readsMoved = null;
    moved?.complete();
  }
}

/// The chat each device shows, by the paired app it is (null for none),
/// each with how many shows came up to it: the chat shown latest goes
/// first. Each order alike is told as it moves. How many of each device's
/// orders are open, its streams'; and what waits for every order's reads,
/// told as those of any end ([StartReads.idle]).
final class _Shown {
  final devices = <int?, ({int chatId, int place})>{};
  final streams = <int?, int>{};
  var shows = 0;
  final orders = <StartReads>{};
  Completer<void>? readsMoved;

  void moved() {
    for (final order in orders.toList()) {
      order._next();
    }
  }
}

/// A read waiting its turn: its chat's, the [asked]th asked, taken once
/// [ready], when given, is done, its error or not.
final class _Read {
  _Read(this.chatId, this.asked, Future<void>? ready, this.run)
    : ready =
          ready?.then<void>((_) {}, onError: (Object _) {}) ??
          Future<void>.value(),
      isReady = ready == null;

  final int chatId;
  final int asked;
  final Future<void> ready;
  bool isReady;
  final Future<void> Function() run;
}
