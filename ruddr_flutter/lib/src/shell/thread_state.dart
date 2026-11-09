import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import 'draft_sync.dart';
import 'open_chat.dart';
import 'time.dart';

/// A chat's thread as the window holds it: the items read so far, the oldest
/// first, and which of them arrived while it was open.
@immutable
class Thread {
  const Thread({
    this.items = const [],
    this.arrived = const {},
    this.loaded = false,
    this.atStart = false,
    this.loadingOlder = false,
    this.pages = 0,
    this.pagesWithoutStart = 0,
    this.fromQueue = const {},
    this.taken = const {},
    this.ended,
    this.expiry,
  });

  final List<ThreadItem> items;

  /// The ids of the items that arrived after the newest page, which open in
  /// at the end.
  final Set<String> arrived;

  /// Whether the newest page is in.
  final bool loaded;

  /// Whether the items reach back to the chat's start.
  final bool atStart;

  final bool loadingOlder;

  /// How many pages were read. Each moves reading on, even one that brought
  /// nothing new.
  final int pages;

  /// How many pages in a row the thread read with no turn's start it can
  /// tell ([turnStartIn]): none once a page brings the first start the
  /// thread holds. A newest page read again after a drop counts none.
  final int pagesWithoutStart;

  /// Whether what comes before the first turn's start the items tell waits
  /// undrawn ([entriesOf]): until the thread reaches the chat's start, or
  /// for [_startPages] pages with no start, after which it is drawn as
  /// yours.
  bool get waitsForStart => !atStart && pagesWithoutStart < _startPages;

  /// The queued message that each message the agent took was, by id: it is
  /// drawn where that one was, and arrived when that one did, so that it
  /// opens in only if no frame drew that one. Of a message that went through
  /// two queues, the server's and then Claude's, it is the first one.
  final Map<String, String> fromQueue;

  /// The queued messages the agent took whose message hasn't come yet, by id,
  /// with their text, the oldest first. Each is SPEC §9.4's dequeue, then a
  /// user line at the turn's end: one event, the message taken at the turn's
  /// end, whose two entries come in separate changes. One whose message
  /// hasn't come for 2 s leaves as removed.
  final Map<String, String> taken;

  /// What the server said when it ended the chat's stream, which ends the
  /// thread until the chat opens again; null while the stream lasts.
  final String? ended;

  /// When Claude starts deleting the chat's history, as its stream last said,
  /// or null before it said.
  final HistoryExpiry? expiry;

  Thread copyWith({
    List<ThreadItem>? items,
    Set<String>? arrived,
    bool? loaded,
    bool? atStart,
    bool? loadingOlder,
    int? pages,
    int? pagesWithoutStart,
    Map<String, String>? fromQueue,
    Map<String, String>? taken,
    String? ended,
    HistoryExpiry? expiry,
  }) => Thread(
    items: items ?? this.items,
    arrived: arrived ?? this.arrived,
    loaded: loaded ?? this.loaded,
    atStart: atStart ?? this.atStart,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    pages: pages ?? this.pages,
    pagesWithoutStart: pagesWithoutStart ?? this.pagesWithoutStart,
    fromQueue: fromQueue ?? this.fromQueue,
    taken: taken ?? this.taken,
    ended: ended ?? this.ended,
    expiry: expiry ?? this.expiry,
  );
}

/// How many pages in a row with no turn's start the thread reads while what
/// comes before the first start it can tell waits undrawn, so that a turn
/// longer than that shows (K2).
const _startPages = 3;

/// How long a queued message the agent took waits for its message, which
/// Claude writes some milliseconds after it took it (SPEC §9.4). One Claude
/// never writes, such as one you take back into its input, leaves as removed
/// once this passes, and a message that comes later is a new one.
const _taking = Duration(seconds: 2);

/// How long a message you sent waits for the first of yours with its words
/// once the send went through, before its line says it wasn't sent (chat.md,
/// *Your message shows as you send it*).
const _landing = Duration(seconds: 10);

/// Numbers the messages this window sends, so that each on its way is known
/// apart, in every thread and as long as the window lasts.
var _sent = 0;

/// Whether [item] is a message of yours on its way from this window.
bool _onItsWay(ThreadItem item) => item is YourMessage && item.sending != null;

/// The thread of each open chat: its newest page, then what arrives live,
/// and older pages as you scroll up to them (SPEC §12.4).
final threadProvider = NotifierProvider.autoDispose
    .family<ThreadNotifier, Thread, ChatId>(ThreadNotifier.new);

class ThreadNotifier extends Notifier<Thread> {
  ThreadNotifier(this.chat);

  final ChatId chat;

  /// Where the page before the oldest read ends.
  String? _before;

  /// The newest page on its way, read as the thread opens and again after a
  /// dropped connection or a transcript switch. A later read drops its
  /// answer.
  _PageRead? _newest;

  /// The older page on its way. A newest page read drops its answer, and its
  /// cursor with it, when it begins and when it comes in.
  _PageRead? _older;

  /// How long each of the queued messages the agent took has left to wait
  /// for its message, by id.
  final _waits = <String, Timer>{};

  /// Each message the agent took from your queue, by id, with the queued one
  /// whose place it took. A message takes a queued one's place once: seen
  /// again, from the page, a replayed change or twice in one, it takes
  /// nothing more, and its queued one, brought again, doesn't come back.
  final _paired = <String, String>{};

  /// What the agents' CLI answered calls with, by the call's id, from the
  /// results of the pages the thread took and of what the stream brought: a
  /// call's result can come before the call, on a newer page, and a take of
  /// the call can come after it.
  final _answers = <String, CliAnswer>{};

  /// How long each message on its way, once its send went through, has left
  /// to wait for its message, by id.
  final _landings = <String, Timer>{};

  /// Keeps the thread while a message of yours is on its way, so that it
  /// hears its message come, or says it didn't, while you're away from the
  /// chat, and keeps its words to send again.
  KeepAliveLink? _kept;

  @override
  Thread build() {
    _before = null;
    _older = null;
    _paired.clear();
    _answers.clear();
    final backend = ref.watch(backendProvider);
    final live = backend.watchThread(chat).listen(_arrive, onError: _failed);
    ref.onDispose(live.cancel);
    ref.onDispose(_stopWaiting);
    ref.onDispose(() {
      for (final landing in _landings.values) {
        landing.cancel();
      }
      _landings.clear();
      _kept = null;
    });
    // The chat's Allow?s and its agent's stops are the window's own pieces
    // of the thread, kept as long as the window is.
    ref.listen(
      attentionsProvider.select((all) => all[chat] ?? const <ThreadItem>[]),
      (_, pieces) => _attend(pieces),
    );
    // An Allow? of the chat's that goes takes the latest line the thread
    // holds as it goes for its own, which the chat's row can lag behind.
    // Once nothing of yours is on its way, the thread goes with its chat.
    listenSelf((_, thread) {
      _hear(thread.items);
      if (_kept != null && !thread.items.any(_onItsWay)) {
        _kept!.close();
        _kept = null;
      }
    });
    // A thread the server ended starts again as its chat opens again, even
    // while the view it left still holds it as it fades out.
    ref.listen(openChatIdProvider, (_, open) {
      if (open == chat && state.ended != null) ref.invalidateSelf();
    });
    unawaited(_readNewest(backend, known: const [], sent: const {}));
    return Thread(
      items: _place(const [], ref.read(attentionsProvider)[chat] ?? const []),
    );
  }

  /// Tells the window's Allow?s the time of the latest of [items].
  void _hear(List<ThreadItem> items) {
    if (items.isEmpty) return;
    final latest = items
        .map((item) => item.at)
        .reduce((latest, at) => at.isAfter(latest) ? at : latest);
    ref.read(attentionsProvider.notifier).heard(chat, latest);
  }

  /// [items] with the window's own [pieces] in place of those they had. An
  /// Allow? that waits for your answer sits under everything, since what it
  /// asks about can come after it, and once it went its line stays where the
  /// card was; each other piece sits where its time puts it.
  static List<ThreadItem> _place(
    List<ThreadItem> items,
    List<ThreadItem> pieces,
  ) => [
    ..._merge(
      [
        for (final item in items)
          if (item is! Asked && item is! Stopped) item,
      ],
      [
        for (final piece in pieces)
          if (piece is! Asked || piece.went) piece,
      ]..sort((a, b) => _timeOf(a).compareTo(_timeOf(b))),
    ),
    for (final piece in pieces)
      if (piece case Asked(went: false)) piece,
  ];

  /// When [item] comes among the transcript's items: an Allow? that went,
  /// when its line does.
  static DateTime _timeOf(ThreadItem item) => switch (item) {
    Asked(:final lineAt?) => lineAt,
    _ => item.at,
  };

  /// [items] in their order, and each of [others], in theirs, just before the
  /// first of [items] later than it comes (see [_timeOf]).
  static List<ThreadItem> _merge(
    List<ThreadItem> items,
    List<ThreadItem> others,
  ) {
    final merged = <ThreadItem>[];
    var next = 0;
    for (final item in items) {
      while (next < others.length && _timeOf(others[next]).isBefore(item.at)) {
        merged.add(others[next++]);
      }
      merged.add(item);
    }
    return [...merged, ...others.skip(next)];
  }

  /// Whether no page holds [item], so that only the thread keeps it: a
  /// message you queued or that is on its way, or the line of a key you
  /// pressed.
  static bool _liveOnly(ThreadItem item) =>
      (item is YourMessage && (item.queued || item.sending != null)) ||
      (item is Notice && item.live);

  /// Takes the chat's pieces as they changed: each that came opens in, once
  /// the newest page is in.
  void _attend(List<ThreadItem> pieces) {
    final known = {for (final item in state.items) item.id};
    state = state.copyWith(
      items: _place(state.items, pieces),
      arrived: {
        ...state.arrived,
        if (state.loaded)
          for (final piece in pieces)
            if (!known.contains(piece.id)) piece.id,
      },
    );
  }

  /// [items] with each id once (SPEC §12.4): where it first comes, as it
  /// last comes.
  static Iterable<ThreadItem> _once(List<ThreadItem> items) =>
      {for (final item in items) item.id: item}.values;

  void _arrive(ThreadChange change) {
    // What you're writing in the chat, which its composer may take.
    if (change.draft case final draft?) {
      ref.read(draftSyncProvider).heard(chat, draft);
    }
    if (change.expiry case final expiry?) {
      state = state.copyWith(expiry: expiry);
    }
    if (change.ended case final ended?) {
      state = state.copyWith(ended: ended);
      return;
    }
    if (change.answers.isNotEmpty) _answer(change.answers);
    if (change.resync) {
      _requeue(change.items);
    } else {
      _take(change);
    }
    if (change.reread) {
      _dropOlder();
      unawaited(
        _readNewest(
          ref.read(backendProvider),
          known: [for (final item in state.items) item.id],
          sent: {
            for (final item in state.items)
              if (_onItsWay(item)) item.id,
          },
        ),
      );
    }
  }

  /// Takes [answers], what the agents' CLI answered calls with as the
  /// stream brings its results: each team line the thread holds of those
  /// calls takes its answer, and so does each take of them that comes later.
  void _answer(Map<String, CliAnswer> answers) {
    _answers.addAll(answers);
    final items = state.items;
    final told = [for (final item in items) answeredBy(item, answers)];
    for (var index = 0; index < told.length; index++) {
      if (!identical(told[index], items[index])) {
        state = state.copyWith(items: told);
        return;
      }
    }
  }

  /// Reports what ended the chat's stream, such as a chat the server doesn't
  /// have, and a page that couldn't be read.
  static void _failed(Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while following a chat's thread"),
      ),
    );
  }

  /// Takes [queued], every message queued now, in place of those the thread
  /// had queued: one that isn't among them went while the window couldn't
  /// hear, and its message, if the agent took it, comes with the newest page.
  /// One new to the thread takes the place of the first of yours on its way
  /// with its words.
  void _requeue(List<ThreadItem> queued) {
    _stopWaiting();
    final now = {for (final item in queued) item.id: item};
    final known = {for (final item in state.items) item.id};
    final items = [
      for (final item in state.items)
        if (item is! YourMessage || !item.queued)
          item
        else
          ?now.remove(item.id),
    ];
    final fromQueue = {...state.fromQueue};
    final came = <ThreadItem>[];
    for (final item in now.values) {
      final sent = known.contains(item.id) ? null : _sentAs(items, item);
      if (sent == null) {
        came.add(item);
      } else {
        _land(items, item, sent, fromQueue);
      }
    }
    state = state.copyWith(
      items: [...items, ...came],
      arrived: {
        ...state.arrived,
        if (state.loaded)
          for (final item in came)
            if (!known.contains(item.id)) item.id,
      },
      fromQueue: fromQueue,
      taken: const {},
    );
  }

  /// The message of yours on its way among [items] that [item] is, when it
  /// is a message of yours that came after it (chat.md, *Your message shows
  /// as you send it*): the first sent with its words, as [_words] reads them,
  /// of those [among] when given. A message takes one's place once.
  String? _sentAs(
    List<ThreadItem> items,
    ThreadItem item, {
    Set<String>? among,
  }) => switch (item) {
    YourMessage(sending: null, :final id, :final text)
        when !_paired.containsKey(id) =>
      items
          .where(
            (each) =>
                each is YourMessage &&
                each.sending != null &&
                _words(each.text) == _words(text) &&
                (among?.contains(each.id) ?? true),
          )
          .firstOrNull
          ?.id,
    _ => null,
  };

  /// [text]'s words as the transcript can bring them back: with no space or
  /// line break at its ends, such as one you sent after the last line, and
  /// with each of Windows' line breaks as one.
  static String _words(String text) => text.replaceAll('\r\n', '\n').trim();

  /// Puts [item] in [sent]'s place among [items], the message of yours on
  /// its way it is: it is drawn as that one was, and arrived when that one
  /// did, so that it opens in only if no frame drew that one.
  void _land(
    List<ThreadItem> items,
    ThreadItem item,
    String sent,
    Map<String, String> fromQueue,
  ) {
    items[items.indexWhere((each) => each.id == sent)] = item;
    _paired[item.id] = sent;
    fromQueue[item.id] = sent;
    _landings.remove(sent)?.cancel();
  }

  /// Drops the older page on its way, if one is: its answer, and the cursor
  /// it brings, may not fit the thread the newest page leaves.
  void _dropOlder() {
    if (_older == null) return;
    _older = null;
    state = state.copyWith(loadingOlder: false);
  }

  /// Reads the newest page and takes it in (SPEC §12.4), as the thread opens
  /// and again after a dropped connection. Its items take the place of what
  /// the thread had of them, in the page's order: each as the page has it,
  /// unless the stream brought a newer take, or took it away, while the page
  /// was on its way. What came while the window couldn't hear opens in, each
  /// item where its time puts it. All the thread read stays when the page
  /// reaches what the thread held as the page was asked for, the [known]
  /// ids in their order, and what it held before the first of them the page
  /// holds stays before the page, though the stream took that one away
  /// since. Else the thread starts again from the page, so that scrolling up
  /// reads what lies between, keeping only what no page holds and what the
  /// stream brought meanwhile. Each team line, the page's and the thread's,
  /// takes what the CLI answered it, as the page's results or those the
  /// thread took before say it, but a take the stream brought meanwhile.
  /// Each message of yours new to the thread takes the place of the first
  /// of yours on its way with its words, of those [sent] before the page was
  /// asked for, which it can hold.
  Future<void> _readNewest(
    Backend backend, {
    required List<String> known,
    required Set<String> sent,
  }) async {
    final read = _newest = _PageRead();
    final ThreadPage page;
    try {
      page = await backend.page(chat);
    } catch (error, stack) {
      if (ref.mounted && identical(_newest, read)) {
        _newest = null;
        _failed(error, stack);
      }
      return;
    }
    if (!ref.mounted || !identical(_newest, read)) return;
    _newest = null;
    _older = null;
    _answers.addAll(page.answers);
    final heard = read.heard;
    final held = {for (final item in page.items) item.id};
    final had = {for (final item in state.items) item.id: item};
    // The page's items in its order, each as the stream last brought it if
    // it did while the page was on its way, and none it took away meanwhile.
    final fresh = [
      for (final item in _once(page.items))
        if (!heard.contains(item.id))
          answeredBy(item, _answers)
        else
          ?had[item.id],
    ];
    // The messages of yours on their way that the page's take their places,
    // by the id of the page's.
    final onItsWay = [
      for (final item in state.items)
        if (_onItsWay(item)) item,
    ];
    final landed = <String, String>{};
    for (final item in fresh) {
      if (had.containsKey(item.id)) continue;
      final took = _sentAs(onItsWay, item, among: sent);
      if (took == null) continue;
      onItsWay.removeWhere((each) => each.id == took);
      landed[item.id] = took;
      _paired[item.id] = took;
      _landings.remove(took)?.cancel();
    }
    final loaded = state.loaded;
    final reaches = page.before == null || held.any(known.contains);
    final restarts = loaded && !reaches;
    // What the thread read before the first item of it the page holds stays
    // before the page, in its order.
    final anchor = loaded && reaches ? known.indexWhere(held.contains) : -1;
    final before = <String>{if (anchor > 0) ...known.take(anchor)};
    final older = <ThreadItem>[];
    final rest = <ThreadItem>[];
    for (final item in state.items) {
      if (held.contains(item.id) || landed.containsValue(item.id)) continue;
      if (restarts && !_liveOnly(item) && !heard.contains(item.id)) continue;
      (before.contains(item.id) ? older : rest).add(
        heard.contains(item.id) ? item : answeredBy(item, _answers),
      );
    }
    if (!loaded || restarts) _before = page.before;
    final items = _place([
      ...older,
      ..._merge(fresh, rest),
    ], ref.read(attentionsProvider)[chat] ?? const []);
    // Read again after a drop, it brings only what's newer: it counts no
    // page, unless the first turn's start the thread tells is its own.
    final start = _startOf(items);
    final pagesWithoutStart = loaded && reaches
        ? (start == _startOf(state.items) ? state.pagesWithoutStart : 0)
        : (start == null ? 1 : 0);
    state = state.copyWith(
      items: items,
      pagesWithoutStart: pagesWithoutStart,
      arrived: {
        ...state.arrived,
        if (loaded)
          for (final item in fresh)
            if (!had.containsKey(item.id) && !landed.containsKey(item.id))
              item.id,
      },
      fromQueue: {...state.fromQueue, ...landed},
      loaded: true,
      atStart: loaded && reaches
          ? state.atStart || page.before == null
          : page.before == null,
      loadingOlder: false,
      pages: state.pages + 1,
    );
  }

  /// Takes [change] as the live tail brings it.
  void _take(ThreadChange change) {
    // One that brings none, such as a draft's, leaves the thread as it is.
    if (change.items.isEmpty && change.gone.isEmpty) return;
    // A page on its way holds an older take of each of them.
    final heard = [for (final item in change.items) item.id, ...change.gone];
    _newest?.heard.addAll(heard);
    _older?.heard.addAll(heard);
    final gone = change.gone.toSet();
    // The queued messages whose messages took their places.
    final went = {..._paired.values};
    // The queued messages that went, which come again where the agent took
    // them, in this change or a later one: those the thread had, and those
    // this change brings and takes at once, as Claude writes a message it
    // queues and takes as its turn ends, such as a background task's.
    final taken = <String, String>{
      ...state.taken,
      for (final item in [...state.items, ...change.items])
        if (item case YourMessage(
          queued: true,
          :final id,
          :final text,
        ) when gone.contains(id) && !went.contains(id))
          id: text,
    };
    // A queued message the agent took stays queued until its message comes,
    // which then takes its place.
    final next = [
      for (final item in state.items)
        if (!gone.contains(item.id) || taken.containsKey(item.id)) item,
    ];
    final held = {for (final item in state.items) item.id};
    final arrived = {...state.arrived};
    final fromQueue = {...state.fromQueue};
    for (final brought in change.items) {
      // A take of a call the CLI answered before reads as answered.
      final item = answeredBy(brought, _answers);
      if (went.contains(item.id)) continue;
      final at = next.indexWhere((old) => old.id == item.id);
      if (at >= 0) {
        next[at] = item;
      } else {
        next.add(item);
      }
      // A message shows once, by its id, whichever of the page and the stream
      // brings it first, and its queued one goes as it is taken. It takes one
      // once: seen again, it takes nothing more, so that two identical
      // messages stay two (SPEC §9.4).
      final took = switch (item) {
        YourMessage(queued: false, :final id, :final text)
            when !_paired.containsKey(id) =>
          taken.entries
              .where((queued) => queued.value == text)
              .firstOrNull
              ?.key,
        // Claude's own queue takes one the server kept, as hc typed it
        // mid-turn, whether or not the server said yet that it went (SPEC
        // §21), and the server's saying so later takes nothing more. It
        // takes one kept before it was queued: a later one with its words
        // is another message, so that two stay two.
        YourMessage(
          queued: true,
          held: false,
          :final id,
          :final text,
          at: final queuedAt,
        )
            when !_paired.containsKey(id) =>
          next
              .whereType<YourMessage>()
              .where(
                (kept) =>
                    kept.held &&
                    kept.text == text &&
                    !kept.at.isAfter(queuedAt) &&
                    !went.contains(kept.id),
              )
              .firstOrNull
              ?.id,
        _ => null,
      };
      // Else one new to the thread is the first of yours on its way from
      // this window with its words, and takes its place.
      final sent = took == null && at < 0 ? _sentAs(next, item) : null;
      if (sent != null) {
        next.removeLast();
        _land(next, item, sent, fromQueue);
        continue;
      }
      if (took != null) {
        _paired[item.id] = took;
        taken.remove(took);
        _waits.remove(took)?.cancel();
        next.removeWhere((old) => old.id == took);
        went.add(took);
      }
      if (at >= 0) continue;
      // A new one is drawn where its queued one was, if the thread held that
      // one, or the one it took the place of, as Claude's queue takes one the
      // server kept, whether it came in this change or an earlier one: it
      // takes the first one's place, so that the window finds it in one step.
      // One taken from a queued one this change brought for nothing the
      // thread held opens in as any new one does.
      if (took != null &&
          (held.contains(took) || fromQueue.containsKey(took))) {
        fromQueue[item.id] = fromQueue[took] ?? took;
      } else if (state.loaded) {
        arrived.add(item.id);
      }
    }
    // Each the agent took now waits for its message, which a later change
    // can bring.
    for (final id in taken.keys) {
      if (state.taken.containsKey(id)) continue;
      _waits[id] = Timer(_taking, () => _letGo(id));
    }
    state = state.copyWith(
      // What comes takes its time among the window's own pieces: an Allow?
      // that waits stays under it.
      items: _place(next, ref.read(attentionsProvider)[chat] ?? const []),
      arrived: arrived,
      fromQueue: fromQueue,
      taken: taken,
    );
  }

  /// Lets the queued message [id] go once its message hasn't come for as
  /// long as a message the agent took waits: it leaves as removed, and a
  /// message with its words that comes later is a new one.
  void _letGo(String id) {
    _waits.remove(id);
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id != id) item,
      ],
      taken: {
        for (final MapEntry(:key, :value) in state.taken.entries)
          if (key != id) key: value,
      },
    );
  }

  /// Lets your message [id] go at once, which the server took back before it
  /// went in (SPEC §21): no message of its comes to take its place, whether
  /// the live tail has said it went or says so later.
  void takenBack(String id) {
    if (!ref.mounted) return;
    _waits[id]?.cancel();
    _letGo(id);
  }

  /// Sends [text] to the chat's agent, and shows it at once, on its way,
  /// where it will land: under the line of what the agent does now, with
  /// what you queued, while the agent works or something of yours waits;
  /// at the thread's end otherwise (chat.md, *Your message shows as you send
  /// it*). The first of yours with its words that comes after it takes its
  /// place. A send the server refuses leaves none of it, and throws. A
  /// command, for the agent's screen (/) or its shell (!), goes alone: the
  /// transcript never brings it back as yours, so none of it shows.
  Future<void> send(String text) async {
    if (text.startsWith('/') || text.startsWith('!')) {
      return ref.read(draftSyncProvider).send(chat, text);
    }
    final id = 'sending:${_sent++}';
    final working =
        ref
            .read(chatsProvider)
            .value
            ?.any(
              (each) => each.id == chat && each.state == AgentState.working,
            ) ??
        false;
    final message = YourMessage(
      id: id,
      at: ref.read(clockProvider).now(),
      text: text,
      sending: Sending(
        behind:
            working ||
            state.items.any(
              (item) =>
                  item is YourMessage &&
                  (item.queued || (item.sending?.behind ?? false)),
            ),
      ),
    );
    _kept ??= ref.keepAlive();
    state = state.copyWith(
      items: _place([
        ...state.items,
        message,
      ], ref.read(attentionsProvider)[chat] ?? const []),
      arrived: {...state.arrived, if (state.loaded) id},
    );
    await _sendOut(id, text);
  }

  /// Sends [id], a message of yours on its way that wasn't sent, again as it
  /// was, where it is: its line goes, and the first of yours with its words
  /// has 10 s again once the send went through. A send the server refuses
  /// leaves none of it, and throws.
  Future<void> sendAgain(String id) async {
    final message = state.items
        .whereType<YourMessage>()
        .where((item) => item.id == id && (item.sending?.notSent ?? false))
        .firstOrNull;
    if (message == null) return;
    _restate(id, notSent: false);
    await _sendOut(id, message.text);
  }

  /// Gives [text], the message [id] on its way, to the server: once the send
  /// went through, the first of yours with its words has 10 s to come, and
  /// then its line says it wasn't sent. One the server refuses leaves the
  /// thread, and what it threw goes on.
  Future<void> _sendOut(String id, String text) async {
    try {
      await ref.read(draftSyncProvider).send(chat, text);
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(
          items: [
            for (final item in state.items)
              if (item.id != id) item,
          ],
        );
      }
      rethrow;
    }
    if (!ref.mounted || !state.items.any((item) => item.id == id)) return;
    _landings[id] = Timer(_landing, () {
      _landings.remove(id);
      _restate(id, notSent: true);
    });
  }

  /// Says whether [id], a message of yours on its way, was [notSent].
  void _restate(String id, {required bool notSent}) {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item case YourMessage(:final sending?) when item.id == id)
            YourMessage(
              id: item.id,
              at: item.at,
              text: item.text,
              sending: Sending(behind: sending.behind, notSent: notSent),
            )
          else
            item,
      ],
    );
  }

  /// Stops each queued message the agent took from waiting, as the thread
  /// takes the queue anew or goes.
  void _stopWaiting() {
    for (final wait in _waits.values) {
      wait.cancel();
    }
    _waits.clear();
  }

  /// Reads the page before the oldest item, unless the thread reaches the
  /// chat's start or a page is on its way. One that fails is read again the
  /// next time, and one that comes after the newest page was read again is
  /// dropped. The page's items come before the thread's, in the page's
  /// order, each the thread holds as the thread has it, which the stream
  /// keeps fresh, and none the stream took away while the page was on its
  /// way. The lines no page holds that start the thread, kept as the newest
  /// page started it again, take their time among the page's items. Each
  /// team line, the page's and the thread's, takes what the CLI answered it,
  /// as the page's results or those the thread took before say it, but a
  /// take the stream brought meanwhile.
  Future<void> loadOlder() async {
    if (!state.loaded || state.atStart || state.loadingOlder) return;
    final read = _older = _PageRead();
    state = state.copyWith(loadingOlder: true);
    final ThreadPage page;
    try {
      page = await ref.read(backendProvider).page(chat, before: _before);
    } catch (_) {
      if (ref.mounted && identical(_older, read)) _dropOlder();
      rethrow;
    }
    if (!ref.mounted || !identical(_older, read)) return;
    _older = null;
    _before = page.before;
    _answers.addAll(page.answers);
    final heard = read.heard;
    // Each team line but the takes the stream brought while the page was on
    // its way takes what the CLI answered it, on this page or another.
    final had = {
      for (final item in state.items)
        if (item is! Asked && item is! Stopped)
          item.id: heard.contains(item.id) ? item : answeredBy(item, _answers),
    };
    final held = {for (final item in page.items) item.id};
    final rest = [
      for (final item in had.values)
        if (!held.contains(item.id)) item,
    ];
    final strays = rest.takeWhile(_liveOnly).length;
    final items = _place([
      ..._merge([
        for (final item in _once(page.items))
          if (had[item.id] case final kept?)
            kept
          else if (!heard.contains(item.id))
            answeredBy(item, _answers),
      ], rest.sublist(0, strays)),
      ...rest.skip(strays),
    ], ref.read(attentionsProvider)[chat] ?? const []);
    state = state.copyWith(
      items: items,
      // A page that brings the first turn's start the thread tells ends the
      // count; one that doesn't adds to it.
      pagesWithoutStart: _startOf(items) == _startOf(state.items)
          ? state.pagesWithoutStart + 1
          : 0,
      atStart: page.before == null,
      loadingOlder: false,
      pages: state.pages + 1,
    );
  }
}

/// The id of the first turn's start [items] tell, if any ([turnStartIn]).
String? _startOf(List<ThreadItem> items) => switch (turnStartIn(items)) {
  final at? => items[at].id,
  null => null,
};

/// A page on its way, with the ids of the items the stream brought or took
/// away since it was asked for, whose takes are newer than the page's.
final class _PageRead {
  final heard = <String>{};
}

/// The Allow?s answered from this window, each by its chat and its id. An
/// answer goes once (SPEC §10): it holds from the press on, before the
/// server has it, and while its card is built again, as you come back to
/// its chat or from its screen. Only one that failed is given back.
final answersProvider = NotifierProvider<Answers, Set<(ChatId, String)>>(
  Answers.new,
);

class Answers extends Notifier<Set<(ChatId, String)>> {
  @override
  Set<(ChatId, String)> build() => const {};

  /// Takes an answer to [chat]'s Allow? [approval]: false when it has one.
  bool take(ChatId chat, String approval) {
    if (state.contains((chat, approval))) return false;
    state = {...state, (chat, approval)};
    return true;
  }

  /// Gives back the answer to [chat]'s Allow? [approval], as when answering
  /// failed.
  void release(ChatId chat, String approval) =>
      state = {...state}..remove((chat, approval));
}

/// The window's own pieces of each chat's thread: its Allow?s and its
/// agent's stops, which the transcript doesn't hold (SPEC §10). Each lasts as
/// long as the window, and one that went stays, as gone, so a chat you come
/// back to still shows them.
final attentionsProvider =
    NotifierProvider<Attentions, Map<ChatId, List<ThreadItem>>>(Attentions.new);

class Attentions extends Notifier<Map<ChatId, List<ThreadItem>>> {
  /// The id of the stop each chat's agent is in, while it lasts.
  final _stops = <ChatId, String>{};

  /// How many stops were drawn, which numbers the next.
  var _made = 0;

  @override
  Map<ChatId, List<ThreadItem>> build() {
    ref.listen(chatsProvider, (_, chats) {
      if (chats.value case final chats?) state = _attend(state, chats);
    });
    return switch (ref.read(chatsProvider).value) {
      final chats? => _attend(const {}, chats),
      null => const {},
    };
  }

  /// [pieces] with [chats]' Allow?s and stops as they are now.
  Map<ChatId, List<ThreadItem>> _attend(
    Map<ChatId, List<ThreadItem>> pieces,
    List<Chat> chats,
  ) => {
    for (final chat in chats)
      if (_piecesOf(pieces[chat.id] ?? const [], chat) case final next
          when next.isNotEmpty)
        // A chat whose pieces stay as they were keeps them, so that its
        // thread hears of no change.
        chat.id: _same(pieces[chat.id], next) ? pieces[chat.id]! : next,
  };

  /// Whether [was] and [next] draw the same pieces.
  static bool _same(List<ThreadItem>? was, List<ThreadItem> next) {
    if (was == null || was.length != next.length) return false;
    for (var index = 0; index < next.length; index++) {
      if (_drawn(was[index]) != _drawn(next[index])) return false;
    }
    return true;
  }

  /// What a piece draws, as a value to compare.
  static Object _drawn(ThreadItem piece) => switch (piece) {
    Asked(
      :final approval,
      :final went,
      :final lineAt,
      :final unansweredSince,
    ) =>
      (
        approval.id,
        approval.kind,
        approval.tool,
        approval.summary,
        approval.screen,
        approval.requestedAt,
        went,
        lineAt,
        unansweredSince,
      ),
    Stopped(:final id, :final at, :final stop, :final screen, :final went) => (
      id,
      at,
      stop,
      screen,
      went,
    ),
    _ => piece.id,
  };

  /// The time of the latest line each chat's thread held, as it last held
  /// them, which can be ahead of the chat's row.
  final _heard = <ChatId, DateTime>{};

  /// Takes [at] as the time of the latest line [chat]'s thread holds.
  void heard(ChatId chat, DateTime at) => _heard[chat] = at;

  /// When the line of [chat]'s Allow? for [approval] comes among its items
  /// once it went: after all the chat had as it went, as far as its thread
  /// or its row knows, however far the row lags, so that the line stays
  /// under the call it asked about; and never before the card came.
  DateTime _lineAt(Chat chat, Approval approval) => [
    approval.requestedAt,
    ?chat.latestAt,
    ?_heard[chat.id],
  ].reduce((latest, at) => at.isAfter(latest) ? at : latest);

  /// [items], [chat]'s pieces so far, with its Allow?s and stop as they are
  /// now: each one that came follows the rest, and each one that went stays,
  /// as gone.
  List<ThreadItem> _piecesOf(List<ThreadItem> items, Chat chat) {
    final now = ref.read(clockProvider).now();
    final asked = {
      for (final approval in chat.approvals) approval.id: approval,
    };
    // Claude's own dialog stands for the stop it caused.
    final stopped = chat.stopNeedsYou;
    final stop = _stops[chat.id];
    final next = [
      for (final item in items)
        switch (item) {
          Asked(went: false, :final approval, :final unansweredSince) =>
            switch (asked.remove(approval.id)) {
              final asking? => Asked(asking, unansweredSince: unansweredSince),
              // Its line stays where the card was.
              null => Asked(
                approval,
                wentAt: now,
                lineAt: _lineAt(chat, approval),
                unansweredSince: unansweredSince,
              ),
            },
          Stopped(went: false) when item.id == stop =>
            stopped
                ? Stopped(
                    id: item.id,
                    at: item.at,
                    stop: chat.stop ?? AgentStop.error,
                    screen: chat.attention,
                  )
                : Stopped(
                    id: item.id,
                    at: item.at,
                    stop: item.stop,
                    screen: item.screen,
                    went: true,
                  ),
          _ => item,
        },
    ];
    if (!stopped) _stops.remove(chat.id);
    for (final approval in asked.values) {
      next.add(
        Asked(
          approval,
          unansweredSince: approval.kind == ApprovalKind.dialog
              ? _unansweredSince(chat.id, next, now)
              : null,
        ),
      );
    }
    if (stopped && !_stops.containsKey(chat.id)) {
      final id = 'stop:${_made++}';
      _stops[chat.id] = id;
      next.add(
        Stopped(
          id: id,
          at: chat.since ?? now,
          stop: chat.stop ?? AgentStop.error,
          screen: chat.attention,
        ),
      );
    }
    return next;
  }

  /// When the hook's Allow? that Claude's own dialog follows was asked: the
  /// chat's latest, which went within the minute before with no answer from
  /// you, as the hook gives up and Claude shows its dialog (SPEC §10,
  /// *Timeout*). Null when there is none, or when you answered it: a dialog
  /// after your answer is an ask of its own.
  DateTime? _unansweredSince(
    ChatId chat,
    List<ThreadItem> pieces,
    DateTime now,
  ) {
    final hook = pieces.reversed
        .whereType<Asked>()
        .where((piece) => piece.approval.kind == ApprovalKind.hook)
        .firstOrNull;
    final wentAt = hook?.wentAt;
    if (hook == null || wentAt == null) return null;
    if (ref.read(answersProvider).contains((chat, hook.approval.id))) {
      return null;
    }
    if (now.difference(wentAt) > const Duration(minutes: 1)) return null;
    return hook.approval.requestedAt;
  }
}
