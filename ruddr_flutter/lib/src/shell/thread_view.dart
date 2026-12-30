import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/foundation.dart'
    show ValueListenable, listEquals, mapEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show
        ClipRectLayer,
        LayerHandle,
        PipelineOwner,
        RenderAbstractViewport,
        RenderProxyBox,
        RenderSliver,
        ScrollDirection;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:positioned_sliver_list/positioned_sliver_list.dart';
import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/background_run.dart' show BackgroundRuns;
import '../model/chat.dart';
import '../model/chat_find.dart' show FoundItem;
import '../model/chat_order.dart';
import '../model/chat_thread.dart';
import '../model/goals.dart' show GoalStep, everyLabel;
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/centred_column.dart';
import '../widgets/fold.dart';
import '../widgets/found_words.dart';
import '../widgets/follows_foot.dart' show atFoot;
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show HeardStop, KeyList;
import '../widgets/jump_button.dart';
import '../widgets/line_box.dart';
import '../widgets/pending_dim.dart';
import '../widgets/quiet_scrollbar.dart';
import '../widgets/room_above.dart';
import '../widgets/room_below.dart';
import '../widgets/scrolled_selection.dart';
import '../widgets/selection_lines.dart';
import '../widgets/system_bars.dart' show StatusBarScroll;
import '../widgets/thread_keyboard.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/zoom.dart' show inShortWindow;
import 'attention.dart';
import 'chat_draws.dart';
import 'chat_find_state.dart' show viewedFind;
import 'chat_find_view.dart' show FoundInThread;
import 'chat_menu.dart' show chatActionsProvider;
import 'chat_composer.dart' show useStagedRoom;
import 'chat_models.dart';
import 'chat_map_state.dart';
import 'chat_threads.dart';
import 'chat_view_size.dart' show largestChatViewProvider;
import 'decisions_state.dart' show sidePanelProvider;
import 'compaction_marker.dart';
import 'composer.dart';
import 'decision_card.dart';
import 'disk_trouble.dart';
import 'history_wait.dart';
import 'on_its_way.dart';
import 'page_card.dart';
import 'in_turn.dart';
import 'info_run.dart';
import 'interrupted.dart';
import 'issue_card.dart';
import 'last_answer.dart';
import 'live_line.dart';
import 'run_now_line.dart' show RunNowLine;
import 'margin.dart' show AgentNote, YourNote;
import 'message_frame.dart';
import 'message_images.dart';
import 'message_text.dart';
import 'named_files.dart' show SaidIn, saidIn;
import 'not_sent_line.dart';
import 'queue_back.dart' show editQueued;
import 'pause.dart';
import 'queue_link.dart';
import 'thread_landing.dart';
import 'read_selection.dart';
import 'staged.dart';
import 'staged_tab.dart';
import 'routines.dart' show RoutineLineView;
import 'thread_state.dart';
import 'thread_turn.dart';
import 'whole_chat.dart';
import 'written_by.dart';
import 'time.dart';
import 'window_keys.dart' show Keys;

/// How near the foot of what's read away from the foot the page after it
/// is read.
const _reach = 600.0;

/// How much longer than its window a thread with older history scrolls, at
/// the least: about the room the history's line takes above what's drawn,
/// where it stands while the page before comes (L104).
const _roomAbove = 48.0;

/// How far from the end the way to the latest glides, after it jumps there
/// from further up (motion.md, *The review*).
const _glide = Motion.landingGlide;

/// How far above the composer the buttons that jump through the thread wait
/// (the chat page's `.jumps`).
const _overComposer = 10.0;

/// How far apart the buttons that jump through the thread stand, one above
/// the other (the chat page's `.jumps`).
const _betweenJumps = 8.0;

/// How far down the thread's top fades its older messages out (app.css's
/// `.thread`): a message of yours the button back to it brings lands just
/// under it, its first line whole.
const threadFade = 28.0;

/// An open chat's thread: your bubbles and the agent's, and the information
/// lines between them, in one column with the newest at the foot. Older pages
/// are read as you scroll up to them, and what arrives opens in at the end
/// as the thread glides up (motion.md). What arrives while you read further
/// up waits for you to come back to the end, so nothing moves under you.
///
/// It is handed its [chat]'s id, and builds as what it draws of it changed
/// ([_ThreadDraws]; A524): what its agent does now is the live line's to
/// read ([LiveLine]), and what a card draws, the card's.
///
/// Given a subagent's [run], by its id, it is that one's thread in the same view,
/// to read alone (A766): what it was asked, its steps and its words, and at its
/// foot where it is, or how it ended ([RunNowLine]). Files, links and pictures in it
/// are its chat's, as it works in its folder; nothing in it is sent, answered or
/// made a thread of.
class ThreadView extends HookConsumerWidget {
  const ThreadView({super.key, required this.chat, this.run});

  final ChatId chat;
  final String? run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draws = useDrawn(ref, drawnOf(chat, _threadDrawsOf));
    if (draws == null) return const SizedBox.shrink();
    final run = this.run;
    return _Thread(
      chat: chat,
      run: run,
      row: run == null
          ? draws
          : _runDrawsOf(
              draws,
              works: ref.watch(
                viewedThread(chat, run).select(
                  (thread) => thread.run != null && thread.run!.end == null,
                ),
              ),
            ),
    );
  }
}

/// What a chat's thread draws of the chat itself: its agent, which wrote its
/// pieces, and whether that one is on its terminal yet, as one the chat moves
/// to isn't at first (A525); when the chat was made, before which each turn is
/// yours; and
/// whether the line of what its agent does now stands at its foot, for its
/// turn, a pause or a compaction, its turn that ended short, or its start, and
/// what it runs beside its turn, whose lines stand there too (A765).
typedef _ThreadDraws = ({
  AgentKind kind,
  bool onTerminal,
  DateTime? createdAt,
  bool working,
  BackgroundRuns background,
  bool underway,
  bool interrupted,
  bool starting,
});

_ThreadDraws _threadDrawsOf(Chat chat) => (
  kind: chat.kind,
  onTerminal: chat.agentId != null,
  createdAt: chat.createdAt,
  // What the agent does now ends the thread while it works on a turn, as
  // its machine tells it (chat-list/p2 A; A162).
  working: chat.atWork,
  // So does what runs beside its turn, its subagents and the commands it left
  // running, until each reports back, its turn over or not (S58, A765).
  background: chat.besideStep,
  // A pause or a compaction says what it's at there over all else, and
  // stays while its agent rests, as it stops or before hc tells it at work
  // on the compaction (S50); never while it waits at its own dialog, whose
  // card says it waits on you.
  underway: chat.underway != null && chat.state != AgentState.stopped,
  // So does its turn that ended short, while Ruddr resumes it, saying why
  // and when it tries again (S146; agents.md, *Auto resume*); past its 6
  // hours its stop's card says it instead. And its switch at a limit,
  // through its restart (S204).
  interrupted:
      chat.switchingTo != null ||
      (chat.interrupted?.waitsForYou == false && chat.state == AgentState.idle),
  // And its agent's start, once it shows (A487), but for your Start fresh on
  // its way, whose own words stand at the thread's foot.
  starting: chat.starting && !chat.startsFresh,
);

/// What a subagent's run draws of [chat]'s: the agent that wrote it, and where it
/// stands itself, its line standing at its foot whether it still [works] or not.
_ThreadDraws _runDrawsOf(_ThreadDraws chat, {required bool works}) => (
  kind: chat.kind,
  onTerminal: true,
  createdAt: null,
  working: works,
  background: BackgroundRuns.none,
  underway: false,
  interrupted: false,
  starting: false,
);

/// [ThreadView]'s thread, from [row] and what the window holds of it. It
/// says what stands where, and tells each part of its view what that part
/// draws ([_ThreadTells]), so that a part builds as that changed and none
/// beside it: a message builds its own bubble, and a call none.
class _Thread extends HookConsumerWidget {
  const _Thread({required this.chat, required this.run, required this.row});

  final ChatId chat;
  final String? run;
  final _ThreadDraws row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sizes = Sizes.of(context);
    final source = viewedThread(chat, run);
    final thread = ref.watch(source);
    // What the newest page brings as a kept chat opens at its foot, what
    // came while it was closed, takes its place in the frame it lands in:
    // nothing in the thread moves for it (L191).
    final caughtUp = useRef(thread.caughtUp);
    final atOnce = caughtUp.value != thread.caughtUp;
    caughtUp.value = thread.caughtUp;
    // A wheel's notch glides, as a browser's does (chat.md, *Fixes you asked
    // for*, 2).
    final scroll = useWheelGlideController();
    // The list's own controller, which tells where its pieces are in the
    // view and lands one there, built or not.
    final list = useMemoized(ListController.new);
    useEffect(() => list.dispose, [list]);
    // Where the view is: a scroll's, or a jump of the list's, which lands
    // in its layout and tells the scroll's listeners nothing, as where its
    // pieces are then does.
    final moved = useMemoized(
      () => Listenable.merge([scroll, list.itemPositions]),
      [scroll, list],
    );
    // Whether the thread is laid out: one built out of sight, as a
    // coordinator's under its member's chat on the phone, is not until it
    // shows, and rests at its end until then.
    bool laidOut() =>
        scroll.hasClients &&
        scroll.position.hasPixels &&
        scroll.position.hasContentDimensions;
    // At the end: at the foot of the chat, which a part of the chat the
    // thread opened at away from it is not, nor what it drew there while
    // what came in below waits to be drawn (A106; below).
    final wasAway = useRef(false);
    bool atItsFoot() =>
        !ref.read(source).away &&
        !wasAway.value &&
        (!laidOut() || atFoot(scroll.position));
    // Nor is it while its Find has you at one it found, so that nothing that
    // arrives moves it (A550).
    final find = viewedFind(chat, run);
    final atFound = ref.watch(
      find.select((finding) => finding.on != null && !finding.stays),
    );
    bool atEnd() => !atFound && atItsFoot();

    // What arrived and is shown. Coming back to the end shows the rest.
    final shown = useMemoized(() => <String>{});
    final wasAtEnd = useRef(true);
    final cameBack = useState(0);
    if (atEnd()) shown.addAll(thread.arrived);
    // A message the agent took from your queue arrived when its queued one
    // did: it waits, and opens in, as that one would have.
    String arrivedAs(String id) => thread.fromQueue[id] ?? id;
    // While the thread holds a part of the chat away from its foot, it
    // draws that part, and what it holds below it, the foot's, waits (A106).
    // What comes in below what it draws, as a page read as you scroll down
    // to it, waits while you scroll, and comes in as the view rests,
    // leaving what you read where it is.
    final scrolling = laidOut() && scroll.position.isScrollingNotifier.value;
    // What took its place up the thread, by a time you've been shown, as the
    // line of a thread started on a message there does, shows wherever you
    // read, and only what comes under it all waits (threads.md, *The chat
    // shows its line alone*; A544). It too comes in as the view rests.
    final up = {
      for (final item in _upThread(thread, shown: shown, arrivedAs: arrivedAs))
        arrivedAs(item.id),
    };
    final holdsUp = useRef(false);
    holdsUp.value = up.isNotEmpty && scrolling;
    if (!holdsUp.value) shown.addAll(up);
    final waiting = thread.arrived.difference(shown);
    final lastDrawn = useRef<String?>(null);
    final holdsBelow = useRef(false);
    final openings = useRef(thread.openings);
    final rests = useState(0);
    var drawnEnd = thread.drawnEnd;
    // Whether it draws another part of the chat than it drew (A106).
    final swapped = thread.openings != openings.value;
    final lastAt = switch (lastDrawn.value) {
      final id? when wasAway.value && !swapped => thread.items.indexWhere(
        (item) => item.id == id,
      ),
      _ => -1,
    };
    final comesBelow = lastAt >= 0 && lastAt + 1 < drawnEnd;
    holdsBelow.value = comesBelow && scrolling;
    if (holdsBelow.value) drawnEnd = lastAt + 1;
    // Whether what it draws is away from the foot: what ends the thread
    // there, what the agent does now and the history's notice, waits below.
    final farHere = drawnEnd < thread.items.length;
    // A page's question gets no card here: its page's card stands for it
    // (round 2 of design page 2, rnext 4).
    bool shows(ThreadItem item) =>
        !(item is DecisionCard &&
            (ref
                    .watch(chatDecisionProvider((chat, item.decision)))
                    ?.decision
                    .onPage ??
                ref.watch(pageQuestionProvider(item.decision))));
    final items = [
      for (final item in thread.items.take(drawnEnd))
        if (shows(item)) item,
    ];
    final drawnItems = [
      for (final item in items)
        if (!waiting.contains(arrivedAs(item.id))) item,
    ];
    // Whether what waits holds something you'd stop to read, which the
    // button to the latest marks with its dot.
    final news = arrivedCalls(thread, shows: shows).any(waiting.contains);
    // The line of what the agent does now stands above what you queued for
    // it (chat.md, *Thinking*). While you read further up, it comes and goes
    // as what arrives does, once you're back at the end.
    final working = useRef(row.working);
    final background = useRef(row.background);
    final underway = useRef(row.underway);
    final interrupted = useRef(row.interrupted);
    final starting = useRef(row.starting);
    if (atEnd()) {
      working.value = row.working;
      background.value = row.background;
      underway.value = row.underway;
      interrupted.value = row.interrupted;
      starting.value = row.starting;
    }
    // What the oldest page holds is drawn at once as the page says its turns
    // stand (A64); from a server that doesn't say, a turn whose start is on
    // a page not read yet waits for it, undrawn, while the thread reads on
    // (K2). A session brought in reads as yours up to when it came in
    // (quiet.md).
    // Which agent wrote each piece (A458): above a move's line, the one it
    // moved from, as the line says. The row names the next agent as its
    // launch begins, its line comes once it's on its terminal: until then
    // the thread is still the first one's (A525).
    final writes = useRef(row.kind);
    if (row.onTerminal ||
        thread.items.whereType<AgentSwitch>().lastOrNull?.to == row.kind) {
      writes.value = row.kind;
    }
    final writerOf = useMemoized(() => writersOf(thread.items, writes.value), [
      thread.items,
      writes.value,
    ]);
    final entries = entriesOf(
      drawnItems,
      working: working.value && !farHere,
      // A subagent's run ends with its line, which says how once it did (A766).
      background: (run != null || background.value.isNotEmpty) && !farHere,
      underway: underway.value && !farHere,
      interrupted: interrupted.value && !farHere,
      starting: starting.value && !farHere,
      fromStart: thread.atStart,
      lead: thread.lead,
      untold: thread.untold,
      createdAt: row.createdAt,
      answersMail: run != null,
    );

    // What arrived and has opened in, so it doesn't open again when it is
    // built anew after scrolling far from it.
    final opened = useMemoized(() => <String>{});
    // What arrived before the view was built, as it comes back from its
    // agent's screen: the thread comes back as it was, what opened once and
    // what came while the screen showed in its place, and nothing in it
    // opens in again (motion.md).
    final settled = useMemoized(() => {...thread.arrived});

    // What each piece is known by: the key it was first drawn with, which it
    // keeps as older items join it from a page or newer ones arrive, and with
    // it what it shows, such as an open run. A message the agent took from
    // your queue keeps the queued one's. Each key is one piece's: when a
    // reread splits a piece, as a reply read anew between two of a run's
    // calls does, its last part keeps the key, at the piece's foot, and each
    // part above it takes a key of its own, drawn as it was, without opening
    // in. When pieces join, as two runs do once what stood between them goes,
    // the joined piece keeps the key of the one at its foot, and those above
    // it fold away.
    final keys = useMemoized(() => <String, String>{});
    final claimed = <String>{};
    // A new piece is known by its first item, unless that key is or was
    // another piece's: one on its way out keeps its key until it is gone. A
    // part [split] off a piece is drawn as it was.
    String newKey(ThreadEntry entry, {required bool split}) {
      var key = entry.id;
      for (var n = 2; keys.containsValue(key); n++) {
        key = '${entry.id} $n';
      }
      if (split) opened.add(key);
      return key;
    }

    String keyOf(ThreadEntry entry) {
      String? known(ThreadItem item) => switch (thread.fromQueue[item.id]) {
        final queued? => keys[queued] ?? queued,
        null => keys[item.id],
      };
      final knowns = entry.items.map(known).nonNulls;
      final key =
          knowns.where((each) => !claimed.contains(each)).lastOrNull ??
          newKey(entry, split: knowns.isNotEmpty);
      claimed.add(key);
      for (final item in entry.items) {
        keys[item.id] = key;
      }
      return key;
    }

    // A piece that leaves the thread, such as a call the live tail takes
    // away or a line a resync drops, folds away where it was while the rest
    // closes in on it (motion.md). One scrolled far off goes at once.
    final drawn = useRef(const <(String, ThreadEntry)>[]);
    final built = useMemoized(() => <String, State<_Entry>>{});
    final folded = useMemoized(() => <String>{});
    final refold = useState(0);
    // Newest first, so that the last part of a piece a reread splits keeps
    // its key.
    final named = [for (final entry in entries.reversed) (keyOf(entry), entry)];
    // The line of what the agent does now takes a key of its own each time it
    // comes, and again as a message you queued goes above it, as the agent
    // takes it: the line then folds away over the message and opens in under
    // it, so that neither jumps (motion.md). It is just there when the chat
    // opens on it, and opens in otherwise.
    final nowKey = useRef(0);
    final underNow = useRef(const <String>{});
    final hadNow = useRef<bool?>(null);
    final nowAt = named.indexWhere((each) => each.$2 is NowLine);
    if (nowAt >= 0) {
      final over = [for (final (key, _) in named.skip(nowAt + 1)) key];
      if (hadNow.value != true || over.any(underNow.value.contains)) {
        nowKey.value++;
      }
      final key = 'live line ${nowKey.value}';
      named[nowAt] = (key, named[nowAt].$2);
      if (hadNow.value == null) opened.add(key);
    }
    underNow.value = {
      for (final (key, _) in named.take(math.max(0, nowAt))) key,
    };
    hadNow.value = nowAt >= 0;
    // What the thread draws as it opens at another part of the chat takes
    // the place of what it drew, which goes at once (A106).
    if (swapped) drawn.value = const [];
    final (keyed, leaving) = _withLeaving(
      named.reversed.toList(),
      drawn: drawn.value,
      held: {
        for (final item in thread.items)
          if (shows(item)) item.id,
      },
      built: built.containsKey,
      folded: folded,
    );
    drawn.value = keyed;

    // What the thread says of when its pieces came, such as the agent's
    // bubbles and the cards' Allow?s and stops, and the days until its agent
    // deletes the chat's history change only at midnight, when it reads the
    // time again.
    final expiresAt = thread.expiry?.at;
    final time = useTime(ref.watch(clockProvider), nextMidnight);
    final today = useRef(time);
    if (!sameDay(today.value, time)) today.value = time;
    final now = today.value;

    // The line of the day its agent, as Claude, starts deleting the chat's
    // history comes, goes and changes as what arrives does: while you read
    // further up, it waits for you to come back to the end, so nothing
    // moves under you. It names the agent as its descriptor does (A147), the
    // one whose history goes: a chat that moved from Claude to Codex loses
    // Claude's (A525).
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    final agentName = agents
        .of(
          [
            row.kind,
            for (final item in thread.items.reversed)
              if (item is AgentSwitch) item.from,
            ...agents.kinds,
          ].firstWhere(
            (kind) => agents.of(kind).can.contains(AgentCan.historyExpiry),
            orElse: () => row.kind,
          ),
        )
        .name;
    final notice = useRef<String?>(null);
    if (atEnd()) {
      notice.value = expiresAt == null
          ? null
          : expiryNotice(agentName, expiresAt, now);
    }

    // How tall what the thread draws is, its scroll view's content as laid
    // out: lines that join a folded run leave it as it was.
    final content = useMemoized(GlobalKey.new);
    // The line where the history will stand while it's on its way (L100),
    // which what's drawn is measured without, as it comes and goes.
    final waitLine = useMemoized(GlobalKey.new);
    // A status-bar tap lands within the window of history already read.
    // Fetch again once the reader scrolls or takes another way through it.
    final atLoadedTop = useRef(false);
    double? drawnHeight() => switch (content.currentContext
        ?.findRenderObject()) {
      final RenderSliver sliver => switch (sliver.geometry?.scrollExtent) {
        final extent? => switch (waitLine.currentContext?.findRenderObject()) {
          final RenderBox line when line.hasSize => extent - line.size.height,
          _ => extent,
        },
        null => null,
      },
      _ => null,
    };
    // The pages read and the items held as this build has them, and whether
    // a piece leaves; as the last frame laid them out, with how tall what it
    // drew was and whether it rested.
    final building = useRef((0, 0, false))
      ..value = (thread.pages, thread.items.length, leaving.isNotEmpty);
    final drew = useRef<(int, int, double, bool)?>(null);
    // Whether it reads the page before what it holds for you, scrolled up
    // to its top (L104), which the line where its history will stand says.
    final readsOlder = useState(false);
    // Going to what came at a time, as letting go of the thumb further than
    // what's drawn does (scroll.md), with how many pages the thread had read
    // then (below); and whether it's going, which its scrollbar keeps the
    // thumb and its day where you let go by.
    // Its Find goes by an item, and holds no thumb (A550).
    final goingTo = useRef<_GoingTo?>(null);
    final seeks = useRef<FoundItem?>(null);
    final going = useValueNotifier(false);
    void goes(_GoingTo? to) {
      goingTo.value = to;
      going.value = to != null && to.item == null;
    }

    // Goes nowhere far now, as you take the thumb again or go elsewhere: the
    // part of the chat on its way no longer opens.
    void staysHere() {
      atLoadedTop.value = false;
      if (goingTo.value == null) return;
      goes(null);
      ref.read(source.notifier).stopOpening();
    }

    // Until that part comes, what it draws is another place, which goes from
    // sight as you let go, and its agent's face stands in its middle once
    // the wait has held.
    final goesFar = goingTo.value != null && thread.opening;
    final wait = historyWaitOf(thread, readsOlder: readsOlder.value);
    // Its agent's face stands for its history while it comes, in its
    // middle with none of it drawn yet, else at its top, where older history
    // will come, and what comes rises in under it as it leaves (design page
    // 57). The line of what its agent does now isn't history, and stands at
    // its foot under the face (design page 57, 3).
    final face = useHistoryFace(
      chat: chat,
      wait: goesFar ? null : wait,
      failed: thread.failed,
      again: () => ref.read(source.notifier).readAgain(),
      history: [
        for (final (key, entry) in keyed)
          if (entry is! NowLine) key,
      ],
    );
    void say(ValueNotifier<bool> says, bool reads) {
      if (says.value == reads) return;
      // Out of the frame that read it, as a notification of the scroll's
      // layout can.
      scheduleMicrotask(() {
        if (context.mounted) says.value = reads;
      });
    }

    void sayReadsOlder(bool reads) => say(readsOlder, reads);

    // After a frame: what it laid out, and whether that rests, with no piece
    // leaving, as one that folded away does until the thread builds again,
    // and nothing moving, as a line opening in does: nothing animates, or
    // what's drawn is as tall as the frame before drew it, unless the
    // thread [built] in this frame, as what a build starts, such as the
    // history's notice opening in, moves only from the next one.
    bool measure({required bool built}) {
      final height = drawnHeight();
      if (height == null) return true;
      final (pages, items, leaves) = building.value;
      final rests =
          !leaves &&
          (WidgetsBinding.instance.transientCallbackCount == 0 ||
              (!built && height == drew.value?.$3));
      drew.value = (pages, items, height, rests);
      return rests;
    }

    // By how much the list guesses the pieces it hasn't laid out, up at its
    // top, taller than the least they can take: counted too tall, two screens
    // of them are fewer, and the page before them is asked for too late.
    double overLeast() {
      final pieces = drawn.value;
      if (!list.isAttached || list.numberOfItems != pieces.length) return 0;
      final view = ref.read(largestChatViewProvider);
      var over = 0.0;
      for (final (index, (_, entry)) in pieces.indexed) {
        final (tall, guessed) = list.extentForIndex(pieces.length - 1 - index);
        if (!guessed) break;
        over += tall - view.leastOf(entry);
      }
      return over;
    }

    // Whether you hold the thread's thumb (below): held, it reads no page,
    // nor does a run's rest in it ([ThumbHeld]), since letting it go opens
    // the thread wherever it went at once (A106).
    final thumbHeld = useValueNotifier(false);
    void readOlder() {
      if (!context.mounted ||
          !laidOut() ||
          thumbHeld.value ||
          atLoadedTop.value) {
        return;
      }
      // Only from what the last frame laid out: what the thread holds since
      // reads on once a frame has laid it out.
      final now = ref.read(source);
      final drawn = drew.value;
      if (drawn == null ||
          drawn.$1 != now.pages ||
          drawn.$2 != now.items.length) {
        return;
      }
      final (_, _, height, _) = drawn;
      final position = scroll.position;
      final short = height < position.viewportDimension;
      // Older history loads only as you scroll above what the chat's
      // model holds, its turn and the history above it that fills the view
      // (A170), off its foot, into the room above what's drawn when that's
      // short: never as the chat opens, short or not (A131). Up there, the
      // thread reads on whatever the pages before brought, as lines that
      // join a folded run (L104).
      final up = position.pixels > position.minScrollExtent + .5;
      // It reads ahead of you, two screens up (S598), and its face stands
      // only where you reach the top before the page comes.
      final above = position.maxScrollExtent - position.pixels;
      final ahead =
          above - overLeast() <
          historyScreensAhead * position.viewportDimension;
      final top = above < historyFaceReach;
      // Said once it knows whether it asks for the page before, after the
      // ask: a page that comes is drawn and the next asked for in one frame,
      // so that the line where its history will stand holds between the
      // pages your scroll reads one after another (L145), in the line's own
      // words (L104).
      void tell() {
        final reading = ref.read(source);
        sayReadsOlder(
          (short || up) && !reading.atStart && reading.loadingOlder && top,
        );
      }

      // While a piece leaves, as after a drop, what's drawn isn't yet what
      // the thread holds: a short thread asks for nothing until it's gone.
      if (building.value.$3 && short) {
        tell();
        return;
      }
      if (up && ahead) {
        // A page that fails is read again once its wait ends, as the thread
        // builds again, while the view still stands here.
        ref.read(source.notifier).loadOlder().ignore();
      }
      tell();
    }

    // Away from the foot, near the foot of what's read there, the page after
    // it, as the page before is read near its top (A106): only from what the
    // last frame laid out, and not while what came below waits for the view
    // to rest.
    void readNewer() {
      if (!context.mounted ||
          !laidOut() ||
          holdsBelow.value ||
          thumbHeld.value ||
          atLoadedTop.value) {
        return;
      }
      final now = ref.read(source);
      if (!now.away || now.loadingNewer || now.opening) return;
      if (drew.value?.$1 != now.pages) return;
      final position = scroll.position;
      if (position.pixels - position.minScrollExtent < _reach) {
        ref.read(source.notifier).loadNewer().ignore();
      }
    }

    // After the frame: what it laid out, then the fill; while what's drawn
    // moves, again after each frame that comes, until it rests. Once a
    // frame, and whether the thread built in it.
    final measuring = useRef(false);
    final looksAgain = useRef<VoidCallback?>(null);
    final buildsIn = useRef(false);
    void afterFrame({bool build = false}) {
      if (build) buildsIn.value = true;
      if (measuring.value) return;
      measuring.value = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        measuring.value = false;
        if (!context.mounted) return;
        final fresh = buildsIn.value;
        buildsIn.value = false;
        final rests = measure(built: fresh);
        if (!rests) afterFrame();
        looksAgain.value?.call();
        readOlder();
        readNewer();
      });
    }

    useEffect(() {
      void scrolled() {
        readOlder();
        readNewer();
        final end = atEnd();
        if (end && !wasAtEnd.value) cameBack.value++;
        wasAtEnd.value = end;
      }

      scroll.addListener(scrolled);
      return () => scroll.removeListener(scrolled);
    }, [scroll]);
    // Scrolled up to the top of what's read, the page before it, even after
    // one that brought nothing new. What's drawn is measured after each
    // frame the thread builds in, as what it builds can change its height
    // outside the list, as the history's notice does.
    afterFrame(build: true);
    // And as what's drawn changes height, as when a run opens.
    useEffect(() {
      list.extentsChangedListenable.addListener(afterFrame);
      return () => list.extentsChangedListenable.removeListener(afterFrame);
    }, [list]);

    // The latest into view: from far up, a jump to near the end, then a
    // glide the rest of the way, as the review lands far down its page
    // (motion.md). The button fades away as the thread goes, and comes back
    // if a scroll of yours stops it short. What waited opens in at the end,
    // as it does when you scroll back.
    final heading = useValueNotifier(false);
    // Whether the foot opens again, from a part of the chat away from it:
    // the frame that draws it lands near its end (below).
    final toFoot = useRef(false);
    Future<void> toTheLatest() async {
      if (!laidOut()) return;
      atLoadedTop.value = false;
      // Find holds you on none of what it found any more.
      if (atFound) ref.read(find.notifier).letGo();
      // Away from the foot, the foot opens first, near its end, and the way
      // goes on from there as from far up (A106).
      final reading = ref.read(source);
      if (reading.away || reading.opening) {
        goes(null);
        heading.value = true;
        toFoot.value = true;
        ref.read(source.notifier).toTheFoot();
        await WidgetsBinding.instance.endOfFrame;
        if (!context.mounted) return;
        heading.value = false;
        if (!laidOut()) return;
      }
      final position = scroll.position;
      final end = position.minScrollExtent;
      final glide = Motion.of(context).medium;
      if (glide == Duration.zero) return jumpThenGlide(position, end, glide);
      heading.value = true;
      await jumpThenGlide(position, end, glide);
      if (context.mounted) heading.value = false;
    }

    // A message you send, or send again, goes on its way at the thread's
    // foot, and the view goes there with it, from wherever you read up the
    // thread (A514; chat.md, *What waits to go in stands at the foot*).
    final sends = useRef(thread.sends);
    if (thread.sends > sends.value && !atEnd()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) unawaited(toTheLatest());
      });
    }
    sends.value = thread.sends;

    final last = keyed.length - 1;
    final places = {
      for (final (index, (key, _)) in keyed.indexed) key: last - index,
    };

    // Your messages' places, the nearest the end first.
    final yours = [
      for (final (index, (key, entry)) in keyed.indexed.toList().reversed)
        if (entry is Bubble && entry.yours && !leaving.contains(key))
          last - index,
    ];
    // How far a message's top is from its piece's: the gap over it, none
    // for the oldest read.
    double gapOver(int place) => place == last ? 0 : sizes.threadGap;
    // Where each piece in view starts, up from the view's foot, by its key,
    // as the list last laid them out: by place, they'd be wrong as soon as
    // a piece comes in under them, until the list lays them out again.
    final tops = useValueNotifier(const <String, double>{});
    final laid = useRef(keyed);
    // As what came in below what it drew away from the foot comes in, or
    // what takes its place up the thread, under what you read (A544), the
    // lowest piece in view, as the last frame laid it out, and how far up
    // the view its foot stood, where it stays (A106; below).
    (String, double)? keeps;
    // The pieces that leave what's over them where it is as they open in.
    final pushes = useMemoized(() => <String>{});
    final comesUp = !holdsUp.value && up.isNotEmpty && !atEnd();
    if ((comesBelow && !holdsBelow.value || comesUp) && list.isAttached) {
      final pieces = laid.value;
      ItemPosition? lowest;
      for (final each in list.itemPositions.value) {
        if (each.index >= pieces.length) continue;
        if (lowest == null || each.index < lowest.index) lowest = each;
      }
      if (lowest != null) {
        keeps = (
          pieces[pieces.length - 1 - lowest.index].$1,
          lowest.itemLeadingEdge,
        );
      }
      // What comes up the thread under that piece, out of sight, is there at
      // once, as only what opens in sight moves; above it, it moves nothing
      // you read.
      if (comesUp) {
        final under = [
          for (final (key, entry) in keyed.skip(
            last - (places[keeps?.$1] ?? last) + 1,
          ))
            if (entry.items.any((item) => up.contains(arrivedAs(item.id)))) key,
        ];
        opened.addAll(under);
        if (under.isEmpty && !comesBelow) keeps = null;
        // The line of a thread you started from a message in sight leaves
        // that message where you pressed, and what's under it glides down:
        // at once under reduced motion, as the message is held there.
        final yours = keyed.lastIndexWhere(
          (each) =>
              !under.contains(each.$1) &&
              switch (each.$2) {
                ThreadLinePiece(:final item) =>
                  up.contains(arrivedAs(item.id)) &&
                      ref
                          .read(threadStartsProvider.notifier)
                          .startedHere(item.thread),
                _ => false,
              },
        );
        if (yours > 0 && Motion.of(context).medium > Duration.zero) {
          pushes.add(keyed[yours].$1);
        } else if (yours > 0) {
          final over = keyed[yours - 1].$1;
          final at = list.itemPositions.value
              .where(
                (each) =>
                    each.index < pieces.length &&
                    pieces[pieces.length - 1 - each.index].$1 == over,
              )
              .firstOrNull;
          if (at != null) keeps = (over, at.itemLeadingEdge);
        }
      }
    }
    laid.value = keyed;
    useEffect(() {
      void heard() {
        if (!laidOut()) return;
        final view = scroll.position.viewportDimension;
        final pieces = laid.value;
        tops.value = {
          for (final each in list.itemPositions.value)
            if (each.index < pieces.length)
              pieces[pieces.length - 1 - each.index].$1:
                  each.itemTrailingEdge * view,
        };
      }

      list.itemPositions.addListener(heard);
      return () => list.itemPositions.removeListener(heard);
    }, [list]);
    // The line you read keeps its place as the phone is turned: the frame
    // that turns it builds the thread, which brings its list there (below).
    final turns = useState(0);
    final keepsLine = useRef<KeepsLine?>(null);
    final window = View.of(context);
    useEffect(() {
      final keeps = KeepsLine(
        context: context,
        window: window,
        list: list,
        view: () => switch (content.currentContext?.findRenderObject()) {
          final drawn? when laidOut() => RenderAbstractViewport.maybeOf(drawn),
          _ => null,
        },
        under: threadFade,
        atFoot: () => atEnd() && !ref.read(source).away,
        keyAt: (place) => switch (laid.value) {
          final pieces when place < pieces.length =>
            pieces[pieces.length - 1 - place].$1,
          _ => null,
        },
        onTurned: () => turns.value++,
      );
      keepsLine.value = keeps;
      WidgetsBinding.instance.addObserver(keeps);
      return () => WidgetsBinding.instance.removeObserver(keeps);
    }, [list, window]);
    // Where the view stands, as it rests: the piece at its foot and where
    // that piece's foot stands up the view, none at the chat's foot, and
    // the piece at its top, which the window keeps with what the thread
    // holds from that top down, so that the chat opens there again (L191).
    void tellPlace() {
      if (!context.mounted || !laidOut() || !list.isAttached) return;
      if (scroll.position.isScrollingNotifier.value) return;
      final pieces = laid.value;
      ItemPosition? lowest;
      ItemPosition? highest;
      for (final each in list.itemPositions.value) {
        if (each.index >= pieces.length) continue;
        if (pieces[pieces.length - 1 - each.index].$2.items.isEmpty) continue;
        if (lowest == null || each.index < lowest.index) lowest = each;
        if (highest == null || each.index > highest.index) highest = each;
      }
      if (lowest == null || highest == null) return;
      final foot = atEnd();
      ref
          .read(source.notifier)
          .placeIs(
            ThreadPlace(
              top: pieces[pieces.length - 1 - highest.index].$2.items.first.id,
              at: foot
                  ? null
                  : pieces[pieces.length - 1 - lowest.index].$2.items.last.id,
              edge: foot ? 0 : lowest.itemLeadingEdge,
            ),
          );
    }

    // The lowest of the agent's replies any part of which shows, as the
    // view rests, which Send feedback quotes while the chat is the last on
    // screen (feedback.md, *An agent's answer*; A403): its blocks' ids,
    // never their words.
    void tellAnswer() {
      if (!context.mounted || !laidOut() || !list.isAttached) return;
      if (scroll.position.isScrollingNotifier.value) return;
      final pieces = laid.value;
      (int, Bubble)? lowest;
      for (final each in list.itemPositions.value) {
        if (each.index >= pieces.length) continue;
        final piece = pieces[pieces.length - 1 - each.index].$2;
        if (piece is! Bubble || piece.yours) continue;
        if (lowest == null || each.index < lowest.$1) {
          lowest = (each.index, piece);
        }
      }
      if (run != null) return;
      ref.read(lastAnswerProvider.notifier).inView(chat, switch (lowest) {
        (_, final answer)? => AnswerShown(chat, [
          for (final block in answer.blocks) block.id,
        ]),
        null => null,
      });
    }

    // Where it rests, as it lands and as a scroll ends.
    void rested() {
      tellPlace();
      tellAnswer();
    }

    useEffect(() {
      list.itemPositions.addListener(rested);
      return () => list.itemPositions.removeListener(rested);
    }, [list]);
    // Opened where you left it, the piece that stood at the view's foot
    // stands there again in its first frame (L191).
    final opensAt = useMemoized(() {
      final place = ref.read(source.notifier).standsAt;
      final at = place?.at;
      if (place == null || at == null) return null;
      final index = keyed.lastIndexWhere(
        (each) => each.$2.items.any((item) => item.id == at),
      );
      return index < 0 ? null : (last - index, place.edge);
    });
    // The nearest of your messages whose top is above the view's, one cut
    // at the top among them (chat.md, *Scrolled up*, 2).
    int? yoursAbove() {
      final shown = tops.value;
      if (!laidOut() || shown.isEmpty) return null;
      final view = scroll.position.viewportDimension;
      final highest = shown.keys
          .map((key) => places[key] ?? -1)
          .reduce(math.max);
      for (final place in yours) {
        final top = shown[keyed[last - place].$1];
        if (top == null && place > highest) return place;
        if (top != null && top - gapOver(place) > view + .5) return place;
      }
      return null;
    }

    // Back to the next of your messages up the thread: its top lands just
    // under the thread's fade, from far up with a jump to near it, then a
    // glide the rest of the way, as the latest does (motion.md). A press
    // before it lands goes on to the one above it.
    final headingTo = useRef<String?>(null);
    // The piece at [place] into view, its top just under the thread's fade:
    // at once, in the frame that lays it out, built or not.
    Rect Function(int, RenderBox) topOf(int place) {
      final gap = gapOver(place);
      return (_, _) => Rect.fromLTWH(0, gap, 0, 0);
    }

    Future<void> standAt(int place) => list.jumpToIndex(
      place,
      alignment: 1,
      offset: -threadFade,
      targetRectResolver: topOf(place),
    );

    // The same, gliding there: from far, a jump to near it, then a glide the
    // rest of the way, while it is still [going] there.
    Future<void> landOn(int place, bool Function() going) async {
      final gap = gapOver(place);
      final glide = Motion.of(context).medium;
      // Where it lands: with its piece's top at the view's, and then down by
      // what's between its top and the fade's foot.
      if (glide > Duration.zero &&
          (list.estimateOffsetToReveal(place, 1) +
                      threadFade -
                      gap -
                      scroll.position.pixels)
                  .abs() >
              _glide) {
        await list.jumpToIndex(
          place,
          alignment: 1,
          offset: _glide - threadFade,
          targetRectResolver: topOf(place),
        );
        if (!going()) return;
      }
      await list.scrollToIndex(
        place,
        alignment: 1,
        offset: -threadFade,
        targetRectResolver: topOf(place),
        duration: glide,
        curve: Motion.curve,
      );
    }

    // The status bar lands on the oldest piece already loaded, without
    // fetching history while the reader stays there.
    void toLoadedTop() {
      if (!laidOut() || !list.isAttached) return;
      final oldest = keyed.indexWhere((piece) => !leaving.contains(piece.$1));
      if (oldest < 0) return;
      staysHere();
      seeks.value = null;
      atLoadedTop.value = true;
      unawaited(
        landOn(last - oldest, () => context.mounted && atLoadedTop.value),
      );
    }

    // What [at] says of the piece at [place] to [alignment] of the view, as
    // [landOn] lands: at its middle at .5, at its foot at 0.
    Future<void> bring(
      int place,
      bool Function() going, {
      required bool fresh,
      required double alignment,
      required Rect Function(RenderBox box) at,
    }) async {
      Rect rect(int _, RenderBox box) => at(box);
      final glide = Motion.of(context).medium;
      // In the frame that draws it, it isn't laid out yet to say how far.
      final away = fresh
          ? _glide + 1
          : list.estimateOffsetToReveal(place, alignment) -
                scroll.position.pixels;
      if (glide > Duration.zero && away.abs() > _glide) {
        await list.jumpToIndex(
          place,
          alignment: alignment,
          offset: away < 0 ? -_glide : _glide,
          targetRectResolver: rect,
        );
        if (!going()) return;
      }
      await list.scrollToIndex(
        place,
        alignment: alignment,
        targetRectResolver: rect,
        duration: glide,
        curve: Motion.curve,
      );
    }

    // The chat's map, which its scrollbar measures the whole chat by (S119;
    // scroll.md), and the label beside the thumb tells the time by: away
    // from the foot, with what lies below what's drawn (A106). A subagent's run
    // has none, and it measures what's read of it.
    final map = run == null ? ref.watch(chatMapProvider(chat)) : null;
    final whole = map == null
        ? null
        : WholeChat(
            map: map,
            oldest: thread.items.firstOrNull?.at,
            atStart: thread.atStart,
            newest: farHere ? items.lastOrNull?.at : null,
          );

    // When the message at [at] in the whole chat came, as the label beside
    // the thumb names it while you drag it: in what's read, where the drag
    // scrolls the view, the first piece with a time under the thread's fade,
    // where the thread lands on one, or the oldest read, once the view's top
    // stands above them all, at the top of what's read; above it, and below
    // it away from the foot, by the chat's map, which the thread opens at as
    // you let go (A106).
    DateTime? timeAt(WholeChat? whole, double at) {
      if (!laidOut()) return null;
      final position = scroll.position;
      final read = ScrollPlace.of(position);
      final above = whole?.unread(read.whole) ?? 0;
      final pieces = laid.value;
      if (at >= above &&
          at <= above + read.whole &&
          list.isAttached &&
          pieces.isNotEmpty) {
        final top = position.pixels + position.viewportDimension - threadFade;
        final from = math.min(
          list.indexForScrollOffset(top) ?? pieces.length - 1,
          pieces.length - 1,
        );
        for (var place = from; place >= 0; place--) {
          if (pieces[pieces.length - 1 - place].$2.items.firstOrNull?.at
              case final time?) {
            return time;
          }
        }
      }
      return whole?.timeAt(at, read.whole);
    }

    // Whether the thread draws what came at [at]: from its oldest item
    // drawn, or its start, up to its newest away from the foot, and on to
    // the end at the foot.
    bool draws(Thread thread, DateTime at) {
      final drawn = thread.items.take(thread.drawnEnd);
      final oldest = drawn.firstOrNull?.at;
      final newest = drawn.lastOrNull?.at;
      return (thread.atStart || (oldest != null && !oldest.isAfter(at))) &&
          (!thread.away || (newest != null && !newest.isBefore(at)));
    }

    // Where the piece [to] lands on stands among [pieces]: the piece the
    // thread showed at its time, the last that began at it or before, as
    // the label beside the thumb names the view's top while you drag it, on
    // the day it names: one of the day before gives way to the first after
    // it. One Find went to is the piece that holds its item, where one does
    // (A550).
    int? placeOf(List<(String, ThreadEntry)> pieces, _GoingTo to) {
      if (to.item case final id?) {
        final holds = pieces.lastIndexWhere(
          (piece) => piece.$2.items.any((item) => item.id == id),
        );
        if (holds >= 0) return pieces.length - 1 - holds;
      }
      bool from(ThreadItem item) => !item.at.isBefore(to.at);
      final firstFrom = pieces.indexWhere((piece) => piece.$2.items.any(from));
      final at = switch (pieces.lastIndexWhere(
        (piece) => !(piece.$2.items.firstOrNull?.at.isAfter(to.at) ?? true),
      )) {
        final before
            when before >= 0 &&
                sameDay(pieces[before].$2.items.first.at, to.at) =>
          before,
        final before => firstFrom >= 0 ? firstFrom : math.max(0, before),
      };
      return at < 0 || pieces.isEmpty ? null : pieces.length - 1 - at;
    }

    // Takes the view to the piece at [place], which [to] is, [fresh] in the
    // frame that draws it: where you let go of the thumb stands there at
    // once; what Find goes to lands by its item, its word in sight, and
    // going back to where you were reading stands as it stood
    // ([_GoingTo.item], [_GoingTo.edge]).
    void land(int place, _GoingTo to, {bool fresh = false}) {
      bool going() => context.mounted && goingTo.value == null;
      unawaited(switch (to) {
        _GoingTo(item: null) => standAt(place),
        _GoingTo(:final edge?) => bring(
          place,
          going,
          fresh: fresh,
          alignment: edge,
          at: (box) => Rect.fromLTWH(0, box.size.height, 0, 0),
        ),
        _ => bring(
          place,
          going,
          fresh: fresh,
          alignment: .5,
          at: (box) =>
              RenderFoundWords.strongIn(box) ??
              Rect.fromLTWH(0, gapOver(place), 0, 0),
        ),
      });
    }

    // Opens the chat at [to], which the thread doesn't draw, reading the
    // stretch of the chat's map that holds it and those around it at once,
    // and none between (A106): it lands there in the frame that draws them
    // (below).
    void openAtIt(_GoingTo to) {
      atLoadedTop.value = false;
      goes(to);
      unawaited(
        ref.read(source.notifier).openAt(to.at).then((opened) {
          if (!opened && context.mounted && identical(goingTo.value, to)) {
            goes(null);
          }
        }),
      );
    }

    // You take the thumb, or let it go: held, it chooses another place than
    // the one the thread was going to.
    void holdThumb(bool held) {
      thumbHeld.value = held;
      if (held) staysHere();
    }

    // Letting go of the thumb in what's drawn leaves the thread where the
    // drag did. Where the view's top can't stand in it, above it or below it
    // away from the foot, the chat opens there (A106): on the piece the
    // label beside the thumb names, at once where the thread draws it, else as
    // the chat opens at it.
    void letGo(WholeChat? whole, double at) {
      if (!laidOut() || !list.isAttached) return;
      final read = ScrollPlace.of(scroll.position);
      final above = whole?.unread(read.whole) ?? 0;
      if (at >= above && at <= above + read.whole - read.view + .5) return;
      final time = timeAt(whole, at);
      if (time == null) return;
      final now = ref.read(source);
      final to = _GoingTo(at: time, pages: now.pages);
      if (draws(now, time)) {
        if (placeOf(laid.value, to) case final place?) land(place, to);
        return;
      }
      openAtIt(to);
    }

    // Its Find goes to [item], which came at [at], or, given [edge], back to
    // it as it stood (A550): once the thread draws it, it lands there, and a
    // part of the chat it doesn't draw it opens at.
    void goTo(DateTime at, {required String item, double? edge}) {
      if (!laidOut() || !list.isAttached) return;
      final now = ref.read(source);
      final to = _GoingTo(at: at, pages: now.pages, item: item, edge: edge);
      if (!draws(now, at)) return openAtIt(to);
      staysHere();
      if (placeOf(laid.value, to) case final place?) land(place, to);
    }

    // Opened where you left it, what stood there let go since, it's read
    // again there (A653).
    useEffect(() {
      final reads = ref.read(source.notifier).takeReadsAt();
      if (reads case (:final place, :final at)?) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          goTo(at, item: place.at!, edge: place.edge);
        });
      }
      return null;
    }, const []);

    // In the frame that draws another part of the chat, or what came in
    // below what it drew, the view stands where it belongs before anything
    // is painted (A106): on the piece it went to, once what it opened at
    // comes; near the end of the foot, as the jump to the latest opens it
    // again; and with what you read where it was, as the phone is turned
    // (L657) or a page comes in below.
    final turned = keepsLine.value?.take();
    if (list.isAttached) {
      if (goingTo.value case final to?
          when !thread.opening && thread.pages != to.pages) {
        goes(null);
        if (draws(thread, to.at) ? placeOf(keyed, to) : null
            case final place?) {
          land(place, to, fresh: true);
        }
      } else if (toFoot.value && !thread.away && !thread.opening) {
        toFoot.value = false;
        if (keyed.isNotEmpty) {
          unawaited(
            list.jumpToIndex(
              0,
              offset: Motion.of(context).medium > Duration.zero ? -_glide : 0,
            ),
          );
        }
      } else if ((turned, places[turned?.key]) case (
        final line?,
        final place?,
      )) {
        keepsLine.value?.lands(line, place);
      } else if (keeps case (final key, final edge)) {
        if (places[key] case final place?) {
          unawaited(list.jumpToIndex(place, alignment: edge));
        }
      }
    }
    lastDrawn.value = drawnEnd > 0 ? thread.items[drawnEnd - 1].id : null;
    wasAway.value = farHere;
    openings.value = thread.openings;

    Future<void> toYourPrevious() async {
      if (!laidOut() || !list.isAttached) return;
      final from = places[headingTo.value];
      final place = from == null
          ? yoursAbove()
          : yours.where((each) => each > from).firstOrNull;
      if (place == null) return;
      staysHere();
      final key = keyed[last - place].$1;
      headingTo.value = key;
      try {
        await landOn(place, () => context.mounted && headingTo.value == key);
      } finally {
        if (headingTo.value == key) headingTo.value = null;
      }
    }

    // Where its Find goes (A550): to one it found, your word in sight, or
    // back to where you were reading before it went anywhere. The word may
    // come only once the run that folds it opens, or what it stands for is
    // read, so each frame that lays the thread out looks for it again until
    // it's in sight, or you scroll.
    final finds = ref.watch(find.select((finding) => finding.goes));
    final found = useRef(ref.read(find.notifier).taken);
    // The word it goes to, down the view; null while it isn't drawn.
    Rect? wordInView() {
      final view = scroll.position.context.notificationContext
          ?.findRenderObject();
      if (view == null || !view.attached) return null;
      return RenderFoundWords.strongIn(view);
    }

    bool inSight(Rect word) =>
        word.top >= threadFade &&
        word.bottom <= scroll.position.viewportDimension;
    // Takes the view to [word], drawn already: its middle at the view's, or
    // as near it as the thread's ends let it. Whether it had to.
    bool toWord(Rect word) {
      final position = scroll.position;
      final end =
          (position.pixels + position.viewportDimension / 2 - word.center.dy)
              .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (inSight(word) || (end - position.pixels).abs() < .5) return false;
      unawaited(jumpThenGlide(position, end, Motion.of(context).medium));
      return true;
    }

    void seek() {
      if (seeks.value == null || !laidOut() || !list.isAttached) return;
      if (goingTo.value != null || scroll.position.isScrollingNotifier.value) {
        return;
      }
      final word = wordInView();
      if (word == null || toWord(word)) return;
      if (drew.value?.$4 ?? true) seeks.value = null;
    }

    looksAgain.value = seek;
    void goNow() {
      final finds = ref.read(find).goes;
      if (!context.mounted ||
          finds == null ||
          finds.serial == found.value ||
          !laidOut() ||
          !list.isAttached) {
        return;
      }
      found.value = finds.serial;
      ref.read(find.notifier).took(finds);
      if (finds.back case (:final place, :final at)?) {
        seeks.value = null;
        if (place?.at case final item? when at != null) {
          goTo(at, item: item, edge: place!.edge);
        } else {
          unawaited(toTheLatest());
        }
        return;
      }
      final to = seeks.value = finds.to;
      if (to == null) return;
      if (wordInView() case final word?) {
        toWord(word);
      } else {
        goTo(to.at, item: to.itemId);
      }
    }

    if (finds != null && finds.serial != found.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => goNow());
    }

    // Back to the card a decision's head or a page's title goes back to
    // (navigation.md, *A thing's head carries its links*): the thread lands
    // on it as on your previous message, reading the pages before what it
    // holds until the card comes, and rings it while the landing holds. A
    // card the thread doesn't hold back to its start leaves it where it is.
    final landing = ref.watch(
      threadLandingProvider.select(
        (landing) => run == null && landing?.chat == chat ? landing : null,
      ),
    );
    final ringed = landing == null
        ? -1
        : keyed.lastIndexWhere(
            (each) =>
                !leaving.contains(each.$1) && each.$2.items.any(landing.lands),
          );
    final landed = useRef<int?>(null);
    final landingAsked = useRef(false);
    void landNow() {
      landingAsked.value = false;
      final landing = ref.read(threadLandingProvider);
      if (!context.mounted ||
          landing == null ||
          landing.chat != chat ||
          landed.value == landing.serial ||
          !laidOut() ||
          !list.isAttached) {
        return;
      }
      staysHere();
      final pieces = laid.value;
      final at = pieces.lastIndexWhere(
        (each) => each.$2.items.any(landing.lands),
      );
      if (at < 0) {
        final now = ref.read(source);
        if (!now.loaded) return;
        // Away from the foot, what it goes back to is back from the foot,
        // which opens first (A106).
        if (now.away) {
          ref.read(source.notifier).toTheFoot();
          return;
        }
        if (now.atStart) {
          landed.value = landing.serial;
          return;
        }
        // The thread builds again as the page comes, or once a failed one's
        // wait ends, and looks again.
        ref.read(source.notifier).loadOlder().ignore();
        return;
      }
      landed.value = landing.serial;
      unawaited(
        landOn(
          pieces.length - 1 - at,
          () =>
              context.mounted &&
              ref.read(threadLandingProvider)?.serial == landing.serial,
        ),
      );
    }

    if (landing != null &&
        landed.value != landing.serial &&
        !landingAsked.value) {
      landingAsked.value = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => landNow());
    }

    // The piece above it is live: a run there, whose lines arrive, lies
    // folded into the line of what the agent does now, which alone says it,
    // and each click on that line opens the run or folds it back (shell.md,
    // *Information lines pass by*). What a subagent was asked is none of its
    // work, and stands over its line with nothing after it too, as it does all
    // the while where its agent tells no more of it (A766).
    final ending = working.value && !farHere
        ? keyed.lastIndexWhere(
            (each) =>
                !_waits(each.$2) &&
                each.$2 is! NowLine &&
                !leaving.contains(each.$1),
          )
        : -1;
    final live = switch (ending < 0 ? null : keyed[ending].$2) {
      Run(lines: [FromAgent()]) when run != null => -1,
      Run() => ending,
      _ => -1,
    };
    final liveClicks = useValueNotifier(0);
    final hold = useMemoized(_ThreadHold.new)
      ..scroll = scroll
      ..list = list
      ..moved = moved
      ..content = content
      ..waitLine = waitLine
      ..toLoadedTop = toLoadedTop
      ..tops = tops
      ..heading = heading
      ..thumbHeld = thumbHeld
      ..going = going
      ..liveClicks = liveClicks
      ..opensAt = opensAt
      ..opened = opened
      ..settled = settled
      ..pushes = pushes
      ..built = built
      ..now = now
      ..atItsFoot = atItsFoot
      ..yoursAbove = yoursAbove
      ..toYourPrevious = toYourPrevious
      ..toTheLatest = toTheLatest
      ..timeAt = timeAt
      ..holdThumb = holdThumb
      ..letGo = letGo
      ..readPages = () {
        readOlder();
        readNewer();
      }
      ..scrollEnds = () {
        if (holdsBelow.value || holdsUp.value) rests.value++;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          rested();
          if (context.mounted) looksAgain.value?.call();
        });
      }
      ..youScroll = () {
        if (atLoadedTop.value) {
          atLoadedTop.value = false;
          afterFrame();
        }
        seeks.value = null;
      }
      ..left = (key) {
        folded.add(key);
        refold.value++;
      };
    return _ThreadTells(
      chat: chat,
      run: run,
      hold: hold,
      whole: whole,
      atOnce: atOnce,
      middle: (wait: face.middle, goesFar: goesFar, chat: chat),
      leavingFace: face.leaving,
      loaded: thread.loaded,
      roomAbove: thread.loaded && !thread.atStart,
      notice: (words: farHere ? null : notice.value, started: thread.started),
      top: face.top,
      jumps: (away: farHere, news: news, waits: waiting.isNotEmpty),
      yours: [for (final place in yours) keyed[last - place].$1],
      keyed: keyed,
      places: places,
      leaving: leaving,
      live: live,
      ringed: ringed,
      foot: (
        step:
            working.value ||
            underway.value ||
            interrupted.value ||
            starting.value,
        runs: background.value,
        steps: row.working || row.underway || row.interrupted || row.starting,
      ),
      arrived: thread.arrived,
      fromQueue: thread.fromQueue,
      writerOf: writerOf,
      writer: writes.value,
      risesBy: face.risesBy,
      child: const _OverJumps(child: _ThreadFrame()),
    );
  }
}

/// Where the thread goes: what came [at] a time, with how many [pages] it
/// had read as it set out, as you let go of its thumb; or, of what came then,
/// the piece that holds [item], as Find goes to what it found, its foot
/// [edge] up the view when it goes back to where you were reading (A550).
class _GoingTo {
  const _GoingTo({required this.at, required this.pages, this.item, this.edge});

  final DateTime at;
  final int pages;
  final String? item;
  final double? edge;
}

/// What the parts of a chat's thread share, made once with it ([_Thread]):
/// its scroll, its list and its keys; and what they do, each as the thread's
/// latest build has it, so that a part that wasn't built again does what the
/// thread does now.
class _ThreadHold {
  late ScrollController scroll;
  late ListController list;

  /// Told as the view moves: a scroll, or a jump of the list's.
  late Listenable moved;

  /// The scroll view's content, and the line where its history will stand.
  late GlobalKey content, waitLine;
  late VoidCallback toLoadedTop;

  /// Where each piece in view starts, up from the view's foot, by its key.
  late ValueNotifier<Map<String, double>> tops;

  /// Whether it's on its way to the latest.
  late ValueNotifier<bool> heading;

  /// Whether you hold its thumb.
  late ValueNotifier<bool> thumbHeld;

  /// Whether it's on its way to where you let go of its thumb.
  late ValueListenable<bool> going;

  /// The clicks on the line of what the agent does now, each opening the
  /// live run over it or folding it back.
  late ValueNotifier<int> liveClicks;

  /// Where it opens, as you left it (L191): a piece's place, and how far up
  /// the view its foot stands.
  late (int, double)? opensAt;

  /// The pieces that have opened in, by key, and the items that came before
  /// the view was built.
  late Set<String> opened, settled;

  /// The pieces, by key, that leave what's over them where it is as they open
  /// in, and push what's under them down, in place of the thread keeping its
  /// foot (A544).
  late Set<String> pushes;

  /// The pieces built now, by key, which each joins while it is.
  late Map<String, State<_Entry>> built;

  /// The day it tells the time by.
  late DateTime now;

  /// Whether the view stands at the chat's foot, its Find having you at one
  /// it found there too.
  late bool Function() atItsFoot;
  late int? Function() yoursAbove;
  late Future<void> Function() toYourPrevious, toTheLatest;
  late DateTime? Function(WholeChat? whole, double at) timeAt;
  late ValueChanged<bool> holdThumb;
  late void Function(WholeChat? whole, double at) letGo;

  /// Reads the pages before and after what it holds, where the view stands
  /// near them.
  late VoidCallback readPages;

  /// Called as a scroll of it ends, and as you scroll it, which ends what
  /// its Find still goes to.
  late VoidCallback scrollEnds, youScroll;

  /// Called as the piece known by a key has folded away.
  late void Function(String key) left;
}

/// The parts of a chat's thread that each read what they draw of it: how
/// much of the chat its scrollbar measures, the face in its middle, what
/// scrolls, its history's notice, its pieces' order, the face at its top and
/// the buttons that jump through it. A piece is a part by its key.
enum _Part { bar, middle, scroll, notice, pieces, top, jumps }

/// What a chat's thread tells each part of its view, by [_Part] or by a
/// piece's key, as its build has it: a part builds again as what it reads
/// changed, and alone (A524).
class _ThreadTells extends InheritedModel<Object> {
  _ThreadTells({
    required this.chat,
    required this.run,
    required this.hold,
    required this.whole,
    required this.atOnce,
    required this.middle,
    required this.leavingFace,
    required this.loaded,
    required this.roomAbove,
    required this.notice,
    required this.top,
    required this.jumps,
    required this.yours,
    required this.keyed,
    required this.places,
    required this.leaving,
    required this.live,
    required this.ringed,
    required this.foot,
    required this.arrived,
    required this.fromQueue,
    required this.writerOf,
    required this.writer,
    required this.risesBy,
    required super.child,
  });

  final ChatId chat;

  /// The subagent of the chat's whose run it is, by its id (A766); null for the
  /// chat's own thread.
  final String? run;
  final _ThreadHold hold;

  /// The whole chat, which its scrollbar measures; null for none known.
  final WholeChat? whole;

  /// Whether nothing of it moves in this frame ([_AtOnce]).
  final bool atOnce;

  /// What the face in its middle says while it draws none of its history,
  /// whether it stands there for a place far from what it draws, and whose
  /// it is.
  final ({ViewWait? wait, bool goesFar, ChatId chat}) middle;

  /// The face that stood at its top, as it leaves.
  final Widget leavingFace;

  /// Whether it holds its newest page, and whether the chat has history
  /// older than what's drawn.
  final bool loaded, roomAbove;

  /// The history's notice, once shown, and whether the stream started.
  final ({String? words, bool started}) notice;

  /// The face where older history will come, while it's on its way.
  final Widget? top;

  /// Whether it draws a part of the chat away from its foot; whether
  /// anything that arrived waits to be drawn, and whether that holds
  /// something you'd stop to read.
  final ({bool away, bool news, bool waits}) jumps;

  /// Your messages' pieces, by key, the nearest the end first.
  final List<String> yours;

  /// Its pieces, the oldest first, each by its key; the place of each up from
  /// the foot; those that left it, and fold away; the run that ends it while
  /// its agent works, whose lines arrive, by its place from the oldest, or
  /// -1 for none; and the card it landed on.
  final List<(String, ThreadEntry)> keyed;
  final Map<String, int> places;
  final Set<String> leaving;
  final int live;
  final int ringed;

  /// What stands at its foot, as it was kept there while you read further up
  /// (A185): whether what its agent does now does, and what it runs beside its
  /// turn; and whether it does something now ([LiveLine.steps]).
  final ({bool step, BackgroundRuns runs, bool steps}) foot;

  /// The items that arrived while the chat was open, and what each message of
  /// yours was drawn by before ([Thread.arrived], [Thread.fromQueue]).
  final Set<String> arrived;
  final Map<String, String> fromQueue;

  /// Which agent wrote each item ([writersOf]; A458), the chat's by default.
  final AgentKind Function(String id) writerOf;
  final AgentKind writer;

  /// How a piece rises in under the history's face ([HistoryFace.risesBy]).
  final Animation<double>? Function(String key) risesBy;

  /// What each piece read of it, as it stood as it was read.
  final _read = <String, _PieceDraws?>{};

  /// What [part] of the thread reads of it, told again only as that changes.
  static _ThreadTells of(BuildContext context, _Part part) =>
      InheritedModel.inheritFrom<_ThreadTells>(context, aspect: part)!;

  /// What the piece known by [key] draws, told again only as that changes;
  /// null once it's gone from the thread.
  static _PieceDraws? pieceOf(BuildContext context, String key) =>
      InheritedModel.inheritFrom<_ThreadTells>(
        context,
        aspect: key,
      )!._pieceOf(key);

  /// It as it stands, with nothing told again.
  static _ThreadTells at(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ThreadTells>()!;

  _PieceDraws? _pieceOf(String key) => _read.putIfAbsent(key, () {
    final place = places[key];
    if (place == null) return null;
    final index = keyed.length - 1 - place;
    final entry = keyed[index].$2;
    // A message the agent took from your queue opens in if its queued one
    // arrived and never did.
    final came = fromQueue[entry.id] ?? entry.id;
    final blocks = entry is Bubble ? entry.blocks : const <ThreadItem>[];
    return _PieceDraws(
      entry: entry,
      writer: switch (entry.items.firstOrNull) {
        final item? => writerOf(item.id),
        null => writer,
      },
      rise: risesBy(key),
      comes:
          entry is NowLine ||
          (arrived.contains(came) && !hold.settled.contains(came)),
      leaving: leaving.contains(key),
      first: index == 0,
      live: index == live,
      opensRun: entry is NowLine && live >= 0,
      foot: entry is NowLine ? foot : null,
      ringed: index == ringed,
      now: hold.now,
      arrivals: {
        for (final block in blocks)
          if (arrived.contains(block.id)) block.id,
      },
      drawnAs: {for (final block in blocks) block.id: ?fromQueue[block.id]},
    );
  });

  // Each part says for itself whether what it reads changed.
  @override
  bool updateShouldNotify(_ThreadTells oldWidget) => true;

  @override
  bool updateShouldNotifyDependent(
    _ThreadTells oldWidget,
    Set<Object> dependencies,
  ) => dependencies.any(
    (part) => switch (part) {
      _Part.bar => whole != oldWidget.whole,
      _Part.middle => atOnce != oldWidget.atOnce || middle != oldWidget.middle,
      _Part.scroll =>
        loaded != oldWidget.loaded || roomAbove != oldWidget.roomAbove,
      _Part.notice => notice != oldWidget.notice,
      _Part.pieces => !_sameKeys(keyed, oldWidget.keyed),
      _Part.top => top != oldWidget.top,
      _Part.jumps =>
        jumps != oldWidget.jumps || !listEquals(yours, oldWidget.yours),
      final String key => _pieceOf(key) != oldWidget._pieceOf(key),
      _ => true,
    },
  );

  /// Whether the pieces of [a] and of [b] are the same ones, in one order.
  static bool _sameKeys(
    List<(String, ThreadEntry)> a,
    List<(String, ThreadEntry)> b,
  ) => a.length == b.length && a.indexed.every((at) => at.$2.$1 == b[at.$1].$1);
}

/// What one piece of a chat's thread draws: the same as another of the same
/// entry, standing as it stood.
@immutable
class _PieceDraws {
  const _PieceDraws({
    required this.entry,
    required this.writer,
    required this.rise,
    required this.comes,
    required this.leaving,
    required this.first,
    required this.live,
    required this.opensRun,
    required this.foot,
    required this.ringed,
    required this.now,
    required this.arrivals,
    required this.drawnAs,
  });

  final ThreadEntry entry;

  /// The agent that wrote it ([writersOf]; A458): the chat's, or, above a
  /// move's line, the one it moved from, which its words and its lines
  /// name, and whose marks and lists read your words in it ([WrittenBy]).
  final AgentKind writer;

  /// How it rises in under the history's face, as what came while it stood
  /// ([RisesIn]); null for a piece that was there.
  final Animation<double>? rise;

  /// Whether it arrived while the chat was open, and opens in once.
  final bool comes;

  /// Whether it left the thread, so that it folds away where it is.
  final bool leaving;

  /// Whether it is the oldest read, with nothing above it.
  final bool first;

  /// Whether it is the run that ends the thread while the agent works, whose
  /// lines arrive.
  final bool live;

  /// Whether a run is live over the line of what the agent does now, for its
  /// click to open.
  final bool opensRun;

  /// What stands at the thread's foot, for the line there ([_ThreadTells.foot]);
  /// null for any other piece.
  final ({bool step, BackgroundRuns runs, bool steps})? foot;

  /// Whether it is the card the thread landed on, ringed ([CardRing]).
  final bool ringed;

  final DateTime now;

  /// The blocks of its message that arrived while the chat was open.
  final Set<String> arrivals;

  /// The id each message of yours was drawn by before it took the place of
  /// one on its way or queued, by its own ([BubbleView.drawnAs]).
  final Map<String, String> drawnAs;

  @override
  bool operator ==(Object other) =>
      other is _PieceDraws &&
      other.entry == entry &&
      other.writer == writer &&
      other.rise == rise &&
      other.comes == comes &&
      other.leaving == leaving &&
      other.first == first &&
      other.live == live &&
      other.opensRun == opensRun &&
      other.foot == foot &&
      other.ringed == ringed &&
      other.now == now &&
      setEquals(other.arrivals, arrivals) &&
      mapEquals(other.drawnAs, drawnAs);

  @override
  int get hashCode => Object.hash(entry, leaving, first, live, ringed);
}

/// How far over the thread's foot the lower of the buttons that jump through
/// it stands ([_Jumps]): over the composer, and over the tab of staged messages
/// while that stands there.
///
/// Where its agent answered you stands over the composer, that keeps the tab's
/// room itself ([AnsweredBar]), and the thread ends above both.
double _jumpsOver(BuildContext context, WidgetRef ref, _ThreadTells tells) {
  final _ThreadTells(:chat, :run) = tells;
  if (run != null) return _overComposer;
  final (:over, stands: _) = _tabOver(ref, chat);
  final tabStands =
      over &&
      ref.watch(stagedProvider.select((all) => all[chat]?.isNotEmpty ?? false));
  return _overComposer + (tabStands ? StagedTab.heightOf(context) : 0);
}

/// [child], the thread, its thumb's way on the phone ending over the buttons
/// that jump through it ([_Jumps]), whether they show or not.
class _OverJumps extends ConsumerWidget {
  const _OverJumps({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ThumbFoot(
    room: JumpButton.footOf(
      context,
      above: _jumpsOver(context, ref, _ThreadTells.at(context)),
      count: 2,
      between: _betweenJumps,
    ),
    child: child,
  );
}

/// The buttons that jump through the thread. Scrolled up, one waits just
/// above the composer at its right edge, and brings you back to the latest
/// (chat.md, *Scrolled up*). Above it, in a place of its own, which it keeps
/// while the latest's fades, a second one takes you back to your previous
/// message once one of yours is above the view. At the end, neither shows.
/// Their shadows fall on the composer, as the chat draws the thread over it.
/// While a tab of staged messages stands on the composer, they stand above
/// it, gliding up as it rises and down as it sinks (design page 22, 5). On the
/// phone, the thumb's way ends over them, and glides with them ([ThumbFoot]).
class _Jumps extends ConsumerWidget {
  const _Jumps();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tells = _ThreadTells.of(context, _Part.jumps);
    final _ThreadTells(:hold, jumps: (:away, :news, :waits)) = tells;
    final buttons = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        HookBuilder(
          builder: (context) {
            // Only once the view has left the end, and not on the way
            // back to it, as the button to the latest, so that at the
            // end it never covers your bubbles (the owner,
            // 2026-11-09).
            final read = useMemoized(
              () => Listenable.merge([hold.moved, hold.tops]),
              [hold],
            );
            final back = useListenableSelector(
              read,
              () => !hold.atItsFoot() && hold.yoursAbove() != null,
            );
            final going = useValueListenable(hold.heading);
            return JumpButton(
              glyph: Glyphs.chevronsUp,
              label: 'Your previous message',
              shown: back && !going,
              onPressed: () => unawaited(hold.toYourPrevious()),
            );
          },
        ),
        const SizedBox(height: _betweenJumps),
        HookBuilder(
          builder: (context) {
            final up = useListenableSelector(
              hold.moved,
              () => !hold.atItsFoot(),
            );
            final going = useValueListenable(hold.heading);
            return JumpButton(
              glyph: Glyphs.chevronsDown,
              label: 'To the latest',
              shown: (up || away || waits) && !going,
              dot: news,
              onPressed: () => unawaited(hold.toTheLatest()),
            );
          },
        ),
      ],
    );
    return AnimatedPositioned(
      duration: Motion.of(context).medium,
      curve: Motion.curve,
      left: 0,
      right: 0,
      bottom: _jumpsOver(context, ref, tells),
      child: ComposerColumn(
        child: Align(
          alignment: Alignment.bottomRight,
          heightFactor: 1,
          child: buttons,
        ),
      ),
    );
  }
}

/// A chat's thread's view: what scrolls, under its scrollbar and the buttons
/// that jump through it. Its text is selectable throughout, as a page's is
/// (chat.md, *Hover and copy*), Search beside Copy finding the words as a
/// live page of its chat.
///
/// Its one scrollbar, its thumb alone (scroll/p4 A), measures the whole
/// chat, its map's estimate of what isn't read above what is (scroll.md, *It
/// measures the whole chat*). As you drag it, the day and time you'd land on
/// ride beside it, the day alone on the phone, and letting go where nothing
/// is read yet opens the chat there, both staying until it does.
class _ThreadFrame extends StatelessWidget {
  const _ThreadFrame();

  @override
  Widget build(BuildContext context) {
    final hours = Hours.of(context);
    final _ThreadTells(:chat, :hold, :whole, :leavingFace) = _ThreadTells.of(
      context,
      _Part.bar,
    );
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        NotificationListener<ThumbHoldNotification>(
          onNotification: (thumb) {
            if (thumb.depth == 0) hold.holdThumb(thumb.held);
            return false;
          },
          child: QuietScrollbar(
            controller: hold.scroll,
            measure: whole?.measure,
            toPixels: whole?.toPixels,
            label: (context, at) => switch (hold.timeAt(whole, at)) {
              final time? when FormFactor.of(context) == FormFactor.phone =>
                ThumbLabel(day: dayNameLabel(time, hold.now)),
              final time? => ThumbLabel(
                time: buildLabel(time, hold.now, hours),
              ),
              null => null,
            },
            onLetGo: (at) => hold.letGo(whole, at),
            going: hold.going,
            // The jumps over the thread, and under the label, which you look
            // at as you drag the thumb.
            over: const _Jumps(),
            // What came in below what's drawn, away from the foot, comes in
            // as the view rests (A106).
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (_) {
                hold.scrollEnds();
                return false;
              },
              child: ThumbHeld(
                held: hold.thumbHeld,
                child: ReadSelection(
                  chat: chat,
                  child: const ThreadKeyboard(child: _FaceOver()),
                ),
              ),
            ),
          ),
        ),
        // The face that stood at its top, as it rises from where it stood
        // and fades, ahead of the older history coming in under it (design
        // page 57, 3).
        Positioned.fill(child: leavingFace),
      ],
    );
  }
}

/// What scrolls, under its agent's face while none of its history is drawn
/// yet ([WaitsFor]); and out of sight while the thread reads the part of the
/// chat you let go of the thumb at, which what it draws isn't: nothing stands
/// there until that comes, but the same face once the wait has held.
class _FaceOver extends StatelessWidget {
  const _FaceOver();

  @override
  Widget build(BuildContext context) {
    final _ThreadTells(:hold, :atOnce, :run, middle: (:wait, :goesFar, :chat)) =
        _ThreadTells.of(context, _Part.middle);
    return _AtOnce(
      atOnce: atOnce,
      child: WaitsFor(
        wait: wait,
        chat: chat,
        rises: true,
        builder: (_) => WaitsFor(
          wait: goesFar ? const ViewReading('Reading the history') : null,
          chat: chat,
          keeps: true,
          builder: (_) => IgnorePointer(
            ignoring: goesFar,
            child: NotificationListener<UserScrollNotification>(
              onNotification: (scrolls) {
                if (scrolls.direction != ScrollDirection.idle) hold.youScroll();
                return false;
              },
              child: FoundInThread(
                chat: chat,
                run: run,
                child: const _Scroll(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What scrolls: the thread's pieces, what its foot says under them, and
/// where older history will come over them. It rests on its newest line, so
/// what opens or folds in it keeps its foot, and stays where it is as what's
/// above glides (motion.md).
class _Scroll extends StatelessWidget {
  const _Scroll();

  @override
  Widget build(BuildContext context) {
    final sizes = Sizes.of(context);
    final _ThreadTells(:hold, :loaded, :roomAbove) = _ThreadTells.of(
      context,
      _Part.scroll,
    );
    return RestsOnFoot(
      child: ShaderMask(
        // Older messages fade out above (app.css's `.thread`).
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0x00000000), Color(0xFF000000)],
          stops: [0, math.min(1, threadFade / bounds.height)],
        ).createShader(bounds),
        // Laid out at last, as it shows, it reads the page before what it
        // read as it would have then.
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            hold.readPages();
            return false;
          },
          // Its selection's edges where the window draws them, and its
          // scroll at them, as it draws bigger (A226). Nothing in it is
          // built by its size: a step of a panel's glide, which narrows the
          // chat, lays its column out again, centred, and builds none of its
          // lines (A319); nor does a step of the phone's keyboard, which
          // leaves it less height (A178).
          child: ScrolledSelection(
            child: StatusBarScroll(
              toTop: () => hold.toLoadedTop(),
              child: CustomScrollView(
                controller: hold.scroll,
                reverse: true,
                // Its bar is the thread's own, around it, which measures
                // the whole chat (scroll.md).
                scrollBehavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false),
                slivers: [
                  const _StagedRoom(),
                  ScrolledContent(
                    // One column, as wide as the window lets it be (app.css's
                    // `.thread`), centred on whole pixels.
                    child: SliverCentredColumn(
                      key: hold.content,
                      padding: sizes.threadPadding,
                      column: sizes.threadColumn,
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          // There with the newest page, or with the stream's
                          // start once it comes after that page (A63).
                          if (loaded) const _ExpiryNotice(),
                          // Its newest rows, or those you left it at, come
                          // first as a chat opens (A687).
                          const SliverInTurn(
                            part: Part.above,
                            stretch: 280,
                            then: 560,
                            sliver: _Pieces(),
                          ),
                          const _HistoryTop(),
                        ],
                      ),
                    ),
                  ),
                  // Above that, while the chat has history older than
                  // what's drawn, room to scroll up into, however little
                  // is drawn: it reads the page before, and the scrollbar
                  // shows there's more. None at the chat's start (L104).
                  if (roomAbove) const RoomAbove(extent: _roomAbove),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether a tab that stands on chat [chat]'s box, of what's staged, stands
/// [over] its thread, and whether the box [stands] at all, which an archived
/// chat's doesn't. Where its agent answered you stands over the box, the tab
/// stands over that instead ([AnsweredBar]).
({bool over, bool stands}) _tabOver(WidgetRef ref, ChatId chat) {
  final draws = ref.watch(drawnOf(chat, (chat) => (archived: chat.archived)));
  final stands = !(draws?.archived ?? true);
  final free = ref.watch(
    chatModelProvider(chat).select((model) => model?.answered.isEmpty ?? true),
  );
  return (over: stands && free, stands: stands);
}

/// The room a chat's thread keeps at its foot, under its last piece, while the
/// tab of what's staged stands over it (chat.md, *Stage a message, send
/// another, bring it back*), so that the tab never covers Cancel under a
/// message on its way, or Send again. It opens and folds with the tab
/// ([useStagedRoom]), and it alone builds as it does. Up the thread, what you
/// read stays where it is as the tab comes and goes, whether the room is the
/// thread's or the bar's of its agent's answers, which lifts the thread's
/// foot instead.
class _StagedRoom extends HookConsumerWidget {
  const _StagedRoom();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final _ThreadTells(:chat, :run) = _ThreadTells.at(context);
    // A subagent's run has no box.
    if (run != null) return const SliverToBoxAdapter();
    final (:over, :stands) = _tabOver(ref, chat);
    return RoomBelow(
      extent: useStagedRoom(context, ref, chat, stands: over),
      over: useStagedRoom(context, ref, chat, stands: stands),
    );
  }
}

/// Under everything, what you queued and the cards too, the day Claude starts
/// deleting the chat's history, from 15 days before (SPEC §9.1): it opens in
/// or folds away as the day comes near or moves off.
class _ExpiryNotice extends StatelessWidget {
  const _ExpiryNotice();

  @override
  Widget build(BuildContext context) {
    final _ThreadTells(notice: (:words, :started)) = _ThreadTells.of(
      context,
      _Part.notice,
    );
    return SliverToBoxAdapter(
      child: Fold(
        key: ValueKey(started),
        child: switch (words) {
          final words? => Padding(
            padding: EdgeInsets.only(top: Sizes.of(context).threadGap),
            child: InfoLineRow(glyph: Glyphs.alert, what: words),
          ),
          null => null,
        },
      ),
    );
  }
}

/// The thread's pieces, in positioned_sliver_list's list, which keeps the
/// scroll bar steady as older pages come in, and can jump to a piece, built
/// or not (chat.md, *Fixes you asked for*, 2). It builds as a piece comes,
/// goes or moves, and each piece reads what it draws by its key
/// ([_PieceOf]).
class _Pieces extends StatelessWidget {
  const _Pieces();

  @override
  Widget build(BuildContext context) {
    final _ThreadTells(:hold, :keyed, :places) = _ThreadTells.of(
      context,
      _Part.pieces,
    );
    return KeyList.pieces(
      controller: hold.list,
      count: keyed.length,
      // Its newest message, over what stands under it, as what its agent is
      // doing; its foot while it holds none.
      chosenAt: () => math.max(
        0,
        keyed.reversed.toList().indexWhere((each) => each.$2 is Bubble),
      ),
      child: SuperSliverList(
        listController: hold.list,
        initialIndex: hold.opensAt?.$1,
        initialAlignment: hold.opensAt?.$2 ?? 0,
        delegate: SliverChildBuilderDelegate(
          (context, place) {
            final key = keyed[keyed.length - 1 - place].$1;
            return _PieceOf(
              key: ValueKey(key),
              known: key,
              child: const HeardStop(child: _Entry()),
            );
          },
          childCount: keyed.length,
          findChildIndexCallback: (key) =>
              places[(key as ValueKey<String>).value],
        ),
      ),
    );
  }
}

/// Above it all, where the history will stand, while it's on its way: why,
/// with its agent's avatar moving; it opens in and folds away as its cause
/// comes and goes (L100). The fill measures what's drawn without it.
class _HistoryTop extends StatelessWidget {
  const _HistoryTop();

  @override
  Widget build(BuildContext context) {
    final _ThreadTells(:hold, :top) = _ThreadTells.of(context, _Part.top);
    return SliverToBoxAdapter(
      child: KeyedSubtree(
        key: hold.waitLine,
        child: switch (top) {
          final top? => Padding(
            padding: EdgeInsets.only(bottom: Sizes.of(context).threadGap),
            child: top,
          ),
          null => const SizedBox.shrink(),
        },
      ),
    );
  }
}

/// Names the piece under it to itself, [known]: the piece is made the same
/// for each, so that the list, as it builds, builds none of them.
class _PieceOf extends InheritedWidget {
  const _PieceOf({super.key, required this.known, required super.child});

  final String known;

  static String at(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PieceOf>()!.known;

  // The list keys each piece by it, so none becomes another.
  @override
  bool updateShouldNotify(_PieceOf oldWidget) => known != oldWidget.known;
}

/// [child], which moves nothing while [atOnce]: each of its transitions
/// that starts then reaches its end at once, as under reduced motion
/// ([Motion.instant]), as what came while a kept chat was closed takes
/// its place (L191).
class _AtOnce extends StatelessWidget {
  const _AtOnce({required this.atOnce, required this.child});

  final bool atOnce;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: atOnce ? media.copyWith(disableAnimations: true) : media,
      child: child,
    );
  }
}

/// What of [thread] that arrived and isn't [shown] took its place up it,
/// above or right under something you've been shown, by the id it arrived by:
/// all but what comes under everything shown, which waits for you there.
Iterable<ThreadItem> _upThread(
  Thread thread, {
  required Set<String> shown,
  required String Function(String id) arrivedAs,
}) {
  if (thread.arrived.every(shown.contains)) return const [];
  bool waits(ThreadItem item) =>
      thread.arrived.contains(arrivedAs(item.id)) &&
      !shown.contains(arrivedAs(item.id));
  final drawn = thread.items.sublist(0, thread.drawnEnd);
  final last = drawn.lastIndexWhere(
    (item) => standsInChat(item) && !waits(item),
  );
  if (last < 0) return const [];
  return [
    for (final (index, item) in drawn.indexed)
      if (waits(item) &&
          standsInChat(item) &&
          (index < last || isRuddrs(item) && !item.at.isAfter(drawn[last].at)))
        item,
  ];
}

/// Whether [entry] is a message you queued, or one on its way behind them,
/// which waits at the thread's foot.
bool _waits(ThreadEntry entry) => entry is Bubble && entry.waits;

/// [keyed] with each piece [drawn] showed that has left the thread since,
/// kept where it was, after the piece it followed, until it has [folded]
/// away; and the keys of those it keeps. A piece leaves once each of its
/// items has left the thread, none of them [held] now, or joined a piece
/// shown, as a run's do when it joins the run below it. One that isn't
/// [built] now, scrolled far off, goes at once, and so does one whose items
/// the thread holds but no piece shows, as before a turn's start.
(List<(String, ThreadEntry)>, Set<String>) _withLeaving(
  List<(String, ThreadEntry)> keyed, {
  required List<(String, ThreadEntry)> drawn,
  required Set<String> held,
  required bool Function(String key) built,
  required Set<String> folded,
}) {
  final shown = {for (final (key, _) in keyed) key};
  final joined = {
    for (final (_, entry) in keyed)
      for (final item in entry.items) item.id,
  };
  final kept = <String?, List<(String, ThreadEntry)>>{};
  final leaving = <String>{};
  String? after;
  for (final (key, entry) in drawn) {
    if (shown.contains(key)) {
      after = key;
    } else if (built(key) &&
        !folded.contains(key) &&
        entry.items.every(
          (item) => !held.contains(item.id) || joined.contains(item.id),
        )) {
      leaving.add(key);
      (kept[after] ??= []).add((key, entry));
    }
  }
  folded.clear();
  if (kept.isEmpty) return (keyed, leaving);
  return (
    [
      ...?kept[null],
      for (final each in keyed) ...[each, ...?kept[each.$1]],
    ],
    leaving,
  );
}

/// One piece of the thread, which opens in when it arrived while the chat was
/// open, and folds away once it leaves. It reads what it draws by its key
/// ([_PieceDraws]), and builds as that changed.
class _Entry extends ConsumerStatefulWidget {
  const _Entry();

  @override
  ConsumerState<_Entry> createState() => _EntryState();
}

class _EntryState extends ConsumerState<_Entry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _open;
  late final _opening = Motion.curved(_open);

  /// It whole, whatever of it shows yet, and how far open it was as it last
  /// pushed what's under it down.
  final _whole = GlobalKey();
  var _pushed = 0.0;

  /// What the thread knows it by.
  late final String _known;

  /// What it shares with the thread's other parts, and whose thread it is.
  late final _ThreadHold _hold;
  late final ChatId _chat;
  late final String? _run;

  /// What it draws, as it was last once it's gone from the thread.
  late _PieceDraws _draws;

  @override
  void initState() {
    super.initState();
    _known = _PieceOf.at(context);
    final tells = _ThreadTells.at(context);
    _hold = tells.hold;
    _chat = tells.chat;
    _run = tells.run;
    _draws = tells._pieceOf(_known)!;
    final arrived = _draws.comes && _hold.opened.add(_known);
    _open = AnimationController(vsync: this, value: arrived ? 0 : 1)
      ..addStatusListener((status) {
        if (status.isDismissed) _folded();
      });
    _hold.built[_known] = this;
    if (arrived && _hold.pushes.contains(_known)) {
      _opening.addListener(_push);
    }
  }

  /// Scrolls the thread by what it opened since, before the frame lays that
  /// out, so that what's over it stays where it is: never while you scroll.
  void _push() {
    final opened = _opening.value - _pushed;
    _pushed = _opening.value;
    final whole = _whole.currentContext?.size?.height;
    final position = Scrollable.maybeOf(context)?.position;
    if (whole == null ||
        position == null ||
        position.isScrollingNotifier.value) {
      return;
    }
    position.correctBy(whole * opened);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final left = _draws.leaving;
    _draws = _ThreadTells.pieceOf(context, _known) ?? _draws;
    if (_draws.comes) _hold.opened.add(_known);
    _open.duration = Motion.of(context).medium;
    if (_draws.leaving) {
      _fold();
    } else if (left || _open.isDismissed) {
      _open.forward();
    }
  }

  /// Folds it away where it is, unless it is folding already.
  void _fold() {
    if (_open.status == AnimationStatus.reverse) return;
    _open.reverse();
    // Under reduced motion it folds at once, and one that started open never
    // reported it, so its listener heard nothing.
    if (_open.isDismissed) _folded();
  }

  /// Tells the thread, once it has folded away, after the frame, so that the
  /// thread builds without it.
  void _folded() {
    if (!_draws.leaving) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _draws.leaving) _hold.left(_known);
    });
  }

  @override
  void dispose() {
    if (identical(_hold.built[_known], this)) _hold.built.remove(_known);
    _opening.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hours = Hours.of(context);
    final chat = _chat;
    final _PieceDraws(:entry, :writer, :now, :leaving, :live) = _draws;
    final gap = _draws.first ? 0.0 : Sizes.of(context).threadGap;
    void interrupt() => ref.read(chatActionsProvider).stopTurn(chat);
    final piece = FoldTransition(
      sizeFactor: _opening,
      // In the thread it keeps its foot as it opens or folds, so what it
      // shows stays where it is while what's above glides (motion.md). Open,
      // what it shows may draw past the column, as a line's ground does.
      alignment: RestsOnFoot.alignmentOf(context),
      // Each piece is the column's width (app.css's `.thread > *`). A run
      // keeps the room over it itself, which folds with it into the line
      // of what the agent does now.
      child: Container(
        key: _whole,
        width: double.infinity,
        // A thread's line keeps its own, close under its message.
        padding: EdgeInsets.only(
          top: entry is Run || entry is ThreadLinePiece ? 0 : gap,
        ),
        child: WrittenBy(
          agent: writer,
          child: switch (entry) {
            final Bubble bubble => BubbleView(
              chat: chat,
              bubble: bubble,
              now: now,
              arrivals: _draws.arrivals,
              drawnAs: _draws.drawnAs,
              onInterrupt: interrupt,
              onEditQueued: () => unawaited(editQueued(ref, chat)),
              line: sendingLineOf(chat, bubble),
              quotable: _run == null,
            ),
            final Run run => InfoRun(
              run: run,
              chat: chat,
              live: live,
              toggle: live ? _hold.liveClicks : null,
              gap: gap,
            ),
            Attention(:final item) => AttentionPiece(
              item: item,
              chat: chat,
              now: now,
            ),
            CompactionLine(:final item) => CompactionMarker(
              compaction: item,
              now: now,
            ),
            // A subagent's says where it is, or how it ended (A766).
            NowLine() when _run != null => RunNowLine(
              chat: chat,
              run: _run,
              leaving: leaving,
              onTap: _draws.opensRun && !leaving
                  ? () => _hold.liveClicks.value++
                  : null,
            ),
            // As it folds away, it opens and stops nothing.
            NowLine() => LiveLine(
              chat: chat,
              step: _draws.foot!.step,
              runs: _draws.foot!.runs,
              steps: _draws.foot!.steps,
              leaving: leaving,
              onTap: _draws.opensRun && !leaving
                  ? () => _hold.liveClicks.value++
                  : null,
              onStop: leaving ? null : interrupt,
            ),
            // The decision its agent opened here, kept current.
            DecisionCardPiece(:final item) => DecisionCardView(
              card: item,
              chat: chat,
              now: now,
              ringed: _draws.ringed,
            ),
            // A thread's line, under what it started from (threads.md).
            ThreadLinePiece(:final item) => ChatThreadLine(
              line: item,
              chat: chat,
              now: now,
              gap: gap,
            ),
            // The page its agent put here, kept current.
            PageCardPiece(:final item) => PageCardView(
              card: item,
              chat: chat,
              now: now,
              ringed: _draws.ringed,
            ),
            // The issue you gave it by Start (A688).
            IssueCardPiece(:final item) => IssueCardView(card: item, now: now),
            // What its agent runs on from here, with when (picker.md).
            RunsOnLine(:final item) => InfoLineRow(
              glyph: Glyphs.tune,
              what: runsOnLabel(item.runsOn),
              detail: InfoDetail.plain(stampLabel(item.at, now, hours)),
            ),
            // What its machine's disk cost it while it took no writes
            // (A536; design page 128's `.gone`).
            DiskOutageLine(:final item) => InfoLineRow(
              glyph: Glyphs.disk,
              what: '',
              detail: InfoDetail.plain(diskOutageLabel(item, now, hours)),
            ),
            // Where it moved to another agent (A458; design page 112's
            // `#chat-sent`): who wrote what's above it, who what's below, and
            // what that one runs on, each agent by its descriptor's name.
            AgentSwitchLine(:final item) => Consumer(
              builder: (context, ref, _) {
                final to = ref.watch(agentProvider(item.to)).name;
                return InfoLineRow(
                  glyph: Glyphs.swap,
                  what: agentSwitchLabel(
                    ref.watch(agentProvider(item.from)).name,
                    to,
                  ),
                  code: to,
                  detail: switch (agentSwitchDetail(item)) {
                    final detail? => InfoDetail.plain(detail),
                    null => null,
                  },
                );
              },
            ),
            // A line of its subscription (S204, S221; design page 32, the
            // switch; the limits page, A165, A166): which subscription ran
            // out, which window and when it resets; where it was pinned or
            // picked, by whom and when; what a limit's hold waited for, and
            // when it went on; and where it went on, on what; its agent by its
            // descriptor's name (A147).
            SwitchLine(:final item) => HookConsumer(
              builder: (context, ref, _) {
                final agent = ref.watch(agentProvider(writer));
                // The wait that holds its chat, whose line follows the
                // minute it resumes at (L619).
                final wait = ref
                    .watch(
                      drawnOf(
                        chat,
                        (chat) => (wait: chat.atWork ? null : chat.limitWait),
                      ),
                    )
                    ?.wait;
                final now = useTime(
                  ref.watch(clockProvider),
                  (now) => subscriptionDetailChanges(item, now, wait: wait),
                );
                // A member's coordinator by its chat's name (L539).
                final coordinator = ref.watch(
                  chatsProvider.select((chats) {
                    final all = chats.value ?? const <Chat>[];
                    final of = all
                        .where((each) => each.id == chat)
                        .firstOrNull
                        ?.coordinator;
                    return all
                        .where((each) => each.id == of)
                        .firstOrNull
                        ?.agentName;
                  }),
                );
                return InfoLineRow(
                  glyph: subscriptionGlyph(item, agent),
                  what: subscriptionLabel(item, agent.name),
                  // The subscription, as code (page 32).
                  code: subscriptionCode(item),
                  detail: switch (subscriptionDetail(
                    item,
                    now,
                    hours,
                    coordinator: coordinator,
                    wait: wait,
                  )) {
                    final detail? => InfoDetail.plain(detail),
                    null => null,
                  },
                );
              },
            ),
            // A step of one of its routines, or a run of one, which opens its
            // turn (A477).
            RoutinePiece(:final item) => RoutineLineView(
              item: item,
              chat: chat,
              now: now,
            ),
            // Where it moved onto a newer Claude Code or Codex, Ruddr's line,
            // or why it couldn't (S147).
            NewVersionLine(:final item) => InfoLineRow(
              glyph: item.failure == null ? Glyphs.reload : Glyphs.alert,
              what: newVersionLabel(item),
              detail: InfoDetail.plain(newVersionDetail(item, now, hours)),
              warn: item.failure != null,
            ),
            // A lost connection's or capacity's run of Ruddr's tries, its one
            // line where the turn stopped, told again in place (S244; design
            // page 43): its tip the agent's own words, on a hover, and on the
            // phone on a long press, as a tip does there.
            LostConnectionPiece(:final item) => Consumer(
              builder: (context, ref, _) {
                final agent = ref.watch(agentProvider(writer));
                final (:what, :detail) = lostConnectionWords(
                  item,
                  agent,
                  hours,
                );
                final line = InfoLineRow(
                  glyph: Glyphs.lostConnection,
                  what: what,
                  detail: switch (detail) {
                    final detail? => InfoDetail.plain(detail),
                    null => null,
                  },
                  strong: true,
                );
                return switch (lostConnectionTip(item, agent, hours)) {
                  final tip? => Tip(tip: tip, onPhone: true, child: line),
                  null => line,
                };
              },
            ),
            // Where it started fresh, across the chat: what's above it the
            // new session doesn't have (design page 17, Started fresh).
            PauseLine(:final item) when item.fresh => AcrossMarker(
              words: freshLabel(item, now, hours),
              solid: true,
            ),
            // When it paused or resumed (the shell page, pauseone), and what
            // stopped it, a restart, after it.
            PauseLine(:final item) => InfoLineRow(
              glyph: item.resumed ? Glyphs.resume : Glyphs.pause,
              what: pauseLabel(item, now, hours),
              detail: switch (pauseDetail(item)) {
                final why? => InfoDetail.plain(why),
                null => null,
              },
            ),
          },
        ),
      ),
    );
    // What it holds of a selection is copied apart from the next piece's,
    // and a message's Copy and mark are drawn past the piece's edges.
    final lines = SelectionLines(
      child: switch (entry) {
        final Bubble bubble => Consumer(
          builder: (context, ref, piece) => MessageFrame(
            text: [
              for (final block in bubble.blocks) _textOf(block),
            ].join('\n\n'),
            ring: bubble.yours ? _yourCorners : null,
            // A message the server holds opens a thread; one on its
            // way, held or queued doesn't yet, and none of a subagent's
            // run does. The thread's line
            // stands under the whole message, by its last block.
            onReply:
                _run == null &&
                    bubble.sending == null &&
                    bubble.held == null &&
                    !bubble.queued
                ? () => ref
                      .read(sidePanelProvider.notifier)
                      .replyInThread(chat, bubble.blocks.last.id)
                : null,
            child: piece!,
          ),
          child: piece,
        ),
        _ => piece,
      },
    );
    return switch (_draws.rise) {
      final rise? => RisesIn(rise: rise, child: lines),
      null => lines,
    };
  }
}

/// A message: yours in a bubble at the right, and the agent's words on the
/// page at the left, across the column, with no bubble (chat.md, *The agent
/// writes on the page*), each under the time it came (the chat page's
/// `.msg`). A block that arrives for it opens in under the others; one from
/// an older page is just there. A message you queued is dimmed, its ground
/// and words alike, until the agent takes it, when it comes up to full;
/// Queued and Interrupt and send are under it, at its right edge (the shell
/// page, team), or, for one the server keeps until an agent is up, [line].
/// One on its way from this window is dimmed as a queued one is, with
/// nothing under it until [line] says it wasn't sent (chat.md, *Your message
/// shows as you send it*), or, for a new chat's first, that it's queued. Its mentions are chips, in yours and the agent's
/// (MessageText), and the images yours carried are under its words, or
/// alone.
///
/// In [BubbleLook.note], in one of a chat's threads, it is drawn as a page's
/// note is (threads.md, *The panel is a page's margin*): yours as you wrote
/// it, with no bubble, and the agent's led by [face], its name and when
/// ([YourNote], [AgentNote]); the rest as in the chat.
class BubbleView extends StatefulWidget {
  const BubbleView({
    super.key,
    required this.chat,
    required this.bubble,
    required this.now,
    this.arrivals = const {},
    this.drawnAs = const {},
    this.onInterrupt,
    this.onEditQueued,
    this.line,
    this.look = BubbleLook.chat,
    this.face,
    this.avatar,
    this.name,
    this.detail,
    this.mark,
    this.end,
    this.unread = false,
    this.over,
    this.box,
    this.quotable = true,
  });

  /// Whether words of it you select can start a thread, once the server holds
  /// it: not in a subagent's run, which you read alone (A766).
  final bool quotable;

  /// How it is drawn: in the chat, or as a page's note is.
  final BubbleLook look;

  /// The chat whose agent's face leads the agent's words as a note.
  final ChatId? face;

  /// As a note, the face that leads its words in [face]'s place, as a
  /// person's from GitHub ([AgentNote.avatar]); and what stands after its
  /// name and when ([AgentNote.mark]).
  final Widget? avatar;
  final Widget? mark;

  /// As a note, what stands at the end of its name's line, as your reply's
  /// Edit and Delete in GitHub's thread ([AgentNote.end]).
  final Widget? end;

  /// As a note, what names the agent, as a unit's reviewer by its name in
  /// its team, else [face]'s; what follows its name, as a finding's round;
  /// and whether a dot leads the agent's words, a reply you hadn't read
  /// ([AgentNote]). In the line [over] your words, [detail] comes before
  /// when.
  final String? name;
  final String? detail;
  final bool unread;

  /// As a note of yours, what leads the line over your words, what they're
  /// on or what they answered, with [detail] and when after it; null where
  /// they have no line, as what they're on stands over the thread they're
  /// in. And what stands in your words' place while you edit them.
  final List<Widget>? over;
  final Widget? box;

  /// The chat whose thread it is in, which keeps its images: null
  /// while its place doesn't know it yet, as a page's note before its
  /// page's row comes, when its words show and its images' boxes stand
  /// empty until it does ([MessageImages.chat]).
  final ChatId? chat;

  /// The id each message of yours was drawn by before it took the place of
  /// one on its way or queued, by its own: its words and its images stay
  /// those drawn, and a change in its words moves (A66's review).
  final Map<String, String> drawnAs;

  final Bubble bubble;
  final DateTime now;

  /// The items that arrived while the chat was open.
  final Set<String> arrivals;

  /// Ends the agent's turn, so that a queued message goes in.
  final VoidCallback? onInterrupt;

  /// Takes what you queued back into the box you wrote it in to edit, the
  /// chat's composer or its thread's box, as a tap on its queued line does
  /// on the phone; null where nothing takes it back.
  final VoidCallback? onEditQueued;

  /// What a message says under it in place of Queued and Interrupt and
  /// send: one the server keeps, that waits for the server or that wasn't
  /// sent ([sendingLineOf]), or a new chat's first on its way there
  /// ([WaitLine]).
  final Widget? line;

  /// How tall a thread's last line stands over its foot under [context], the
  /// room under it in its bubble and [under] it in its thread with it, a
  /// chat's own unless given: what a box at that foot leaves in sight on a
  /// phone, whatever the keyboard leaves (A649). None on the desktop, nor on
  /// a phone turned sideways, where the thread gives way to its box down to
  /// nothing, and what stands over them, as its Resolve, stays (L647).
  static double lastLineIn(BuildContext context, {double? under}) {
    if (FormFactor.of(context) != FormFactor.phone || inShortWindow(context)) {
      return 0;
    }
    final sizes = Sizes.of(context);
    return TextSize.line(context, sizes.bubbleText, height: _lineHeight) +
        _yourRoom.bottom +
        (under ?? sizes.threadPadding.bottom);
  }

  /// How tall a line of its words is, of their size.
  static const _lineHeight = 1.5;

  /// The room round your words in their bubble: more under their last line
  /// than over their first.
  static const _yourRoom = EdgeInsets.fromLTRB(12, 8, 12, 11);

  @override
  State<BubbleView> createState() => _BubbleViewState();
}

class _BubbleViewState extends State<BubbleView> {
  /// The blocks it has shown, which don't open in again.
  late final _shown = {for (final block in widget.bubble.blocks) block.id};

  /// What the bubble draws, which keeps its state as it goes under its dim
  /// and comes out again.
  final _drawn = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final bubble = widget.bubble;
    final yours = bubble.yours;
    final queued = bubble.queued;
    final sending = bubble.sending;
    final note = widget.look == BubbleLook.note;
    final sizes = Sizes.of(context);
    final text = TextStyle(
      fontSize: sizes.bubbleText,
      height: BubbleView._lineHeight,
      color: palette.ink,
    );
    // In the chat, one the server holds.
    final stands = !note && sending == null && bubble.held == null && !queued;
    final column = MessageWords(
      chat: widget.chat,
      blocks: bubble.blocks,
      // A note has no bubble, yours or the agent's.
      onPage: !yours || note,
      drawnAs: widget.drawnAs,
      joins: {
        for (final block in bubble.blocks)
          if (widget.arrivals.contains(block.id) && !_shown.contains(block.id))
            block.id,
      },
      // As Reply in thread offers a thread on it (docs.md, *A note on words*).
      quotable: stands && widget.quotable,
      finds: stands,
    );
    _shown.addAll(bubble.blocks.map((block) => block.id));
    // A note's words take the note's type.
    final words = note
        ? column
        : DefaultTextStyle.merge(style: text, child: column);
    final frame = MessageFrame.of(context);
    if (note) return FramedMessage(child: _note(palette, frame, words));
    final stamp = stampLabel(bubble.blocks.first.at, widget.now, hours);
    final time = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: switch (bubble.blocks.first) {
        // Yours that set a goal or a loop says its kind before its time,
        // by its icon (design page 96, rules 2 and 8): "Goal · 14:30",
        // "Every 5 minutes · 14:30".
        YourMessage(goal: final goal?) when goal.step == GoalStep.started => Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Glyph(
              goal.loop ? Glyphs.loop : Glyphs.goal,
              size: 12,
              color: palette.ink2,
            ),
            Text(
              '${goal.loop ? everyLabel(goal.everySeconds) : 'Goal'} · $stamp',
              style: stampStyle(context),
            ),
          ],
        ),
        _ => Text(stamp, style: stampStyle(context)),
      },
    );
    final message = Column(
      crossAxisAlignment: yours
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        // The time it came over it, yours as the agent's, at its edge, and
        // its Copy beside it (the chat page's `.who`). The agent's role
        // comes with step 2; until then, its time alone.
        LineBox(
          fontSize: FontSizes.xs,
          alignment: yours
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: frame == null
              ? time
              : KeyedSubtree(key: frame.time, child: time),
        ),
        const SizedBox(height: 3),
        _InItsRoom(
          // The agent's across the whole column, as the chat page
          // stretches its `.msg.agent .bubble`.
          share: yours ? sizes.bubbleWidth : null,
          // The whole bubble, its ground and its words, at the page's dim
          // while it is on its way or queued, which comes up to full once
          // the agent takes it. A long press on it takes it back on the
          // phone ([_takesBack]).
          child: PendingDim(
            on: queued || sending != null,
            child: GestureDetector(
              key: _drawn,
              onLongPress: _takesBack,
              child: _ringed(
                yours,
                yours
                    ? DecoratedBox(
                        key: frame?.marks,
                        decoration: BoxDecoration(
                          color: palette.me,
                          borderRadius: _yourCorners,
                        ),
                        child: Padding(
                          padding: BubbleView._yourRoom,
                          // As wide as what it holds is, which a code block
                          // or a rule then spans, as app.css's blocks do.
                          child: IntrinsicWidth(child: words),
                        ),
                      )
                    // On the page, with no ground: the chat page's
                    // `.msg.agent .bubble`, its room at the sides alone.
                    : Padding(
                        key: frame?.marks,
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: words,
                      ),
              ),
            ),
          ),
        ),
        Fold(
          child: switch (sending) {
            Sending() => widget.line,
            null when queued =>
              widget.line ?? _queuedLine(palette, stampStyle(context)),
            null when _fromMemory => const FromMemoryLine(),
            null => null,
          },
        ),
      ],
    );
    return FramedMessage(child: message);
  }

  /// Whether the server holds any of these words in memory alone (A536),
  /// which the line under them says until they're kept.
  bool get _fromMemory => widget.bubble.blocks.any(
    (block) => block is AgentMessage && block.fromMemory,
  );

  /// [drawn], the bubble, [yours] or the agent's, ringed while the new
  /// thread's card it starts is open, in the chat it knows.
  Widget _ringed(bool yours, Widget drawn) => switch (widget.chat) {
    final chat? => ThreadFromRing(
      chat: chat,
      items: _shown,
      corners: yours ? _yourCorners : BorderRadius.circular(Radii.card),
      child: drawn,
    ),
    null => drawn,
  };

  /// It as a page's note, [words] its own: yours as you wrote them, its
  /// Copy floating over the end of their first line, or after the line over
  /// them where they have one ([BubbleView.over]), with nothing under that
  /// line where they say nothing, as an answer given with no words; or the
  /// agent's led by its face, its name and when, its Copy after them;
  /// dimmed as in the chat while on its way or queued, what it says then
  /// under it.
  Widget _note(Palette palette, MessageFrameState? frame, Widget words) {
    final bubble = widget.bubble;
    final sending = bubble.sending;
    final body = widget.over != null
        ? YourNote(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  _lineOver(palette, frame, widget.over!),
                  if (widget.box case final box?)
                    box
                  else if (!_saysNothing(bubble))
                    KeyedSubtree(key: frame?.marks, child: words),
                ],
              ),
            ],
          )
        : bubble.yours
        ? YourNote(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  KeyedSubtree(key: frame?.marks, child: words),
                  if (frame != null)
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      // As tall as its first line, which its Copy stands
                      // level with.
                      child: Builder(
                        builder: (context) {
                          final style = DefaultTextStyle.of(context).style;
                          return KeyedSubtree(
                            key: frame.time,
                            child: SizedBox(
                              height:
                                  (style.fontSize ?? FontSizes.m) *
                                  (style.height ?? Fonts.height),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ],
          )
        : AgentNote(
            chat: widget.face,
            avatar: widget.avatar,
            mark: widget.mark,
            end: widget.end,
            name: widget.name,
            detail: widget.detail,
            at: bubble.blocks.last.at,
            now: widget.now,
            unread: widget.unread,
            stamp: frame?.time,
            child: widget.box ?? KeyedSubtree(key: frame?.marks, child: words),
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PendingDim(
          on: bubble.queued || sending != null,
          child: GestureDetector(
            key: _drawn,
            onLongPress: _takesBack,
            child: body,
          ),
        ),
        Fold(
          child: switch (sending) {
            Sending() => widget.line,
            null when bubble.queued =>
              widget.line ?? _queuedLine(palette, stampStyle(context)),
            null when _fromMemory => const FromMemoryLine(),
            null => null,
          },
        ),
      ],
    );
  }

  /// The line over your words as a note ([BubbleView.over]): [over], then
  /// [BubbleView.detail] and when, as an agent's name's line says them
  /// ([AgentNote]), going on under it where they need more than its width.
  Widget _lineOver(
    Palette palette,
    MessageFrameState? frame,
    List<Widget> over,
  ) => Wrap(
    spacing: 6,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      ...over,
      KeyedSubtree(
        key: frame?.time,
        child: Text(
          [
            ?widget.detail,
            stampLabel(
              widget.bubble.blocks.last.at,
              widget.now,
              Hours.of(context),
            ),
          ].join(' · '),
          style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
        ),
      ),
    ],
  );

  /// [BubbleView.onEditQueued], but for an ask you sent from a review's or an
  /// issue's sheet, which no box of the chat takes back ([YourMessage.fromAsk]).
  VoidCallback? get _edits =>
      widget.bubble.fromAsk ? null : widget.onEditQueued;

  /// What a long press on a queued message does on the phone: takes it
  /// back into its box to edit, as ↑ does on the desktop and a tap on
  /// its queued line does there ([BubbleView.onEditQueued]), at once, with
  /// the short tick of the phone's long presses and no menu between
  /// (chat.md, *A queued message comes back into the box*). Null on the
  /// desktop, where ↑ does it, and for a message that isn't queued or one
  /// the server keeps until its agent is up, whose words a long press
  /// selects, as it does any message's.
  VoidCallback? get _takesBack {
    final bubble = widget.bubble;
    final edits = _edits;
    if (FormFactor.of(context) != FormFactor.phone ||
        !bubble.queued ||
        bubble.sending != null ||
        widget.line != null ||
        edits == null) {
      return null;
    }
    return () {
      unawaited(HapticFeedback.selectionClick());
      edits();
    };
  }

  /// What a queued message says under it: Queued, and Interrupt and send as
  /// a [QueueLink], with its key after it on the desktop, where ↑ takes it
  /// back to edit, named on it; on the phone a tap on it does
  /// ([BubbleView.onEditQueued]; navigation.md, *Doors, menus and keys*,
  /// rule 5 and the phone). An ask's offers neither. It ends where the bubble
  /// ends, at its right edge (app.css's `.msg.me` lines its `.who` up with the
  /// bubble), and folds away there.
  Widget _queuedLine(Palette palette, TextStyle who) {
    final edits = FormFactor.of(context) == FormFactor.phone ? _edits : null;
    return TouchTarget.heard(
      apart: edits != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: edits,
        child: _queuedWords(palette, who),
      ),
    );
  }

  Widget _queuedWords(Palette palette, TextStyle who) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
      child: LineBox(
        fontSize: FontSizes.xs,
        alignment: AlignmentDirectional.centerEnd,
        child: Text.rich(
          TextSpan(
            text: 'Queued',
            children: [
              // ↑ edits it from the composer, as only the desktop names
              // (navigation.md, *Doors, menus and keys*, rule 5).
              if (FormFactor.of(context) != FormFactor.phone &&
                  !widget.bubble.fromAsk)
                TextSpan(
                  text: ' (${keyName(Keys.editQueued)} to edit)',
                  style: TextStyle(color: palette.ink4),
                ),
              const TextSpan(text: ' · '),
              AmongWords(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: QueueLink(
                  label: 'Interrupt and send',
                  firstClickOnly: true,
                  style: who,
                  onTap: widget.onInterrupt,
                ),
              ),
              // Ctrl+Enter does it from the composer (chat.md), which only
              // the desktop names.
              if (FormFactor.of(context) != FormFactor.phone)
                TextSpan(
                  text: ' (${keyName(Keys.sendNow)})',
                  style: TextStyle(color: palette.ink4),
                ),
            ],
          ),
          style: who,
        ),
      ),
    );
  }
}

/// [child], a bubble, in the room of its message's column: yours at its end,
/// as wide as it needs, up to [share] of the room; the agent's, with none,
/// across it. Its room is read as it lays out, so that a chat that narrows,
/// as beside a panel that opens, builds none of its messages again (A601).
class _InItsRoom extends StatelessWidget {
  const _InItsRoom({required this.share, required this.child});

  final double? share;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (share) {
    final share? => FractionallySizedBox(
      widthFactor: share,
      child: Align(alignment: AlignmentDirectional.topEnd, child: child),
    ),
    null => SizedBox(width: double.infinity, child: child),
  };
}

/// The text of a message's [block], as written.
String _textOf(ThreadItem block) => switch (block) {
  YourMessage(:final text) || AgentMessage(:final text) => text,
  _ => '',
};

/// Whether [bubble] holds no words and no images, as an answer of yours
/// given with none.
bool _saysNothing(Bubble bubble) => bubble.blocks.every(
  (block) =>
      _textOf(block).trim().isEmpty &&
      !(block is YourMessage && MessageImages.any(block)),
);

/// What a message's [blocks] say, as your bubble, the agent's words and a
/// note draw them: each block's words a paragraph, as far apart as a
/// block's own paragraphs, those [joins] names opening in; then, 6 px under
/// them, the images yours carried, which [chat] keeps (the shell page's
/// `.shot`). A message of images alone has no words to draw. Each block is
/// known by the id [drawnAs] gives it, or its own ([BubbleView.drawnAs]).
/// Your bubble draws it, and a thread's note your words with none
/// (AGENTS.md, Code: one core).
class MessageWords extends StatelessWidget {
  const MessageWords({
    super.key,
    required this.chat,
    required this.blocks,
    required this.onPage,
    this.drawnAs = const {},
    this.joins = const {},
    this.quotable = false,
    this.finds = false,
  });

  /// Whether a Find of its thread's lights its words ([FoundWords]).
  final bool finds;

  /// Whether a selection in each block's words can start a thread on them,
  /// as in its [chat]'s own thread, once the server holds it
  /// ([QuotableWords]).
  final bool quotable;

  /// The chat that keeps the images: null while it isn't known yet
  /// ([MessageImages.chat]).
  final ChatId? chat;

  final List<ThreadItem> blocks;

  /// Whether they are drawn on the page, as the agent's words and a note's
  /// are, rather than in a bubble ([MessageText.onPage]).
  final bool onPage;

  final Map<String, String> drawnAs;

  /// The blocks that open in, by their ids.
  final Set<String> joins;

  @override
  Widget build(BuildContext context) {
    final paragraphs = [
      for (final (index, block) in blocks.indexed)
        // A message of images alone has no words to draw.
        if (block is! YourMessage ||
            block.text.isNotEmpty ||
            !MessageImages.any(block))
          _Paragraph(
            key: ValueKey(drawnAs[block.id] ?? block.id),
            text: _textOf(block),
            // As far apart as a block's own paragraphs.
            gap: index == 0 ? 0 : MessageText.blockGap,
            onPage: onPage,
            images: switch (block) {
              YourMessage(:final ownImages, :final images) =>
                (ownImages ?? images).length,
              _ => 0,
            },
            // Yours draw the skills, commands and files you picked back
            // as their chips (A175).
            picks: block is YourMessage,
            // Yours on its way takes its time, and its links, once the
            // server holds it.
            said: switch ((chat, block)) {
              (null, _) || (_, YourMessage(sending: _?)) => null,
              (final chat?, _) => saidIn(chat, at: block.at),
            },
            joins: joins.contains(block.id),
            quotedIn: switch (chat) {
              final chat? when quotable => (chat: chat, item: block.id),
              _ => null,
            },
            finds: finds ? block.id : null,
          ),
    ];
    // Your images under your words (the shell page's `.shot`), 6 px under
    // them.
    final shots = [
      for (final block in blocks)
        if (block is YourMessage && MessageImages.any(block))
          Padding(
            key: ValueKey(('images', drawnAs[block.id] ?? block.id)),
            padding: EdgeInsets.only(top: paragraphs.isEmpty ? 0 : 6),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              child: MessageImages(chat: chat, message: block),
            ),
          ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [...paragraphs, ...shots],
    );
  }
}

/// How a message is drawn ([BubbleView]): in the chat, yours in a bubble
/// and the agent's on the page; or as a page's note is, in one of the
/// chat's threads (threads.md, *The panel is a page's margin*).
enum BubbleLook { chat, note }

/// A message in a thread outside the chat, drawn as the chat's own
/// ([BubbleView]) in a page note's look (threads.md, *One core*; AGENTS.md,
/// Code; A187): in one of chat [chat]'s threads, the chat's message a new
/// thread starts from, or a page's note, yours, its agent's reply or a
/// unit's reviewer's finding. Its words, its pictures, dimmed while on its
/// way or queued and what it says then under it, and its Copy, never Reply
/// in thread (threads.md, *A thread is a thread, not a chat*), shown as the
/// chat shows it. A message of [thread]'s that wasn't sent is sent again
/// there, and one it queued comes back into its box on the phone, at a long
/// press on it or a tap on its Queued line ([editQueued]). A decision's
/// thread draws its notes, answers and replies so too, with a line [over]
/// yours that says what each is on (small-r5/p2 A).
class ThreadNote extends ConsumerWidget {
  const ThreadNote({
    super.key,
    required this.chat,
    this.thread,
    required this.bubble,
    required this.face,
    required this.now,
    this.arrivals = const {},
    this.drawnAs = const {},
    this.name,
    this.detail,
    this.unread = false,
    this.avatar,
    this.mark,
    this.end,
    this.actions = const [],
    this.over,
    this.box,
  });

  /// The chat that keeps its images and takes what it queued: null while
  /// its place doesn't know it yet, as a page's note before its page's
  /// row comes ([BubbleView.chat]).
  final ChatId? chat;

  /// The chat's thread it is in; null for the chat's own message, or a
  /// page's note.
  final ChatThreadId? thread;

  final Bubble bubble;

  /// The chat whose agent's face and name lead the agent's words.
  final ChatId? face;

  final DateTime now;

  /// Those that arrived while it showed, and what each was drawn by
  /// ([BubbleView.arrivals], [BubbleView.drawnAs]).
  final Set<String> arrivals;
  final Map<String, String> drawnAs;

  /// What names its agent and what follows the name, and whether a dot
  /// leads its words ([BubbleView.name], [BubbleView.detail],
  /// [BubbleView.unread]).
  final String? name;
  final String? detail;
  final bool unread;

  /// The face that leads its words in [face]'s place, as a person's from
  /// GitHub, and what stands after its name and when ([BubbleView.avatar],
  /// [BubbleView.mark]).
  final Widget? avatar;
  final Widget? mark;

  /// What stands at the end of its name's line, as your reply's Edit and
  /// Delete in GitHub's thread ([AgentNote.end]).
  final Widget? end;

  /// Its actions before its Copy ([MessageFrame.actions]), as a GitHub
  /// comment's Ask about it.
  final List<MessageAction> actions;

  /// What leads the line over your words, as a decision's note says what
  /// it's pinned to, before [detail] and when ([BubbleView.over]); null for
  /// no line. And the box its words are edited in, in their place, yours
  /// under that line ([BubbleView.box]).
  final List<Widget>? over;
  final Widget? box;

  /// Its words, as its Copy copies them; and what a line that stands for it
  /// says, its pictures' for one of pictures alone ([lineWordsOf]).
  String get words =>
      [for (final block in bubble.blocks) _textOf(block)].join('\n\n');
  String get lineWords => switch (bubble.blocks) {
    [final YourMessage yours] => yours.lineText,
    _ => words,
  };

  /// Whether it carries pictures, which stand under its words.
  bool get pictured => bubble.blocks.any(
    (block) => block is YourMessage && MessageImages.any(block),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // With its words in their box, or none under its line, there's nothing
    // to copy.
    if (box != null || over != null && _saysNothing(bubble)) {
      return _view(ref);
    }
    return MessageFrame(
      text: words,
      // Yours has no bubble for a tap's mark to ring but its words' box, a
      // box in the page.
      ring: bubble.yours ? BorderRadius.circular(Radii.card) : null,
      actions: actions,
      copyGround: Palette.of(context).page,
      copyAfter: over == null ? null : true,
      child: _view(ref),
    );
  }

  Widget _view(WidgetRef ref) {
    final chat = this.chat;
    return BubbleView(
      chat: chat,
      bubble: bubble,
      now: now,
      arrivals: arrivals,
      drawnAs: drawnAs,
      look: BubbleLook.note,
      face: face,
      avatar: avatar,
      mark: mark,
      end: end,
      name: name,
      detail: detail,
      unread: unread,
      over: over,
      box: box,
      onInterrupt: chat == null
          ? null
          : () => ref.read(chatActionsProvider).stopTurn(chat),
      // What you queued in one of the chat's threads comes back into its
      // box, as the chat's into its composer.
      onEditQueued: switch ((chat, thread)) {
        (final chat?, final thread?) => () => unawaited(
          editQueued(ref, chat, thread: thread),
        ),
        _ => null,
      },
      line: chat == null ? null : sendingLineOf(chat, bubble, thread: thread),
    );
  }
}

/// Your bubble's corners, a box in the page's, its tail at the foot of your
/// side (app.css's `.msg.me .bubble`).
const _yourCorners = BorderRadius.only(
  topLeft: Radius.circular(Radii.card),
  topRight: Radius.circular(Radii.card),
  bottomLeft: Radius.circular(Radii.card),
  bottomRight: Radius.circular(Radii.tail),
);

/// Its child at its own width, and a height that moves from [from] to the
/// child's as [glide] runs, the child's own with none: a paragraph whose
/// words changed in place glides to its new height rather than jumping
/// there. What the child shows past the height is cut.
class _HeightFrom extends SingleChildRenderObjectWidget {
  const _HeightFrom({required this.from, required this.glide, super.child});

  final double? from;
  final Animation<double> glide;

  @override
  _RenderHeightFrom createRenderObject(BuildContext context) =>
      _RenderHeightFrom(from, glide);

  @override
  void updateRenderObject(BuildContext context, _RenderHeightFrom render) =>
      render.from = from;
}

class _RenderHeightFrom extends RenderProxyBox {
  _RenderHeightFrom(this._from, this._glide);

  final Animation<double> _glide;

  double? _from;
  set from(double? from) {
    if (from == _from) return;
    _from = from;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _glide.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _glide.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    final child = this.child!..layout(constraints, parentUsesSize: true);
    final to = child.size.height;
    final from = _from;
    size = constraints.constrain(
      Size(
        child.size.width,
        from == null ? to : lerpDouble(from, to, _glide.value)!,
      ),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child!;
    if (child.size.height <= size.height) {
      _clip.layer = null;
      context.paintChild(child, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _clip.layer,
    );
  }
}

/// A block of a message, which opens in when it [joins] a bubble already
/// shown.
class _Paragraph extends StatefulWidget {
  const _Paragraph({
    super.key,
    required this.text,
    required this.gap,
    required this.onPage,
    required this.images,
    required this.joins,
    this.picks = false,
    this.said,
    this.quotedIn,
    this.finds,
  });

  /// The item a Find of its thread's lights its words by ([FoundWords]); null
  /// where none does.
  final String? finds;

  /// The chat it's said in, and when ([MessageText.said]).
  final SaidIn? said;

  final String text;

  /// The chat and its message, by its id, whose words a selection in it can
  /// start a thread on ([QuotableWords]); null where none can.
  final ({ChatId chat, String item})? quotedIn;

  /// The room above it.
  final double gap;

  /// Whether it is drawn on the page, as the agent's words are, rather than
  /// in a bubble ([MessageText.onPage]).
  final bool onPage;

  /// How many images its message carried ([MessageText.images]).
  final int images;

  final bool joins;

  /// Whether it's your words, which draw your picks back as chips
  /// ([MessageText.picks]).
  final bool picks;

  @override
  State<_Paragraph> createState() => _ParagraphState();
}

class _ParagraphState extends State<_Paragraph> with TickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    value: widget.joins ? 0 : 1,
  );
  late final _opening = Motion.curved(_open);

  /// The glide from the height its words had to the height they have, as
  /// your message's change in place.
  late final _change = AnimationController(vsync: this, value: 1);
  late final _changing = Motion.curved(_change);

  /// The height it glides from, once its words changed.
  double? _from;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _open.duration = motion.medium;
    _change.duration = motion.medium;
    if (_open.isDismissed) _open.forward();
  }

  @override
  void didUpdateWidget(_Paragraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Your message's words that change in place, as its transcript's copy
    // takes its place with fewer lines (A66's review), move from the height
    // they had to theirs, as what folds in the thread does (motion.md).
    final box = context.findRenderObject() as RenderBox?;
    if (oldWidget.text != widget.text &&
        !widget.onPage &&
        box != null &&
        box.hasSize) {
      _from = box.size.height;
      _change.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _changing.dispose();
    _change.dispose();
    _opening.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _HeightFrom(from: _from, glide: _changing, child: _paragraph(context));

  Widget _paragraph(BuildContext context) {
    // It opens at its own width, so the bubble keeps its width, and in the
    // thread it keeps its foot, drawn where it ends up. It cuts its words
    // only while it opens: at rest, a chip on its first line, a little
    // taller than the line, keeps its whole border (L325).
    return FoldTransition(
      sizeFactor: _opening,
      alignment: RestsOnFoot.alignmentOf(context),
      fixedCrossAxisSizeFactor: 1,
      child: Padding(
        padding: EdgeInsets.only(top: widget.gap),
        child: switch (widget.quotedIn) {
          (:final chat, :final item) => QuotableWords(
            chat: chat,
            item: item,
            child: _found,
          ),
          null => _found,
        },
      ),
    );
  }

  /// Its words, lit where its thread's Find finds them.
  Widget get _found => switch (widget.finds) {
    final item? => FoundWords(item: item, child: text),
    null => text,
  };

  /// Its words, as a message's are drawn.
  Widget get text => MessageText(
    widget.text,
    onPage: widget.onPage,
    images: widget.images,
    picks: widget.picks,
    said: widget.said,
  );
}
