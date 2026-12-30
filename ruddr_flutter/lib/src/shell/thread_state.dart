import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/background_opened.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/chat_map.dart';
import '../model/chat_model.dart';
import '../model/chat_order.dart';
import '../model/chat_thread.dart';
import '../model/page.dart';
import '../model/goals.dart' show GoalLine;
import '../model/shortcuts.dart';
import '../model/thread.dart';
import '../widgets/reported.dart';
import 'chat_map_state.dart';
import 'composer.dart';
import 'draft_sync.dart';
import 'chat_models.dart';
import 'kept_boxes.dart';
import 'kept_sends.dart';
import 'left_kept.dart';
import 'send_to.dart';
import 'new_chat.dart';
import 'sent_once.dart';
import 'thread_acts.dart' show onItsWay, writing;
import 'time.dart';

/// The items of [thread] that arrived after its newest page and call you
/// ([callsYou]), by the ids they arrived as ([Thread.arrived],
/// [Thread.fromQueue]), but those [shows] leaves out: what a thread's To
/// the latest marks with its dot until its view has stood at its foot since
/// they came (chat.md, *Scrolled up*), the chat's and a card's alike
/// ([FollowsFoot.calls]). An older page, which comes in above, adds none.
Set<String> arrivedCalls(
  Thread thread, {
  bool Function(ThreadItem item) shows = _all,
}) => {
  for (final item in thread.items)
    if (thread.fromQueue[item.id] ?? item.id case final arrivedAs
        when thread.arrived.contains(arrivedAs) &&
            callsYou(item) &&
            shows(item))
      arrivedAs,
};

bool _all(ThreadItem item) => true;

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
    this.fromQueue = const {},
    this.taken = const {},
    this.expiry,
    this.started = false,
    this.lead,
    this.untold = const {},
    this.retryAt,
    this.far = const {},
    this.opening = false,
    this.loadingNewer = false,
    this.openings = 0,
    this.caughtUp = 0,
    this.failed,
    this.rereads = false,
    this.sends = 0,
    this.run,
  });

  /// What the subagent's run it is says of itself (A766); null until it's told,
  /// and for a chat's thread.
  final SubagentRun? run;

  /// How many times you sent a message from its box, or sent one again, in
  /// this window: each time, it goes on its way at the thread's foot, and
  /// the view goes there with it (A514). A note's send, which goes from its
  /// own place, moves no view.
  final int sends;

  /// How many times the newest page brought what came while the chat was
  /// closed, read as a kept chat opens at its foot (L186): each time, what
  /// it brought takes its place in the frame it lands in, and nothing moves
  /// (L191).
  final int caughtUp;

  final List<ThreadItem> items;

  /// The ids of the items read from a part of the chat away from its foot,
  /// which the thread opened at, as a day far up (A106), until what's read
  /// reaches the foot again; empty while what it holds reaches the foot.
  /// What it holds after the last of them is the foot's, which it keeps
  /// following the chat at, and waits below.
  final Set<String> far;

  /// Whether the thread holds a part of the chat away from its foot
  /// ([far]).
  bool get away => far.isNotEmpty;

  /// How many of [items] the thread draws: while [away], up to the last
  /// read away from the foot, with what takes its time among them, as the
  /// line of a thread started on that last one, right under it; else all of
  /// them.
  int get drawnEnd {
    if (!away) return items.length;
    var end = items.lastIndexWhere((item) => far.contains(item.id)) + 1;
    while (end > 0 &&
        end < items.length &&
        isRuddrs(items[end]) &&
        !items[end].at.isAfter(items[end - 1].at)) {
      end++;
    }
    return end;
  }

  /// Whether a part of the chat away from what's read is on its way, which
  /// the thread opens at (A106).
  final bool opening;

  /// Whether the page after what's read away from the foot is on its way.
  final bool loadingNewer;

  /// How many times the thread opened at a part of the chat away from its
  /// foot, or at its foot again from there: each time, what it draws is
  /// another part of the chat, which takes the place of what it drew.
  final int openings;

  /// When the newest page, which failed, is asked for again; null while
  /// none failed since the last that came (L100).
  final DateTime? retryAt;

  /// Why the read of what it opens with failed, as its call did (A182):
  /// its archived chat's model, or a member's fill; null while none failed
  /// since it came, and from when it's read again
  /// ([ThreadNotifier.readAgain]).
  final Object? failed;

  /// Whether its archived chat's model is read again as you asked, after
  /// its read failed, while it holds what it drew from the last (A182;
  /// [ThreadNotifier.readAgain]): its history waits for it as a thread that
  /// opens does. A kept thread whose chat opens again waits for none, as it
  /// shows what it keeps (chat.md, *It opens where you left it*).
  final bool rereads;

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

  /// When Claude starts deleting the chat's history, as its stream last said,
  /// or null before it said.
  final HistoryExpiry? expiry;

  /// Whether the stream's start came, whose day of the history's expiry
  /// shows at once, as the rest of what it brings does (A63).
  final bool started;

  /// Where the turns stand as the items begin, as the oldest page read says
  /// it (S74), with the calls of yours that each page read since names, or
  /// past [untold], as the oldest page that says it says it, when the
  /// pages before it don't; null when no page read says
  /// ([ThreadPage.lead]). The thread draws its items by it at once (A64).
  final PageLead? lead;

  /// The ids of the items that pages read before [lead]'s brought when
  /// they don't say where their turns stand, as one whose turn began
  /// further back than the server scans: up to the last of them, the
  /// thread is read as K2 reads items with no lead, and [lead] holds past
  /// it ([entriesOf]), whatever the stream takes, puts back or brings
  /// after it. Empty when [lead] holds from the first item.
  final Set<String> untold;

  Thread copyWith({
    List<ThreadItem>? items,
    Set<String>? arrived,
    bool? loaded,
    bool? atStart,
    bool? loadingOlder,
    int? pages,
    Map<String, String>? fromQueue,
    Map<String, String>? taken,
    HistoryExpiry? expiry,
    bool? started,
    Object? lead = _asItWas,
    Set<String>? untold,
    Object? retryAt = _asItWas,
    Set<String>? far,
    bool? opening,
    bool? loadingNewer,
    int? openings,
    int? caughtUp,
    Object? failed = _asItWas,
    bool? rereads,
    int? sends,
    SubagentRun? run,
  }) => Thread(
    run: run ?? this.run,
    sends: sends ?? this.sends,
    caughtUp: caughtUp ?? this.caughtUp,
    failed: identical(failed, _asItWas) ? this.failed : failed,
    rereads: rereads ?? this.rereads,
    retryAt: identical(retryAt, _asItWas) ? this.retryAt : retryAt as DateTime?,
    far: far ?? this.far,
    opening: opening ?? this.opening,
    loadingNewer: loadingNewer ?? this.loadingNewer,
    openings: openings ?? this.openings,
    items: items ?? this.items,
    arrived: arrived ?? this.arrived,
    loaded: loaded ?? this.loaded,
    atStart: atStart ?? this.atStart,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    pages: pages ?? this.pages,
    fromQueue: fromQueue ?? this.fromQueue,
    taken: taken ?? this.taken,
    expiry: expiry ?? this.expiry,
    started: started ?? this.started,
    lead: identical(lead, _asItWas) ? this.lead : lead as PageLead?,
    untold: untold ?? this.untold,
  );
}

/// What [Thread.copyWith] takes for a lead it keeps as it was, as null
/// says the oldest page doesn't say where its turns stand.
const _asItWas = Object();

/// How long a queued message the agent took waits for its message, which
/// Claude writes some milliseconds after it took it (SPEC §9.4). One Claude
/// never writes leaves as removed once this passes, and a message that comes
/// later is a new one; one pulled back into its input leaves at once (S57).
const _taking = Duration(seconds: 2);

/// How much before its queued copy Claude can stamp the line of a message
/// it took mid-turn, which it stamps when it queued it, the copy when it
/// wrote its `enqueue` (L176's probe): 29 ms on the median, 195 ms at most,
/// of 124 in the owner's transcripts. Its line takes it within this.
const _queuedFirst = Duration(seconds: 1);

/// How long a message you sent waits for the first of yours with its words
/// once the send went through, before its line says it wasn't sent (chat.md,
/// *Your message shows as you send it*), counted only while its chat is
/// caught up (S301; startup.md, *A message is on its way until a caught-up
/// server confirms or refuses it*).
const _landing = Duration(seconds: 10);

/// Numbers the messages this window sends, so that each on its way is known
/// apart, in every thread and as long as the window lasts.
var _sent = 0;

/// How long a message you sent has left to wait for its message
/// ([_landing]), and the timer counting it down while its chat is caught
/// up, none while it isn't.
class _Landing {
  _Landing(this.left);

  Duration left;
  Timer? _timer;
  DateTime? _since;

  /// Counts down from [now], calling [ended] once it ran out.
  void run(DateTime now, VoidCallback ended) {
    if (_timer != null) return;
    _since = now;
    _timer = Timer(left, ended);
  }

  /// Stops counting at [now], keeping what's left.
  void pause(DateTime now) {
    final since = _since;
    _timer?.cancel();
    _timer = null;
    _since = null;
    if (since != null) left -= now.difference(since);
    if (left.isNegative) left = Duration.zero;
  }

  void cancel() => _timer?.cancel();
}

/// Whether [item] is a message of yours on its way from this window.
bool _onItsWay(ThreadItem item) => item is YourMessage && item.sending != null;

/// Each of the chats' threads as it last stood once read, which it opens
/// from as it opens again (A425), until the window lets go of the one you
/// left longest ago ([LeftKept]).
final threadsKeptProvider = Provider<Map<ChatThreadId, Thread>>((_) => {});

/// The threads you started from this window, each with what you started
/// it with on its way, as its card draws it (A425): under the id each
/// stands by until the server names it ([starting]), then under the id it
/// named, until that thread's own takes it.
final threadStartsProvider =
    NotifierProvider<ThreadStarts, Map<ChatThreadId, List<ThreadItem>>>(
      ThreadStarts.new,
    );

class ThreadStarts extends Notifier<Map<ChatThreadId, List<ThreadItem>>> {
  @override
  Map<ChatThreadId, List<ThreadItem>> build() => const {};

  /// The threads the server named that you started from this window.
  final _here = <ChatThreadId>{};

  /// Whether you started [thread] from this window, once the server named it.
  bool startedHere(ChatThreadId thread) => _here.contains(thread);

  /// Starts [thread] with [items], your words in it on their way.
  void put(ChatThreadId thread, List<ThreadItem> items) =>
      state = {...state, thread: List.unmodifiable(items)};

  /// The server named [thread], one on its way, [named]: what it started
  /// with begins the named one.
  void named(ChatThreadId thread, ChatThreadId named) {
    _here.add(named);
    final items = state[thread];
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != thread) key: value,
      named: ?items,
    };
  }

  /// [thread]'s own took what it started with, or the start didn't go.
  void taken(ChatThreadId thread) {
    if (!state.containsKey(thread)) return;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != thread) key: value,
    };
  }
}

/// The thread of each open chat: its newest page, then what arrives live,
/// and older pages as you scroll up to them (SPEC §12.4).
final threadProvider = NotifierProvider.autoDispose
    .family<ThreadNotifier, Thread, ChatId>(ThreadNotifier.new);

/// The messages of each of a chat's threads the window shows, by the chat
/// and the thread (S94; threads.md): the chat's thread in another place
/// (AGENTS.md, Code, one core), its pages its own, what comes in it heard
/// from the chat's live tail, which leaves them out of the chat's, and
/// your words in it sent to it.
final chatThreadItemsProvider = NotifierProvider.autoDispose
    .family<ThreadNotifier, Thread, (ChatId, ChatThreadId)>(
      (of) => ThreadNotifier(of.$1, of.$2),
    );

/// A subagent's run, by its chat and its id (A766): the chat's thread in another
/// place, which you read alone. Its pages are its own, and what comes in it its
/// own stream brings, with what it says of itself ([Thread.run]).
final runThreadProvider = NotifierProvider.autoDispose
    .family<ThreadNotifier, Thread, RunOf>(
      (of) => ThreadNotifier.ofRun(of.chat, of.id),
    );

/// The thread a view of [chat] draws: of its subagent's [run], or, with none,
/// the chat's.
NotifierProvider<ThreadNotifier, Thread> viewedThread(
  ChatId chat,
  String? run,
) => run == null
    ? threadProvider(chat)
    : runThreadProvider((chat: chat, id: run));

/// Each subagent's run as it last stood, with where its view did, which it opens
/// from as it opens again, as a chat does (A766), until the window lets go of
/// the one you left longest ago ([LeftKept]).
final runsKeptProvider =
    Provider<Map<RunOf, ({Thread thread, String? before, ThreadPlace? place})>>(
      (_) => {},
    );

/// What holds the messages of [chat]'s thread [thread], or, with none, of
/// the chat, for an act of yours on one of them from what draws it.
ThreadNotifier messagesOf(WidgetRef ref, ChatId chat, ChatThreadId? thread) =>
    thread == null
    ? ref.read(threadProvider(chat).notifier)
    : ref.read(chatThreadItemsProvider((chat, thread)).notifier);

/// What the box a reply in [thread] is written in is known by, which
/// keeps it while the app runs.
KeptBox threadDraft(ChatThreadId thread) =>
    PlaceBox(DraftPlace(DraftPlaceKind.thread, thread.value));

/// What the box a message of yours in [chat] is written in is known by: in
/// [thread], its reply's; else the chat's composer's, by the key it is
/// drawn with ([keys]), whichever is open.
Object? boxOf(ChatId chat, ChatThreadId? thread, Map<ChatId, Object> keys) {
  if (thread != null) return threadDraft(thread);
  return keys[chat] ?? chat;
}

/// What the chat's live tail brings, as its thread hears it, for each of
/// its threads' own to take theirs from (S94): it lasts while either
/// listens.
final _heardProvider = Provider.autoDispose.family<_Heard, ChatId>((ref, chat) {
  final heard = _Heard();
  ref.onDispose(heard.close);
  return heard;
});

/// What the chat's live tail brings ([changes]). What of it stands in a thread
/// that no page holds, the chat's model keeps ([ChatModel.live]; A739).
class _Heard {
  final changes = StreamController<ThreadChange>.broadcast();

  void add(ThreadChange change) {
    if (!changes.isClosed) changes.add(change);
  }

  Future<void> close() => changes.close();
}

/// What [change], as the chat's live tail brings it, brings [thread]: its
/// own items, what went from the queue, and what it says of the stream.
ThreadChange _ownOf(ThreadChange change, ChatThreadId thread) => ThreadChange(
  items: change.threaded[thread] ?? const [],
  answers: change.answers,
  gone: change.gone,
  pulled: change.pulled,
  resync: change.resync,
  reread: change.reread,
  start: change.start,
  dropped: change.dropped,
);

class ThreadNotifier extends Notifier<Thread> {
  ThreadNotifier(this.chat, [this.thread]) : run = null;

  /// It for the run of a subagent of [chat]'s, by its id.
  ThreadNotifier.ofRun(this.chat, String this.run) : thread = null;

  final ChatId chat;

  /// The chat's thread it holds, for one of the chat's threads' own; null
  /// for the chat's.
  final ChatThreadId? thread;

  /// The subagent whose run it holds, by its id; null for the chat's and its
  /// threads'.
  final String? run;

  /// Whether it holds the chat's own thread.
  bool get _chats => thread == null && run == null;

  /// The chat's Allow?s and its agent's stops, as the window holds them:
  /// the chat's thread's own pieces, which a thread of it holds none of.
  List<ThreadItem> get _pieces =>
      _chats ? ref.read(attentionsProvider)[chat] ?? const [] : const [];

  /// A page of what it holds: its thread's; or the chat's, above its turn
  /// as you scroll up to it, through its history, which brings the
  /// decisions and pages its items hold for their cards (S154), by the
  /// pieces its thread draws when [pieces] (S598), as a scroll up reads
  /// it, else as the chat's map cuts its stretches; or its turn, its
  /// model's, which no read brings.
  Future<ThreadPage> _pageOf(
    Backend backend, {
    String? before,
    bool pieces = false,
  }) async {
    if (thread case final thread?) {
      return backend.threadPage(thread, before: before);
    }
    if (run case final run? when before != null) {
      return backend.subagentRunPage(chat, run, before);
    }
    if (before == null) {
      final model = ref.read(chatModelsProvider)[chat];
      if (model == null) throw StateError('no model of chat ${chat.value}');
      return _split(model.turn).page;
    }
    final history = await backend.history(chat, before, pieces: pieces);
    if (ref.mounted) {
      ref
          .read(historyHeldProvider.notifier)
          .read(
            chat,
            history,
            key: (before: before, fillKey: null),
            pieces: pieces,
          );
    }
    return history.page;
  }

  /// Where the page before the oldest read ends.
  String? _before;

  /// The pages on their way, by which they are (SPEC §12.5): a later read
  /// of one drops the answer of the one before it.
  /// - The newest page, read as the thread opens and again after a dropped
  ///   connection or a transcript switch.
  /// - The older page, or the one that failed while it waits to be asked
  ///   for again. A newest page read drops it, and its cursor with it, when
  ///   it begins and when it comes in.
  /// - The part of the chat the thread opens at away from what it holds
  ///   (A106), which the jump back to the foot drops too.
  /// - The page after what's read away from the foot, or the one that
  ///   failed while it waits to be asked for again.
  final _pages = KeyedReads<_Page>();

  /// The ids of the items the stream brought or took away since each page
  /// on its way was asked for, whose takes are newer than the page's: they
  /// go as its read ends or is dropped.
  final _heard = <_Page, Set<String>>{};

  /// When the newest page, after it failed, is asked for again.
  final _newestAgain = _Again();

  /// When the older page, after it failed, may be asked for again.
  final _olderAgain = _Again();

  /// When the page after what's read away from the foot, after it failed,
  /// may be asked for again.
  final _newerAgain = _Again();

  /// Where the foot stands in the chat's history while the thread holds a
  /// part away from it ([Thread.far]): where the page before its oldest
  /// item ends, and how its turns stand as it begins, as the thread held
  /// them there, for when it opens the foot again.
  _Foot? _foot;

  /// The cursor of the newest stretch of the chat's map that the part away
  /// from the foot read, which the page after it follows (A106).
  String? _readTo;

  /// How long each of the queued messages the agent took has left to wait
  /// for its message, by id.
  final _waits = <String, Timer>{};

  /// The copies of messages of yours that went in, by id: each one a later
  /// copy took, and each above one taken that none took ([_pair]). None
  /// waits again, though the server lists it again, as it lists one it
  /// kept until it reads its line (SPEC §21); one that none took stays,
  /// shown as sent.
  final _gone = <String>{};

  /// What each message the server put back in its agent's queue stands as now,
  /// by the id it stood under until then ([YourMessage.was]; S934).
  final _nowAs = <String, String>{};

  /// How far each copy of a message of yours took its message, by id: the
  /// stage of the copy it took ([_stageOf]). A copy takes its message once,
  /// and later only a copy of it from a stage it went past, which came
  /// after it ([_pair]).
  final _tookTo = <String, int>{};

  /// The copies of yours shown as sent, which went in with no copy of them
  /// to take their places ([_wentIn]), by id, until their own lines come:
  /// a line that took no other copy takes one such that was sent no later
  /// than it, as a page can bring a line after the stream brought a later
  /// one ([_pair]).
  final _sentAlone = <String>{};

  /// Yours on their way whose send the server hasn't answered as taken
  /// (S301): still going, as one held up by a restart, or its answer lost.
  /// The server may never have had them, so a later message's line takes
  /// none of them as gone in with it; each waits for its own line, or its
  /// 10 s.
  final _unanswered = <String>{};

  /// Yours on their way the server said it saved and hasn't typed yet
  /// (S307), each asked its fate again as the server next catches up with
  /// the chat.
  final _saved = <String>{};

  /// Yours on their way from this window that a copy the server keeps for
  /// its agent took (SPEC §21), by that kept copy's id, each with its send
  /// (A228): the kept copy is that send until a later copy of it takes it,
  /// its line by the send's id too ([_pair]), and should it leave with no
  /// line of its, yours is on its way again in its place, and the server
  /// says what became of it ([_noLine]).
  final _heldSends = <String, YourMessage>{};

  /// What an act of yours takes out of the thread from the frame of the
  /// press, by id, as the server told it last: what you queued here that Up
  /// is taking back ([takesOut]; A519), or a message Not sent that Edit is,
  /// each with what hears that it stands here again after all; and one Not
  /// sent that goes again, in whose place yours on its way stands
  /// ([Sending.kept]; S766), with none, as it stands again as its send ends
  /// ([_standsNotSent]).
  final _leaving = <String, (YourMessage, void Function(Set<String>)?)>{};

  /// Whether the server is caught up with the chat, as the thread follows
  /// it while something of yours waits on it ([_followCatchingUp]).
  ProviderSubscription<bool>? _catchingUp;

  /// Follows whether the server is caught up with the chat, from the first
  /// message of yours that waits on it until the thread goes (S301): their
  /// 10 s run only while it is, stopping as the server falls behind it, or
  /// its stream drops, and going on once it's caught up again; and one the
  /// server saved, not typed, is asked its fate again as the server catches
  /// up once more (S307).
  void _followCatchingUp() {
    _catchingUp ??= ref.listen(
      chatModelProvider(chat).select((model) => model?.caughtUp ?? false),
      (_, caughtUp) {
        final now = ref.read(clockProvider).now();
        for (final MapEntry(key: id, value: landing) in [
          ..._landings.entries,
        ]) {
          caughtUp
              ? landing.run(now, () => _notLanded(id))
              : landing.pause(now);
        }
        if (caughtUp) {
          _clearDrafts();
          final saved = [..._saved];
          _saved.clear();
          saved.forEach(_askFate);
        }
      },
    );
  }

  /// What results answered their calls with, by the call's id, from the
  /// pages the thread took and from what the stream brought: a call's result
  /// can come before the call, on a newer page, and a take of the call can
  /// come after it.
  final _answers = <String, CliAnswer>{};

  /// How long each message on its way, once its send went through or its
  /// answer was lost, has left to wait for its message, by id, counted
  /// while its chat is caught up ([_caughtUp]).
  final _landings = <String, _Landing>{};

  /// Whether the server is caught up with the chat (S301;
  /// [ChatModel.caughtUp]): its model's word, none while the store holds no
  /// model of it, as while its first after a restart is on its way.
  bool get _caughtUp => ref.read(chatModelProvider(chat))?.caughtUp ?? false;

  /// Ruddr's lines that wait for their place, by id: those of the chat's
  /// Allow?s that went, as the stream's start last brought them, and each
  /// that came since of a time the thread doesn't hold, or ahead of what its
  /// chat tells of its thread. Each takes its place among what the thread
  /// holds, by its time, as pages come in (SPEC §10; A544).
  final _lines = <String, ThreadItem>{};

  /// The lines of the chat's threads, each of which stands in what the
  /// thread holds of its time, however it came to hold it (A544); none in a
  /// thread's own.
  Iterable<ThreadLine> get _threadLines => !_chats
      ? const []
      : (ref.read(chatModelsProvider)[chat]?.threads ?? const []).map(
          threadLineOf,
        );

  /// Keeps the thread while a message of yours is on its way, so that it
  /// hears its message come, or says it didn't, while you're away from the
  /// chat, and keeps its words to send again.
  KeepAliveLink? _kept;

  @override
  Thread build() {
    _before = null;
    _dropPage(_Page.older);
    _dropPage(_Page.opening);
    _dropPage(_Page.newer);
    _foot = null;
    _readTo = null;
    _gone.clear();
    _tookTo.clear();
    _sentAlone.clear();
    _unanswered.clear();
    _saved.clear();
    _typed.clear();
    _backs.clear();
    _drafts.clear();
    _heldSends.clear();
    _keptHere.clear();
    _wentBy.clear();
    _leaving.clear();
    _nowAs.clear();
    _catchingUp = null;
    _answers.clear();
    _lines.clear();
    final backend = ref.watch(backendProvider);
    ref.onDispose(_stopWaiting);
    // A thread that goes asks for no page again.
    ref.onDispose(() {
      _newestAgain.reset();
      _olderAgain.reset();
      _newerAgain.reset();
    });
    ref.onDispose(() {
      for (final landing in _landings.values) {
        landing.cancel();
      }
      _landings.clear();
      _kept = null;
    });
    // Once nothing of yours is on its way, nor kept for its agent in the
    // place of one that was (A228), the thread goes with its chat.
    listenSelf((_, thread) {
      if (_kept != null &&
          !thread.items.any(
            (item) => _onItsWay(item) || _heldSends.containsKey(item.id),
          )) {
        _kept!.close();
        _kept = null;
      }
    });
    // One that went, or that you took back, this device keeps no more.
    listenSelf((_, thread) {
      if (_keptHere.isEmpty && _wentBy.isEmpty) return;
      final stand = {
        for (final item in thread.items)
          if (item case YourMessage(sending: Sending(:final sendId?))) sendId,
      };
      _wentBy.removeWhere((sendId, _) => !stand.contains(sendId));
      for (final sendId in _keptHere.difference(stand)) {
        _keptHere.remove(sendId);
        ref.read(keptSendsProvider).letGo(sendId);
      }
    });
    if (run case final run?) return _ofRun(backend, (chat: chat, id: run));
    final heard = ref.watch(_heardProvider(chat));
    if (thread case final thread?) {
      // A thread you started (A425): what you sent in it stands on its way
      // from the frame you sent it, and nothing is read of one the server
      // hasn't named yet; the one it named begins with it, its page taking
      // its place as it comes.
      final started = ref.read(threadStartsProvider)[thread];
      if (onItsWay(thread)) {
        ref.listen(threadStartsProvider.select((all) => all[thread]), (
          _,
          items,
        ) {
          if (items != null) state = state.copyWith(items: items);
        });
        return Thread(items: started ?? const [], loaded: true, atStart: true);
      }
      if (started != null) {
        final starts = ref.read(threadStartsProvider.notifier);
        scheduleMicrotask(() => starts.taken(thread));
        // Its first page holds them, as the server started it with them.
        _startedWith = {for (final item in started) item.id};
      }
      // It opens from memory, as a chat does (chat.md, *Every chat opens
      // at once*; A425): as it last stood, what you sent on its way left
      // to its own, while its newest page is read again, what came
      // meanwhile taking its place at once.
      final keptAll = ref.read(threadsKeptProvider);
      final kept = keptAll[thread];
      listenSelf((_, now) {
        if (now.loaded) keptAll[thread] = now;
      });
      final place = (chat: chat, thread: thread, run: null);
      final all = ref.read(leftKeptProvider)..opened(place);
      ref.onDispose(() {
        if (keptAll[thread] case final left?) {
          all.left(
            place,
            bytes: bytesOfItems(left.items),
            go: () => keptAll.remove(thread),
          );
        }
      });
      // What no page of it holds, as a reply you queued in it before it opened
      // or as you were in another chat: the chat's model has it (A739).
      final live = ref.read(chatModelsProvider)[chat]?.live[thread];
      if (kept != null && started == null) {
        final standing = [
          for (final item in kept.items)
            if (!isLiveOnly(item)) item,
        ];
        ref.listen(threadProvider(chat), (_, _) {});
        final comes = heard.changes.stream.listen(
          (change) => _arrive(_ownOf(change, thread)),
        );
        ref.onDispose(comes.cancel);
        unawaited(
          _readNewest(backend, known: standing, sent: const {}, news: false),
        );
        return Thread(
          items: _place([...standing, ...?live], _pieces),
          loaded: true,
          atStart: kept.atStart,
        );
      }
      // What comes in it, the chat's live tail brings: the chat's thread
      // stays open while it does.
      ref.listen(threadProvider(chat), (_, _) {});
      final comes = heard.changes.stream.listen(
        (change) => _arrive(_ownOf(change, thread)),
      );
      ref.onDispose(comes.cancel);
      unawaited(_readNewest(backend, known: const [], sent: const {}));
      // After what you started it with, on its way.
      return Thread(items: _place([...?started, ...?live], _pieces));
    }
    // The chat's Allow?s and its agent's stops are the window's own pieces
    // of the thread, kept as long as the window is.
    ref.listen(
      attentionsProvider.select((all) => all[chat] ?? const <ThreadItem>[]),
      (_, pieces) => _attend(pieces),
    );
    // The chat's model, as the window's one store keeps it (A131), is what
    // the thread draws: it opens from it at once, where you left it, and
    // follows what the store takes after it. Nothing is read as it opens.
    final models = ref.read(chatModelsProvider.notifier)..opens(chat);
    ref.onDispose(() => models.closes(chat));
    final follows = models.changesOf(chat).listen((change) {
      switch (change) {
        case ChatThreadChanged(change: final changed):
          _arrive(changed);
          // Its threads' own take theirs after it.
          heard.add(changed);
        case ChatModelWhole(:final model) when !state.loaded:
          state = _withFill(
            _opened(
              state.copyWith(failed: null, rereads: false),
              model,
              models.leftOf(chat),
            ),
          );
        // After a dropped stream, the chat's model whole again: what's
        // queued now, then its turn, as after the chat's stream's resync. Its
        // open threads read their newest page again, which its turn doesn't
        // hold: what their agent took or wrote meanwhile is there alone.
        case ChatModelWhole(:final model):
          if (state.rereads) state = state.copyWith(rereads: false);
          final (:page, :queued) = _split(model.turn);
          final resync = ThreadChange(
            items: queued,
            threaded: {
              for (final MapEntry(key: thread, value: items)
                  in model.live.entries)
                thread: items.where(isQueued).toList(),
            },
            resync: true,
            reread: true,
            expiry: model.expiry,
          );
          _arrive(resync);
          heard.add(resync);
          _takeTurn(page);
        // After a dropped stream, what the thread holds stands (A460;
        // phone-open/p1): none of it is taken again. As a stream that
        // brings anything, it says the server answers, so what waits to be
        // asked for again is, a fill the drop ended among it.
        case ChatModelHeld(:final expiry):
          _arrive(ThreadChange(expiry: expiry == state.expiry ? null : expiry));
          heard.add(const ThreadChange());
          final filled = _withFill(state);
          if (!identical(filled, state)) state = filled;
        case ChatTurnMoved(:final turn):
          _takeTurn(_split(turn).page);
        // A read of its fill ended: what landed draws, else its line goes,
        // and one that failed says why (A182).
        case ChatFillRead(:final failed):
          state = _withFill(state.copyWith(failed: failed), read: false);
        // Its model's read, an archived chat's, began, whatever the last
        // one's failure said, or failed (A182).
        case ChatModelReading() when state.failed != null:
          state = state.copyWith(failed: null);
        case ChatModelFailed(:final error):
          state = state.copyWith(failed: error, rereads: false);
        case ChatThreadsChanged():
          _drawLines(news: true);
        case ChatModelsDropped():
          _arrive(const ThreadChange(dropped: true));
          heard.add(const ThreadChange(dropped: true));
        default:
      }
    });
    ref.onDispose(follows.cancel);
    _standsAt = null;
    _pageStarts.clear();
    // What it draws from its top down, with where its view stands, the
    // store keeps as where you left the chat (L191).
    listenSelf((_, now) => _leave(now));
    final first = Thread(items: _place(const [], _pieces));
    final model = ref.read(chatModelsProvider)[chat];
    if (model == null) return first;
    // A member's chat draws the history above its turn as it opens, the
    // fill that landed for its key, or its line while it's read (A170).
    return _withFill(_opened(first, model, models.leftOf(chat)));
  }

  /// The run [of] as it opens: as it stood when you left it, what came since to
  /// come with its newest page; else empty until that comes.
  Thread _ofRun(Backend backend, RunOf of) {
    final keptAll = ref.read(runsKeptProvider);
    final kept = keptAll[of];
    _runOpens = true;
    _standsAt = kept?.place;
    _before = kept?.before;
    final place = (chat: chat, thread: null, run: of.id);
    final left = ref.read(leftKeptProvider)..opened(place);
    listenSelf((_, now) => _keepRun(now));
    ref.onDispose(() {
      if (keptAll[of] case (:final thread, before: _, place: _)?) {
        left.left(
          place,
          bytes: bytesOfItems(thread.items),
          go: () => keptAll.remove(of),
        );
      }
    });
    final tells = backend
        .watchSubagentRun(chat, of.id)
        .listen(
          _hearRun,
          onError: (Object error) => state = state.copyWith(failed: error),
        );
    ref.onDispose(tells.cancel);
    // A page that was on its way as you left it is asked for again, or none is.
    return kept?.thread.copyWith(
          failed: null,
          loadingOlder: false,
          opening: false,
        ) ??
        const Thread();
  }

  /// Whether its run's newest page is the first since it opened.
  var _runOpens = false;

  /// Keeps [now], its run, with where its view stands, for when it opens again.
  void _keepRun(Thread now) {
    if (!now.loaded) return;
    ref.read(runsKeptProvider)[(chat: chat, id: run!)] = (
      thread: now,
      before: _before,
      place: _standsAt,
    );
  }

  /// Takes [change], as its run's stream brings it.
  void _hearRun(SubagentRunChange change) {
    switch (change) {
      case SubagentRunTold(:final run):
        // One that can't be read has no page on its way: what it holds is all
        // there is of it.
        final settles = !state.loaded && run.unreadable;
        state = state.copyWith(
          run: run,
          failed: null,
          loaded: settles ? true : null,
          atStart: settles ? true : null,
        );
      case SubagentRunPage(:final page):
        unawaited(_takeRunPage(page));
      case SubagentRunMoved(:final change):
        _arrive(change);
    }
  }

  /// Takes [page], its run's newest, as the chat's turn is taken ([_opened]):
  /// left at its foot, it opens at its foot; left up in it, what came since
  /// waits below. A run has no map to open a part of it by, so where more than a
  /// page came between, that is read back first. What can't be read of it is
  /// read as you scroll up.
  Future<void> _takeRunPage(ThreadPage page) async {
    _dropOlder();
    final (:read, :heard) = _reading(_Page.newest);
    final known = state.items;
    final held = {for (final item in known) _taken(item)};
    var whole = page;
    while (known.isNotEmpty &&
        whole.before != null &&
        !whole.items.any((item) => held.contains(_taken(item)))) {
      final ThreadPage older;
      try {
        older = await _pageOf(
          ref.read(backendProvider),
          before: whole.before,
          pieces: true,
        );
      } catch (_) {
        break;
      }
      if (!ref.mounted || !read.lands) return;
      whole = _joinedPages(older, whole);
    }
    if (!ref.mounted || !read.lands) return;
    _ended(read);
    final atFoot = _runOpens && _standsAt?.at == null;
    _runOpens = false;
    final now = _withNewest(
      state,
      whole,
      heard,
      known: known,
      sent: const {},
      news: !atFoot,
    );
    state = atFoot ? now.copyWith(caughtUp: now.caughtUp + 1) : now;
  }

  /// [now] with the chat's fill (A170; a team member's chat, its model
  /// naming its key, [ChatModel.fillKey]): the history above its turn that
  /// its model leaves out, the one that landed for its model's key, merged
  /// whole into what the thread holds, each of its items once, by its id,
  /// unless the thread holds all of it already (A174). One that reaches
  /// above what the thread holds is taken in as the page before it is
  /// ([loadOlder]), and a scroll up reads on from its cursor; one that
  /// meets what the thread read above it brings what it adds where it
  /// stands, below that, and a scroll up reads on from where it did. While
  /// the thread holds a part away from its foot, the fill, history of the
  /// foot's, waits for the foot to open again ([_leaveFar]). With none
  /// landed, it has the store read it, when [read] ([ChatModels.readFill]),
  /// and the history's line stands over the turn while a read is on its
  /// way.
  Thread _withFill(Thread now, {bool read = true}) {
    final models = ref.read(chatModelsProvider.notifier);
    if (models.state[chat]?.fillKey == null) return now;
    final page = models.fillOf(chat)?.page;
    if (page == null) {
      if (read) models.readFill(chat);
      final reading = models.readingFill(chat) || _pages.reading(_Page.older);
      return now.loadingOlder == reading
          ? now
          : now.copyWith(loadingOlder: reading);
    }
    // What the thread holds of the fill, it holds as it does (A170, A174).
    final fill = _withRests(page.items, now.items);
    final held = {for (final item in now.items) item.id};
    final first = page.items.firstOrNull;
    if (now.away ||
        first == null ||
        fill.every((item) => held.contains(item.id))) {
      return now.loadingOlder && !_pages.reading(_Page.older)
          ? now.copyWith(loadingOlder: false)
          : now;
    }
    _pageStarts[first.id] = (page.before, page.lead);
    // Where the fill meets what the thread holds, at the first item of it
    // the thread holds: what the thread read above that stays above the
    // fill, as what's read away from the foot stays above the page read
    // after it ([loadNewer]).
    final ids = {for (final item in fill) item.id};
    final meets = now.items.indexWhere((item) => ids.contains(item.id));
    final above = now.items.take(math.max(0, meets)).toList();
    if (!above.any((item) => _paged(item) && !isRuddrs(item))) {
      _before = page.before;
      return _withOlder(now, page, const {});
    }
    _answers.addAll(page.answers);
    return now.copyWith(
      items: _place(
        _withLines([
          ...above,
          ..._pagedBefore(fill, now.items.sublist(meets), const {}),
        ], atStart: now.atStart),
        _pieces,
      ),
      loadingOlder: now.loadingOlder && _pages.reading(_Page.older),
      pages: now.pages + 1,
    );
  }

  /// [turn], a chat's model's, as a page of its thread, and the messages
  /// queued now that end it, which no page holds.
  static ({ThreadPage page, List<ThreadItem> queued}) _split(ThreadPage turn) =>
      (
        page: ThreadPage(
          items: [
            for (final item in turn.items)
              if (!isQueued(item)) item,
          ],
          before: turn.before,
          answers: turn.answers,
          lead: turn.lead,
        ),
        queued: turn.items.where(isQueued).toList(),
      );

  /// The thread as the chat opens from [model] (A131): from where you
  /// [left] it, when you did, with what came since in place below it
  /// (L191), else from its turn, the messages queued now at its foot, and
  /// the history's expiry. Its turn tells where its turns stand as it
  /// begins, so nothing waits for a page before it. Left scrolled up, a
  /// turn that moved on past all it kept while it was closed, more than a
  /// page coming, leaves what it kept where you left it, away from its foot
  /// (A106), and the turn its foot below it, so that it opens where you
  /// were and reads down what came between (L191; A249). Left at its foot,
  /// it opens at its foot.
  Thread _opened(Thread first, ChatModel model, ChatLeft? left) {
    final (:page, :queued) = _split(model.turn);
    final from = first.copyWith(
      // What the server holds goes in before what's still on its way from here,
      // as what you sent after a new chat's first message (A635).
      items: _place([...queued, ...first.items], _pieces),
      expiry: model.expiry,
      started: true,
    );
    final keptPage = left?.page;
    _readsAt = switch (left) {
      ChatLeft(place: final place?, at: final at?) => (place: place, at: at),
      _ => null,
    };
    if (keptPage == null) {
      // Where you stood, kept with none of the thread, opens it from its
      // turn (A263).
      _standsAt = left?.place;
      return _withNewest(from, page, const {}, known: const [], sent: const {});
    }
    // Opened up the thread, where you left it, what came since waits below,
    // as what arrives while you read further up does, and the way to the
    // latest marks it (L191).
    final place = _standsAt = left!.place;
    final kept = _withNewest(
      from,
      keptPage,
      const {},
      known: const [],
      sent: const {},
    );
    final opened = _withNewest(
      _awayIf(kept, page, scrolledUp: place?.at != null),
      page,
      const {},
      known: kept.items,
      sent: const {},
      news: place?.at != null,
    );
    return place?.at != null
        ? opened
        : opened.copyWith(caughtUp: kept.caughtUp + 1);
  }

  /// Takes [page], the chat's turn whole in place of the one it held, as
  /// its model tells it once the turn moved on or after a dropped stream:
  /// as the newest page read again was (L100). A page before what the
  /// thread held, on its way, is dropped: the thread may start again from
  /// the turn, but where its view stands up the thread, which stays as a
  /// part away from the foot ([_awayIf]).
  void _takeTurn(ThreadPage page) {
    _dropOlder();
    state = _withNewest(
      _awayIf(state, page, scrolledUp: _standsAt?.at != null),
      page,
      const {},
      known: state.items,
      sent: {
        for (final item in state.items)
          if (_onItsWay(item)) item.id,
      },
    );
    // A member's thread takes the fill for its turn's key, or reads it, its
    // turn having moved on or come whole again (A170).
    state = _withFill(state);
  }

  /// [held], what the thread holds, as a part of the chat away from its
  /// foot (A106) when its view stands [scrolledUp] and [turn], the chat's,
  /// moved on past all of it while the thread couldn't follow, more than a
  /// page coming, as while the chat was closed or its stream dropped: what
  /// it holds stays where you were, the turn its foot below it, and you
  /// read down what came between (L191; A249). Else [held] as it is.
  Thread _awayIf(Thread held, ThreadPage turn, {required bool scrolledUp}) {
    if (!scrolledUp || !held.loaded || held.away || turn.before == null) {
      return held;
    }
    final taken = {for (final item in turn.items) _taken(item)};
    if (held.items.any((item) => taken.contains(_taken(item)))) return held;
    return held.copyWith(
      far: {
        for (final item in held.items)
          if (_paged(item)) item.id,
      },
    );
  }

  /// The ids of the newest page the thread last took, where it ends, and
  /// how its turns stand as it begins: what of the thread it keeps as the
  /// chat's newest page (L186).
  Set<String>? _newestIds;
  String? _newestBefore;
  PageLead? _newestLead;

  /// Where each page the thread read begins, by its first item's id: where
  /// the page before it ends, and how its turns stand as it begins. What
  /// the window keeps of the thread begins at one of them (L191).
  final _pageStarts = <String, (String?, PageLead?)>{};

  /// Where the chat's view opens though the thread holds none of it, the
  /// window having let it go since you left ([LeftKept]): it's read again
  /// there ([openAt]), once.
  ({ThreadPlace place, DateTime at})? takeReadsAt() {
    final reads = _readsAt;
    _readsAt = null;
    return reads;
  }

  ({ThreadPlace place, DateTime at})? _readsAt;

  /// Where the chat's view stands, as it last said ([placeIs]), or as the
  /// window kept it as the thread opened: where a view opens.
  ThreadPlace? get standsAt => _standsAt;
  ThreadPlace? _standsAt;

  /// Takes [place] as where the chat's view stands now, which the window
  /// keeps with what the thread holds from its top down, so that the chat
  /// opens there again (L191). Where it stands, at its foot or up its
  /// thread, the window keeps as it's told, whatever of the thread it keeps
  /// with it ([_leave]), as one not yet loaded keeps none (A263).
  void placeIs(ThreadPlace? place) {
    if (place == _standsAt) return;
    _standsAt = place;
    if (thread != null) return;
    if (run != null) return _keepRun(state);
    ref.read(chatModelsProvider.notifier).stands(chat, place);
    _leave(state);
  }

  /// Keeps what [now] draws from its newest page on, or from where the
  /// page its view's top stands in begins, or the page its turn's start
  /// does when no page says where its turns stand, as the chat's newest
  /// page in [pages], with where its view stands, while it's kept: what
  /// the stream brought after it too, but none of what only the window or
  /// the live tail holds. One away from the chat's foot keeps what it draws
  /// there, from where the page its view's top stands in begins, else from
  /// its first, and none of the foot below it, which the chat's turn brings
  /// as it opens again (A106; A249).
  void _leave(Thread now) {
    final ids = _newestIds;
    final models = ref.read(chatModelsProvider.notifier);
    if (ids == null ||
        thread != null ||
        !models.state.containsKey(chat) ||
        !now.loaded) {
      return;
    }
    final end = now.drawnEnd;
    // A newest page the thread draws none of, as a turn whose only reply
    // Ruddr drops, begins where what it draws ends: what's kept is the
    // page the view's top stands in, down to there (A263).
    final held = now.away
        ? end
        : now.items.indexWhere((item) => ids.contains(item.id));
    final newest = held < 0 ? end : held;
    // From the top of the view, when that's above the newest page, or away
    // from the foot: from where the page that holds it begins (L191).
    var (from, before, lead) = now.away
        ? (0, _before, now.lead)
        : (newest, _newestBefore, _newestLead);
    final top = switch (_standsAt) {
      final place? => now.items.indexWhere((item) => item.id == place.top),
      null => -1,
    };
    if (top >= 0 && top < newest) {
      for (var at = top; at >= 0; at--) {
        if (_pageStarts[now.items[at].id] case (final cursor, final starts)) {
          (from, before, lead) = (at, cursor, starts);
          break;
        }
      }
    }
    models.leave(
      chat,
      ChatLeft(
        ThreadPage(
          items: [
            for (final item in now.items.sublist(from, end))
              if (!isLiveOnly(item) &&
                  !isWindows(item) &&
                  item is! ApprovalLine)
                item,
          ],
          before: before,
          lead: lead,
        ),
        _standsAt,
      ),
    );
  }

  /// [items], each where the chat's transcript has it, with the window's own
  /// [pieces] in place of those they had. What of yours waits to go in
  /// ([waitsToGoIn]) stands under all the rest, in the order you sent it:
  /// its line comes after every line the thread holds, so what its agent
  /// writes meanwhile comes in above it, and the thread reads as it will
  /// when the chat opens again (A514). An Allow? that waits for your answer
  /// sits under everything, since what it asks about can come after it,
  /// until its line comes, which takes its place at once, whether or not its
  /// row still lists it; a stop sits where its time puts it, until its line
  /// takes its place so too.
  static List<ThreadItem> _place(
    List<ThreadItem> items,
    List<ThreadItem> pieces,
  ) {
    final lined = {
      for (final item in items)
        if (item is ApprovalLine) item.approval.id,
    };
    final over = {
      for (final item in items)
        if (item case Stopped(kept: true, :final id)) id,
    };
    return [
      ...withLines(
        [
          for (final item in items)
            if (standsInChat(item) && !(item is Pause && item.starting)) item,
        ],
        [
          for (final piece in pieces)
            if (piece is Pause ||
                (piece is Stopped && !over.contains(piece.id)))
              piece,
        ],
      ),
      ...items.where(waitsToGoIn),
      for (final piece in pieces)
        if (piece case Asked(:final approval) when !lined.contains(approval.id))
          piece,
    ];
  }

  /// Takes [lines], the lines of the chat's Allow?s that went as its
  /// stream's start brings them, in place of those it brought before, so
  /// that one that went while the window couldn't hear comes back where its
  /// card was ([_drawLines]).
  void _takeLines(List<ApprovalLine> lines, {required bool news}) {
    _lines
      ..removeWhere((_, line) => line is ApprovalLine)
      ..addAll({for (final line in lines) line.id: line});
    _drawLines(news: news);
  }

  /// Draws each of Ruddr's lines the thread holds the time of and doesn't
  /// hold yet ([_withLines]), once the newest page is in. As [news], after
  /// the stream's start, it opens in.
  void _drawLines({required bool news}) {
    if (!state.loaded) return;
    final known = {for (final item in state.items) item.id};
    final items = _withLines(
      state.items,
      atStart: state.atStart,
      far: state.far,
    );
    if (identical(items, state.items)) return;
    state = state.copyWith(
      items: _place(items, _pieces),
      arrived: {
        ...state.arrived,
        if (news)
          for (final item in items)
            if (!known.contains(item.id)) item.id,
      },
    );
  }

  /// [items] with each of Ruddr's lines they don't hold whose time they do
  /// ([TimesHeld]): those kept until then ([_lines]) and the chat's threads'
  /// ([_threadLines]). One of another time comes with its page, as one of a
  /// time between what's read away from the foot, [far], and the foot does.
  /// A thread's line is its thread's alone once that is told: what was kept
  /// for it until then goes.
  List<ThreadItem> _withLines(
    List<ThreadItem> items, {
    required bool atStart,
    Set<String> far = const {},
  }) {
    final threadLines = _threadLines.toList();
    for (final line in threadLines) {
      _lines.remove(line.id);
    }
    final held = {for (final item in items) item.id};
    final times = _times(items, atStart: atStart, far: far);
    if (!times.any) return items;
    final placed = [
      for (final line in [..._lines.values, ...threadLines])
        if (!held.contains(line.id) && times.hold(line)) line,
    ];
    return placed.isEmpty ? items : withLines(items, placed);
  }

  /// The times of the chat [items] hold, with what's read away from its foot,
  /// [far].
  static TimesHeld _times(
    List<ThreadItem> items, {
    required bool atStart,
    required Set<String> far,
  }) => TimesHeld(
    items,
    atStart: atStart,
    farEnd: far.isEmpty
        ? 0
        : items.lastIndexWhere((item) => far.contains(item.id)) + 1,
  );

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

  /// What [item] is known by where a page meets what the thread holds: its
  /// id and its time, as a page's card come back to the chat keeps its id at
  /// a later time (S114, L146).
  /// What a thread you started stood with as it opened (A425), your
  /// message on its way among them, which its first page holds as the
  /// server started it: they give the page their place.
  Set<String> _startedWith = const {};

  static (String, int) _taken(ThreadItem item) =>
      (item.id, item.at.microsecondsSinceEpoch);

  void _arrive(ThreadChange change) {
    // A stream that dropped brings nothing, and says nothing of the server
    // answering: the window's foot says the server is out of reach, for
    // the whole app (loading.md).
    if (change.dropped) return;
    if (change.expiry case final expiry?) {
      state = state.copyWith(expiry: expiry);
    }
    // What the stream's start brings is what the chat holds as the thread
    // opens, not news: it takes its place at once, whether it comes before
    // the newest page or after it, and what comes after it opens in (A63).
    if (change.start) state = state.copyWith(started: true);
    final news = !change.start;
    if (change.answers.isNotEmpty) _answer(change.answers);
    if (change.lines.isNotEmpty) _takeLines(change.lines, news: news);
    if (change.resync) {
      _requeue(change.items);
    } else {
      _take(change, news: news);
    }
    // A stream that reconnects or brings anything says the server answers:
    // a page that failed is asked for again at once.
    // A chat's turn comes whole in its model again instead ([_takeTurn]).
    if (thread != null && (change.reread || _newestAgain.waiting)) {
      _readAgain();
    } else if (_olderAgain.waiting) {
      _dropOlder();
    }
    if (_newerAgain.waiting) _dropNewer();
  }

  /// Reads what it opens with again, whose read failed ([Thread.failed];
  /// A182), as the store has it: its archived chat's model, while the
  /// store holds none, which the store says is on its way again, whatever
  /// the thread held of it before; else a member's fill, on its way again
  /// from now.
  void readAgain() {
    if (state.failed == null) return;
    // Its stream ended as it failed.
    if (run != null) return ref.invalidateSelf();
    final models = ref.read(chatModelsProvider.notifier);
    if (!models.state.containsKey(chat)) {
      models.readAgain(chat);
      // On its way again, as the store said, which took its failure.
      if (state.loaded && state.failed == null) {
        state = state.copyWith(rereads: true);
      }
    } else {
      state = _withFill(state.copyWith(failed: null));
    }
  }

  /// Reads the newest page again, as after a dropped connection.
  void _readAgain() {
    _dropOlder();
    _newestAgain.stop();
    if (state.retryAt != null) state = state.copyWith(retryAt: null);
    unawaited(
      _readNewest(
        ref.read(backendProvider),
        known: state.items,
        sent: {
          for (final item in state.items)
            if (_onItsWay(item)) item.id,
        },
      ),
    );
  }

  /// Takes [answers], what results answered their calls with as the stream
  /// brings them: each of those calls the thread holds takes its answer, and
  /// so does each take of them that comes later.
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

  /// Reports a page that couldn't be read.
  static void _failed(Object error, StackTrace stack) {
    reportError(error, stack, "while following a chat's thread");
  }

  /// What you queued here that waits in the agent's own queue, which Up
  /// takes back: none the server keeps for its agent ([YourMessage.held]), and
  /// no ask you sent from elsewhere ([YourMessage.fromAsk]).
  List<YourMessage> get inQueue => [
    for (final item in state.items)
      if (item case final YourMessage message
          when message.queued && !message.held && !message.fromAsk)
        message,
  ];

  /// Takes [messages] of yours out of here, back to their box: what you
  /// queued ([inQueue]), as Up does (shell.md, *Up takes the queue back*;
  /// A519), or one Not sent, as Edit does (S766). They leave from the frame
  /// of the press, as what the server says was pulled back does. What of
  /// them stands here after all comes back: what [standAgain] says, and what
  /// the server lists again after a dropped connection, which [stands]
  /// hears.
  void takesOut(
    List<YourMessage> messages, {
    required void Function(Set<String> ids) stands,
  }) {
    if (messages.isEmpty) return;
    final ids = [for (final message in messages) message.id];
    _take(ThreadChange(gone: ids, pulled: ids), news: true);
    for (final message in messages) {
      _leaving[message.id] = (message, stands);
    }
  }

  /// What your message [id] stands as now: [id], or what the server put it back
  /// as since, for what holds it from before ([takesOut]).
  String nowOf(String id) => switch (_nowAs[id]) {
    final now? => nowOf(now),
    null => id,
  };

  /// What of [items] the server put back in its agent's queue, by the id each
  /// stood under until then ([YourMessage.was]; S934), whose place it takes.
  /// What of it you're taking back stays out of here under its new id too.
  Map<String, YourMessage> _putBackIn(List<ThreadItem> items) {
    final again = <String, YourMessage>{};
    for (final item in items) {
      if (item case YourMessage(:final id, :final was?)) {
        again[was] = item;
        _nowAs[was] = id;
        if (_tookTo[was] case final took?) _tookTo[id] ??= took;
        if (_leaving.remove(was) case (_, final stands)?) {
          _leaving[id] = (item, stands);
        }
      }
    }
    return again;
  }

  /// Those of [ids] taken out of here ([takesOut]) weren't taken back: each
  /// stands here again, but one the server said went since.
  void standAgain(Set<String> ids) {
    if (!ref.mounted) return;
    final back = [for (final id in ids) ?_leaving.remove(id)?.$1];
    if (back.isNotEmpty) _take(ThreadChange(items: back), news: true);
  }

  /// Takes [queued], every message queued now, in place of those the thread
  /// had queued. One of yours that isn't among them went while the window
  /// couldn't hear: it waits for its line, which comes with the newest page
  /// if the agent took it, until that page is in. Another agent's that isn't
  /// goes at once, its line coming with that page too, or its new id, as from
  /// a server updated since, standing among them (A525). One that went in
  /// doesn't come back ([_gone]), one put back in the queue takes the place it
  /// had ([_putBackIn]), and what is new pairs by order ([_pair]).
  void _requeue(List<ThreadItem> queued) {
    _stopWaiting();
    final again = _putBackIn(queued);
    // What you were taking back as the connection dropped, the list has the
    // last word on; what goes again stays out until its send ends.
    final leaving = {..._leaving};
    _leaving.clear();
    final stands = <void Function(Set<String>), Set<String>>{};
    for (final item in queued) {
      switch (leaving[item.id]) {
        case (_, final heard?):
          stands.putIfAbsent(heard, () => {}).add(item.id);
        case (_, null) when item is YourMessage:
          _leaving[item.id] = (item, null);
        default:
      }
    }
    for (final MapEntry(key: heard, value: ids) in stands.entries) {
      heard(ids);
    }
    final now = {
      for (final item in queued)
        if (!_leaving.containsKey(item.id)) item.id: item,
    };
    final known = {for (final item in state.items) item.id};
    final left = <String, String>{
      for (final item in state.items)
        if (item case YourMessage(queued: true, :final id, :final text)
            when !now.containsKey(id) &&
                !_gone.contains(id) &&
                !again.containsKey(id))
          id: text,
    };
    final items = [
      for (final item in state.items)
        if (again[item.id] case final putBack?)
          ?now.remove(putBack.id)
        else if (!isQueued(item) || left.containsKey(item.id))
          item
        else
          ?now.remove(item.id),
    ];
    final came = [
      for (final item in now.values)
        if (!_gone.contains(item.id)) item,
    ];
    final arrived = {
      ...state.arrived,
      if (state.loaded)
        for (final item in came)
          if (!known.contains(item.id)) item.id,
    };
    final fromQueue = _drawnAsBefore(again);
    final taken = {...left};
    state = state.copyWith(
      items: _place(
        _pair(
          [...items, ...came],
          fresh: {
            for (final item in came)
              if (!known.contains(item.id)) item.id,
          },
          inPlace: true,
          drawn: known,
          fromQueue: fromQueue,
          arrived: arrived,
          taken: taken,
        ),
        _pieces,
      ),
      arrived: arrived,
      fromQueue: fromQueue,
      taken: taken,
    );
  }

  /// [Thread.fromQueue] with what was put back in the queue, [again], each
  /// drawn as it was where it stood ([_putBackIn]).
  Map<String, String> _drawnAsBefore(Map<String, YourMessage> again) => {
    ...state.fromQueue,
    for (final item in state.items)
      if (again[item.id] case final now?)
        now.id: state.fromQueue[item.id] ?? item.id,
  };

  /// Where [item] is on its way in, when it is a copy of a message of yours
  /// (A73): 0 on its way from this window, 1 kept by the server for its
  /// agent (SPEC §21), 2 in Claude's queue, 3 its line, which waits for
  /// nothing; null for any other item.
  static int? _stageOf(ThreadItem item) => switch (item) {
    YourMessage(sending: _?) => 0,
    YourMessage(held: true) => 1,
    YourMessage(queued: true) => 2,
    YourMessage() => 3,
    _ => null,
  };

  /// Pairs the copies of your messages among [items] by order (A73; the
  /// owner's answer to chat/p5, C): your messages go in in the order you
  /// sent them, so each copy from a later stage ([_stageOf]), in the order
  /// they came, takes the oldest waiting copy with its words, the first
  /// from the top as [_matchOf] finds it, that was sent no later than it
  /// (Claude's queued copy, for its line, no later than [_queuedFirst] after
  /// it), each taken once; and a message taken means every one waiting above
  /// it went in too, matched or not, which then shows as sent, right above
  /// it. A copy takes
  /// its message once, and later only a copy of it from a stage it went
  /// past, which came after it ([_tookTo]); one on its way from this window
  /// only a copy new to the thread, of [sendable] when given, takes, since
  /// its time is the window's own. Neither one that went in nor one shown
  /// as sent waits again ([_gone]), though one shown as sent is still its
  /// own line's to take when that line comes later ([_sentAlone]).
  ///
  /// A new copy of the [fresh] ones that waits too goes where the one it
  /// took was, [inPlace], when that one was on its way from this window or
  /// it is Claude's queued one, so that the waiting stay in the order they
  /// were sent; else, and a line always, it stays where it came, which is
  /// where the transcript has it (A514). One that takes one [drawn] before is
  /// drawn as that one was ([fromQueue]) and doesn't open in ([arrived]),
  /// unless its place is past others of those drawn ([_passes]): that one
  /// folds away where it was, and it opens in where it stands. One taken no
  /// longer waits for its line ([taken]), nor for its send's answer.
  List<ThreadItem> _pair(
    List<ThreadItem> items, {
    required Set<String> fresh,
    required bool inPlace,
    required Set<String> drawn,
    required Map<String, String> fromQueue,
    required Set<String> arrived,
    required Map<String, String> taken,
    Set<String>? sendable,
  }) {
    final list = [...items];
    bool waits(ThreadItem item) =>
        (_stageOf(item) ?? 3) < 3 && !_gone.contains(item.id);
    if (!list.any((item) => waits(item) || _sentAlone.contains(item.id))) {
      return list;
    }
    final takers =
        [
          for (final (index, item) in list.indexed)
            if (item is YourMessage &&
                (_stageOf(item) ?? 0) > 0 &&
                !_gone.contains(item.id))
              (index: index, item: item),
        ]..sort((a, b) {
          final byTime = a.item.at.compareTo(b.item.at);
          return byTime != 0 ? byTime : a.index.compareTo(b.index);
        });
    for (final (index: _, :item) in takers) {
      if (_gone.contains(item.id)) continue;
      final stage = _stageOf(item)!;
      final took = _tookTo[item.id] ?? -1;
      if (took >= stage - 1) continue;
      final isNew = fresh.contains(item.id);
      // What it may take: a waiting copy from a stage before its own and
      // past the one it took, sent no later than it; one on its way from
      // this window, which only a new copy takes; and one that went in
      // unmatched, whose own line, which took no other, still takes it.
      bool mayTake(YourMessage other) {
        // One the server says never went in is no copy of another by its
        // words: only what goes under its own send's id takes it (S766).
        if (other.id == item.id || other.notSent != null) return false;
        if (_sentAlone.contains(other.id)) {
          return stage == 3 && took < 0 && !other.at.isAfter(item.at);
        }
        final at = _stageOf(other)!;
        if (!waits(other)) return false;
        if (at >= stage || at <= took) return false;
        return switch (at) {
          0 => isNew && (sendable?.contains(other.id) ?? true),
          // Claude's queued copy, which its line can be stamped before.
          2 when stage == 3 => !other.at.isAfter(item.at.add(_queuedFirst)),
          _ => !other.at.isAfter(item.at),
        };
      }

      // A copy that says which send of yours it is takes that one alone,
      // never another by its words (S307): one from a stage before its own
      // and past the one it took, or one that went in unmatched, for its
      // own line.
      final byId = item.sendId;
      bool takesById(YourMessage other) {
        if (other.id == item.id) return false;
        final sendId =
            other.sending?.sendId ??
            other.sendId ??
            _heldSends[other.id]?.sending?.sendId;
        if (sendId != byId) return false;
        if (_sentAlone.contains(other.id)) return stage == 3 && took < 0;
        if (!waits(other)) return false;
        // One Not sent goes again as any you send: a copy the server keeps
        // of it then, on whichever device, takes it.
        if (other.notSent != null) return item.notSent == null && took < 0;
        final at = _stageOf(other)!;
        return at < stage &&
            at > took &&
            (at != 0 || (sendable?.contains(other.id) ?? true));
      }

      final String? pick;
      if (byId != null) {
        pick = list.whereType<YourMessage>().where(takesById).firstOrNull?.id;
      } else {
        final waiting = [
          for (final other in list.whereType<YourMessage>())
            if (mayTake(other)) other,
        ];
        pick = _matchOf(item.text, [
          for (final each in waiting)
            (
              id: each.id,
              text: each.text,
              notSent: each.sending?.notSent ?? false,
            ),
        ]);
      }
      if (pick == null) continue;
      final at = list.indexWhere((each) => each.id == pick);
      final picked = list[at] as YourMessage;
      // A copy the server keeps for its agent that takes yours on its way
      // from this window is its send now (A228); one a later copy takes
      // went in, and its send with it.
      _heldSends.remove(pick);
      if (stage == 1 && picked.sending != null) _heldSends[item.id] = picked;
      // Every one waiting above it that it could take by its words went in
      // too; one already Not sent stopped waiting, and stays so, to send
      // again; and one whose send's answer was lost may never have gone
      // (S301). One that says which send it is took that one alone.
      final wentIn = [
        for (var above = 0; byId == null && above < at; above++)
          if (list[above] case final YourMessage other
              when mayTake(other) &&
                  !_sentAlone.contains(other.id) &&
                  !_unanswered.contains(other.id) &&
                  !(other.sending?.notSent ?? false))
            _wentIn(other, taken),
      ];
      final went = {for (final each in wentIn) each.id};
      final elsewhere =
          (stage == 3 || picked.notSent != null) &&
          _passes(list, item, picked, drawn.difference(went));
      // A line that takes one shown as sent took its message whole.
      _tookTo[item.id] = _sentAlone.remove(pick) ? 2 : _stageOf(picked)!;
      _gone.add(pick);
      _landings.remove(pick)?.cancel();
      _waits.remove(pick)?.cancel();
      taken.remove(pick);
      // One that waited to go again went in, its answer lost or still to
      // come.
      if (picked.sending?.waits ?? false) _backs.remove(pick)?.complete(true);
      // It arrived when the one it took did ([Thread.fromQueue]).
      if (isNew &&
          !elsewhere &&
          !fromQueue.containsKey(item.id) &&
          (drawn.contains(pick) || fromQueue.containsKey(pick))) {
        fromQueue[item.id] = fromQueue[pick] ?? pick;
        arrived.remove(item.id);
      }
      if (isNew &&
          inPlace &&
          (stage == 2 || (stage < 3 && picked.sending != null))) {
        list.removeWhere((each) => each.id == item.id);
        list[list.indexWhere((each) => each.id == pick)] = item;
      } else {
        list.removeWhere((each) => each.id == pick);
      }
      if (wentIn.isNotEmpty) {
        list
          ..removeWhere((each) => went.contains(each.id))
          ..insertAll(list.indexWhere((each) => each.id == item.id), wentIn);
      }
    }
    return list;
  }

  /// Whether [line], a line of yours, or one that waits as it goes again,
  /// stands among [list] past one of those [drawn] from where [copy], the
  /// copy of it it takes, stands: above one of yours sent before it that
  /// still waits, as one whose send never reached the server; or under what
  /// came since one that waited no more.
  static bool _passes(
    List<ThreadItem> list,
    YourMessage line,
    YourMessage copy,
    Set<String> drawn,
  ) {
    final at = list.indexWhere((each) => each.id == copy.id);
    final came = list.indexWhere((each) => each.id == line.id);
    // Whether each stands above one at [place], which [waits] or not: what
    // waits stands under all the rest ([_place]).
    bool above(int index, int place, {required bool waits}) =>
        waitsToGoIn(list[index]) == waits ? index < place : waits;
    final waited = waitsToGoIn(copy), waits = waitsToGoIn(line);
    for (final (index, each) in list.indexed) {
      if (index == at || index == came || !drawn.contains(each.id)) continue;
      if (each is Asked) continue;
      if (above(index, at, waits: waited) != above(index, came, waits: waits)) {
        return true;
      }
    }
    return false;
  }

  /// [message], a copy of yours that went in with no copy of it to take its
  /// place, as sent: its send answered, and waiting no more ([taken]), but
  /// for its own line, should that come later ([_sentAlone]).
  YourMessage _wentIn(YourMessage message, Map<String, String> taken) {
    _gone.add(message.id);
    _sentAlone.add(message.id);
    _heldSends.remove(message.id);
    _landings.remove(message.id)?.cancel();
    _waits.remove(message.id)?.cancel();
    taken.remove(message.id);
    return YourMessage(
      id: message.id,
      at: message.at,
      text: message.text,
      images: message.images,
      sendId: message.sending?.sendId ?? message.sendId,
      goal: message.goal,
    );
  }

  /// Which of [sent], your messages in the order you sent them, a message
  /// of [text] the transcript brings is (A66's review): the first with its
  /// very words, as [_same] reads them; else the first with its words as
  /// [_words] reads them that is still on its way, one already Not sent
  /// only when no other is, so that the transcript's copies take their
  /// messages in the order they went.
  static String? _matchOf(
    String text,
    List<({String id, String text, bool notSent})> sent,
  ) {
    final same = _same(text);
    for (final each in sent) {
      if (_same(each.text) == same) return each.id;
    }
    final words = _words(text);
    final like = [
      for (final each in sent)
        if (_words(each.text) == words) each,
    ];
    return (like.where((each) => !each.notSent).firstOrNull ?? like.firstOrNull)
        ?.id;
  }

  /// [text] as the transcript brings it back when it keeps its words: with
  /// no space or line break at its ends, such as one you sent after the
  /// last line, and with each of Windows' line breaks as one.
  static String _same(String text) => text.replaceAll('\r\n', '\n').trim();

  /// [text]'s words as the transcript can bring them back, which a message
  /// of yours is known by: its images and its blank lines aside (A66), as
  /// Claude writes its own `[Image #1]` for an image it attaches and drops
  /// the blank lines of such a message (S78's probe), and the server draws
  /// one it can't show as `[image]`; each line with its runs of spaces as
  /// one and none at its ends, as one you sent after the last line, and
  /// each of Windows' line breaks as one.
  static String _words(String text) => [
    for (final line
        in text
            .replaceAll(_imageMarks, '')
            .replaceAll('\r\n', '\n')
            .split('\n'))
      if (line.replaceAll(_spaces, ' ').trim() case final words
          when words.isNotEmpty)
        words,
  ].join('\n');

  /// Claude's mark of an image it attached, and the server's of one it
  /// can't show.
  static final _imageMarks = RegExp(r'\[Image #\d+\]|\[image\]');

  /// A run of spaces or tabs.
  static final _spaces = RegExp(r'[ \t]+');

  /// Begins reading [page]: its read, and the ids the stream brings or
  /// takes away while it's on its way.
  ({KeyedRead<_Page> read, Set<String> heard}) _reading(_Page page) =>
      (read: _pages.begin(page), heard: _heard[page] = <String>{});

  /// Ends [read], its key's newest, with what the stream brought while it
  /// was on its way.
  void _ended(KeyedRead<_Page> read) {
    read.end();
    _heard.remove(read.key);
  }

  /// Drops [page]'s read on its way, if one is, with what the stream
  /// brought meanwhile.
  void _dropPage(_Page page) {
    _pages.drop(page);
    _heard.remove(page);
  }

  /// Drops the older page on its way, if one is: its answer, and the cursor
  /// it brings, may not fit the thread the newest page leaves. One that
  /// failed waits no more: the view asks for it again while it stands at
  /// the thread's top.
  void _dropOlder() {
    _olderAgain.stop();
    if (!_pages.reading(_Page.older)) return;
    _dropPage(_Page.older);
    state = state.copyWith(loadingOlder: false);
  }

  /// Drops the page after what's read away from the foot, if one is on its
  /// way, as [_dropOlder] does the older one's.
  void _dropNewer() {
    _newerAgain.stop();
    if (!_pages.reading(_Page.newer)) return;
    _dropPage(_Page.newer);
    state = state.copyWith(loadingNewer: false);
  }

  /// Reads the newest page and takes it in (SPEC §12.4), as the thread opens
  /// and again after a dropped connection. Its items take the place of what
  /// the thread had of them, in the page's order: each as the page has it,
  /// unless the stream brought a newer take, or took it away, while the page
  /// was on its way. What came while the window couldn't hear opens in, each
  /// item where its time puts it. All the thread read stays when the page
  /// reaches what the thread held as the page was asked for, the [known]
  /// items in their order, where one of its items is one of them by its id
  /// and its time, and what it held before the first of them the page holds
  /// stays before the page, though the stream took that one away since: a
  /// page's card come back to the chat keeps its id at a later time, a new
  /// item there (L146). Else the thread starts again from the page, so that scrolling up
  /// reads what lies between, keeping only what no page holds and what the
  /// stream brought meanwhile. Each call, the page's and the thread's, takes
  /// what its result answered it, as the page's results or those the
  /// thread took before say it, but a take the stream brought meanwhile.
  /// Your messages pair by order ([_pair]): a line new to the thread takes
  /// one on its way from this window only of those [sent] before the page
  /// was asked for, and one that left a queue unheard goes unless its line
  /// is on the page. A page that moved from this chat since the chat took it
  /// leaves its card, whichever of the page and the stream brought its
  /// move's line (S114). One that fails is asked for again while the thread
  /// is held ([_Again]), and at once when the stream reconnects or brings
  /// anything, until one comes: the first of a run is reported. What it
  /// brings new opens in unless it isn't [news] ([_withNewest]).
  Future<void> _readNewest(
    Backend backend, {
    required List<ThreadItem> known,
    required Set<String> sent,
    bool news = true,
  }) async {
    final (:read, :heard) = _reading(_Page.newest);
    final ThreadPage page;
    try {
      page = await _pageOf(backend);
    } catch (error, stack) {
      if (ref.mounted && read.lands) {
        _ended(read);
        if (_newestAgain.first) _failed(error, stack);
        // The thread says when it asks again, while it waits (L100).
        final wait = _newestAgain.after(_readAgain);
        state = state.copyWith(
          retryAt: ref.read(clockProvider).now().add(wait),
        );
      }
      return;
    }
    if (!ref.mounted || !read.lands) return;
    _ended(read);
    _newestAgain.reset();
    if (state.retryAt != null) state = state.copyWith(retryAt: null);
    final caught = _withNewest(
      state,
      page,
      heard,
      known: known,
      sent: sent,
      news: news,
    );
    state = news ? caught : caught.copyWith(caughtUp: caught.caughtUp + 1);
  }

  /// [from] with [page], the chat's newest, taken in as [_readNewest]
  /// says, but what the stream took since it was asked for, [heard]: the
  /// page the thread read, or the one the window kept of an active chat
  /// as the thread opens (L186). What it brings that the thread didn't
  /// hold opens in when it's [news], and takes its place at once when it
  /// isn't, as what came while a kept chat was closed.
  Thread _withNewest(
    Thread from,
    ThreadPage page,
    Set<String> heard, {
    required List<ThreadItem> known,
    required Set<String> sent,
    bool news = true,
  }) {
    _newestIds = {for (final item in page.items) item.id};
    _newestBefore = page.before;
    _newestLead = page.lead;
    if (page.items.firstOrNull case final first?) {
      _pageStarts[first.id] = (page.before, page.lead);
    }
    _olderAgain.reset();
    _dropPage(_Page.older);
    _answers.addAll(page.answers);
    final held = {for (final item in page.items) _taken(item)};
    bool holds(ThreadItem item) => held.contains(_taken(item));
    final had = {for (final item in from.items) item.id: item};
    // A page that moved from this chat since the chat took it leaves its
    // card, whichever of the page and the stream brought its move's line;
    // the page's take of that card is an old one, and a card the stream
    // brought as the page came back stays where the thread holds it (S114).
    final left = _leftIn([...page.items, ...from.items]);
    final standing = [
      for (final item in _once(page.items))
        if (!_isLeft(item, left)) item,
    ];
    final stands = {for (final item in standing) item.id};
    // What a rest of the page stands for, which the thread held as lines,
    // as its turn before held them, goes: the rest stands for its places now
    // (A170; A174).
    final rests = page.items.whereType<RunRest>().toList();
    // The page's items in its order, each as the stream last brought it if
    // it did while the page was on its way, and none it took away meanwhile.
    final fresh = [
      for (final item in standing)
        if (!heard.contains(item.id))
          answeredBy(item, _answers)
        else
          ?had[item.id],
    ];
    final loaded = from.loaded;
    final reaches = page.before == null || known.any(holds);
    final restarts = loaded && !reaches;
    // While the thread holds a part of the chat away from its foot, only the
    // foot starts again from the page: what's read away from it stays as it
    // is, and the foot below it begins where the page does (A106).
    final keepsFar = restarts && from.away;
    final far = <String>{
      if (keepsFar)
        for (final item in from.items.take(from.drawnEnd)) item.id,
    };
    // What the thread read before the first item of it the page holds stays
    // before the page, in its order.
    final anchor = loaded && reaches ? known.indexWhere(holds) : -1;
    final before = <String>{
      if (anchor > 0)
        for (final item in known.take(anchor)) item.id,
    };
    // A page that holds the first item the thread read, and items above it,
    // as a model whose fill reaches higher after a drop (A170), is where
    // the thread begins now: a scroll up reads on from its cursor.
    final reachesAbove =
        anchor == 0 &&
        page.items.indexWhere((item) => _taken(item) == _taken(known.first)) >
            0;
    final older = <ThreadItem>[];
    final rest = <ThreadItem>[];
    final startedWith = _startedWith;
    _startedWith = const {};
    for (final item in [
      for (final item in from.items)
        if (!stands.contains(item.id)) ..._beside(item, rests),
    ]) {
      if (stands.contains(item.id) ||
          _isLeft(item, left) ||
          startedWith.contains(item.id)) {
        continue;
      }
      if (restarts &&
          !isLiveOnly(item) &&
          !heard.contains(item.id) &&
          !far.contains(item.id)) {
        continue;
      }
      (before.contains(item.id) ? older : rest).add(
        heard.contains(item.id) ? item : answeredBy(item, _answers),
      );
    }
    if (keepsFar) {
      _foot = (
        before: page.before,
        atStart: page.before == null,
        lead: page.lead,
        untold: const {},
      );
    } else if (!loaded || restarts || reachesAbove) {
      _before = page.before;
    }
    final atStart = keepsFar
        ? from.atStart
        : loaded && reaches
        ? from.atStart || page.before == null
        : page.before == null;
    final arrived = {
      ...from.arrived,
      if (loaded && news)
        for (final item in fresh)
          if (!had.containsKey(item.id)) item.id,
    };
    final fromQueue = {...from.fromQueue};
    final taken = {...from.taken};
    // Your messages pair by order, a page's line taking only what was on
    // its way from this window before the page was asked for.
    final paired = _pair(
      _place(
        _withLines(
          [...older, ...merged(fresh, rest)],
          atStart: atStart,
          far: keepsFar ? far : from.far,
        ),
        _pieces,
      ),
      fresh: {
        for (final item in fresh)
          if (!had.containsKey(item.id)) item.id,
      },
      sendable: sent,
      inPlace: false,
      drawn: had.keys.toSet(),
      fromQueue: fromQueue,
      arrived: arrived,
      taken: taken,
    );
    // One that left a queue while the window couldn't hear, whose line this
    // page doesn't bring, didn't go in: it goes ([_requeue]); one the server
    // kept for its agent in the place of yours on its way from this window
    // gives it its place back, as its wait for its line ends ([_noLine]).
    for (final id in taken.keys) {
      if (!_waits.containsKey(id) && _heldSends.containsKey(id)) {
        _waits[id] = Timer(Duration.zero, () => _noLine(id));
      }
    }
    final unheard = {
      for (final id in taken.keys)
        if (!_waits.containsKey(id)) id,
    };
    taken.removeWhere((id, _) => unheard.contains(id));
    final items = [
      for (final item in paired)
        if (!unheard.contains(item.id)) item,
    ];
    // Read again after a drop where no page the thread read says where its
    // turns stand, one that says leads from its first item, and what the
    // thread read before it is read as K2 reads (A64).
    final adopts = loaded && reaches && from.lead == null && page.lead != null;
    final untold = keepsFar
        ? from.untold
        : !loaded || !reaches
        ? const <String>{}
        : adopts
        ? before
        : from.untold;
    return from.copyWith(
      items: items,
      arrived: arrived,
      fromQueue: fromQueue,
      taken: taken,
      loaded: true,
      atStart: atStart,
      loadingOlder: false,
      pages: from.pages + 1,
      // Where the turns stand as the items begin: as the page says when the
      // thread starts from it or had none, else as the thread had it.
      lead: keepsFar
          ? from.lead
          : reachesAbove
          ? _joined(page.lead, from.lead)
          : loaded && reaches && !adopts
          ? _joined(from.lead, page.lead)
          : page.lead,
      untold: untold,
    );
  }

  /// What of [item] no rest of [rests] stands for (A170; A174): none of
  /// a line one stands for, a rest of the thread with only its places none
  /// stands for, each stretch of them one rest, and anything else whole: a
  /// line with no place, as everything Ruddr adds is, no rest stands for.
  static List<ThreadItem> _beside(ThreadItem item, List<RunRest> rests) {
    if (rests.isEmpty) return [item];
    if (item is RunRest) {
      return item.keeping(
        (at) => !rests.any(
          (rest) => rest.id != item.id && rest.holds(item.runId, at),
        ),
      );
    }
    return rests.any((rest) => rest.covers(item)) ? const [] : [item];
  }

  /// [page] as [items], what the thread holds, hold what it holds too
  /// (A170; A174), each place of a run once: each line of it a rest of
  /// [items] stands for given back to the rest, which stands where the
  /// first of them did; and each of its own rests standing for only the
  /// places of its run [items] holds neither as lines nor in a rest, each
  /// stretch of them one rest, with what [items] holds of the others in
  /// their places among them. What the thread draws stays as it is.
  static List<ThreadItem> _withRests(
    List<ThreadItem> page,
    List<ThreadItem> items,
  ) {
    final kept = items.whereType<RunRest>().toList();
    final drawn = {
      for (final item in items)
        if (item is! RunRest && item.runId != null && item.runAt != null)
          (item.runId, item.runAt): item,
    };
    final given = <String>{};
    final withRests = <ThreadItem>[];
    for (final item in page) {
      if (item is! RunRest) {
        final rest = kept.where((rest) => rest.covers(item)).firstOrNull;
        if (rest == null) {
          withRests.add(item);
        } else if (given.add(rest.id)) {
          withRests.add(rest);
        }
        continue;
      }
      final (run, from) = (item.runId, item.runAt);
      if (run == null || from == null) {
        withRests.add(item);
        continue;
      }
      // Its places in turn: a free one joins the stretch going on, and one
      // the thread holds ends it, what holds it standing there.
      var start = -1;
      void stretchTo(int end) {
        if (start < 0) return;
        withRests.add(item.stretch(start, end));
        start = -1;
      }

      for (var at = from; at < from + item.count; at++) {
        final line = drawn[(run, at)];
        final rest = line == null
            ? kept
                  .where((rest) => rest.id != item.id && rest.holds(run, at))
                  .firstOrNull
            : null;
        if (line == null && rest == null) {
          if (start < 0) start = at;
          continue;
        }
        stretchTo(at);
        final holder = line ?? rest!;
        if (given.add(holder.id)) withRests.add(holder);
      }
      stretchTo(from + item.count);
    }
    return withRests;
  }

  /// Takes [change] as the live tail brings it: what is new in it opens in,
  /// once the newest page is in, when it is [news].
  void _take(ThreadChange change, {required bool news}) {
    // One that brings none, such as a draft's, leaves the thread as it is.
    if (change.items.isEmpty && change.gone.isEmpty) return;
    final again = _putBackIn(change.items);
    change.gone
      ..forEach(_leaving.remove)
      ..forEach(_lines.remove);
    // A page on its way holds an older take of each of them.
    final heard = [for (final item in change.items) item.id, ...change.gone];
    for (final MapEntry(key: page, value: since) in _heard.entries) {
      if (_pages.reading(page)) since.addAll(heard);
    }
    final gone = change.gone.toSet();
    // Those of them pulled back into the agent's input, which no message of
    // theirs comes to take the places of: they leave at once.
    final pulled = change.pulled.toSet();
    // The queued messages that went, but not pulled back, which come again
    // where the agent took them, in this change or a later one: those the
    // thread had, and those this change brings and takes at once, as Claude
    // writes a message it queues and takes as its turn ends, such as a
    // background task's.
    final taken = <String, String>{
      ...state.taken,
      for (final item in [...state.items, ...change.items])
        if (item case YourMessage(
          queued: true,
          :final id,
          :final text,
        ) when gone.contains(id) && !_gone.contains(id) && !pulled.contains(id))
          id: text,
    };
    // A queued message the agent took stays queued until its message comes,
    // which then takes its place; one that went in shown as sent stays; and one
    // put back in the queue stands where it stood.
    final next = [
      for (final item in state.items)
        if (again[item.id] case final putBack?)
          putBack
        else if (!gone.contains(item.id) ||
            taken.containsKey(item.id) ||
            _gone.contains(item.id))
          item,
    ];
    final held = {for (final item in state.items) item.id};
    final arrived = {...state.arrived};
    final fromQueue = _drawnAsBefore(again);
    final fresh = <String>{};
    final times = _times(state.items, atStart: state.atStart, far: state.far);
    for (final brought in change.items) {
      // A take of a call answered before reads as answered.
      final item = answeredBy(brought, _answers);
      // A copy of yours that went in doesn't come back (SPEC §21).
      if (_gone.contains(item.id)) continue;
      // Told again as you take it back or send it again, it stays out.
      if (_leaving[item.id] case (_, final stands)?) {
        if (item case YourMessage(queued: true)) {
          _leaving[item.id] = (item, stands);
          continue;
        }
        _leaving.remove(item.id);
      }
      final at = next.indexWhere((old) => old.id == item.id);
      if (at >= 0) {
        next[at] = item;
        continue;
      }
      // One of a time the thread doesn't hold comes with its page, and a
      // thread's line, which says nothing before its thread is told, opens in
      // as it is ([_drawLines]).
      if (state.loaded &&
          isRuddrs(item) &&
          (!times.hold(item) ||
              item is ThreadLine &&
                  !_threadLines.any((line) => line.id == item.id))) {
        _lines[item.id] = item;
        continue;
      }
      // Each stands where the chat's transcript has it (A544): a thread's
      // line under what it started from (threads.md, *The chat shows its line
      // alone*), an Allow?'s and a page's move to another chat where their
      // cards were (SPEC §10; S114), and what of yours waits under them all
      // ([_place]), as under a move to another agent, which your message
      // moved the chat to and is typed after (A458).
      next.insert(placeOf(next, item), item);
      // A message shows once, by its id, whichever of the page and the
      // stream brings it first; a new one opens in, unless it takes the
      // place of a copy of its message the window drew ([_pair]).
      fresh.add(item.id);
      if (state.loaded && news) arrived.add(item.id);
    }
    // What was pulled back leaves, whether the thread held it or this change
    // brought it: its words are in the agent's box.
    next.removeWhere((item) => pulled.contains(item.id));
    pulled.forEach(_heldSends.remove);
    // A page that moved to another chat takes its card from this one, as a
    // read of it after shows it, its move's line in its place (S114).
    final left = _leftIn(change.items);
    if (left.isNotEmpty) next.removeWhere((item) => _isLeft(item, left));
    // Your messages pair by order, either copy come first.
    final shown = _pair(
      next,
      fresh: fresh,
      inPlace: true,
      drawn: held,
      fromQueue: fromQueue,
      arrived: arrived,
      taken: taken,
    );
    // Each the agent took now waits for its message, which a later change
    // can bring.
    for (final id in taken.keys) {
      if (state.taken.containsKey(id)) continue;
      _waits[id] = Timer(_taking, () => _noLine(id));
    }
    state = state.copyWith(
      // What comes takes its time among the window's own pieces: an Allow?
      // that waits stays under it.
      items: _place(shown, _pieces),
      arrived: arrived,
      fromQueue: fromQueue,
      taken: taken,
    );
  }

  /// The page [item] says moved from this chat to another, and when, when it
  /// is the line of that move (S114); null for any other.
  ({PageId page, DateTime at})? _movedAway(ThreadItem item) => switch (item) {
    PageLine(
      :final page,
      entry: PageEntry(kind: PageEntryKind.move, :final fromChat, :final at),
    )
        when fromChat == chat =>
      (page: page, at: at),
    _ => null,
  };

  /// When each page last moved from this chat to another, by the lines of
  /// those moves among [items] and those of a time the thread doesn't hold
  /// yet (S114).
  Map<PageId, DateTime> _leftIn(Iterable<ThreadItem> items) {
    final left = <PageId, DateTime>{};
    for (final item in [...items, ..._lines.values]) {
      if (_movedAway(item) case (
        :final page,
        :final at,
      ) when !(left[page]?.isAfter(at) ?? false)) {
        left[page] = at;
      }
    }
    return left;
  }

  /// Whether [item] is the card of a page that moved from this chat after the
  /// chat took it, by when each page last moved away, [left] ([_leftIn]): its
  /// move's line stands in its place. A page that came back since has a card
  /// from then, which stays (S114).
  static bool _isLeft(ThreadItem item, Map<PageId, DateTime> left) =>
      switch (item) {
        PageCard(:final page, :final at) => left[page]?.isAfter(at) ?? false,
        _ => false,
      };

  /// The queued copy of yours [id] went, and its message hasn't come for
  /// as long as one the agent took waits ([_taking]), or the newest page,
  /// read again as the window couldn't hear, doesn't bring it. One the
  /// server kept for its agent in the place of yours on its way from this
  /// window ([_heldSends]) gives it its place back: it is on its way again,
  /// where it waited, its 10 s long run, and the server says what became
  /// of it as of one whose 10 s ran out ([_askFate]), once caught up with
  /// the chat (A228): refused, it goes back to its box, with why; canceled
  /// on any device, it leaves; left in its agent's box, its line says Not
  /// sent, with Send again (S335). Any other leaves as removed ([_letGo]).
  void _noLine(String id) {
    _waits.remove(id);
    final message = _heldSends.remove(id);
    final sending = message?.sending;
    if (!ref.mounted) return;
    if (message == null ||
        sending == null ||
        !state.items.any((item) => item.id == id)) {
      return _letGo(id);
    }
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == id)
            YourMessage(
              id: id,
              at: item.at,
              text: message.text,
              images: message.images,
              goal: message.goal,
              sending: sending.standing(
                behind: true,
                notSent: false,
                waits: false,
              ),
            )
          else
            item,
      ],
      taken: {
        for (final MapEntry(:key, :value) in state.taken.entries)
          if (key != id) key: value,
      },
    );
    _land(id, after: Duration.zero);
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
    _heldSends.remove(id);
    _letGo(id);
  }

  /// Sends [text] to the chat's agent, and shows it at once, on its way,
  /// where it will land: under the line of what the agent does now, with
  /// what you queued, while the agent works or something of yours waits;
  /// at the thread's end otherwise (chat.md, *Your message shows as you send
  /// it*). The first of yours with its words that comes after it takes its
  /// place. A send the server refuses leaves none of it, and throws. A
  /// command, for the agent's screen (/) or its shell (!), goes alone: the
  /// transcript never brings it back as yours, so none of it shows. Its
  /// [images] go with it, and it shows them on its way; and so do the
  /// [chips] you picked in it (A175), which it shows in the agent's own
  /// form, as its line comes back from the agent ([writtenFor]), and the
  /// bubble draws them back as their chips. One that [keepsDraft] leaves
  /// the chat's draft as it is, as a note sent to the chat does (L153), and
  /// its Send again does too. Its first copy takes its place by its send's
  /// id when the copy carries one, else by its words; past its 10 s, the
  /// server says what became of it ([_askFate]; S307). One that sets a
  /// goal or a loop, [goal], its words led by its agent's command [lead]
  /// code units long, as `/goal ` or `/loop 5m `, isn't such a command:
  /// its agent writes it back as your message (S531), so it shows on its
  /// way as that copy will, its words alone under its goal's line, and
  /// takes its place by its send's id (A368's answer).
  Future<void> send(
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool keepsDraft = false,
    GoalLine? goal,
    int lead = 0,
  }) async {
    if (thread == null && goal == null && _isCommand(text)) {
      return ref
          .read(draftSyncProvider)
          .send(
            chat,
            text,
            images: images,
            chips: chips,
            keepsDraft: keepsDraft,
          );
    }
    final id = 'sending:${_sent++}';
    final sendId = newSendId();
    final kind = ref
        .read(chatsProvider)
        .value
        ?.where((each) => each.id == chat)
        .firstOrNull
        ?.kind;
    final shown = text.substring(lead);
    final shownChips = [for (final chip in chips) chip.movedBy(-lead)];
    final message = YourMessage(
      id: id,
      at: ref.read(clockProvider).now(),
      text: kind == null
          ? shown
          : writtenFor(shown, shownChips, ref.read(agentProvider(kind))),
      goal: goal,
      sending: Sending(
        behind: _behind(state.items),
        images: images,
        words: text,
        chips: chips,
        sendId: sendId,
        keepsDraft: keepsDraft,
      ),
    );
    _show(message, goes: !keepsDraft);
    await _sendOut(
      id,
      text,
      images,
      chips: chips,
      sendId: sendId,
      keepsDraft: keepsDraft,
    );
  }

  /// Whether [text] is a command for the agent's screen (/) or its shell (!).
  static bool _isCommand(String text) =>
      text.startsWith('/') || text.startsWith('!');

  /// Whether a message you send now waits behind the turn its agent is at,
  /// as its machine tells it (chat-list/p2 A; A162), or the one its pause
  /// waits to end ([Chat.turnOpen]; S379), since a command left in the
  /// background keeps none; or behind others of yours among [items].
  bool _behind(List<ThreadItem> items) =>
      (ref
              .read(chatsProvider)
              .value
              ?.any((each) => each.id == chat && each.turnOpen) ??
          false) ||
      items.any(
        (item) =>
            item is YourMessage &&
            (item.waiting || (item.sending?.behind ?? false)),
      );

  /// Sends [id], a message of yours that wasn't sent, again as it was, its
  /// images and its send's id too, which the server types once (S301): its
  /// line goes, and the first of yours with its words has 10 s again once
  /// the send went through. It goes on its way at the thread's end
  /// ([_againAtTheEnd]). A send the server refuses leaves none of it, and
  /// throws; one of a message the server keeps ([YourMessage.notSent]),
  /// which sends what it kept, leaves it Not sent, with why (S766).
  Future<void> sendAgain(String id) async {
    final message = notSentOf(id);
    if (message == null) return;
    final kept = message.sending == null;
    // As the server kept it.
    final sending =
        message.sending ??
        Sending(
          behind: true,
          chips: message.chips,
          sendId: message.sendId,
          keepsDraft: true,
          kept: id,
        );
    if (kept) {
      _kept ??= ref.keepAlive();
      _leaving[id] = (message, null);
    }
    await _sendOut(
      _againAtTheEnd(message, sending),
      sending.words ?? message.text,
      sending.images,
      chips: sending.chips,
      sendId: sending.sendId,
      keepsDraft: sending.keepsDraft,
      before: _wentBy[sending.sendId] ?? DraftAsSent(null),
      kept: sending.kept,
      at: ref.read(clockProvider).now(),
    );
  }

  /// Keeps what the thread holds, its view gone meanwhile or not, until what
  /// it returns is called: as Edit under a message waits for its images.
  void Function() keeps() => ref.keepAlive().close;

  /// The message of yours [id] while it says it wasn't sent, this window's
  /// own or one the server keeps so, which hasn't gone since; null for any
  /// other.
  YourMessage? notSentOf(String id) => state.items
      .whereType<YourMessage>()
      .where(
        (item) =>
            item.id == id &&
            !state.taken.containsKey(id) &&
            (item.notSent != null || (item.sending?.notSent ?? false)),
      )
      .firstOrNull;

  /// Puts [message], one that wasn't sent, on its way again as [sending] has
  /// it, and returns the id it goes by: where it is when it ends the thread,
  /// drawn as it was, else at its end, as one you send now, since its line
  /// comes after all that came under it (A514): it folds away where it was
  /// and opens in there, and the view goes with it ([Thread.sends]).
  String _againAtTheEnd(YourMessage message, Sending sending) {
    state = state.copyWith(sends: state.sends + 1);
    final under = state.items
        .skipWhile((item) => item.id != message.id)
        .skip(1)
        .any((item) => item is! Asked);
    if (!under && message.sending != null) {
      _restate(message.id, notSent: false);
      return message.id;
    }
    final others = [
      for (final item in state.items)
        if (item.id != message.id) item,
    ];
    final id = 'sending:${_sent++}';
    state = state.copyWith(
      items: _place([
        ...others,
        YourMessage(
          id: id,
          at: ref.read(clockProvider).now(),
          text: message.text,
          images: message.images,
          goal: message.goal,
          sending: Sending(
            behind: _behind(others),
            images: sending.images,
            words: sending.words,
            chips: sending.chips,
            sendId: sending.sendId,
            keepsDraft: sending.keepsDraft,
            kept: sending.kept,
          ),
        ),
      ], _pieces),
      arrived: {...state.arrived, if (under && state.loaded) id},
      fromQueue: under
          ? null
          : {...state.fromQueue, id: state.fromQueue[message.id] ?? message.id},
    );
    return id;
  }

  /// [id], a message Not sent that went again ([Sending.kept]), didn't go:
  /// it stands Not sent where it is, for [why] when the server refused it,
  /// else as it said before. False for one the server said went meanwhile,
  /// which waits for its copy, as any that went.
  bool _standsNotSent(String id, {String? why}) {
    final told = _leaving.remove(_sendingOf(id)?.sending?.kept)?.$1;
    if (told == null) return false;
    _unanswered.remove(id);
    _saved.remove(id);
    _landings.remove(id)?.cancel();
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == id)
            why == null ? told : told.notSentFor(why)
          else
            item,
      ],
      fromQueue: {
        for (final MapEntry(:key, :value) in state.fromQueue.entries)
          if (key != id) key: value,
        // One that had folded away from where it was is drawn as it went.
        if (state.arrived.contains(id)) told.id: id,
      },
    );
    return true;
  }

  /// Shows [message], yours on its way, where it will land, and keeps the
  /// thread while it is; the view [goes] with it, as you send it from its
  /// box ([Thread.sends]). One that waits no more stands [among] the rest, by
  /// its time.
  void _show(YourMessage message, {bool goes = false, bool among = false}) {
    _kept ??= ref.keepAlive();
    state = state.copyWith(
      items: _place(
        among ? merged(state.items, [message]) : [...state.items, message],
        _pieces,
      ),
      arrived: {...state.arrived, if (state.loaded) message.id},
      sends: goes ? state.sends + 1 : null,
    );
  }

  /// Gives [text] and [images], the message [id] on its way, to the server,
  /// with its [sendId], until it answers ([_untilTaken]): from then on, the
  /// first of yours with its words has 10 s to come while its chat is
  /// caught up, and then the server says what became of it. One the server
  /// refuses leaves the thread, and its refusal goes on; one you took back
  /// ends here. One whose answer was lost where it can't go again, as to an
  /// older server, waits its 10 s too, never handed back, as the server may
  /// have typed it ([answerLost]; A338). One the last start left [waited]
  /// for the server already, by the draft it first went by, and one you send
  /// again went [before] by its own: neither is a Send pressed in its box,
  /// which keeps what you wrote there since (A612). One the server
  /// [kept] as Not sent, by its id there, goes as the server kept it
  /// ([Backend.sendAgain]), and refused, stands Not sent again
  /// ([_standsNotSent]). It goes [at] the time you sent it again, else its
  /// own.
  Future<void> _sendOut(
    String id,
    String text,
    List<YourImage> images, {
    List<MessageChip> chips = const [],
    String? sendId,
    bool keepsDraft = false,
    DraftAsSent? waited,
    DraftAsSent? before,
    String? kept,
    DateTime? at,
  }) async {
    _unanswered.add(id);
    // Its box, whose draft goes with it: its thread's reply's, or the
    // chat's.
    final box = boxOf(chat, thread, ref.read(chatKeysProvider));
    final sync = ref.read(draftSyncProvider);
    final wentBy = waited ?? before;
    final draft = wentBy ?? sync.asSent(box);
    if (sendId != null) _wentBy[sendId] = draft;
    final bool lost;
    try {
      lost = await answerLost(() async {
        if (kept != null) {
          await _untilTaken(
            id,
            (_) => ref.read(backendProvider).sendAgain(chat, kept),
            draft: draft,
            waited: false,
            at: at,
          );
          return;
        }
        switch (thread) {
          // In a thread of the chat, tagged with it (S94): an act of yours
          // on its row, which counts the reply and opens it again in the
          // frame you send it (A425), as your words show on their way.
          case final thread?:
            // As your acts on it make it: a reply on the way before this
            // one counts already, so this one counts after it.
            final acts = ref.read(actsProvider.notifier);
            final row = switch (ref
                .read(chatModelsProvider)[chat]
                ?.threads
                .where((each) => each.id == thread)
                .firstOrNull) {
              final told? => acts.over(chatThreadActs, [
                told,
              ], (each) => each.id).single,
              null => null,
            };
            final now = ref.read(clockProvider).now();
            final backend = ref.read(backendProvider);
            final from = sync.sending(box, waited: wentBy);
            await acts.act(
              [if (row != null) writing(row, at: now)],
              () async => switch (await _untilTaken(
                id,
                (late) => from(
                  (box) => backend.writeInThread(
                    thread,
                    text,
                    images: images,
                    chips: chips,
                    sendId: sendId,
                    box: box,
                  ),
                  sendId: sendId,
                  late: late,
                ),
                draft: draft,
                waited: waited != null,
                at: at,
              )) {
                (:final made) => made,
                // The server's row counts it already.
                null => throw const TakenBack(),
              },
              // The server's answer counts its reply: it stands until the
              // server's row reaches that count.
              landed: (written) => [
                if (row != null)
                  writing(row, at: now, counted: written.replies),
              ],
            );
          case null:
            // One that waited, or that you send again, may come after a draft
            // written since, on another device too, which the window can't
            // know yet: it leaves the draft, which goes once it went, by its
            // answer or its line, while it's still its own words.
            var left = false;
            await _untilTaken(
              id,
              (late) => sync.send(
                chat,
                text,
                images: images,
                chips: chips,
                sendId: sendId,
                keepsDraft: keepsDraft || (left = late || before != null),
              ),
              draft: draft,
              waited: waited != null,
              at: at,
            );
            if (left && !keepsDraft) _clearsDraft(draft);
        }
      });
    } on Refused catch (refused) {
      if (kept != null) {
        if (!ref.mounted) return;
        if (!_standsNotSent(
          id,
          why: refused is TakenBack ? null : refused.reason,
        )) {
          _restate(id, waits: false);
          _land(id);
        }
        return;
      }
      _unanswered.remove(id);
      if (ref.mounted) {
        state = state.copyWith(
          items: [
            for (final item in state.items)
              if (item.id != id) item,
          ],
        );
      }
      if (refused is TakenBack) return;
      rethrow;
    }
    if (!ref.mounted) return;
    if (lost && kept == null && sendId != null) _keptHere.add(sendId);
    // One the server keeps stands as it told it last, where its answer was
    // lost and it can't go again by itself, unless it said it went.
    if (lost && kept != null && _standsNotSent(id)) return;
    // Its answer lost, it waits for its message, as one that went does.
    if (!lost) _unanswered.remove(id);
    _restate(id, waits: false);
    _land(id);
  }

  /// [id], on its way, waits [after], 10 s ([_landing]) unless said, for
  /// its message while its chat is caught up.
  void _land(String id, {Duration after = _landing}) {
    if (!ref.mounted || !state.items.any((item) => item.id == id)) return;
    _followCatchingUp();
    final landing = _landings[id] = _Landing(after);
    if (_caughtUp) {
      landing.run(ref.read(clockProvider).now(), () => _notLanded(id));
    }
  }

  /// [id]'s 10 s ran out with none of its message come, its chat caught
  /// up: the server says what became of it ([_askFate]).
  void _notLanded(String id) {
    _landings.remove(id);
    _askFate(id);
  }

  /// Asks the server what became of [id], a message of yours on its way,
  /// by its send's id, and goes by its word (S307): typed, it waits for
  /// the item it became, which takes its place by its id; saved, it stays
  /// on its way, asked again as the server next catches up; refused, it
  /// goes back to its box, with why in the server's words; canceled, as
  /// Cancel took it back on any device, it leaves (SPEC §21; A228); and of
  /// one the caught-up server holds no record, its line says it wasn't
  /// sent, with Send again under the same id, over a restart of the app too
  /// ([KeepsSends.keepNotSent]; A592). One with no id, or an ask the
  /// server doesn't answer, is asked again as it next catches up.
  Future<void> _askFate(String id) async {
    final sendId = _sendingOf(id)?.sending?.sendId;
    if (sendId == null) return _restate(id, notSent: true);
    final SendFate fate;
    try {
      fate = await ref.read(backendProvider).sendFate(chat, sendId);
    } catch (_) {
      if (ref.mounted) _saved.add(id);
      return;
    }
    if (!ref.mounted) return;
    final message = _sendingOf(id);
    if (message == null || (message.sending?.notSent ?? false)) return;
    switch (fate) {
      case SendTyped():
        // Its line comes, unless it stands above what the thread holds, as
        // one typed long before: yours goes then, the chat holding it.
        if (!_typed.add(id)) {
          _typed.remove(id);
          takenBack(id);
        } else {
          _land(id);
        }
      case SendSaved():
        _saved.add(id);
      case SendRefused(:final reason):
        _backToItsBox(message, why: reason);
      case SendCanceled():
        takenBack(id);
      case SendUnknown():
        _restate(id, notSent: true);
        _keptHere.add(sendId);
        ref.read(keptSendsProvider).keepNotSent(_sendOf(message, sendId));
    }
  }

  /// The sends' ids of yours this device keeps with nothing of them going, until
  /// the thread holds them no more: each whose answer was lost where it can't
  /// go again, until the server says what became of it, and each that stands
  /// Not sent (A592).
  final _keptHere = <String>{};

  /// The box's draft each message of yours first went by, by its send's id,
  /// which holds its own words, for Send again to go by.
  final _wentBy = <String, DraftAsSent>{};

  /// [message], yours, under [sendId], as this device keeps it: sent [at], or
  /// at its own time.
  KeptSend _sendOf(YourMessage message, String sendId, {DateTime? at}) {
    final sending = message.sending!;
    return KeptSend(
      sendId: sendId,
      at: at ?? message.at,
      words: sending.words ?? message.text,
      images: sending.images,
      chips: sending.chips,
      box: ref.read(draftSyncProvider).placeOf(_boxOf(message)),
      to: ToChat(
        chat,
        thread: thread,
        shown: message.text,
        goal: message.goal,
        keepsDraft: sending.keepsDraft,
      ),
    );
  }

  /// The box [message], yours on its way, was written in, which one that
  /// leaves it as it is, as a note sent from Notes, wasn't.
  Object? _boxOf(YourMessage message) => message.sending!.keepsDraft
      ? null
      : boxOf(chat, thread, ref.read(chatKeysProvider));

  /// The message of yours [id] while it is on its way, none once it's
  /// gone.
  YourMessage? _sendingOf(String id) => state.items
      .whereType<YourMessage>()
      .where((item) => item.id == id && item.sending != null)
      .firstOrNull;

  /// Takes [message] out of the thread and gives its words and images back
  /// to the box it was written in, as a refused send does, which says
  /// [why] under it (A228), if it was.
  void _backToItsBox(YourMessage message, {String? why}) {
    // One the server keeps stands Not sent, its words where they were.
    if (_standsNotSent(message.id, why: why)) return;
    _unanswered.remove(message.id);
    _saved.remove(message.id);
    _landings.remove(message.id)?.cancel();
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id != message.id) item,
      ],
    );
    _giveBack(message, why: why);
  }

  /// Sends [kept], a message of yours to this chat or in this thread that
  /// waited for the server as the window last closed, on under the id it
  /// went with (A515), drawn on its way where it will land; nothing for one
  /// whose line the thread holds. One the server refuses, or that waited
  /// too long, goes back to its box, with why. One that stood Not sent
  /// stands so again, and one the server may take twice doesn't go: the
  /// server says what became of it ([_askFate]; A592). One that never went, as
  /// it [waited] for no server but its chat to start (A635), goes as any you
  /// send; a command, for its agent's screen, shows no more ([send]).
  Future<void> goOn(KeptSend kept, ToChat to, {bool waited = true}) async {
    final sends = ref.read(keptSendsProvider);
    if (state.items.any(
      (item) => item is YourMessage && item.sendId == kept.sendId,
    )) {
      return sends.letGo(kept.sendId);
    }
    final draft = DraftAsSent.kept(kept);
    if (waited && !to.keepsDraft) {
      ref
          .read(draftSyncProvider)
          .goesOn(boxOf(chat, thread, ref.read(chatKeysProvider)), draft);
    }
    final message = YourMessage(
      id: 'sending:${_sent++}',
      at: kept.at,
      text: to.shown,
      goal: to.goal,
      sending: Sending(
        behind: !kept.notSent && _behind(state.items),
        images: kept.images,
        words: kept.words,
        chips: kept.chips,
        sendId: kept.sendId,
        keepsDraft: to.keepsDraft,
        notSent: kept.notSent,
      ),
    );
    if (kept.notSent) {
      _wentBy[kept.sendId] = draft;
      _keptHere.add(kept.sendId);
      return _show(message, among: true);
    }
    if (!waited && thread == null && _isCommand(kept.words)) {
      final sync = ref.read(draftSyncProvider);
      final keeps = ref.keepAlive();
      try {
        await sends.until(
          kept,
          (_) => sync.send(
            chat,
            kept.words,
            images: kept.images,
            chips: kept.chips,
            keepsDraft: true,
            sendId: kept.sendId,
          ),
        );
        sync.wentLate(chat, draft);
      } on Refused catch (refused) {
        _giveBack(message, why: refused.reason);
      } finally {
        keeps.close();
      }
      return;
    }
    _show(message);
    if (waited && !ref.read(sendsAgainProvider)) {
      _wentBy[kept.sendId] = draft;
      _keptHere.add(kept.sendId);
      _unanswered.add(message.id);
      return _land(message.id, after: Duration.zero);
    }
    try {
      await _sendOut(
        message.id,
        kept.words,
        kept.images,
        chips: kept.chips,
        sendId: kept.sendId,
        keepsDraft: to.keepsDraft,
        waited: waited ? draft : null,
        before: waited ? null : draft,
      );
    } on Refused catch (refused) {
      if (ref.mounted) _giveBack(message, why: refused.reason);
    }
  }

  /// Takes [id], a message of yours that waits for the server, back into
  /// the box it was written in, as Cancel under it does (A515), or one that
  /// says it wasn't sent, as Edit does: it goes no more, held behind what its
  /// box still writes too ([DraftSync.sendFrom]). One the server keeps as Not
  /// sent stands so again ([_standsNotSent]).
  void cancelSend(String id) {
    final message = _sendingOf(id);
    if (message == null) return;
    final sending = message.sending!;
    if (!sending.waits && !sending.notSent) return;
    if (sending.sendId case final sendId?) {
      ref.read(keptSendsProvider).drop(sendId);
    }
    _backs.remove(id)?.complete(false);
    _backToItsBox(message);
  }

  /// Lets go of [draft], the chat's as you sent a message that waited for
  /// the server, once the chat is caught up ([DraftSync.wentLate]).
  void _clearsDraft(DraftAsSent draft) {
    if (!ref.mounted) return;
    _drafts.add(draft);
    _followCatchingUp();
    if (_caughtUp) _clearDrafts();
  }

  void _clearDrafts() {
    final drafts = [..._drafts];
    _drafts.clear();
    for (final draft in drafts) {
      ref.read(draftSyncProvider).wentLate(chat, draft);
    }
  }

  /// The chat's draft as you sent each message that waited and went, until
  /// the chat is caught up ([_clearsDraft]).
  final _drafts = <DraftAsSent>[];

  /// What ends the going again of each of yours that waits for the server,
  /// by id, with whether it went: its line came ([_pair]), or you took it
  /// back ([cancelSend]).
  final _backs = <String, Completer<bool>>{};

  /// Gives [call], your message [id] on its way, to the server until it
  /// answers, told whether it waited before, and answers what it made, or
  /// nothing once its line came first, which says that it went (A515;
  /// chat.md, *Your message shows as you send it*): an answer lost goes
  /// again by itself under its id once the server is back, and this device
  /// keeps it meanwhile ([KeepsSends.until]); one the last start left
  /// [waited] so. While it waits, its line says so, with Cancel
  /// ([Sending.waits]). One canceled on another device while its answer was
  /// lost goes no more. To a server that may take one twice, a lost answer
  /// throws.
  Future<({T made})?> _untilTaken<T>(
    String id,
    Future<T> Function(bool late) call, {
    required DraftAsSent draft,
    required bool waited,
    DateTime? at,
  }) async {
    final message = _sendingOf(id);
    final sendId = message?.sending?.sendId;
    if (message == null || sendId == null) return (made: await call(false));
    final backend = ref.read(backendProvider);
    final keeps = ref.read(keptSendsProvider);
    final send = _sendOf(message, sendId, at: at);
    // One that stood Not sent is on its way again from now.
    if (_keptHere.remove(sendId)) {
      keeps.keep(send.wroteAs(draft.version, writing: draft.writing));
    }
    // The server keeps one that was Not sent itself, whatever this window
    // does.
    final here = message.sending!.kept == null;
    final back = _backs[id] = Completer<bool>();
    // Its pictures that aren't up yet, which go first (A585): it holds those
    // after it meanwhile, which would reach the agent before it. One the
    // server keeps has them.
    final goingUp = [
      if (here)
        for (final image in message.sending!.images)
          if (image.id == null) image,
    ];
    try {
      final sent = await keeps.until(
        send,
        (late) async {
          if (late) {
            if (await backend.sendFate(chat, sendId) is SendCanceled) {
              throw const TakenBack();
            }
            if (ref.mounted) {
              _restate(
                id,
                behind: _behind([
                  for (final item in state.items)
                    if (item.id != id) item,
                ]),
              );
            }
          }
          if (goingUp.isNotEmpty) {
            await backend.putUpImages(goingUp);
            // Taken back meanwhile, it goes no further.
            if (back.isCompleted) throw const TakenBack();
          }
          try {
            return await call(late || goingUp.isNotEmpty);
          } on Unconfirmed catch (unconfirmed) {
            // It can't go again: hc's answer lost on its way, as any.
            if (!ref.mounted || !ref.read(sendsAgainProvider)) {
              throw StateError('$unconfirmed');
            }
            rethrow;
          }
        },
        from: _boxOf(message),
        draft: draft,
        keeps: here,
        stays: here,
        ended: back.future,
        waited: waited,
        goesUp: goingUp.isNotEmpty,
        waits: () {
          if (!ref.mounted ||
              !ref.read(sendsAgainProvider) ||
              (_sendingOf(id)?.sending?.waits ?? true)) {
            return;
          }
          _restate(id, waits: true);
        },
      );
      if (sent != null) return sent;
      if (await back.future) return null;
      throw const TakenBack();
    } finally {
      _backs.remove(id);
    }
  }

  /// Yours on their way the server said it typed, whose line has 10 s more
  /// to come.
  final _typed = <String>{};

  /// Gives [message]'s words and images back to the box it was written in,
  /// which says [why] under it, if given.
  void _giveBack(YourMessage message, {String? why}) {
    final sending = message.sending!;
    ref
        .read(composerDraftsProvider.notifier)
        .restore(
          boxOf(chat, thread, ref.read(chatKeysProvider)),
          sending.words ?? message.text,
          images: sending.images,
          why: why,
          at: message.at,
        );
  }

  /// Says how [id], a message of yours on its way, stands: [notSent], or
  /// that it [waits] for the server, and whether it lands [behind] what its
  /// chat does.
  void _restate(String id, {bool? notSent, bool? waits, bool? behind}) {
    final now = _sendingOf(id)?.sending;
    if (now == null ||
        ((notSent ?? now.notSent) == now.notSent &&
            (waits ?? now.waits) == now.waits &&
            (behind ?? now.behind) == now.behind)) {
      return;
    }
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item case YourMessage(:final sending?) when item.id == id)
            YourMessage(
              id: item.id,
              at: item.at,
              text: item.text,
              images: item.images,
              goal: item.goal,
              sending: sending.standing(
                behind: behind,
                notSent: notSent,
                waits: waits,
              ),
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

  /// Reads the page before the oldest item, by the pieces its thread draws
  /// (S598), unless the thread reaches the chat's start or a page is on
  /// its way. One that fails waits as a newest
  /// page does ([_Again]), or until the stream reconnects or brings
  /// anything, and is read again the next time after that; one that comes
  /// after the newest page was read again is dropped. The page's items come before the thread's, in the page's
  /// order, each the thread holds as the thread has it, which the stream
  /// keeps fresh, and none the stream took away while the page was on its
  /// way. The lines no page holds that start the thread, kept as the newest
  /// page started it again, take their time among the page's items, and so
  /// do Ruddr's lines of the page's time, those the thread kept until it
  /// came among them ([_withLines]); the card of a page that moved from this
  /// chat stays out (S114). Each
  /// call, the page's and the thread's, takes what its result answered it,
  /// as the page's results or those the thread took before say it, but a
  /// take the stream brought meanwhile.
  Future<void> loadOlder() async {
    if (!state.loaded || state.atStart || state.loadingOlder || state.opening) {
      return;
    }
    final (:read, :heard) = _reading(_Page.older);
    state = state.copyWith(loadingOlder: true);
    final ThreadPage page;
    try {
      page = await _pageOf(
        ref.read(backendProvider),
        before: _before,
        pieces: true,
      );
    } catch (_) {
      // It stays on its way, as the thread reads it, until its wait ends.
      if (ref.mounted && read.lands) {
        _olderAgain.after(() {
          if (read.lands) _dropOlder();
        });
      }
      rethrow;
    }
    if (!ref.mounted || !read.lands) return;
    _ended(read);
    _olderAgain.reset();
    _before = page.before;
    if (page.items.firstOrNull case final first?) {
      _pageStarts[first.id] = (page.before, page.lead);
    }
    _takeOlder(page, heard);
  }

  /// Takes [page], which comes before what the thread holds, as [loadOlder]
  /// reads it, or the stretches read at once that meet it ([openAt]), with
  /// the ids of what the stream brought or took away while it was on its
  /// way, [heard].
  void _takeOlder(ThreadPage page, Set<String> heard) =>
      state = _withOlder(state, page, heard);

  /// [from] with [page], the one before what it holds, taken in as
  /// [_takeOlder] takes it.
  Thread _withOlder(Thread from, ThreadPage page, Set<String> heard) {
    _answers.addAll(page.answers);
    final items = _place(
      _withLines(
        _pagedBefore(page.items, from.items, heard),
        atStart: page.before == null,
      ),
      _pieces,
    );
    // A page that doesn't say where its turns stand, as one whose turn began
    // further back than the server scans, leaves the thread's lead holding
    // where it held, past what such pages brought before what the thread
    // held, as a page that overlaps the one after it repeats some of it:
    // what was drawn from there stays as it was (A64).
    final had = {for (final item in from.items) item.id};
    final keepsLead = page.lead == null && from.lead != null;
    final untold = keepsLead
        ? {
            ...from.untold,
            ...page.items
                .map((item) => item.id)
                .takeWhile((id) => !had.contains(id)),
          }
        : const <String>{};
    return from.copyWith(
      items: items,
      atStart: page.before == null,
      loadingOlder: false,
      pages: from.pages + 1,
      lead: keepsLead ? from.lead : _joined(page.lead, from.lead),
      untold: untold,
    );
  }

  /// [page]'s items before [items], which a page newer than it began: each
  /// the thread holds as the thread has it, which the stream keeps fresh,
  /// and none the stream took away while the page was on its way, [heard].
  /// The lines no page holds that start [items], kept as the newest page
  /// started the thread again, take their time among the page's items, and
  /// so do Ruddr's lines of the page's time, wherever [items] held them; the
  /// card of a page that moved from this chat stays out (S114).
  /// Each call, the page's and the thread's, takes what its result answered
  /// it, as the page's results or those the thread took before say it, but
  /// a take the stream brought meanwhile. The window's own pieces, which
  /// [_place] puts back, are left out.
  List<ThreadItem> _pagedBefore(
    List<ThreadItem> read,
    List<ThreadItem> items,
    Set<String> heard,
  ) {
    // What a rest of the thread stands for, which a page read over it
    // holds, stays the rest's (A170), and a rest of the page stands for only
    // what the thread doesn't draw (A174).
    final page = _withRests(read, items);
    // A page that moved from this chat since the chat took it leaves its
    // card, whichever of the page and the stream brought its move's line;
    // the page's take of that card is an old one, and a card the stream
    // brought as the page came back stays where the thread holds it (S114).
    final left = _leftIn([...page, ...items]);
    final standing = [
      for (final item in _once(page))
        if (!_isLeft(item, left)) item,
    ];
    // Each call but the takes the stream brought while the page was on its
    // way takes what its result answered it, on this page or another.
    final had = {
      for (final item in items)
        if (!isWindows(item) && !_isLeft(item, left))
          item.id: heard.contains(item.id) ? item : answeredBy(item, _answers),
    };
    final held = {for (final item in standing) item.id};
    // Ruddr's lines of the page's time, which the thread holds and the page
    // doesn't, take their places again among the page's items: one the
    // stream brought while the page was on its way belongs where its time
    // puts it, whichever came first (SPEC §10, S114).
    final to = standing.lastOrNull?.at;
    bool ofPage(ThreadItem item) =>
        isRuddrs(item) && to != null && !item.at.isAfter(to);
    final others = had.values.where((item) => !held.contains(item.id));
    final rest = [
      for (final item in others)
        if (!ofPage(item)) item,
    ];
    final strays = rest.takeWhile(isLiveOnly).length;
    return withLines([
      ...merged([
        for (final item in standing)
          if (had[item.id] case final kept?)
            kept
          else if (!heard.contains(item.id))
            answeredBy(item, _answers),
      ], rest.sublist(0, strays)),
      ...rest.skip(strays),
    ], others.where(ofPage));
  }

  /// Reads the run back to [at], page by page, and takes them in as one, as its
  /// Find goes to what it found further up than what it holds (A766). Says
  /// whether it did.
  Future<bool> _readsBackTo(DateTime at) async {
    if (!state.loaded || state.atStart) return false;
    final (:read, :heard) = _reading(_Page.opening);
    _dropOlder();
    state = state.copyWith(opening: true);
    ThreadPage? whole;
    try {
      do {
        final older = await _pageOf(
          ref.read(backendProvider),
          before: whole == null ? _before : whole.before,
          pieces: true,
        );
        if (!ref.mounted || !read.lands) return false;
        if (older.items.firstOrNull case final first?) {
          _pageStarts[first.id] = (older.before, older.lead);
        }
        whole = _joinedPages(older, whole);
      } while (whole.before != null &&
          !(whole.items.firstOrNull?.at.isBefore(at) ?? false));
    } catch (error, stack) {
      if (ref.mounted && read.lands) {
        _ended(read);
        state = state.copyWith(opening: false);
        _failed(error, stack);
      }
      return false;
    }
    _ended(read);
    _before = whole.before;
    state = _withOlder(state, whole, heard).copyWith(opening: false);
    return true;
  }

  /// [older] with [page], which comes after it, as one; [older] alone for none.
  static ThreadPage _joinedPages(ThreadPage older, ThreadPage? page) =>
      page == null
      ? older
      : ThreadPage(
          items: [...older.items, ...page.items],
          before: older.before,
          answers: {...older.answers, ...page.answers},
          lead: _joined(older.lead, page.lead),
        );

  /// Opens the thread at the part of the chat around [at] (A106; scroll/p1
  /// A), as a click on a day it doesn't draw does, or letting go of its
  /// line further than what it draws: the stretch of the chat's map that
  /// holds [at], read by its cursor, and the stretches on either side of
  /// it, at once, and none between (SPEC §12.3, `chat.map`), the history's
  /// line standing while they come ([Thread.opening]). What they bring
  /// that meets what the thread holds at its foot joins it, as the pages
  /// back to it would have; else the thread holds them away from its foot
  /// ([Thread.far]), and the foot below them, which it keeps following the
  /// chat at. A part away from the foot it held before goes; one the foot
  /// holds opens the foot again ([toTheFoot]). One that fails leaves the
  /// thread as it was, and is reported. Says whether the thread opened
  /// there, or met it.
  ///
  /// A run has no map: it's read back to there ([_readsBackTo]).
  Future<bool> openAt(DateTime at) async {
    if (run != null) return _readsBackTo(at);
    final stretches = ref.read(chatMapProvider(chat))?.stretches ?? const [];
    if (!_chats || !state.loaded || stretches.isEmpty) return false;
    if (state.away) {
      final foot = state.items.skip(state.drawnEnd).where(_paged).firstOrNull;
      if (foot != null && !foot.at.isAfter(at)) {
        toTheFoot();
        return true;
      }
    }
    final index = math.max(
      0,
      stretches.lastIndexWhere((each) => !each.from.isAfter(at)),
    );
    final last = stretches.length - 1;
    // Each with its page's cursor, the newest with none.
    final around = [
      for (
        var each = math.max(0, index - 1);
        each <= math.min(last, index + 1);
        each++
      )
        if (stretches[each].cursor != null || each == last) stretches[each],
    ];
    final (:read, :heard) = _reading(_Page.opening);
    _dropOlder();
    _dropNewer();
    state = state.copyWith(opening: true);
    final List<ThreadPage> pages;
    try {
      final backend = ref.read(backendProvider);
      pages = await Future.wait([
        for (final stretch in around) _pageOf(backend, before: stretch.cursor),
      ]);
    } catch (error, stack) {
      if (ref.mounted && read.lands) {
        _ended(read);
        state = state.copyWith(opening: false);
        _failed(error, stack);
      }
      return false;
    }
    if (!ref.mounted || !read.lands) return false;
    _ended(read);
    // The stretches read as one page, which says where its turns stand when
    // its oldest does (K2).
    final page = ThreadPage(
      items: [for (final page in pages) ...page.items],
      before: pages.first.before,
      answers: {for (final page in pages) ...page.answers},
      lead: pages.skip(1).fold(pages.first.lead, (lead, page) {
        return _joined(lead, page.lead);
      }),
    );
    _leaveFar();
    // They meet the foot where they hold what it holds, or end where the
    // page before what it holds does.
    final held = {for (final item in state.items) _taken(item)};
    if (around.last.cursor == null ||
        around.last.cursor == _before ||
        page.items.any((item) => held.contains(_taken(item)))) {
      // They meet the foot: the thread reads back to them at once.
      _before = page.before;
      _takeOlder(page, heard);
      state = state.copyWith(
        opening: false,
        pages: state.pages + pages.length - 1,
      );
      return true;
    }
    _foot = (
      before: _before,
      atStart: state.atStart,
      lead: state.lead,
      untold: state.untold,
    );
    _before = page.before;
    _readTo = around.last.cursor;
    _answers.addAll(page.answers);
    final onPage = {for (final item in page.items) item.id};
    final items = _place(
      _withLines(
        _pagedBefore(page.items, state.items, heard),
        atStart: page.before == null,
        far: onPage,
      ),
      _pieces,
    );
    final far = {
      for (final item in items)
        if (onPage.contains(item.id)) item.id,
    };
    if (far.isEmpty) {
      state = state.copyWith(opening: false);
      return false;
    }
    state = state.copyWith(
      items: items,
      far: far,
      openings: state.openings + 1,
      opening: false,
      atStart: page.before == null,
      loadingOlder: false,
      loadingNewer: false,
      pages: state.pages + pages.length,
      lead: page.lead,
      untold: const {},
    );
    return true;
  }

  /// Drops the part of the chat the thread opens at, if one is on its way,
  /// as you go to one it draws meanwhile: it doesn't take that one's place
  /// when it comes (A106).
  void stopOpening() {
    if (!ref.mounted || !_pages.reading(_Page.opening)) return;
    _dropPage(_Page.opening);
    state = state.copyWith(opening: false);
  }

  /// Whether [item] is of what pages hold, which the window's own pieces and
  /// what only the live tail brings are not.
  static bool _paged(ThreadItem item) => !isLiveOnly(item) && !isWindows(item);

  /// Reads the page after what's read away from the foot (A106), as you
  /// scroll down to it: the next stretch of the chat's map, by its cursor,
  /// the newest by none. Its items come after what's read there, each the
  /// thread holds as it has it, and before the foot; once they meet the
  /// foot, or it is the newest page, what's read reaches the foot again,
  /// and the thread draws it and follows the chat there. One that fails
  /// waits as an older page does ([_Again]), and is read again the next
  /// time after that.
  Future<void> loadNewer() async {
    if (!state.away || state.loadingNewer || state.opening) return;
    final stretches = ref.read(chatMapProvider(chat))?.stretches ?? const [];
    final cursor = _cursorAfter(stretches);
    final (:read, :heard) = _reading(_Page.newer);
    state = state.copyWith(loadingNewer: true);
    final ThreadPage page;
    try {
      page = await _pageOf(ref.read(backendProvider), before: cursor);
    } catch (_) {
      // It stays on its way, as the thread reads it, until its wait ends.
      if (ref.mounted && read.lands) {
        _newerAgain.after(() {
          if (read.lands) _dropNewer();
        });
      }
      rethrow;
    }
    if (!ref.mounted || !read.lands || !state.away) return;
    _ended(read);
    _newerAgain.reset();
    _answers.addAll(page.answers);
    final end = state.drawnEnd;
    final far = state.items.sublist(0, end);
    final foot = state.items.sublist(end);
    final inFar = {for (final item in far) item.id};
    final fresh = [
      for (final item in _once(page.items))
        if (!inFar.contains(item.id)) item,
    ];
    final atFoot = {for (final item in foot) _taken(item)};
    final meets =
        cursor == null ||
        cursor == _foot?.before ||
        fresh.any((item) => atFoot.contains(_taken(item)));
    // A line of Ruddr's that came since of a time read there already, as a
    // thread's you started on a message there, stands there (A544).
    final farTo = far.last.at;
    bool ofFar(ThreadItem item) => isRuddrs(item) && !item.at.isAfter(farTo);
    final onPage = {for (final item in fresh) item.id};
    // Each call read away from the foot takes what its result answered it
    // on this page too, but a take the stream brought meanwhile.
    final items = _place(
      _withLines(
        withLines([
          for (final item in far)
            heard.contains(item.id) ? item : answeredBy(item, _answers),
          ..._pagedBefore(
            [
              for (final item in fresh)
                if (!ofFar(item)) item,
            ],
            foot,
            heard,
          ),
        ], fresh.where(ofFar)),
        atStart: state.atStart,
        far: meets ? const {} : {...state.far, ...onPage},
      ),
      _pieces,
    );
    if (meets) {
      final footAt = _foot;
      _foot = null;
      _readTo = null;
      state = state.copyWith(
        items: items,
        far: const {},
        loadingNewer: false,
        pages: state.pages + 1,
        lead: _joined(_joined(state.lead, page.lead), footAt?.lead),
      );
      return;
    }
    _readTo = cursor;
    state = state.copyWith(
      items: items,
      far: {
        ...state.far,
        for (final item in items)
          if (onPage.contains(item.id)) item.id,
      },
      loadingNewer: false,
      pages: state.pages + 1,
      lead: _joined(state.lead, page.lead),
    );
  }

  /// The cursor of the stretch after the newest that the part away from the
  /// foot read, by the chat's [stretches]: as its cursor finds it, else the
  /// first that ends after the newest item read there, the one that holds
  /// it when what it holds goes on past it, as a page you left partway
  /// through a stretch does (A249); none for the newest, whose page is the
  /// newest.
  String? _cursorAfter(List<MapStretch> stretches) {
    final read = _readTo == null
        ? -1
        : stretches.indexWhere((each) => each.cursor == _readTo);
    final int next;
    if (read >= 0) {
      next = read + 1;
    } else {
      final newest = state.items
          .take(state.drawnEnd)
          .where(_paged)
          .lastOrNull
          ?.at;
      next = newest == null
          ? -1
          : stretches.indexWhere((each) => each.to.isAfter(newest));
    }
    return next >= 0 && next < stretches.length ? stretches[next].cursor : null;
  }

  /// Opens the thread's foot again, as the jump to the latest does while
  /// it holds a part of the chat away from it (A106): that part goes, and
  /// the thread holds what it kept following at its foot, read as it was.
  void toTheFoot() {
    if (!ref.mounted) return;
    _dropPage(_Page.opening);
    _leaveFar();
    if (state.opening) state = state.copyWith(opening: false);
  }

  /// Leaves the part of the chat away from the foot that the thread holds,
  /// if it holds one: it holds what it kept at its foot, which begins and
  /// reads on as it did there ([_foot]), with the fill that landed for it
  /// meanwhile, a member's (A174).
  void _leaveFar() {
    if (!state.away) return;
    final foot = _foot;
    _foot = null;
    _readTo = null;
    _dropOlder();
    _dropNewer();
    if (foot != null) _before = foot.before;
    state = _withFill(
      state.copyWith(
        items: _place(state.items.sublist(state.drawnEnd), _pieces),
        far: const {},
        openings: state.openings + 1,
        atStart: foot?.atStart,
        lead: foot == null ? state.lead : foot.lead,
        untold: foot?.untold,
        pages: state.pages + 1,
      ),
      read: false,
    );
  }
}

/// Where the foot of a chat's thread stands in its history while the thread
/// holds a part away from it (A106): as [Thread] has it there.
typedef _Foot = ({
  String? before,
  bool atStart,
  PageLead? lead,
  Set<String> untold,
});

/// Where the turns stand as [lead]'s page begins, with the calls of yours
/// that [newer]'s page names too, which hold for the whole thread; null when
/// [lead]'s page doesn't say.
PageLead? _joined(PageLead? lead, PageLead? newer) => switch ((lead, newer)) {
  (final lead?, final newer?) => PageLead(
    yours: lead.yours,
    turnEnded: lead.turnEnded,
    yourCalls: {...lead.yourCalls, ...newer.yourCalls},
  ),
  (final lead, _) => lead,
};

/// Which page of a thread's is on its way ([ThreadNotifier._pages]).
enum _Page { newest, older, opening, newer }

/// How long a page that failed waits to be asked for again: 1 s after the
/// first of a run, twice as long after each next, and 30 s at most.
final class _Again {
  static const _first = Duration(seconds: 1);
  static const _longest = Duration(seconds: 30);

  Timer? _timer;
  var _wait = _first;

  /// Whether a page that failed waits.
  bool get waiting => _timer?.isActive ?? false;

  /// Whether no page failed since the last that came.
  bool get first => _wait == _first;

  /// Calls [ask] once the wait ends, and doubles the next; returns the wait.
  Duration after(void Function() ask) {
    final wait = _wait;
    _timer?.cancel();
    _timer = Timer(wait, ask);
    _wait = _wait * 2 > _longest ? _longest : _wait * 2;
    return wait;
  }

  /// Ends the wait, keeping how long the next is.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Ends the wait, as a page came.
  void reset() {
    stop();
    _wait = _first;
  }
}

/// The window's own pieces of each chat's thread: its Allow?s and its
/// agent's stops, which the transcript doesn't hold (SPEC §10). An Allow?
/// lasts while it waits, and the line the server keeps of it takes its place
/// once it went (S31). So does a stop, whose line the server keeps where its
/// row dates it (S747; [Chat.stoppedAt]). One it doesn't lasts as long as the
/// window, and stays once it went, as gone, so a chat you come back to still
/// shows it; but one Ruddr gave up on after its tries of a lost connection or
/// capacity, whose own line says so (S244). Your Start
/// fresh on its way stands where its line comes, as its row says it, until
/// the server's line takes its place (A426).
final attentionsProvider =
    NotifierProvider<Attentions, Map<ChatId, List<ThreadItem>>>(Attentions.new);

class Attentions extends Notifier<Map<ChatId, List<ThreadItem>>> {
  /// The id of the stop each chat's agent is in, while it lasts, and whether
  /// its line, once it went, is the server's.
  final _stops = <ChatId, ({String id, bool lined})>{};

  /// How many stops with no date of the server's were drawn, which numbers
  /// the next.
  var _made = 0;

  /// The chats as their pieces were last made of them, so that a chat's new
  /// row has its own made again, and no other's (A661).
  var _chats = ChatsKept();

  @override
  Map<ChatId, List<ThreadItem>> build() {
    _chats = ChatsKept();
    ref.listen(chatsProvider, (_, chats) {
      if (chats.value case final chats?) state = _attend(state, chats);
    });
    return switch (ref.read(chatsProvider).value) {
      final chats? => _attend(const {}, chats),
      null => const {},
    };
  }

  /// [pieces] with [chats]' Allow?s and stops as they are now: the same where
  /// no chat's changed, so that no thread hears of a change.
  Map<ChatId, List<ThreadItem>> _attend(
    Map<ChatId, List<ThreadItem>> pieces,
    List<Chat> chats,
  ) {
    Map<ChatId, List<ThreadItem>>? now;
    for (final id in _chats.take(chats)) {
      final was = pieces[id] ?? const <ThreadItem>[];
      final next = switch (_chats[id]) {
        final chat? => _piecesOf(was, chat),
        null => const <ThreadItem>[],
      };
      if (_same(was, next)) continue;
      now ??= {...pieces};
      if (next.isEmpty) {
        now.remove(id);
      } else {
        now[id] = next;
      }
    }
    return now ?? pieces;
  }

  /// Whether [was] and [next] draw the same pieces.
  static bool _same(List<ThreadItem> was, List<ThreadItem> next) {
    if (was.length != next.length) return false;
    for (var index = 0; index < next.length; index++) {
      if (_drawn(was[index]) != _drawn(next[index])) return false;
    }
    return true;
  }

  /// What a piece draws, as a value to compare.
  static Object _drawn(ThreadItem piece) => switch (piece) {
    Asked(:final approval) => (
      approval.id,
      approval.kind,
      approval.tool,
      approval.summary,
      approval.screen,
      approval.requestedAt,
      approval.forward,
    ),
    Stopped(
      :final id,
      :final at,
      :final stop,
      :final screen,
      :final forward,
      :final went,
      :final interruption,
      :final startLimit,
    ) =>
      (id, at, stop, screen, forward, went, interruption, startLimit),
    _ => piece.id,
  };

  /// [items], [chat]'s pieces so far, with its Allow?s and stop as they are
  /// now: each one that came follows the rest, and one that went leaves, as
  /// its line takes its place, but a stop with no line of the server's, which
  /// stays, as gone.
  List<ThreadItem> _piecesOf(List<ThreadItem> items, Chat chat) {
    final now = ref.read(clockProvider).now();
    final asked = {
      for (final approval in chat.approvals) approval.id: approval,
    };
    // Claude's own dialog stands for the stop it caused.
    final stopped = chat.stopNeedsYou;
    final stop = _stops[chat.id];
    final standing = switch (chat.stoppedAt) {
      _ when !stopped => null,
      final at? => (id: Stopped.idOf(at), lined: true),
      null => (
        id: stop?.id ?? 'stop:${_made++}',
        lined: switch (chat.interruption?.cause) {
          InterruptionCause.connection ||
          InterruptionCause.capacity => chat.stop == AgentStop.interrupted,
          _ => false,
        },
      ),
    };
    final next = <ThreadItem>[
      for (final item in items)
        ?switch (item) {
          Asked(:final approval) => switch (asked.remove(approval.id)) {
            final asking? => Asked(asking),
            null => null,
          },
          // Your Start fresh on its way stands at its foot while the row
          // says so (A426), and goes as the server's line comes.
          Pause(starting: true) => switch (chat.line) {
            Pause(starting: true) => item,
            _ => null,
          },
          Stopped(went: false) when item.id == stop?.id => switch (standing) {
            // The one it was in, as its row says it now.
            (:final id, lined: _) => _stopOf(chat, id: id, at: item.at),
            null when stop!.lined => null,
            null => Stopped(
              id: item.id,
              at: item.at,
              stop: item.stop,
              screen: item.screen,
              forward: item.forward,
              went: true,
              interruption: item.interruption,
              startLimit: item.startLimit,
            ),
          },
          _ => item,
        },
    ];
    for (final approval in asked.values) {
      next.add(Asked(approval));
    }
    if (chat.line case final Pause line
        when line.starting && !next.any((each) => each.id == line.id)) {
      next.add(line);
    }
    if (standing == null) {
      _stops.remove(chat.id);
    } else {
      _stops[chat.id] = standing;
      if (!next.any((each) => each.id == standing.id)) {
        next.add(
          _stopOf(
            chat,
            id: standing.id,
            at: chat.interruption?.waitsForYouSince ?? chat.since ?? now,
          ),
        );
      }
    }
    return next;
  }

  /// The stop [chat]'s agent is in, as its row says it, under [id]: from when
  /// the server dates it, else from [at], as its card was drawn.
  Stopped _stopOf(Chat chat, {required String id, required DateTime at}) =>
      Stopped(
        id: id,
        at: chat.stoppedAt ?? at,
        stop: chat.stop ?? AgentStop.error,
        screen: chat.attention,
        forward: chat.stopForward,
        interruption: chat.interruption,
        startLimit: chat.startLimit,
      );
}
