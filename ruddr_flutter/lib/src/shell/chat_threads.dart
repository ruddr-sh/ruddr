import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/material.dart'
    show InputBorder, InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/call_words.dart' show sideThreadNamed;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/chat_model.dart' show ModelPart;
import '../model/chat_thread.dart';
import '../model/files.dart' show FilesLines;
import '../model/quoted_words.dart';
import '../model/shortcuts.dart' show MessageChip, writtenFor;
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/centred_column.dart' show SliverCentredColumn;
import '../widgets/control.dart';
import '../widgets/field_drag.dart';
import '../widgets/fold.dart' show Fold, RestsOnFoot;
import '../widgets/follows_foot.dart';
import '../widgets/found_words.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeyList;
import '../widgets/head_link.dart';
import '../widgets/in_view.dart';
import '../widgets/in_column.dart';
import '../widgets/labeled_field.dart';
import '../widgets/latest_over.dart';
import '../widgets/least_height.dart' show GiveWay;
import '../widgets/marked_words.dart';
import '../widgets/own_menu.dart';
import '../widgets/reported.dart';
import '../widgets/sentence_input.dart';
import '../widgets/selection_lines.dart';
import '../widgets/still_bars.dart';
import '../widgets/sliver_ground.dart';
import '../widgets/still_list.dart';
import '../widgets/thread_keyboard.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/unselected.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_or_none.dart';
import '../widgets/zoom.dart' show inShortWindow;
import 'box_first.dart';
import 'card_comes.dart';
import 'card_lines.dart' show CardEntry;
import 'chat_composer.dart' show ComposerPart, ComposerUnder;
import 'chat_draws.dart';
import 'composer.dart';
import 'draft_sync.dart' show newSendId;
import 'phone_line.dart' show PanelHereOf;
import 'decisions_state.dart';
import 'kept_sends.dart';
import 'list_spots.dart';
import 'find_field.dart';
import 'found_rows.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'chat_models.dart';
import 'history_wait.dart';
import 'on_its_way.dart';
import 'info_run.dart';
import 'list_groups.dart';
import 'margin.dart';
import 'mentions.dart';
import 'message_text.dart' show MessageLine, MessageText;
import 'named_files.dart' show SaidIn, saidIn;
import 'on_show.dart' show OnShow, useSeen;
import 'open_chat.dart' show typeInProvider;
import 'send_to.dart';
import 'thread_state.dart';
import 'live_line.dart' show LiveLine;
import 'thread_view.dart' show BubbleView, ThreadNote;
import 'chat_name.dart' show NameInPlace, foldedName;
import 'kept_boxes.dart';
import 'warm_chat.dart' show WarmScope;
import 'thread_acts.dart';
import 'thread_says.dart';
import 'threads_open.dart' show useOpenThread;
import 'time.dart';
import 'read_selection.dart';

// The looks a [ThreadCard] takes, the one card's (A187), with it.
export 'margin.dart' show ThreadCardLook;

// A chat's own threads (design page 11, lane B; threads.md; S94): each one
// line in the chat under what started it, and behind the chat's Threads
// door a list of their cards, the page margin's (L57), in every list's
// three groups, that a click opens and nothing else moves (small-r3/p1 A),
// its box at the foot starting one; a card's messages drawn as a page's
// notes are, its box the chat's (A70), what comes in it the chat's thread in
// another place (AGENTS.md, Code, one core).

/// Chat [ChatId]'s threads, in the order they were started (S94), as its
/// model holds them (A131), which the store keeps current, and as your acts
/// on their way make them: one you start, write in or resolve, in the frame
/// you do it ([chatThreadActs]; A425). None for a chat the store holds no
/// model of, and none you started in it.
final chatThreadsProvider = Provider.autoDispose
    .family<List<ChatThread>, ChatId>((ref, chat) {
      final held = ref.watch(
        chatModelProvider(
          chat,
        ).select((model) => model?.threads ?? const <ChatThread>[]),
      );
      ref.watch(actsProvider);
      return ref
          .read(actsProvider.notifier)
          .over(
            chatThreadActs,
            held,
            (thread) => thread.id,
            holds: (added) => added.chat == chat,
          );
    });

/// Whether an act of yours on [ChatThreadId] has been on its way past its
/// wait, its answer not come (A425's answer 2): its time says On its way.
final threadLateProvider = Provider.family<bool, ChatThreadId>(
  (ref, thread) => ref.watch(
    actsProvider.select((acts) => lateIn(acts, chatThreadActs, thread)),
  ),
);

/// A chat's thread, by the chat and the thread, as [chatThreadsProvider]
/// tells it; null while it doesn't.
final chatThreadProvider = Provider.autoDispose
    .family<ChatThread?, (ChatId, ChatThreadId)>(
      (ref, of) => ref.watch(
        chatThreadsProvider(of.$1).select(
          (threads) => threads.where((each) => each.id == of.$2).firstOrNull,
        ),
      ),
    );

/// Where [thread] stands in its list (A77; navigation.md, *Every list in
/// three groups*): waiting while the agent wrote last in a thread you wrote
/// in, a reply you haven't read, as the server says (L163), answered while
/// it is open otherwise, and settled once resolved.
Standing threadStanding(ChatThread thread) => !thread.open
    ? Standing.settled
    : thread.waitsOnYou
    ? Standing.waiting
    : Standing.answered;

/// A thread's place in its list: its group, and when it last moved, by
/// which its group has it, the latest first.
typedef ListPlace = ({Standing standing, DateTime movedAt});

/// The place each thread of chat [ChatId] keeps while its Threads shows
/// them, in the side panel or on the phone's screen: the one it had as you
/// came, or as it came, until you leave the panel or the chat, so that no
/// card moves by itself (small-r3/p1 A; L163). One you read, or that its
/// agent replies in, or that you answer in its box, stays where it stands;
/// only resolving a thread or opening it again moves it. None while they
/// don't show: they stand by where they are as you come back, and the door
/// counts by it all along.
final heldPlacesProvider =
    NotifierProvider.family<HeldPlaces, Map<ChatThreadId, ListPlace>, ChatId>(
      HeldPlaces.new,
    );

class HeldPlaces extends Notifier<Map<ChatThreadId, ListPlace>> {
  HeldPlaces(this.chat);

  final ChatId chat;

  @override
  Map<ChatThreadId, ListPlace> build() {
    final showing = ref.watch(
      sidePanelProvider.select((panel) => panel.threadsShown == chat),
    );
    // As they stood while it slides out, or another screen of the phone's
    // slides in over it.
    if (!showing) return stateOrNull ?? const {};
    ref.listen(chatThreadsProvider(chat), (_, threads) {
      final places = _placesOf(threads, state);
      if (!mapEquals(places, state)) state = places;
    });
    return _placesOf(ref.read(chatThreadsProvider(chat)), const {});
  }

  /// The place of each of [threads]: the one it [held], but for one resolved
  /// since, or opened again, and one that comes.
  static Map<ChatThreadId, ListPlace> _placesOf(
    List<ChatThread> threads,
    Map<ChatThreadId, ListPlace> held,
  ) => {
    for (final thread in threads)
      thread.id: switch (held[thread.id]) {
        final place? when (place.standing != Standing.settled) == thread.open =>
          place,
        _ => _placeOf(thread),
      },
  };
}

/// Where [thread] stands in its list by itself.
ListPlace _placeOf(ChatThread thread) =>
    (standing: threadStanding(thread), movedAt: thread.movedAt);

/// The titles you gave chat [ChatId]'s threads, by thread, which their
/// cards show in place of their topics (threads.md, *A title that holds its
/// first message whole stands alone*; L165): one shows from its save until
/// the thread's stream brings it, or the server's answer where that came
/// first, and goes back on a refusal. A blank one keeps none: the thread's
/// first words come with its stream.
final keptTitlesProvider = NotifierProvider.autoDispose
    .family<KeptTitles, Map<ChatThreadId, String>, ChatId>(KeptTitles.new);

class KeptTitles extends Notifier<Map<ChatThreadId, String>> {
  KeptTitles(this.chat);

  final ChatId chat;

  /// Each thread's latest save (SPEC §12.5): only its answer shows.
  final _saves = KeyedReads<ChatThreadId>();

  @override
  Map<ChatThreadId, String> build() {
    ref.listen(chatThreadsProvider(chat), (_, rows) => _brought(rows));
    return const {};
  }

  /// Titles [thread] [title], folded, or back to its first words when it
  /// is blank.
  void keep(ChatThreadId thread, String title) {
    final save = _saves.begin(thread);
    _show(thread, title.isEmpty ? null : title);
    unawaited(
      ref
          .read(backendProvider)
          .retitleThread(thread, title.isEmpty ? null : title)
          .then(
            (row) {
              if (!ref.mounted || !save.lands) return;
              // What the server took shows until the stream brings it.
              _show(thread, _topicOf(thread) == row.topic ? null : row.topic);
            },
            onError: (Object _) {
              if (ref.mounted && save.lands) _show(thread, null);
            },
          ),
    );
  }

  String? _topicOf(ChatThreadId thread) => ref
      .read(chatThreadsProvider(chat))
      .where((each) => each.id == thread)
      .firstOrNull
      ?.topic;

  /// A kept title the thread's row now shows goes: the row's shows.
  void _brought(List<ChatThread> rows) {
    for (final row in rows) {
      if (state[row.id] == row.topic) _show(row.id, null);
    }
  }

  void _show(ChatThreadId thread, String? title) {
    if (state[thread] == title) return;
    final shown = {...state}..remove(thread);
    if (title != null) shown[thread] = title;
    state = shown;
  }
}

/// [thread]'s title as it stands: yours until the server took it
/// ([keptTitlesProvider]), else its topic.
String titleOf(WidgetRef ref, ChatId chat, ChatThread thread) =>
    ref.watch(keptTitlesProvider(chat).select((kept) => kept[thread.id])) ??
    thread.topic;

/// Asks a thread's title to open as its field, as F2 does while the panel
/// shows it open (navigation.md, *Keys for what's used most*): the thread,
/// until its title takes the ask ([ThreadTitle]), as a chat's name takes
/// Rename's ([renameAskProvider]).
final threadRenameAskProvider =
    NotifierProvider<ThreadRenameAsk, ChatThreadId?>(ThreadRenameAsk.new);

class ThreadRenameAsk extends Notifier<ChatThreadId?> {
  @override
  ChatThreadId? build() => null;

  /// Asks [thread]'s title to open as its field.
  void ask(ChatThreadId thread) => state = thread;

  /// [thread]'s title took the ask.
  void taken(ChatThreadId thread) {
    if (state == thread) state = null;
  }
}

/// [thread]'s title, chat [chat]'s, in [style], which a click or a tap
/// turns into a field in its place, as a chat's name does ([NameInPlace];
/// threads.md, *A title that holds its first message whole stands
/// alone*): Enter keeps it, Escape leaves it as it was, and kept blank it
/// goes back to its first message's first words. Its number, which its tag
/// and its agent's calls name it by, stays. One on words you selected shows
/// them quoted in its title's place ([onWordsLabel]; docs.md, *A note on
/// words*), and its field renames its title all the same. One that doesn't
/// [renames] shows it alone, as a card that isn't open, which a click anywhere
/// on opens (small-r3/p1 A; L748).
class ThreadTitle extends ConsumerWidget {
  const ThreadTitle({
    super.key,
    required this.chat,
    required this.thread,
    required this.style,
    this.renames = true,
  });

  final ChatId chat;
  final ChatThread thread;
  final TextStyle style;
  final bool renames;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = titleOf(ref, chat, thread);
    final id = thread.id;
    final shown = switch (thread.words) {
      final words? => onWordsLabel(words),
      null => title,
    };
    if (!renames) {
      return Text(
        shown,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    return NameInPlace(
      name: shown,
      opening: title,
      style: style,
      onKeep: (typed) =>
          ref.read(keptTitlesProvider(chat).notifier).keep(id, typed),
      asked: ref.watch(threadRenameAskProvider.select((ask) => ask == id)),
      onAskTaken: () => ref.read(threadRenameAskProvider.notifier).taken(id),
      takeTap: () => ThreadKeyboard.tappedWords(context),
    );
  }
}

/// The first words of [text], as a new thread's title holds them until you
/// give it one (threads.md, *Reply in thread*): its first line, up to the
/// first stop, cut at a word near 60 characters.
String firstWordsOf(String text) {
  final line = text.trim().split('\n').first.trim();
  final stop = RegExp(r'[.!?:;,]').firstMatch(line);
  final words = stop == null ? line : line.substring(0, stop.start);
  if (words.length <= 60) return words.trim();
  final cut = words.lastIndexOf(' ', 60);
  return words.substring(0, cut > 20 ? cut : 60).trim();
}

/// A thread's line in the chat (design page 11's `.tl`; threads.md, *The
/// chat shows its line alone*): under the message it started from, at that
/// message's side, or under who started it from nothing, coordinator's or
/// yours: its topic, how many replies, a dot before them for one you
/// haven't read, and the last one's time; Resolved and its topic once
/// resolved, folding to it in place. Its ground rises under the pointer
/// and while the panel shows its thread; a click shows it whole in its
/// card. [gap] is the room the chat keeps over a piece.
class ChatThreadLine extends HookConsumerWidget {
  const ChatThreadLine({
    super.key,
    required this.line,
    required this.chat,
    required this.now,
    required this.gap,
  });

  final ThreadLine line;
  final ChatId chat;
  final DateTime now;
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // Its agent's name and face, over one its agent started by itself.
    final agent = useDrawn(
      ref,
      drawnOf(
        chat,
        (chat) => (
          name: chat.agentName,
          seed: chat.avatarSeed,
          palette: chat.palette,
        ),
      ),
    );
    final thread = ref.watch(chatThreadProvider((chat, line.thread)));
    if (thread == null) return const SizedBox(width: double.infinity);
    final from = thread.fromItem;
    final yours = from == null
        ? !thread.byAgent
        : ref.watch(
            threadProvider(chat).select(
              (shown) =>
                  shown.items.where((item) => item.id == from).firstOrNull
                      is YourMessage,
            ),
          );
    final selected = ref.watch(
      sidePanelProvider.select(
        (panel) =>
            panel.threadsShown == chat &&
            switch (panel.threadShows) {
              ThreadFocus(:final thread) => thread == line.thread,
              _ => false,
            },
      ),
    );
    // Wider as its words grow with the phone's text, up to the whole line.
    final share = math.min(1, .78 * TextSize.times(context, FontSizes.s));
    final pill = LayoutBuilder(
      builder: (context, room) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: room.maxWidth * share),
        child: _LinePill(
          endsWithin: room.maxWidth * share * _LinePill.endsShare,
          item: line.id,
          thread: thread,
          selected: selected,
          now: now,
          onTap: () =>
              ref.read(sidePanelProvider.notifier).openThread(chat, thread.id),
        ),
      ),
    );
    final side = yours ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    // Under its message, close under it.
    if (from != null) {
      return Padding(
        padding: EdgeInsets.only(top: math.min(gap, 4)),
        child: Column(crossAxisAlignment: side, children: [pill]),
      );
    }
    // Under who started it, as under a message (the owner's note on p2).
    final small = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return Padding(
      padding: EdgeInsets.only(top: gap),
      child: Column(
        crossAxisAlignment: side,
        spacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (!yours && agent != null)
                Avatar(
                  seed: agent.seed,
                  colors: AvatarPalettes.of(agent.palette),
                  size: 16,
                  ring: palette.page,
                ),
              Flexible(
                child: Text(
                  yours
                      ? 'You started a thread'
                      : '${agent?.name ?? ''} started a thread',
                  style: small,
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(left: yours ? 0 : 24),
            child: pill,
          ),
        ],
      ),
    );
  }
}

/// A thread's line itself (`.tl`, `.tl.sel`, `.tl.done`).
class _LinePill extends ConsumerWidget {
  const _LinePill({
    required this.endsWithin,
    required this.item,
    required this.thread,
    required this.selected,
    required this.now,
    required this.onTap,
  });

  /// How wide its replies and its time stand at the most, a share of it,
  /// its topic taking the rest: short of that, its time goes.
  final double endsWithin;
  static const endsShare = .64;

  /// The id of the line in its chat's thread.
  final String item;

  /// What a resolved thread's says before its topic.
  static const _resolved = 'Resolved · ';

  final ChatThread thread;
  final bool selected;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final motion = Motion.of(context);
    final done = !thread.open;
    final muted = done ? palette.ink4 : palette.ink3;
    final replies = repliesLabel(thread.replies);
    final ends =
        replies.isNotEmpty || !done && (thread.unread || thread.lastAt != null);
    final words = Row(
      key: ValueKey(done),
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Glyph(done ? Glyphs.check : Glyphs.thread, size: 14, color: muted),
        Flexible(
          child: FoundWords(
            item: item,
            skips: done ? _resolved.length : 0,
            child: Text.rich(
              TextSpan(
                children: [
                  if (done) const TextSpan(text: _resolved),
                  TextSpan(
                    text: thread.topic,
                    style: TextStyle(
                      fontWeight: done ? FontWeight.w400 : FontWeight.w500,
                      color: done ? palette.ink3 : palette.ink,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (ends)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: endsWithin),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (thread.unread && !done) ...[
                  const UnreadDot(),
                  const SizedBox(width: UnreadDot.gap),
                ],
                if (replies.isNotEmpty) Text(replies),
                if (!done && thread.lastAt != null)
                  Flexible(
                    child: WholeOrNone(
                      child: Padding(
                        padding: EdgeInsets.only(left: replies.isEmpty ? 0 : 8),
                        child: Text(
                          ref.watch(threadLateProvider(thread.id))
                              ? 'On its way'
                              : stampLabel(thread.lastAt!, now, hours),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    final height = TextSize.box(context, 28, height: 1);
    return Control(
      onTap: onTap,
      on: selected,
      says: ControlSays.label,
      selected: selected,
      label: [
        '${done ? 'Resolved thread' : 'Thread'} ${thread.topic}',
        if (replies.isNotEmpty) replies,
      ].join(', '),
      words: ControlWords.apart,
      builder: (context, look, child) => Container(
        height: height,
        padding: EdgeInsets.fromLTRB(done ? 4 : 8, 0, 10, 0),
        decoration: BoxDecoration(
          color: palette.hoverRaised.withValues(
            alpha: palette.hoverRaised.a * look.lit,
          ),
          borderRadius: BorderRadius.circular(Radii.control(height)),
          // Its ring gives way to its ground, as `.tl.sel` has it.
          border: done
              ? null
              : Border.all(
                  color: palette.line.withValues(
                    alpha: palette.line.a * (1 - look.lit),
                  ),
                ),
        ),
        child: child,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, height: 1, color: muted),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          // Resolved, it folds to its one line in place; as the window
          // or a panel gives it other room, it takes its new width at
          // once, as what stands around it does.
          child: GlideSize(
            duration: motion.medium,
            child: AnimatedSwitcher(
              duration: motion.medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.reverseCurve,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.centerLeft,
                children: [...previous, ?current],
              ),
              child: words,
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], chat [chat]'s message holding [items], by their ids, ringed
/// while the new thread's card it starts is open (design page 11's
/// `.msg.hl`): a light ring at its [corners], fading in and out as a
/// small change of state does. A card on words you selected in it marks
/// them instead ([QuotableWords]), with no ring.
class ThreadFromRing extends ConsumerWidget {
  const ThreadFromRing({
    super.key,
    required this.chat,
    required this.items,
    required this.corners,
    required this.child,
  });

  final ChatId chat;
  final Set<String> items;
  final BorderRadius corners;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final ringed = ref.watch(
      sidePanelProvider.select(
        (panel) =>
            panel.threadsShown == chat &&
            switch (panel.threadShows) {
              ThreadReply(:final from, words: null) => items.contains(from),
              _ => false,
            },
      ),
    );
    // As a small change of state does (StateFade's time and curve), painted
    // around the message rather than a fade or a ground of its own in it,
    // as its dim and its bubble's ground are.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: ringed ? 1 : 0),
      duration: Motion.of(context).short,
      curve: Motion.curve,
      builder: (context, ring, child) => CustomPaint(
        painter: _Ring(
          corners: corners,
          color: palette.ink3.withValues(alpha: palette.ink3.a * ring),
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// [child], chat [chat]'s message [item]'s words, which a selection in them
/// can start a thread on, as [ReadSelection]'s menu offers it (docs.md, *A
/// note on words*; design page 73's #chat-b): the selection it holds read
/// through a [SelectionLines] of its own, so that what it copies stays as
/// the chat copies it. The words a thread from it is on stay marked in it
/// while that thread is open, Start a thread's new card or the thread shown
/// whole (#chat-c's `.mkw`), fading in and out as a small change of state
/// does, as the ring of a message a whole thread is on does.
class QuotableWords extends HookConsumerWidget {
  const QuotableWords({
    super.key,
    required this.chat,
    required this.item,
    required this.child,
  });

  final ChatId chat;
  final String item;
  final Widget child;

  /// What quotes a selection's words in it, in the selection's bar, menu
  /// and toolbar.
  static const startThreadLabel = 'Start a thread';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final held = useMemoized(SelectionHeld.new);
    final messages = ReadSelection.quotablesOf(context);
    useEffect(() {
      final message = Quotable(
        held: held,
        label: startThreadLabel,
        glyph: Glyphs.thread,
        onQuote: (words) => ref
            .read(sidePanelProvider.notifier)
            .replyInThread(chat, item, words: words),
      );
      messages?.add(message);
      return () => messages?.remove(message);
    }, [messages, chat, item, held]);
    // What it reads of the panel and of the thread open, its own words and
    // no more, so that nothing else of them builds it again.
    final shows = ref.panelHere(
      (panel) => panel.threadsShown != chat
          ? null
          : switch (panel.threadShows) {
              ThreadReply(:final from, :final words) when from == item => (
                words: words,
                thread: null,
              ),
              ThreadFocus(:final thread) => (words: null, thread: thread),
              _ => null,
            },
    );
    final words = switch (shows) {
      (:final QuotedWords words, thread: _) => words,
      (words: _, :final thread?) => ref.watch(
        chatThreadProvider((chat, thread)).select(
          (focused) => focused?.fromItem == item ? focused?.words : null,
        ),
      ),
      _ => null,
    };
    return SelectionLines(
      held: held,
      child: WordsMarked(words: words, child: child),
    );
  }
}

/// A ring 1.5 px wide just outside a box with [corners], in [color]
/// (`.msg.hl .bubble`'s `box-shadow: 0 0 0 1.5px`).
class _Ring extends CustomPainter {
  const _Ring({required this.corners, required this.color});

  final BorderRadius corners;
  final Color color;

  static const _width = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    canvas.drawRRect(
      corners.toRRect(Offset.zero & size).inflate(_width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) =>
      oldDelegate.corners != corners || oldDelegate.color != color;
}

/// What the box a new thread of [chat] is written in is known by.
KeptBox newThreadDraft(ChatId chat) =>
    PlaceBox(DraftPlace.chat(chat, 'thread'));

/// What the box a new thread from [chat]'s message [from] is written in is
/// known by, one on the [words] you selected in it apart.
KeptBox replyInThreadDraft(
  ChatId chat,
  String from,
  QuotedWords? words,
) => PlaceBox(
  DraftPlace.chat(chat, switch (words) {
    QuotedWords(:final start, :final text) =>
      '$_replyKeyStart$from:$start:'
          '${sha256.convert(utf8.encode(text)).toString().substring(0, 16)}',
    null => '$_replyKeyStart$from',
  }),
);

const _replyKeyStart = 'from:';

/// What a new thread from a message is from, as its box's draft keeps it
/// beside its words ([BoxBeside]), so that its card stands on any device.
const _replyBeside = 'from';

/// The new threads you've begun from messages of each chat: those whose
/// boxes hold what you wrote, their title alone too (A533), and those that came back to them, which
/// say why they didn't go (A499). Their cards stay among its threads until
/// they go or you clear them, wherever you went meanwhile, on every device.
final _begunRepliesProvider = NotifierProvider.autoDispose
    .family<_BegunReplies, List<ThreadReply>, ChatId>(_BegunReplies.new);

class _BegunReplies extends Notifier<List<ThreadReply>> {
  _BegunReplies(this.chat);

  final ChatId chat;

  @override
  List<ThreadReply> build() {
    final whys = ref.watch(composerNotSentProvider);
    final words = ref.watch(composerDraftsProvider);
    final titles = ref.watch(boxTitlesProvider);
    return [
      for (final MapEntry(key: box, value: beside)
          in ref.watch(boxBesideProvider).entries)
        if (box case PlaceBox(
          place: DraftPlace(kind: DraftPlaceKind.chat, :final id, :final key),
        ) when id == chat.value && key.startsWith(_replyKeyStart))
          if (whys.containsKey(box) ||
              titles.containsKey(box) ||
              (words[box] ?? '').trim().isNotEmpty)
            if (beside[_replyBeside]
                case {'item': final String from} &&
                    final Map<String, Object?> on)
              ThreadReply(from, words: QuotedWords.fromJson(on['words'])),
    ];
  }

  /// A key in any box asks which are begun, and most change none.
  @override
  bool updateShouldNotify(List<ThreadReply> previous, List<ThreadReply> next) =>
      !listEquals(previous, next);
}

/// The box of a new thread you're in on this device, its title or its words,
/// a card's from a message or the one at the Threads' foot ([_InNewThread]);
/// null while you're in none.
final _newThreadInProvider = NotifierProvider<_NewThreadIn, KeptBox?>(
  _NewThreadIn.new,
);

class _NewThreadIn extends Notifier<KeptBox?> {
  @override
  KeptBox? build() => null;

  /// You're in [box].
  void into(KeptBox box) => state = box;

  /// You left [box], or it left the screen.
  void left(KeptBox box) {
    if (ref.mounted && state == box) state = null;
  }
}

/// [child], which holds a new thread's [box], and tells whether you're in it
/// ([_newThreadInProvider]): not once it leaves the screen, as Threads closes.
class _InNewThread extends HookConsumerWidget {
  const _InNewThread({required this.box, required this.child});

  final KeptBox box;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inIt = ref.read(_newThreadInProvider.notifier);
    useEffect(
      // After the tree builds, which no provider changes in.
      () =>
          () => scheduleMicrotask(() => inIt.left(box)),
      [box],
    );
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (within) => within ? inIt.into(box) : inIt.left(box),
      child: child,
    );
  }
}

/// Whether something of yours waits behind each chat's Threads where it may
/// have no thread yet, for its door ([chatDoorProvider]; A632): a new thread
/// you've begun, on any of your devices, from a message
/// ([_begunRepliesProvider]) or in the box at their foot ([newThreadDraft]),
/// or one on its way to the server, which stands among them already
/// ([chatThreadsProvider]). One you begin here is in front of you, and waits
/// there once you leave its box ([_newThreadInProvider]), so that no door
/// comes as you type; from then on it does until its words go.
final threadBegunProvider = NotifierProvider.autoDispose
    .family<ThreadBegun, bool, ChatId>(ThreadBegun.new);

class ThreadBegun extends Notifier<bool> {
  ThreadBegun(this.chat);

  final ChatId chat;

  /// Whether one waited there as this last looked.
  var _waited = false;

  @override
  bool build() {
    final foot = newThreadDraft(chat);
    final atFoot =
        ref.watch(
          composerDraftsProvider.select(
            (words) => (words[foot] ?? '').trim().isNotEmpty,
          ),
        ) ||
        ref.watch(
          boxTitlesProvider.select((titles) => titles.containsKey(foot)),
        ) ||
        ref.watch(
          composerNotSentProvider.select((whys) => whys.containsKey(foot)),
        );
    final begun = {
      if (atFoot) foot,
      for (final ThreadReply(:from, :words) in ref.watch(
        _begunRepliesProvider(chat),
      ))
        replyInThreadDraft(chat, from, words),
    };
    final inIt = ref.watch(_newThreadInProvider);
    return _waited =
        ref.watch(
          chatThreadsProvider(chat).select((threads) => threads.isNotEmpty),
        ) ||
        begun.any((box) => _waited || box != inIt);
  }
}

/// Asks a chat's new thread's box to take the cursor, as New thread in its
/// menu does: the chat, until its box at the Threads' foot takes the ask
/// ([NewThreadBox]), as Rename's ask is its name's ([RenameAsk]).
final newThreadAskProvider = NotifierProvider<NewThreadAsk, ChatId?>(
  NewThreadAsk.new,
);

class NewThreadAsk extends Notifier<ChatId?> {
  @override
  ChatId? build() => null;

  /// Asks [chat]'s new thread's box to take the cursor.
  void ask(ChatId chat) => state = chat;

  /// [chat]'s box took the ask.
  void taken(ChatId chat) {
    if (state == chat) state = null;
  }
}

/// Chat [chat]'s threads in the panel or on the phone's screen (design
/// page 11, lane B, and page 108, `threads`; threads.md): on the margin's
/// ground, the cards in their two groups down one list under the filter at
/// their head, a thread given the whole panel in their place; and the box
/// that starts one at the foot. Given the whole window, all of them keep a
/// reading width, in its middle. A chat with no thread yet has the margin's
/// ground alone over its box, no group's head on it (L159). Find is its
/// first row in the side panel, and on the phone in its screen's app bar
/// ([ThreadsFind]; navigation.md, *Doors, menus and keys*, rule 4), and
/// while it looks, the cards it finds alone, every one, as All shows them.
/// On a phone turned sideways, the box at the foot folds away while you write
/// in a card's over the keyboard, which leaves room for one, and comes back
/// as the keyboard goes, its words kept (L647).
class ChatThreads extends HookConsumerWidget {
  const ChatThreads({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shows = ref.panelHere((panel) => panel.threadShows);
    final threads = ref.watch(chatThreadsProvider(chat));
    final phone = FormFactor.of(context) == FormFactor.phone;
    // Whether you're in a card, as in its box.
    final inCard = useState(false);
    // The threads waiting on you are read as the panel opens, and stay
    // while it shows them, so that each opens at once (A425).
    for (final thread in threads) {
      if (threadStanding(thread) == Standing.waiting) {
        ref.listen(chatThreadItemsProvider((chat, thread.id)), (_, _) {});
      }
    }
    // An @ in them names its team first, wherever its panel shows.
    if (shows case ThreadFocus(:final thread, panel: true)) {
      if (threads.where((each) => each.id == thread).firstOrNull
          case final found?) {
        return MentionsFor(
          chat: chat,
          child: ReadSelection(
            chat: chat,
            child: ThreadWhole(chat: chat, thread: found),
          ),
        );
      }
    }
    // Find (navigation.md, *Doors, menus and keys*, rule 4): the threads
    // whose title or words hold what it looks for.
    final find = ref.watch(threadsFindProvider(chat)).trim();
    final listed = _threadsFound(ref, chat, threads, find);
    // Until the chat's threads are in, its agent's face once they've been on
    // their way a while, and no empty list (loading.md).
    final read = _threadsRead(ref, chat);
    return MentionsFor(
      chat: chat,
      child: ReadSelection(
        chat: chat,
        child: ColoredBox(
          color: palette.surface,
          // In less room than they take, as over the keyboard on a phone
          // turned sideways, its cards give way to the box at its foot.
          child: GiveWay(
            top: phone
                ? const SizedBox.shrink()
                : InColumn(
                    around: 10,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                      child: ThreadsFind(chat: chat),
                    ),
                  ),
            body: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (inIt) => inCard.value = inIt,
              child: WaitsFor(
                wait: read ? null : const ViewReading('Reading the threads'),
                chat: chat,
                builder: (_) => _ThreadCards(
                  chat: chat,
                  threads: listed,
                  shows: shows,
                  finding: find.isNotEmpty,
                ),
              ),
            ),
            foot: Fold(
              keeps: true,
              takesKeys: true,
              child:
                  phone &&
                      inCard.value &&
                      MediaQuery.viewInsetsOf(context).bottom > 0 &&
                      inShortWindow(context)
                  ? null
                  : InColumn(
                      around: 12,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                        child: _InNewThread(
                          box: newThreadDraft(chat),
                          child: NewThreadBox(chat: chat),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What chat [ChatId]'s Threads' Find looks for, while its Threads shows.
final threadsFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, ChatId>((_) => FindText());

/// [threads] whose title or words hold what [find] looks for, all of
/// them while it looks for nothing ([_threadHolds]).
List<ChatThread> _threadsFound(
  WidgetRef ref,
  ChatId chat,
  List<ChatThread> threads,
  String find,
) => find.isEmpty
    ? threads
    : [
        for (final thread in threads)
          if (_threadHolds(ref, chat, thread, find)) thread,
      ];

/// Whether [thread]'s title holds what [find] looks for, or the words of one
/// of its messages as the window reads them: its newest page, read for it
/// while Find looks, as its card reads it.
bool _threadHolds(WidgetRef ref, ChatId chat, ChatThread thread, String find) {
  if (findsIn(find, [titleOf(ref, chat, thread)])) return true;
  final items = ref.watch(
    chatThreadItemsProvider((chat, thread.id)).select((read) => read.items),
  );
  return findsIn(find, [
    for (final item in items)
      if (item case YourMessage(:final text) || AgentMessage(:final text)) text,
  ]);
}

/// Whether chat [chat]'s threads are in: its model's, as an archived chat's is
/// read as it opens, or come after it (S511).
bool _threadsRead(WidgetRef ref, ChatId chat) {
  final modeled = ref.watch(
    chatModelProvider(chat).select((model) => model != null),
  );
  return modeled && !ref.watch(partComingProvider((chat, ModelPart.threads)));
}

/// Whether [find] has yet to look in some of what it looks in: [chat]'s
/// threads, on their way, or the words of one of [threads] that its title
/// doesn't hold it for.
bool _findReads(
  WidgetRef ref,
  ChatId chat,
  List<ChatThread> threads,
  String find,
) =>
    !_threadsRead(ref, chat) ||
    threads.any(
      (thread) =>
          !findsIn(find, [titleOf(ref, chat, thread)]) &&
          ref.watch(
            chatThreadItemsProvider((
              chat,
              thread.id,
            )).select((read) => !read.loaded && read.failed == null),
          ),
    );

/// Find, the first row of a chat's Threads in the side panel, and in the
/// phone's app bar over them (navigation.md, *Doors, menus and keys*, rule
/// 4): "Find a thread", which looks among them by their titles and their
/// words as you type, how many it found while it looks, once it has read them
/// all, never "0 found" while some are on their way (loading.md), and × or Escape
/// clearing it, as wide as the list, or as the bar leaves it.
class ThreadsFind extends ConsumerWidget {
  const ThreadsFind({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typed = ref.watch(threadsFindProvider(chat));
    final find = typed.trim();
    final threads = ref.watch(chatThreadsProvider(chat));
    final found = _threadsFound(ref, chat, threads, find).length;
    return FindField(
      hint: 'Find a thread',
      text: typed,
      onChanged: ref.read(threadsFindProvider(chat).notifier).look,
      found: find.isEmpty || _findReads(ref, chat, threads, find)
          ? null
          : found,
      maxWidth: double.infinity,
    );
  }
}

/// [threads] by where they stand, each in the place it keeps ([places],
/// [heldPlacesProvider]) or its own, the latest moved first in each group.
Map<Standing, List<ChatThread>> _grouped(
  List<ChatThread> threads,
  Map<ChatThreadId, ListPlace> places,
) {
  final groups = <Standing, List<ChatThread>>{};
  for (final thread in threads) {
    final standing = (places[thread.id] ?? _placeOf(thread)).standing;
    (groups[standing] ??= []).add(thread);
  }
  for (final group in groups.values) {
    _latestFirst(group, places);
  }
  return groups;
}

/// Sorts [threads] the latest moved first, each by the place it keeps.
List<ChatThread> _latestFirst(
  List<ChatThread> threads,
  Map<ChatThreadId, ListPlace> places,
) {
  DateTime movedAt(ChatThread thread) =>
      (places[thread.id] ?? _placeOf(thread)).movedAt;
  return threads..sort((a, b) => movedAt(b).compareTo(movedAt(a)));
}

/// A chat's Threads' filter at its head (patches/c6, rule 10), in the
/// side panel and on the phone's screen alike: Open, Resolved and All,
/// [filter] the one chosen. A thread that stands [open] folds as you choose
/// a filter that doesn't show it; one that leaves its filter as it's open,
/// resolved under Open, stays until it folds.
class _FilterHead extends ConsumerWidget {
  const _FilterHead({
    required this.filter,
    required this.threads,
    required this.open,
  });

  final ValueNotifier<ThreadsFilter> filter;
  final List<ChatThread> threads;
  final Set<ChatThreadId> open;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ThreadsFilterTabs(
    chosen: filter.value,
    onChosen: (chosen) {
      ref.read(sidePanelProvider.notifier).foldThreads({
        for (final thread in threads)
          if (open.contains(thread.id) && !chosen.shows(open: thread.open))
            thread.id,
      });
      filter.value = chosen;
    },
  );
}

/// What a chat's Threads shows under Resolved with no resolved thread.
class _NoResolved extends StatelessWidget {
  const _NoResolved({super.key, required this.inset});

  /// How far in from the cards' sides it says so.
  final double inset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(inset, 16, inset, 0),
    child: Text(
      noResolvedThreads,
      style: TextStyle(
        fontSize: FontSizes.xs,
        height: 1.4,
        color: Palette.of(context).ink3,
      ),
    ),
  );
}

/// The groups of a chat's threads [filter] shows, each with its head, by
/// where it stands ([_grouped]), by the [places] they keep: Waiting on you
/// and Answered for the open ones; the resolved ones alone with no head; or
/// the resolved ones among Answered by their time, the latest moved first.
/// One that stands [open] shows wherever it stands, its filter's or not: one
/// resolved as it's open under Open stays until it folds, and choosing a
/// filter that doesn't show it folds it first.
List<(Standing?, List<ChatThread>)> _filtered(
  Map<Standing, List<ChatThread>> groups,
  ThreadsFilter filter, {
  required Set<ChatThreadId> open,
  required Map<ChatThreadId, ListPlace> places,
}) {
  final waiting = groups[Standing.waiting] ?? const <ChatThread>[];
  final answered = groups[Standing.answered] ?? const <ChatThread>[];
  final settled = groups[Standing.settled] ?? const <ChatThread>[];
  List<ChatThread> latestFirst(Iterable<ChatThread> threads) =>
      _latestFirst(threads.toList(), places);
  final parts = switch (filter) {
    ThreadsFilter.open => [
      (Standing.waiting, waiting),
      (
        Standing.answered,
        latestFirst([
          ...answered,
          ...settled.where((thread) => open.contains(thread.id)),
        ]),
      ),
    ],
    ThreadsFilter.resolved => [
      (
        null,
        latestFirst([
          ...settled,
          ...[
            ...waiting,
            ...answered,
          ].where((thread) => open.contains(thread.id)),
        ]),
      ),
    ],
    ThreadsFilter.all => [
      (Standing.waiting, waiting),
      (Standing.answered, latestFirst([...answered, ...settled])),
    ],
  };
  return [
    for (final (head, group) in parts)
      if (group.isNotEmpty) (head, group),
  ];
}

/// How far apart a chat's threads' cards stand in the side panel's list
/// (design page 108's `.tc3 + .tc3`).
const threadsApart = 10.0;

/// [threads]' cards, down one list that scrolls as any does, in the side
/// panel and on the phone's screen alike (design page 108, `threads`;
/// small-r3/p1 A; design page 11, *Phone*, lane B): each group under its
/// head, a card under the one before it, from the top; under its filter at
/// its head (patches/c6, rule 10), Open, Resolved and All, Open each time
/// it opens: Open shows Waiting on you and Answered, Resolved the resolved
/// threads with no group's head, the latest first, and All the resolved
/// ones among Answered by their time; every thread while Find looks
/// ([finding]), as All does; a new thread's card from a message on top,
/// Reply in thread's, and those that came back, refused, under it, which
/// stay until their words go or you clear them ([_cameBack]).
///
/// A card rests at its line, Waiting on you's open, and a click or a tap
/// opens one whole; nothing opens as the pointer passes, and nothing moves
/// by itself ([heldPlacesProvider]). In the side panel, one opens where you
/// clicked it and comes into sight as it opens ([SliverStillList]). You're in
/// it from there, and the one you were in stays open, its ring gone, so that nothing
/// over the one you clicked moves ([SidePanel.threadsOpen]; small-r3/p2 A). A
/// click on any that stands open folds that one alone, and one on the ground
/// around the cards the one you're in. The phone opens one at a time.
///
/// A thread's card stands as tall as what it holds, in either, and the list
/// scrolls it; its box takes no more than the view ([_CardsView]). The chat's
/// To the latest stands over the list for the one you're in ([LatestOver]). A new
/// thread's on the desktop is no taller than the view, its box, which has the
/// cursor, in sight.
class _ThreadCards extends HookConsumerWidget {
  const _ThreadCards({
    required this.chat,
    required this.threads,
    required this.shows,
    this.finding = false,
  });

  final ChatId chat;
  final List<ChatThread> threads;
  final ThreadShows shows;
  final bool finding;

  /// The room around the cards, and over a card's words at its line.
  static const _around = EdgeInsets.fromLTRB(marginSide, 2, marginSide, 10);
  static const _lineOver = 10.0;

  /// The head over the new threads' cards.
  static const _newHead = ValueKey('group:new');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    // The threads it shows stand as you left them in the chat (A344).
    final filter = useKept(
      ref.read(listSpotsProvider).foldsOf(chat).threadsFilter,
      ThreadsFilter.open,
    );
    final places = ref.watch(heldPlacesProvider(chat));
    final shown = finding ? ThreadsFilter.all : filter.value;
    final focused = switch (shows) {
      ThreadFocus(:final thread) => thread,
      _ => null,
    };
    // The threads whose cards stand whole: the one you're in, and in the side
    // panel those you left open.
    final left = ref.panelHere((panel) => panel.threadsOpen);
    final whole = {if (!phone) ...left, ?focused};
    final parts = _filtered(
      _grouped(threads, places),
      shown,
      open: whole,
      places: places,
    );
    final reply = switch (shows) {
      final ThreadReply reply => reply,
      _ => null,
    };
    // The new threads' cards: the one you write, and those you've begun.
    final replies = <ThreadReply>{
      ?reply,
      ...ref.watch(_begunRepliesProvider(chat)),
    };
    // Waiting on you stands open; the others fold while a new thread is
    // written, as a page's cards do while a note is (design page 73,
    // #chat-c).
    ThreadCardLook lookOf(ChatThread thread, {required bool waits}) =>
        reply != null
        ? ThreadCardLook.line
        : whole.contains(thread.id)
        ? ThreadCardLook.whole
        : waits
        ? ThreadCardLook.open
        : ThreadCardLook.line;
    // The room around a group's head, which the gap under it adds to.
    final head = EdgeInsets.fromLTRB(2, phone ? 10 : 8, 2, 0);
    // Its cards, each as [carded] stands it in its list, by its key there, a
    // new thread's [newMost] tall at the most.
    List<Widget> cards(
      Widget Function(Key key, Widget card, {required bool stays}) carded, {
      double newMost = double.infinity,
    }) => [
      // A new thread's card stands under New, over the others, a head as a
      // group's with no count (design page 73's #chat-c `.grp`).
      if (replies.isNotEmpty)
        ListSection('New', null, key: _newHead, padding: head),
      for (final each in replies)
        carded(
          stays: true,
          _replyKey(each),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: newMost),
            child: _InNewThread(
              box: replyInThreadDraft(chat, each.from, each.words),
              child: ReplyCard(
                chat: chat,
                from: each.from,
                quoted: each.words,
                focused: each == reply,
              ),
            ),
          ),
        ),
      if (parts.isEmpty && replies.isEmpty && shown == ThreadsFilter.resolved)
        _NoResolved(key: const ValueKey('no resolved'), inset: phone ? 20 : 6),
      for (final (stands, group) in parts) ...[
        if (stands case final standing?)
          ListSection(
            standing.label,
            group.length,
            key: ValueKey(standing),
            padding: head,
          ),
        for (final thread in group)
          carded(
            _threadKey(thread.id),
            ThreadCard(
              chat: chat,
              thread: thread,
              look: lookOf(thread, waits: stands == Standing.waiting),
              focused: thread.id == focused,
            ),
            stays: whole.contains(thread.id),
          ),
      ],
    ];
    // Where you left the chat's cards, every thread Find shows from their
    // top (A344).
    final spots = ref.read(listSpotsProvider);
    final leftAt = spots.scrollOf(chat, PanelKind.threads);
    final spot = finding ? null : leftAt;
    final found = useMemoized(FoundRows.new)
      ..looks(finding: finding, left: leftAt);
    final column = Sizes.of(context).threadColumn;
    final latest = useMemoized(LatestBelow.new);
    useEffect(() => latest.dispose, [latest]);
    // The card you're in, while the list has it: Find and the filter leave it
    // out, you being in it still.
    final listed = parts.any(
      (part) => part.$2.any((each) => each.id == focused),
    );
    latest.isIn(reply == null && listed ? focused : null);
    // The threads it lists are read as it lists them, though it builds the
    // cards in sight alone (A719): their last words stand in each card as that
    // scrolls in, and Find looks in them from its first letter.
    for (final (_, group) in parts) {
      for (final thread in group) {
        ref.listen(chatThreadItemsProvider((chat, thread.id)), (_, _) {});
      }
    }
    // On the phone, the card you're in, opened from its line in the chat, or the
    // head over a new thread's, comes into sight where the list stood
    // elsewhere: whole as the screen opens, and its head after that, as one you
    // tap in the list opens where it stands. The panel's own does by itself
    // ([SliverStillList]).
    final comes = !phone
        ? null
        : reply != null
        ? _newHead
        : listed
        ? _threadKey(focused!)
        : null;
    final opens = useRef(true);
    useEffect(() {
      final whole = opens.value;
      opens.value = false;
      if (comes == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        unawaited(
          spots
              .rowsOf(chat, PanelKind.threads)
              .bring(comes, under: _around.top, whole: whole),
        );
      });
      return null;
    }, [comes, reply]);
    // Whether the one you opened still waits for its messages.
    final reads =
        focused != null &&
        !ref.watch(
          chatThreadItemsProvider((chat, focused)).select(
            (items) => items.loaded && items.atStart || items.failed != null,
          ),
        );
    // One stop of Tab's, each card a row, whose messages and box → goes
    // through, one that waits on you or that you left open too (A696): the one
    // you're in, or a new one, is its box and its buttons, which Tab goes
    // through.
    final asRows = shows is ThreadList && replies.isEmpty;
    // The list down a view [height] tall, which builds the cards in sight and a
    // little past it, however many the chat has (A719), and those you're in the
    // box of or left open.
    Widget listOf(
      List<Widget> cards, {
      required double gap,
      required double height,
      StillCards? still,
    }) => GlideList(
      gap: gap,
      gapOverFirst: false,
      oneStop: asRows,
      keepsAlive: true,
      // On the phone, what you write in one stands still as the others grow,
      // else the one you're in, else the first you read (A721). In the panel,
      // [still] says which does.
      holdsSight: still == null,
      held: still != null || focused == null ? null : _threadKey(focused),
      rows: finding ? null : spots.rowsOf(chat, PanelKind.threads),
      still: still,
      // As many as fit, each taken as short as its two lines of words.
      whole: found.atOnce({
        for (final card in cards) card.key!,
      }, fits: (height / (gap + _lineOver + 2 * FontSizes.xs)).ceil()),
      children: cards,
    );
    // Its head goes out of sight where its room holds less than it.
    return GiveWay(
      foot: const SizedBox.shrink(),
      top: finding
          ? const SizedBox.shrink()
          : Fold(
              cutsOpen: false,
              // While a box takes all the room, whole (phone.md; A418).
              child: BoxHasAll.of(context)
                  ? null
                  : InColumn(
                      around: marginSide,
                      child: _FilterHead(
                        filter: filter,
                        threads: threads,
                        open: whole,
                      ),
                    ),
            ),
      body: LayoutBuilder(
        builder: (context, room) {
          final onGround = phone || shows is ThreadList
              ? null
              : () => ref
                    .read(sidePanelProvider.notifier)
                    .showThreads(const ThreadList());
          return _CardsView(
            boxMost: math.max(
              0,
              room.maxHeight -
                  _around.bottom -
                  ThreadCardBody.threadPadding.bottom,
            ),
            latest: latest,
            child: LatestOver(
              latest: latest,
              width: room.maxWidth,
              padding: _around,
              column: column,
              child: GlideScrollView.slivers(
                key: ValueKey(found.returns),
                bars: BarsAt.both,
                spot: spot,
                slivers: phone
                    ? [
                        SliverCentredColumn(
                          padding: _around,
                          column: column,
                          sliver: listOf(
                            cards(
                              (key, card, {required stays}) =>
                                  _Carded(key: key, stays: stays, child: card),
                            ),
                            gap: marginGap,
                            height: room.maxHeight,
                          ),
                        ),
                      ]
                    : [
                        SliverGround(
                          onTap: onGround,
                          sliver: SliverCentredColumn(
                            padding: _around,
                            column: column,
                            sliver: SliverStillList(
                              open: reply != null
                                  ? _replyKey(reply)
                                  : focused == null
                                  ? null
                                  : _threadKey(focused),
                              whole: {
                                for (final each in replies) _replyKey(each),
                                if (reply == null)
                                  for (final thread in whole)
                                    _threadKey(thread),
                              },
                              reads: reads,
                              cards: {
                                for (final each in replies) _replyKey(each),
                                for (final (_, group) in parts)
                                  for (final thread in group)
                                    _threadKey(thread.id),
                              },
                              of: (shown, finding),
                              padding: _around,
                              sliver: (still) => listOf(
                                cards(
                                  newMost: math.max(
                                    0,
                                    room.maxHeight - _around.vertical,
                                  ),
                                  (key, card, {required stays}) => StillItem(
                                    key: key,
                                    id: key,
                                    still: still,
                                    child: _Carded(stays: stays, child: card),
                                  ),
                                ),
                                gap: threadsApart,
                                height: room.maxHeight,
                                still: still,
                              ),
                            ),
                          ),
                        ),
                        // What a short list leaves of the view is its ground
                        // too.
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            excludeFromSemantics: true,
                            onTap: onGround,
                          ),
                        ),
                      ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A chat's thread's [child], its card, in a list that builds those in sight
/// alone: one that [stays], open whole, stays built as it scrolls away, with
/// what it unfolded, where it was read to and what's new in it.
class _Carded extends HookWidget {
  const _Carded({super.key, required this.stays, required this.child});

  final bool stays;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    useAutomaticKeepAlive(wantKeepAlive: stays);
    return child;
  }
}

/// The view a chat's cards scroll in, where a card's box takes [boxMost] at
/// the most, what the view holds of it (L647), and the one you're in tells
/// [latest] where its newest message stands.
class _CardsView extends InheritedWidget {
  const _CardsView({
    required this.boxMost,
    required this.latest,
    required super.child,
  });

  final double boxMost;
  final LatestBelow latest;

  static _CardsView? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CardsView>();

  @override
  bool updateShouldNotify(_CardsView oldWidget) =>
      boxMost != oldWidget.boxMost || latest != oldWidget.latest;
}

/// A thread's card (design page 11's `.tc`): the margin's one card
/// ([MarginThreadCard]; threads.md, *One core*; A187) with a chat's
/// thread's parts. Its head: its topic, how many replies and when, a dot for
/// one you haven't read. Open, its messages, each earlier one a line, and its
/// box, in half the room where cards pile, as a margin's; whole, in all of it,
/// with who resolved it once resolved, its head's Resolve and Open in the panel shown; or at its line, with its last words under it in the
/// chat's Threads ([_LastWords]). Its messages are the chat's in a
/// page note's look ([ThreadNote]), a dot before each reply you hadn't read
/// as it showed whole ([useUnreadMarks]), what its turns ran folded as the
/// chat folds a run. A click anywhere on it shows it whole, focused, ringed
/// while you're in it, and on the desktop a click anywhere on it focused, or
/// whole in the chat's Threads, folds it, but on its box, a link or an icon
/// ([CardClicks]; patches/c6, rule 5); [raised] alone, as the pointer rests
/// on it, it rises over the others. Showing whole, its replies are read, in
/// the chat's Threads while you're in it alone, and a reply that comes in
/// grows it to hold it, the card you clicked staying where it stands, and in
/// a margin the one you rest on (L310).
///
/// In the chat's Threads, focusing it opens it in the side panel. Elsewhere,
/// as in Files' margin (A118), [onFocus] focuses it and [onUnfocus] lets it
/// go where it is, with no Open in the panel; [under] stands under its head,
/// as the lines it's on, and [foot] under its box, as the chat that answers
/// it. In the chat's Threads, one on a file's lines names them under its
/// head ([ThreadOnFile]). Whole as it peeks, it shows no box until a click opens it
/// (patches/c6, rule 2), but one that stands open with its box,
/// [restsBoxed], as Waiting on you does, keeps it to answer in place. Not
/// [boxed], it's the thread whole on the phone's sheet itself, as a page's
/// note is there. [onResolve] hears its Resolve as you press it, as a file's
/// margin and sheet go back to its threads then, as a page's do.
class ThreadCard extends HookConsumerWidget {
  const ThreadCard({
    super.key,
    required this.chat,
    required this.thread,
    required this.look,
    required this.focused,
    this.raised = false,
    this.restsBoxed = false,
    this.onFocus,
    this.onUnfocus,
    this.under,
    this.foot,
    this.boxed = true,
    this.onResolve,
  });

  final ChatId chat;
  final ChatThread thread;
  final ThreadCardLook look;
  final bool focused;
  final bool raised;
  final bool restsBoxed;
  final bool boxed;
  final VoidCallback? onResolve;
  final VoidCallback? onFocus;
  final VoidCallback? onUnfocus;
  final Widget? under;
  final Widget? foot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.read(sidePanelProvider.notifier);
    final whole = look == ThreadCardLook.whole;
    // Its messages come while it stands at its line, so that resting on it
    // shows them at once; its body reads it once it shows them whole.
    ref.listen(chatThreadItemsProvider((chat, thread.id)), (_, _) {});
    final inPanel = onFocus == null;
    // Whether a click on it folds it: in a margin, where it stands open or
    // whole under the pointer before you're in it, only once you are.
    final open = inPanel ? whole : focused;
    // In the chat's Threads, whose list holds what you read and write still, its
    // height glides as it opens from its line or folds to it, and as its
    // messages come.
    final glidesOn = !inPanel
        ? null
        : (
            line: look == ThreadCardLook.line,
            loaded: ref.watch(
              chatThreadItemsProvider((
                chat,
                thread.id,
              )).select((items) => items.loaded),
            ),
          );
    void focus() {
      if (focused) return;
      if (onFocus case final onFocus?) return onFocus();
      panel.openThread(chat, thread.id);
    }

    // A click on it open folds it alone to the form it rests in, as Escape
    // does the one you're in, and it stays folded under the pointer (L170).
    void fold() {
      if (inPanel) return panel.foldThreads({thread.id});
      if (focused) onUnfocus?.call();
    }

    final under =
        this.under ??
        switch (thread.lines) {
          final lines? when inPanel => ThreadOnFile(
            chat: chat,
            thread: thread.id,
            lines: lines,
          ),
          _ => null,
        };
    final head = _CardHead(
      chat: chat,
      thread: thread,
      look: look,
      actions: whole,
      renames: open,
      inPanel: inPanel,
      onResolve: onResolve,
    );
    final headed = under == null
        ? head
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [head, under],
          );
    return MarginThreadCard(
      label: thread.called,
      look: look,
      focused: focused,
      open: open,
      raised: raised,
      boxed: boxed,
      glidesOn: glidesOn,
      onOpen: focus,
      onFold: fold,
      darkens: inPanel && FormFactor.of(context) != FormFactor.phone,
      line: Padding(
        padding: EdgeInsets.fromLTRB(12, 10, 12, inPanel ? 0 : 10),
        child: inPanel
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  headed,
                  _LastWords(chat: chat, thread: thread),
                ],
              )
            : headed,
      ),
      body: _CardBody(
        chat: chat,
        thread: thread,
        whole: whole,
        inIt: focused,
        // One you left open waits for you to be in it again, as one that
        // rests open does.
        reads: whole && (focused || !inPanel),
        // Whole as it peeks in a margin, it shows no box until a click opens
        // it (patches/c6, rule 2), as a page note's field waits (L127), but
        // for one that stands open with it.
        boxed: !whole || focused || restsBoxed || inPanel,
        head: headed,
        foot: foot,
        padding: boxed
            ? ThreadCardBody.threadPadding
            : ThreadCardBody.sheetPadding,
      ),
    );
  }
}

/// The second line of [thread]'s card at rest in chat [chat]'s Threads
/// (design page 108, `threads`; small-r3/p1 A): its last words, cut at one
/// line, as a chat's row has its latest ([MessageLine]), its agent's after its
/// face, yours alone, in your ink, from where its title's words start
/// (threads.md, *Your own words carry no face and no "You"*); who resolved it
/// and when in their place, once resolved, as its band says it open
/// ([ResolvedBy]). With no reply yet, they're the words it started with; where
/// its title holds those whole, which it never says twice, it says
/// [_unanswered] (*A title that holds its first message whole stands alone*).
/// Words that wait for the agent aren't its last yet, as in a chat's row. Its
/// room stands before they're read, so that no card moves as they come.
class _LastWords extends ConsumerWidget {
  const _LastWords({required this.chat, required this.thread});

  final ChatId chat;
  final ChatThread thread;

  static const _unanswered = 'No answer yet';

  /// How tall the line is, as its agent's face, and the room over it and
  /// under it (page 108's `.lw`).
  static const _face = 16.0;
  static const _around = EdgeInsets.symmetric(vertical: 7);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final style = TextStyle(
      fontSize: FontSizes.s,
      height: 1.2,
      color: palette.ink3,
    );
    final (:words, :byAgent, :starts) = ref.watch(
      chatThreadItemsProvider((chat, thread.id)).select(_lastOf),
    );
    // Its agent's face alone, so that nothing else of its chat's row, as
    // what it does now, builds this again.
    final face = ref.watch(
      chatsProvider.select(
        (chats) =>
            switch (chats.value?.where((each) => each.id == chat).firstOrNull) {
              final row? => (seed: row.avatarSeed, palette: row.palette),
              null => null,
            },
      ),
    );
    final titled =
        starts &&
        thread.words == null &&
        foldedName(words) == foldedName(titleOf(ref, chat, thread));
    Widget plain(String line) => WholeLine(
      child: Text(
        line,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
    final (by, line) = switch (words) {
      _ when !thread.open => (
        null,
        WholeLine(
          child: ResolvedBy(
            chat: chat,
            byAgent: thread.resolvedByAgent ?? false,
            at: thread.resolvedAt,
            maxLines: 1,
            style: style,
          ),
        ),
      ),
      '' => (null, const SizedBox.shrink()),
      _ when titled => (null, plain(_unanswered)),
      _ => (
        byAgent,
        MessageLine(
          words,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: byAgent ? style : style.copyWith(color: palette.ink),
          // The chats it names by their numbers, while it names any.
          chats: chatNumbers.hasMatch(words)
              ? ref.watch(chatNamesProvider)
              : ChatNames.none,
        ),
      ),
    };
    return Padding(
      padding: _around,
      child: SizedBox(
        height: TextSize.box(context, _face, height: 1.2),
        child: Unselected(
          child: by ?? false
              ? Row(
                  spacing: 8,
                  children: [
                    SizedBox.square(
                      dimension: _face,
                      child: switch (face) {
                        final face? => Avatar(
                          seed: face.seed,
                          colors: AvatarPalettes.of(face.palette),
                          size: _face,
                          ring: palette.page,
                        ),
                        null => null,
                      },
                    ),
                    Expanded(child: line),
                  ],
                )
              : Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: CardHead.led,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: by == null
                        ? line
                        // Said aloud, they have only this to say whose they
                        // are.
                        : Semantics(label: 'You', child: line),
                  ),
                ),
        ),
      ),
    );
  }

  /// The last words of [items], a thread's, and whether they're its agent's:
  /// none, blank, before they're read. And whether it [starts] with them,
  /// after the message it started from: no one has replied to them yet.
  ({String words, bool byAgent, bool starts}) _lastOf(Thread items) {
    final said = items.items.where(
      (item) => item.id != thread.fromItem && _isWords(item),
    );
    final last = said.lastOrNull ?? items.items.where(_isWords).lastOrNull;
    return (
      words: last == null ? '' : _wordsOf(last),
      byAgent: last is AgentMessage,
      starts: items.atStart && said.length == 1,
    );
  }

  /// Whether [item] is words of yours or the agent's that a card names as
  /// its thread's last: none that wait for the agent, or between its steps,
  /// or with none in them, as an image alone.
  static bool _isWords(ThreadItem item) => switch (item) {
    YourMessage(:final queued, :final sending) =>
      !queued && sending == null && _wordsOf(item).isNotEmpty,
    AgentMessage(:final progress) => !progress && _wordsOf(item).isNotEmpty,
    _ => false,
  };

  static String _wordsOf(ThreadItem item) => switch (item) {
    YourMessage(:final text) || AgentMessage(:final text) => text.trim(),
    _ => '',
  };
}

/// Where a thread on a file's lines is, under its card's head in the
/// chat's Threads (threads.md, *A thread on a file's lines says where it
/// is*): the file and its lines, as `lib/src/picker.dart:42-43`, a link
/// that opens the project's Files there, its card focused, as Expand gives
/// a chat's Files the window ([SidePanelNotifier.openFilesAt]); on the
/// phone, the file's screen at its lines. It takes its own click, never
/// its card's ([OwnClick]).
class ThreadOnFile extends ConsumerWidget {
  const ThreadOnFile({
    super.key,
    required this.chat,
    required this.thread,
    required this.lines,
  });

  final ChatId chat;
  final ChatThreadId thread;
  final FilesLines lines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final label = threadLinesLabel(lines);
    return Align(
      alignment: Alignment.centerLeft,
      child: OwnClick(
        // A touch on it is its own on the phone, though it falls in the
        // touch of the title over it.
        child: TouchTarget(
          // The link in it is a screen reader's by itself.
          apart: false,
          child: HeadLink(
            label: 'Open $label in Files',
            onPressed: () => ref
                .read(sidePanelProvider.notifier)
                .openFilesAt(chat, lines, thread),
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: Fonts.code,
                fontSize: FontSizes.xs,
                color: palette.ink2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A file's lines as a thread's card names them: its path from its
/// worktree, its first line and its last, as `lib/src/picker.dart:42-43`,
/// or its one line, as `lib/src/picker.dart:42`.
String threadLinesLabel(FilesLines lines) => lines.first == lines.last
    ? '${lines.path}:${lines.first}'
    : '${lines.path}:${lines.first}-${lines.last}';

/// A card's head (`.tc-h`, [CardHead]): its thread's icon, a check once
/// resolved, its topic, and how many replies and when, a dot before them
/// while one is unread; with [actions], Resolve while it is open and,
/// [inPanel], Open in the panel. Its title [renames] on a click once the
/// card is open, and its icons take theirs, never its card's ([OwnClick]); the
/// click that opens the card only opens it, on its title too (L748).
class _CardHead extends ConsumerWidget {
  const _CardHead({
    required this.chat,
    required this.thread,
    required this.look,
    required this.actions,
    required this.renames,
    this.inPanel = true,
    this.onResolve,
  });

  final ChatId chat;
  final ChatThread thread;
  final ThreadCardLook look;
  final bool actions;
  final bool renames;
  final bool inPanel;
  final VoidCallback? onResolve;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final replies = look == ThreadCardLook.open
        ? ''
        : repliesLabel(thread.replies);
    final before = replies.isEmpty ? '' : '$replies · ';
    final panel = ref.read(sidePanelProvider.notifier);
    final title = ThreadTitle(
      chat: chat,
      thread: thread,
      renames: renames,
      style: TextStyle(
        fontSize: FontSizes.s,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
    );
    return CardHead(
      apart: actions,
      lead: Glyph(
        thread.open ? Glyphs.thread : Glyphs.check,
        size: 13,
        color: palette.ink3,
      ),
      // One on words you selected quotes them in its topic's place (docs.md,
      // *A note on words*), its line in the chat keeping the topic.
      title: renames ? OwnClick(child: title) : title,
      stands: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (thread.unread) ...[
            const UnreadDot(),
            const SizedBox(width: UnreadDot.gap),
          ],
          // An act of yours on it past its wait says it's on its way in its
          // time's place (A425's answer 2).
          if (ref.watch(threadLateProvider(thread.id)))
            Text('${before}On its way', style: small)
          else
            Stamp(
              thread.lastAt ?? thread.openedAt,
              says: (at, now, hours) => '$before${stampLabel(at, now, hours)}',
              style: small,
            ),
        ],
      ),
      actions: [
        if (actions && thread.open)
          ResolveButton(
            onResolve: () {
              unawaited(
                resolveThread(
                  ProviderScope.containerOf(context, listen: false),
                  thread.chat,
                  thread.id,
                ),
              );
              onResolve?.call();
            },
          ),
        if (actions && inPanel)
          IconButtonGhost(
            glyph: Glyphs.panel,
            label: 'Open in the panel',
            onPressed: () => panel.openThread(chat, thread.id, panel: true),
          ),
      ],
    );
  }
}

/// Resolves [chat]'s [thread] as you, as its agent's `ruddr thread resolve`
/// does, an act of yours ([resolving]; A425): it stands resolved in the frame
/// you ask, its card moving to Settled then. It goes under an id made as you
/// ask, the same when it goes again after a drop, which the server takes
/// once (S629; A445). One the server refuses stands again as it was, its
/// card where it stood. Read through [container], as the card that asked
/// moves to Settled meanwhile.
Future<void> resolveThread(
  ProviderContainer container,
  ChatId chat,
  ChatThreadId thread,
) async {
  final sendId = newSendId();
  try {
    await container.read(actsProvider.notifier).act(
      [
        resolving(
          thread,
          at: container.read(clockProvider).now(),
          sendId: sendId,
        ),
      ],
      () => container
          .read(keptSendsProvider)
          .send(ToThreadResolve(chat, thread), sendId: sendId),
    );
  } on Object catch (_) {
    // The thread stays open, its card where it stood.
  }
}

/// Starts a thread in [chat] with your words, [text], with their [images]
/// and [chips], titled [title], from the chat's message [fromItem], by its
/// id, or on the [quoted] words you selected in it, an act of yours
/// ([starting]; A425), [from] the message itself where this window has it:
/// in the frame you send it, its card stands among the chat's threads with
/// your words in it on their way ([threadStartsProvider]), open in the
/// panel as the server's answer opened it, and the server's thread takes
/// its place as it names it, its words what you sent. It goes under an id
/// made as you send it, the same when it goes again after a drop, by which
/// the server starts it once and the thread it tells is known (S629; A445).
/// One the server refuses leaves, the server's thread too where it showed
/// it before its agent's terminal refused your words (S600), the panel
/// back where you wrote it, the new thread's card from the chat's message
/// or the chat's threads over their box, and its refusal goes on, as that
/// box gives your words back and says why; one whose answer is lost stays
/// on its way, and is reported. Read through [container], as the box that
/// sent it can go meanwhile, as you open another chat.
Future<void> startThreadIn(
  ProviderContainer container,
  ChatId chat,
  String text, {
  KeptBox? written,
  String title = '',
  String? fromItem,
  ThreadItem? from,
  QuotedWords? quoted,
  List<YourImage> images = const [],
  List<MessageChip> chips = const [],
}) async {
  final to = ToNewThread(
    chat,
    title: title,
    from: fromItem,
    fromAt: from?.at,
    quoted: quoted,
  );
  return _starts(
    container,
    container
        .read(keptSendsProvider)
        .made(to, from: written, words: text, images: images, chips: chips),
    to,
    chat,
    written: written,
    title: title,
    from: from,
    fromItem: fromItem,
    fromAt: from?.at,
    quoted: quoted,
  );
}

/// The new thread [kept] starts by [to], in [chat], which the last start
/// left on its way, goes on (A517): its card stands among the chat's
/// threads again, the panel left as it is.
Future<void> threadGoesOn(
  ProviderContainer container,
  KeptSend kept,
  SendCall<ChatThread> to,
  ChatId chat, {
  required Object? written,
  String title = '',
  String? fromItem,
  DateTime? fromAt,
  QuotedWords? quoted,
  FilesLines? lines,
}) => _starts(
  container,
  kept,
  to,
  chat,
  written: written,
  title: title,
  fromItem: fromItem,
  fromAt: fromAt,
  quoted: quoted,
  lines: lines,
  waited: true,
);

/// Starts [kept]'s thread in [chat] by [to], as [startThreadIn] says; one
/// that [waited] for the server over a restart opens nothing.
Future<void> _starts(
  ProviderContainer container,
  KeptSend kept,
  SendCall<ChatThread> to,
  ChatId chat, {
  required Object? written,
  required String title,
  ThreadItem? from,
  String? fromItem,
  DateTime? fromAt,
  QuotedWords? quoted,
  FilesLines? lines,
  bool waited = false,
}) async {
  final kind = container
      .read(chatsProvider)
      .value
      ?.where((each) => each.id == chat)
      .firstOrNull
      ?.kind;
  final KeptSend(:sendId, :at, words: text, :images, :chips) = kept;
  final touch = starting(
    chat,
    at: at,
    text: text,
    pictures: images.length,
    title: title,
    known: container.read(chatModelsProvider)[chat]?.threads ?? const [],
    sendId: sendId,
    fromItem: fromItem,
    fromAt: fromAt,
    words: quoted,
    lines: lines,
  );
  final going = touch.key! as ChatThreadId;
  final starts = container.read(threadStartsProvider.notifier);
  final panel = container.read(sidePanelProvider.notifier);
  starts.put(going, [
    ?from,
    YourMessage(
      id: 'going:thread:${going.value}',
      at: at,
      text: kind == null
          ? text
          : writtenFor(text, chips, container.read(agentProvider(kind))),
      sending: Sending(
        behind: false,
        images: images,
        words: text,
        chips: chips,
      ),
    ),
  ]);
  // Wherever it stands, the thread the server names takes its place: in
  // the panel, as it shows the one on its way, and with what it began.
  ChatThreadId? named;
  void name(ChatThreadId thread) {
    if (named != null) return;
    named = thread;
    starts.named(going, thread);
    final shown = container.read(sidePanelProvider).threadsOf;
    final focus = container.read(sidePanelProvider).threadShows;
    if (shown == chat && focus is ThreadFocus && focus.thread == going) {
      panel.openThread(chat, thread, panel: focus.panel);
    }
  }

  if (!waited) panel.openThread(chat, going);
  try {
    await container
        .read(actsProvider.notifier)
        .act(
          [touch],
          () => container
              .read(keptSendsProvider)
              .go(kept, to, from: written, waited: waited),
          // The server's thread stands from its answer until the stream
          // tells it.
          landed: (started) {
            name(started.id);
            return [
              Touch<ChatThread>(
                chatThreadActs,
                started.id,
                adds: started,
                makes: (held) => held,
                shows: (held) => true,
              ),
            ];
          },
          found: (thread) => name(thread! as ChatThreadId),
        );
  } on Refused {
    // Taken back as its agent's terminal refused it, once the server had
    // told it too (S600): it leaves under the name it took as well.
    starts.taken(going);
    if (named case final thread?) starts.taken(thread);
    final focus = container.read(sidePanelProvider).threadShows;
    if (focus is ThreadFocus &&
        (focus.thread == going || focus.thread == named)) {
      if (fromItem == null) {
        panel.listThreads(chat);
      } else {
        panel.replyInThread(chat, fromItem, words: quoted);
      }
    }
    rethrow;
  } catch (error, stack) {
    // Its answer lost, as the connection dropped: it stays on its way,
    // saying so past its wait (A425's answer 2), your words in it.
    reportError(error, stack, 'while starting a thread');
  }
}

/// An open or whole card's thread (`.tc` open and `.tc.focus`), as the
/// one card draws it ([ThreadCardBody]): [head], then its messages, each
/// earlier one a line, a dot before each reply you hadn't read as it showed
/// [whole], in all its room, under them the line of a turn its agent runs in
/// it ([LiveLine]), a band saying who resolved it once resolved, the box
/// while [boxed], and [foot] under it; its replies are read while it [reads]
/// them, once the newest showed to its foot ([_StandsInView]). While they're on
/// their way, its agent's face heads them, and they rise in under it as it
/// leaves ([useThreadFace]).
class _CardBody extends HookConsumerWidget {
  const _CardBody({
    required this.chat,
    required this.thread,
    required this.whole,
    required this.inIt,
    required this.reads,
    required this.boxed,
    required this.head,
    required this.padding,
    this.foot,
  });

  final ChatId chat;
  final ChatThread thread;
  final EdgeInsets padding;
  final bool whole;

  /// Whether you're in it.
  final bool inIt;
  final bool reads;
  final bool boxed;
  final Widget head;
  final Widget? foot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(chatThreadItemsProvider((chat, thread.id)));
    final marks = useUnreadMarks(
      shows: whole,
      unread: unreadRepliesOf(thread, items),
      sinceYours: repliesSinceYours(thread, items),
    );
    final away = useState(false);
    final (:notes, :live, :held, :seesLatest) = useThreadNotes(
      ref,
      chat,
      thread,
      unread: marks,
      away: away.value,
      gap: ThreadCardBody.gap,
    );
    // A card has no middle: its agent's face stands at its top while its
    // messages come, with none of them drawn yet too (design page 57, 3).
    // What stands under them while its agent works comes in under it too,
    // but the line, which isn't history, as in the chat's view.
    final face = useThreadFace(ref, chat, thread.id, [
      ...notes,
      ...live,
    ], middle: false);
    final newest = newReplyOf(thread, items);
    final seen = useState<String?>(null);
    // Its newest reply waits to be seen. One that its title says, and no message
    // of its own, stands in sight with that.
    final waits =
        newest != null &&
        seen.value != newest &&
        (held.contains(newest) || notes.any((note) => _saysIn(note, newest)));
    // It is read once it shows whole with its agent's words up to its
    // latest drawn, and that one was in sight to its foot, never before you
    // could see them, nor while they wait below what you read, nor while
    // you're away or it's off show (A450).
    final sees = seesLatest && !waits;
    final toRead = reads && sees && thread.unread;
    final read = useSeen(listens: toRead) && toRead;
    useReadThread(ref, thread, reads: read, open: reads, drawn: sees);
    final unread = {...unreadRepliesOf(thread, items), ...marks};
    final find = ref.watch(threadsFindProvider(chat)).trim();
    final view = _CardsView.maybeOf(context);
    final last = notes.whereType<ThreadNote>().lastOrNull;
    final headAt = useMemoized(GlobalKey.new);
    return ThreadCardBody(
      padding: padding,
      head: KeyedSubtree(key: headAt, child: head),
      above: face.top,
      over: face.leaving,
      entries: [
        for (final (at, each) in risenIn(notes, face).indexed)
          switch (notes[at]) {
            final ThreadNote note => CardEntry(
              note,
              note: note,
              stands: note.bubble.blocks.any(
                (block) => unread.contains(block.id),
              ),
              // Find leads to it, whose words it holds.
              shown: find.isNotEmpty && findsIn(find, [note.words]),
              around: (drawn) => RisesIn(
                rise: (each as RisesIn).rise,
                child: _StandsInView(
                  reply: reads && waits && _saysIn(note, newest)
                      ? newest
                      : null,
                  onSeen: (reply) => seen.value = reply,
                  onStands: !inIt || view == null || !identical(note, last)
                      ? null
                      : (share, message) => view.latest.stands(
                          thread.id,
                          share,
                          message: message,
                          at: context,
                          head: headAt.currentContext,
                          news: waits,
                        ),
                  child: drawn,
                ),
              ),
            ),
            _ => CardEntry(each),
          },
      ],
      thread: thread.id,
      inIt: inIt,
      fromStart: items.atStart,
      live: risenIn(live, face),
      onAway: (stands) => away.value = stands,
      calls: {...arrivedCalls(items), ...held},
      sends: (box: threadDraft(thread.id), times: items.sends),
      whole: whole,
      band: thread.open
          ? null
          : ResolvedBand(
              key: const ValueKey('resolved'),
              chat: chat,
              thread: thread,
            ),
      box: !boxed
          ? null
          : switch (view?.boxMost) {
              final most? => ConstrainedBox(
                constraints: BoxConstraints(maxHeight: most),
                child: BoxInRoom(
                  child: ThreadBox(chat: chat, thread: thread),
                ),
              ),
              null => ThreadBox(chat: chat, thread: thread),
            },
      foot: foot,
    );
  }
}

/// Whether [note] draws message [id] of a thread's.
bool _saysIn(Widget note, String? id) =>
    note is ThreadNote && note.bubble.blocks.any((block) => block.id == id);

/// [child], a message of a thread's card, as it stands in every view that scrolls
/// it ([InView]): its card's, and the list's its card stands in, which scrolls a
/// card taller than the view (L748). It tells [onSeen] of [reply], the newest in
/// it and new to you, once its foot, the message's own, stands in sight: one that
/// comes opens in from nothing, on its foot, over [Motion.medium], in sight at
/// first wherever it ends, so it's looked for once it stands whole. And it tells
/// [onStands] wherever it goes, the newest message of the card you're in. Null
/// for neither.
class _StandsInView extends StatefulWidget {
  const _StandsInView({
    required this.reply,
    required this.onSeen,
    required this.onStands,
    required this.child,
  });

  final String? reply;
  final ValueChanged<String> onSeen;
  final void Function(ViewShare share, BuildContext message)? onStands;
  final Widget child;

  @override
  State<_StandsInView> createState() => _StandsInViewState();
}

class _StandsInViewState extends State<_StandsInView>
    with SingleTickerProviderStateMixin {
  late final _opens = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isCompleted) setState(() {});
    });

  /// The reply [_opens] last turned for.
  String? _reply;

  void _comes() {
    if (widget.reply == _reply) return;
    _reply = widget.reply;
    if (_reply != null) unawaited(_opens.forward(from: 0));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _opens.duration = Motion.of(context).medium;
    _comes();
  }

  @override
  void didUpdateWidget(_StandsInView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _comes();
  }

  @override
  void dispose() {
    _opens.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reply = _opens.isCompleted ? widget.reply : null;
    final onStands = widget.onStands;
    return InView(
      reads: reply != null || onStands != null,
      everyView: true,
      onRead: (share) {
        onStands?.call(share, context);
        if (reply != null && share.foot) widget.onSeen(reply);
      },
      child: widget.child,
    );
  }
}

/// The newest reply of [thread] among [items] while it's new to you: come since
/// you last read it, as the thread's row says, or while it showed, which that
/// may not say yet; null for none.
String? newReplyOf(ChatThread thread, Thread items) {
  final newest = _sinceYours(thread, items).lastOrNull;
  final read = thread.readAt;
  if (newest == null || read != null && !newest.at.isAfter(read)) return null;
  return thread.unread || items.arrived.contains(newest.id) ? newest.id : null;
}

/// The replies of [thread] you haven't read, among [items], its messages
/// as the window holds them: its agent's words after your last message in it
/// ([repliesSinceYours]) and since you last read it ([ChatThread.readAt]);
/// none once it's read.
List<String> unreadRepliesOf(ChatThread thread, Thread items) {
  if (!thread.unread) return const [];
  final read = thread.readAt;
  return [
    for (final reply in _sinceYours(thread, items))
      if (read == null || reply.at.isAfter(read)) reply.id,
  ];
}

/// Tells the server you read [thread] while what calls it [reads] it, up to
/// its agent's latest message as it's drawn ([ChatThread.agentAt]), and
/// again as another is: one that comes while a read is on its way stays
/// unread till it's drawn too (S830). While you're in it, [open], read or not, a
/// call of its own is seen there, once its agent's latest is [drawn] in sight
/// ([useOpenThread]; A674).
void useReadThread(
  WidgetRef ref,
  ChatThread thread, {
  required bool reads,
  required bool open,
  required bool drawn,
}) {
  useOpenThread(
    ref,
    open ? sideThreadNamed(thread.id.value) : null,
    shown: OnShow.shownIn(useContext()),
    drawn: drawn,
    // Its agent hasn't written since in the chat's own record of it.
    holds: () =>
        ref
            .read(chatModelProvider(thread.chat))
            ?.threads
            .where((each) => each.id == thread.id)
            .every((each) => each.agentAt == thread.agentAt) ??
        true,
  );
  final upTo = thread.agentAt;
  useEffect(() {
    if (reads) {
      unawaited(
        ref
            .read(backendProvider)
            .readThread(thread.id, upTo: upTo)
            .then<void>((_) {}, onError: (_) {}),
      );
    }
    return null;
  }, [thread.id, reads, upTo]);
}

/// The replies of [thread] after your last message in it, among [items],
/// by their ids: what can be new to you there. All of them while you wrote
/// none, but never the message it started from, which you answered.
List<String> repliesSinceYours(ChatThread thread, Thread items) => [
  for (final reply in _sinceYours(thread, items)) reply.id,
];

List<AgentMessage> _sinceYours(ChatThread thread, Thread items) {
  final last = items.items.lastIndexWhere((item) => item is YourMessage);
  return [
    for (final item in items.items.skip(last + 1))
      if (item is AgentMessage && !item.progress && item.id != thread.fromItem)
        item,
  ];
}

/// Who resolved [thread] and when (`.band`): Writing opens it again, as a
/// page's note does.
class ResolvedBand extends StatelessWidget {
  const ResolvedBand({super.key, required this.chat, required this.thread});

  final ChatId chat;
  final ChatThread thread;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ControlDecoration(color: palette.well),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Glyph(Glyphs.check, size: 13, color: palette.ink3),
          ),
          Expanded(
            child: ResolvedBy(
              chat: chat,
              byAgent: thread.resolvedByAgent ?? false,
              at: thread.resolvedAt,
              after: '. Write to reopen it.',
              style: TextStyle(
                fontSize: FontSizes.xs,
                height: 1.4,
                color: palette.ink2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether [items], [thread]'s messages as the window holds them, have its
/// agent's words up to the latest its row records ([ChatThread.agentAt]),
/// which reading it reads to (S94): only then does a card or the whole
/// panel showing it read it, never on its row alone (the app-reviewer's
/// A84 rounds 1 and 2).
bool drawsLatest(ChatThread thread, Thread items) {
  if (!items.loaded) return false;
  final latest = thread.agentAt;
  return latest == null ||
      items.items.any(
        (item) => item is AgentMessage && !item.at.isBefore(latest),
      );
}

/// [titled]'s messages, chat [chat]'s, as its cards and its whole panel
/// draw them: the chat's own in a page note's look ([ThreadNote]), yours
/// as you wrote them, its agent's led by its face, its name and when, and
/// what its turns ran folded as the chat folds a run ([InfoRun]), each
/// known by its first item, as it was first drawn, a run keeping the room
/// over it, [gap], itself ([OwnRoom]). Reads the thread's pages back to its
/// start, the message it started from, which one on words you chose in it
/// shows as those words alone, quoted as its card quotes them as you write
/// it ([QuotedMessage]; docs.md, *A thread on words you chose holds those
/// words alone*; L421). Its first message doesn't show
/// while its words are its title as it stands ([titleOf]), their runs of
/// whitespace one space (threads.md, *A title that holds its first message
/// whole stands alone*; L165): retitled, it opens in under it, and titled
/// by it again, it folds away. A dot leads each reply [unread] names, one
/// you hadn't read as it showed whole ([useUnreadMarks]).
///
/// While its agent works on a turn run in it, what stands under them is
/// [live], as the chat's view draws its own foot (S336; chat.md, *One
/// machine decides it*, 6): the run its agent's lines arrive in, folded
/// into the line, which a click on the line opens or folds back
/// (*Thinking*, 7); the line of what it does now ([LiveLine]); and your
/// messages waiting under it for its next step (*Thinking*, 3). Never among
/// its [notes], so that a card folding them shows its latest reply with the
/// line under it (the coordinator, A227).
///
/// While its view stands [away] from its foot, it draws the thread as it
/// stood when you left the foot, by the chat's rules (threads.md, *One
/// core*): what arrived since waits below, [held], by the ids its items
/// arrived as, and opens in once you're back there. Its line stands as it
/// stood there too, saying what the agent does now, and folds or opens only
/// once you're back (chat.md, *Its next step*, 7). What waits is unseen
/// until it's drawn (the coordinator, A227): it lights To the latest's
/// dot, whatever its kind, and only what's drawn reads the thread,
/// [seesLatest] once it holds its agent's latest words ([drawsLatest]).
({List<Widget> notes, List<Widget> live, Set<String> held, bool seesLatest})
useThreadNotes(
  WidgetRef ref,
  ChatId chat,
  ChatThread titled, {
  Set<String> unread = const {},
  bool away = false,
  double gap = 0,
}) {
  final thread = titled.id;
  final of = (chat, thread);
  final items = ref.watch(chatThreadItemsProvider(of));
  final title = foldedName(titleOf(ref, chat, titled));
  final more = items.loaded && !items.atStart && !items.loadingOlder;
  useEffect(() {
    if (!more) return null;
    // After the frame, as the chat's thread asks from its own: the ask sets
    // the thread's state, which no build may.
    var gone = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (gone) return;
      unawaited(ref.read(chatThreadItemsProvider(of).notifier).loadOlder());
    });
    return () => gone = true;
  }, [more, items.pages]);
  final now = useTime(
    ref.watch(clockProvider),
    (now) => stampLabelsChange([for (final item in items.items) item.at], now),
  );
  // A turn run in this thread draws its line here, under its latest
  // message, as the chat's view draws its own, from the step the server
  // decides, through the same line (S336; chat.md, *One machine decides
  // it*, 6): while its agent works on that turn, nothing underway. Away
  // from the foot, it stands as it stood there, and says what the agent
  // does now: nothing once that turn is over.
  final works = ref.watch(
    drawnOf(
      chat,
      (chat) =>
          chat.atWork && chat.underway == null && chat.step?.thread == thread,
    ),
  );
  final listed = works != null;
  final turn = works ?? false;
  final working = useRef(turn);
  if (!away) working.value = turn;
  final liveClicks = useValueNotifier(0);
  // While you read up, it draws the thread as it stood when you left the
  // foot, as the chat's view does: what arrived since waits below, marked
  // by To the latest's dot, and opens in once you're back there, the view
  // following it (threads.md, *One core*; the coordinator, A227).
  final shownArrivals = useMemoized(() => <String>{}, [chat, thread]);
  if (!away) shownArrivals.addAll(items.arrived);
  // On words you chose, the message it started from stands as those words
  // alone, quoted, never whole (L421).
  final onWords = switch ((titled.words, titled.fromItem)) {
    (final words?, final from?) => (words: words, from: from),
    _ => null,
  };
  // What waits, by the ids its items arrived as, and what's drawn.
  final held = <String>{};
  final drawn = <ThreadItem>[];
  var quoted = false;
  for (final item in items.items) {
    final arrivedAs = items.fromQueue[item.id] ?? item.id;
    if (item.id == onWords?.from) {
      quoted = true;
    } else if (items.arrived.contains(arrivedAs) &&
        !shownArrivals.contains(arrivedAs)) {
      held.add(arrivedAs);
    } else {
      drawn.add(item);
    }
  }
  final entries = entriesOf(
    drawn,
    fromStart: items.atStart,
    working: working.value,
  );
  final shown = !quoted && items.atStart && _isTitle(entries.firstOrNull, title)
      ? entries.skip(1).toList()
      : entries;
  final nowAt = shown.indexWhere((entry) => entry is NowLine);
  // The run over the line, whose lines arrive, lies folded into it, never
  // among the entries a card folds.
  final liveRun = working.value && nowAt > 0 && shown[nowAt - 1] is Run
      ? nowAt - 1
      : -1;
  Widget? note(ThreadEntry entry, {bool live = false}) =>
      switch ((entry, entry.items.firstOrNull)) {
        (final Bubble bubble, final first?) => ThreadNote(
          key: ValueKey(items.fromQueue[first.id] ?? first.id),
          chat: chat,
          thread: thread,
          bubble: bubble,
          face: chat,
          now: now,
          arrivals: items.arrived,
          drawnAs: items.fromQueue,
          unread: bubble.blocks.any((block) => unread.contains(block.id)),
        ),
        (final Run run, final first?) when listed => OwnRoom(
          key: ValueKey(first.id),
          child: InfoRun(
            run: run,
            chat: chat,
            live: live,
            toggle: live ? liveClicks : null,
            gap: gap,
          ),
        ),
        _ => null,
      };
  final above = liveRun >= 0
      ? liveRun
      : nowAt >= 0
      ? nowAt
      : shown.length;
  final notes = [
    if (onWords case (:final words, :final from) when quoted)
      QuotedMessage(
        key: ValueKey(from),
        text: quotedWordsOf(words),
        said: saidIn(chat),
      ),
    for (final entry in shown.take(above)) ?note(entry),
  ];
  final live = [
    if (liveRun >= 0) ?note(shown[liveRun], live: true),
    if (nowAt >= 0 && listed)
      LiveLine(
        key: const ValueKey(LiveLine),
        chat: chat,
        thread: thread,
        // Its turn over or another thread's, as it stands while you read
        // above the foot, it says nothing and stops nothing.
        stepping: turn,
        onTap: liveRun >= 0 ? () => liveClicks.value++ : null,
        onStop: turn
            ? () => ref.read(chatActionsProvider).stopTurn(chat)
            : null,
      ),
    if (nowAt >= 0)
      for (final entry in shown.skip(nowAt + 1)) ?note(entry),
  ];
  return (
    notes: notes,
    live: live,
    held: held,
    seesLatest: drawsLatest(titled, items.copyWith(items: drawn)),
  );
}

/// Whether [entry], a thread's first, is a message of words alone that
/// are [title], folded.
bool _isTitle(ThreadEntry? entry, String title) => switch (entry) {
  Bubble(blocks: [YourMessage(:final text, images: [])]) ||
  Bubble(blocks: [AgentMessage(:final text)]) => foldedName(text) == title,
  _ => false,
};

/// How [thread]'s messages, chat [chat]'s, come in under its agent's face
/// while they're on their way, [notes] as [useThreadNotes] draws them, as
/// a chat's history does ([useHistoryFace]; design page 57): from its
/// newest page asked for, through every page it reads back, to the
/// message it started from, once the wait has held [onItsWayAfter] (L145).
/// Not [middle], as its card, the face stands at its top with none of
/// them drawn too.
HistoryFace useThreadFace(
  WidgetRef ref,
  ChatId chat,
  ChatThreadId thread,
  List<Widget> notes, {
  bool middle = true,
}) {
  final items = ref.watch(chatThreadItemsProvider((chat, thread)));
  return useHistoryFace(
    chat: chat,
    // It reads back until it reaches its start, between its pages too.
    wait: historyWaitOf(items, readsOlder: !items.atStart),
    failed: items.failed,
    again: () =>
        ref.read(chatThreadItemsProvider((chat, thread)).notifier).readAgain(),
    history: [
      for (final note in notes)
        if (note.key case ValueKey<String>(:final value)) value,
    ],
    middle: middle,
  );
}

/// [notes], each as it comes in under [face] ([RisesIn]): hidden while the
/// face stands over it and rising in as it goes, or whole as it was. One
/// that keeps the room over it, a run ([OwnRoom]), keeps it where its
/// column sees it, and rises within it.
List<Widget> risenIn(List<Widget> notes, HistoryFace face) => [
  for (final note in notes)
    if (note case OwnRoom(:final child))
      OwnRoom(
        key: note.key,
        child: RisesIn(rise: _riseOf(note, face), child: child),
      )
    else
      RisesIn(key: note.key, rise: _riseOf(note, face), child: note),
];

/// How [note] rises in under [face]: whole unless it's history on its way.
Animation<double> _riseOf(Widget note, HistoryFace face) =>
    switch (note.key) {
      ValueKey<String>(:final value) => face.risesBy(value),
      _ => null,
    } ??
    kAlwaysCompleteAnimation;

/// The box at [thread]'s card's foot, or its whole panel's (design page
/// 11's `.tfl`, `.tfld`): the one message box (A70), in a card's look, or
/// the chat's given the whole panel; what you write in it goes to the
/// chat's agent tagged with the thread, through the thread's own thread,
/// as the chat's box sends (AGENTS.md, Code, one core), and opens it again
/// once resolved. What you queued in it comes back into it as into the
/// chat's composer: with ↑ while it's empty on the desktop, and on the
/// phone with a long press on the queued reply or a tap on its Queued line,
/// which put you in it ([editQueued]; chat.md, *A queued message comes back
/// into the box*).
class ThreadBox extends ConsumerWidget {
  const ThreadBox({
    super.key,
    required this.chat,
    required this.thread,
    this.look = BoxLook.card,
    this.focus,
  });

  final ChatId chat;
  final ChatThread thread;
  final BoxLook look;
  final FocusNode? focus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = threadDraft(thread.id);
    return MessageBox(
      draft: draft,
      look: look,
      send: BoxSend.whileWritten,
      growsUp: look != BoxLook.card,
      focus: focus,
      // Resolved, it says that writing there opens it again (L732).
      hint: thread.open ? 'Reply in ${thread.topic}…' : 'Write to reopen it',
      onSend: (text, images, chips) => ref
          .read(chatThreadItemsProvider((chat, thread.id)).notifier)
          .send(text, images: images, chips: chips),
      // Up takes back what you queued in it, as the chat's composer's
      // does, and what waits from elsewhere waits on (S934).
      queued: () => ref
          .read(chatThreadItemsProvider((chat, thread.id)))
          .items
          .any((item) => item is YourMessage && item.queued && !item.held),
      pullsFrom: (chat: chat, thread: thread.id),
      // A queued reply taken back on the phone puts you in it.
      typeIn: ref.watch(
        typeInProvider.select((ask) => ask?.thread == thread.id ? ask : null),
      ),
    );
  }
}

/// A new thread's card from chat [chat]'s message [from], by its id, on
/// top of the others (design page 11, *Reply in thread*, lane B;
/// threads.md): its title at its head, the message's first words, which a
/// click selects so that typing replaces them; the message, as yours or
/// its agent's; and its box, ready for your first reply, the cursor in it.
/// It is the one card's body ([ThreadCardBody]; L288): the message scrolls
/// in its thread's own scroll, from its top, between the title and the box,
/// which stay in sight, and the card takes no more than the room it has.
/// Enter sends to the chat's agent tagged with the new thread, which then
/// shows whole in its card; Escape closes it.
///
/// One the server refuses comes back in it, its words, its title and why
/// it didn't go, and it stays among the chat's threads until they go or you
/// clear them (A499): while you're elsewhere among them, it isn't
/// [focused], and a click in it takes you back into it.
///
/// The message is the one the chat's thread holds, or, further back than
/// this window has read, as for a reply begun on another device, the one the
/// server gives by its id ([chatMessageProvider]; A626). Whether it came or
/// not, the thread starts on it.
///
/// On [quoted] words you selected in the message, Start a thread's (docs.md,
/// *A note on words*; design page 73's #chat-c), its head quotes them in
/// the title's place, `On “…”`, cut to a line, those words alone stand
/// quoted under it, whole and in quotation marks ([quotedWordsOf];
/// thread-words/p1 B, design page 86's #card-d), and its box asks for your
/// thread on them: the thread is titled by your first words, as one with
/// no title is.
class ReplyCard extends HookConsumerWidget {
  const ReplyCard({
    super.key,
    required this.chat,
    required this.from,
    this.quoted,
    this.focused = true,
  });

  final ChatId chat;
  final String from;
  final QuotedWords? quoted;

  /// Whether it's the card you're in among the chat's threads.
  final bool focused;

  /// How tall the row of each bar is that stands for its message until it
  /// comes, about a line of it.
  static const _bar = 22.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:held, :read) = ref.watch(
      threadProvider(chat).select(
        (shown) => (
          held: shown.items.where((each) => each.id == from).firstOrNull,
          read: shown.loaded,
        ),
      ),
    );
    // Kept once read, though the thread lets go of it, as it reads its newest
    // page again after a drop.
    final had = useRef<ThreadItem?>(null);
    if (had.value?.id != from) had.value = null;
    had.value = held ?? had.value;
    final asked = had.value == null && read
        ? ref.watch(chatMessageProvider((chat, from)))
        : null;
    final item = had.value ?? asked?.value;
    final words = switch (item) {
      YourMessage(:final text) || AgentMessage(:final text) => text,
      _ => '',
    };
    final draft = replyInThreadDraft(chat, from, quoted);
    final title = useBoxTitle(ref, draft, own: firstWordsOf(words));
    // What it's from goes with what you write in it.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(boxBesideProvider.notifier).put(draft, _replyBeside, {
          'item': from,
          'words': ?quoted?.toJson(),
        });
      });
      return null;
    }, [draft]);
    final titleFocus = useFocusNode();
    final box = useFocusNode();
    final panel = ref.read(sidePanelProvider.notifier);
    // You're in it as it opens, and let go of it as you go elsewhere among
    // the threads, where it stays with what came back to it.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || box.context == null) return;
        if (!focused) {
          box.unfocus();
          titleFocus.unfocus();
        } else if (!titleFocus.hasFocus) {
          box.requestFocus();
        }
      });
      return null;
    }, [from, quoted, focused]);
    useEffect(() {
      if (focused) return null;
      void into() {
        if (box.hasFocus || titleFocus.hasFocus) {
          panel.replyInThread(chat, from, words: quoted);
        }
      }

      box.addListener(into);
      titleFocus.addListener(into);
      return () {
        box.removeListener(into);
        titleFocus.removeListener(into);
      };
    }, [chat, from, quoted, focused]);
    // A click on the title selects its words, so that typing replaces
    // them (the coordinator's p1).
    useEffect(() {
      void selectAll() {
        if (titleFocus.hasFocus) {
          title.selection = TextSelection(
            baseOffset: 0,
            extentOffset: title.text.length,
          );
        }
      }

      titleFocus.addListener(selectAll);
      return () => titleFocus.removeListener(selectAll);
    }, [titleFocus]);
    final now = ref.watch(clockProvider).now();
    // The chat's message, as the thread's own are drawn, or, on words in it,
    // those words alone, quoted under the head (thread-words/p1 B).
    final message = switch (item) {
      _ when quoted != null => QuotedMessage(
        key: ValueKey(from),
        text: quotedWordsOf(quoted!),
        said: saidIn(chat, at: item?.at),
      ),
      final ThreadItem shown
          when shown is YourMessage || shown is AgentMessage =>
        ThreadNote(
          key: ValueKey(from),
          chat: chat,
          thread: null,
          bubble: Bubble([shown]),
          face: chat,
          now: now,
        ),
      _ => null,
    };
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          // With no words it's put away, a title of yours waiting for the
          // next one there, as a note's words do.
          if (!boxHolds(ref, draft)) {
            ref.read(boxBesideProvider.notifier).put(draft, _replyBeside, null);
          }
          panel.showThreads(const ThreadList());
        },
      },
      child: Semantics(
        container: true,
        label: 'A new thread',
        child: CardGround(
          focused: focused,
          child: ThreadCardBody(
            head: switch (quoted) {
              final quoted? => ThreadOnWords(words: quoted),
              null => NewThreadTitle(
                controller: title,
                focus: titleFocus,
                onSubmitted: box.requestFocus,
              ),
            },
            entries: [
              // One asked for stands as bars until it comes.
              if (message != null || asked != null)
                CardEntry(
                  CardComes(
                    key: ValueKey(from),
                    coming: asked?.isLoading ?? false,
                    bars: const StillBars(count: 2, rowHeight: _bar),
                    child: message,
                  ),
                ),
            ],
            opensAtFoot: false,
            box: MessageBox(
              draft: draft,
              look: BoxLook.card,
              send: BoxSend.whileWritten,
              growsUp: false,
              focus: box,
              hint: quoted == null
                  ? 'Start the thread…'
                  : 'Your thread on these words…',
              onSend: (text, images, chips) {
                final topic = quoted == null ? title.text.trim() : '';
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                return sendsBeside(
                  ref,
                  draft,
                  () => startThreadIn(
                    container,
                    chat,
                    text,
                    written: draft,
                    title: topic,
                    fromItem: from,
                    from: item,
                    quoted: quoted,
                    images: images,
                    chips: chips,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// What [thread]'s card is known by among its list's.
Key _threadKey(ChatThreadId thread) => ValueKey('thread:${thread.value}');

/// What [reply]'s new thread's card is known by: the message it's from, and
/// the words in it it's on, so that a new thread on other words of the same
/// message is a card of its own, its box taking the keyboard.
Key _replyKey(ThreadReply reply) => ValueKey(switch (reply) {
  ThreadReply(:final from, words: final quoted?) =>
    'reply:$from:${quoted.start}:${quoted.text}',
  ThreadReply(:final from) => 'reply:$from',
});

/// What a thread on words you selected is called in its title's place
/// (design page 73's #chat-c `.tc-h`; the coordinator's answer on A270):
/// the words quoted, `On “…”`.
String onWordsLabel(QuotedWords words) => 'On “${words.text}”';

/// The words you selected, as a new thread on them quotes them whole under
/// its head (thread-words/p1 B, design page 86's #card-d): `“…”`.
String quotedWordsOf(QuotedWords words) => '“${words.text}”';

/// A new thread's head on words you selected in a chat's message (design
/// page 73's #chat-c `.tc-h`): the thread's icon, then the words quoted
/// ([onWordsLabel]) on one line, cut at its end, as a card's title is.
class ThreadOnWords extends StatelessWidget {
  const ThreadOnWords({super.key, required this.words});

  final QuotedWords words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      spacing: 8,
      children: [
        Glyph(Glyphs.thread, size: 13, color: palette.ink3),
        Expanded(
          child: Text(
            onWordsLabel(words),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.s,
              fontWeight: FontWeight.w500,
              color: palette.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// The words a new thread is on, quoted under its head (design page 73's
/// `.qt`, page 86's `.tc-q`): drawn as a message's are, a size smaller and
/// in the second ink, the accent's bar along their start.
class QuotedMessage extends StatelessWidget {
  const QuotedMessage({super.key, required this.text, required this.said});

  final String text;

  /// The chat it's said in, and when ([MessageText.said]).
  final SaidIn said;

  /// How thick the bar is, and how far its words stand from it.
  static const bar = 2.0;
  static const inset = 10.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: palette.accent, width: bar),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: inset - bar),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            fontSize: FontSizes.s,
            height: 1.5,
            color: palette.ink2,
          ),
          child: MessageText(text, onPage: true, said: said),
        ),
      ),
    );
  }
}

/// A new thread's card's head (`.tc-h` of Reply in thread's card): the
/// thread's icon, then its title's field in its outline, which you can
/// leave empty; Enter goes on through [onSubmitted], as to the box. Files'
/// new note's card has it too (A118).
class NewThreadTitle extends StatelessWidget {
  const NewThreadTitle({
    super.key,
    required this.controller,
    required this.focus,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 26);
    return Row(
      spacing: 8,
      children: [
        Glyph(Glyphs.thread, size: 13, color: palette.ink3),
        Expanded(
          child: Container(
            height: tall,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.control(tall)),
              border: Border.all(color: palette.line2),
            ),
            child: _TitleField(
              controller: controller,
              focus: focus,
              hint: 'Title (optional)',
              style: TextStyle(
                fontSize: FontSizes.s,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
              onSubmitted: onSubmitted,
            ),
          ),
        ),
      ],
    );
  }
}

/// A one-line field for a thread's title, its [hint] small, italic and
/// muted while empty (`.cmp-title.ph`); Enter goes on through
/// [onSubmitted].
class _TitleField extends HookWidget {
  const _TitleField({
    required this.controller,
    required this.focus,
    required this.hint,
    required this.style,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String hint;
  final TextStyle style;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final typed = useListenableSelector(
      controller,
      () => controller.text.isNotEmpty,
    );
    return Material(
      type: MaterialType.transparency,
      child: LabeledField(
        label: typed ? hint : null,
        child: FieldDrag(
          child: TextField(
            textCapitalization: sentenceCapitalization,
            controller: controller,
            focusNode: focus,
            selectionWidthStyle: BoxWidthStyle.tight,
            contextMenuBuilder: fieldMenu,
            maxLines: 1,
            onSubmitted: (_) => onSubmitted(),
            onTapOutside: (_) => focus.unfocus(),
            cursorColor: palette.ink,
            style: style.copyWith(letterSpacing: 0, height: 1.3),
            decoration: InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w400,
                letterSpacing: 0,
                height: 1.3,
                color: palette.ink4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// + in the head of a chat's Threads (navigation.md, *Doors, menus and
/// keys*, rule 3), as Pages' head has its own: an icon
/// button, its tip "New thread", which puts the cursor in the box at the
/// Threads' foot ([NewThreadBox]), as New thread in the chat's menu does.
class NewThreadButton extends ConsumerWidget {
  const NewThreadButton({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButtonGhost(
    glyph: Glyphs.plus,
    label: 'New thread',
    onPressed: () => ref.read(newThreadAskProvider.notifier).ask(chat),
  );
}

/// The box at the Threads panel's foot (design page 11's `.composer.tnew`;
/// threads.md, *A thread starts from a message, or from nothing*): a title
/// row you can leave empty over the one message box (A70); Enter in the
/// title goes to the message, and Enter there starts the thread, titled,
/// or named by your first words, which then shows whole in its card. New
/// thread in the chat's menu, and + in the head of its Threads
/// ([NewThreadButton]), have it take the cursor as it shows
/// ([newThreadAskProvider]; threads.md, *Threads is the chat's third
/// door*; L162), with threads or none; not where it warms out of sight.
class NewThreadBox extends HookConsumerWidget {
  const NewThreadBox({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = newThreadDraft(chat);
    // Its title is part of what you've begun, kept as its words are, and
    // comes from another device, or back as its thread didn't go.
    final title = useBoxTitle(ref, draft);
    final titleFocus = useFocusNode();
    final box = useFocusNode();
    final asked = ref.watch(newThreadAskProvider.select((ask) => ask == chat));
    final warm = WarmScope.of(context) != null;
    useEffect(() {
      if (!asked || warm) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(newThreadAskProvider.notifier).taken(chat);
        box.requestFocus();
      });
      return null;
    }, [asked, warm]);
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 9, 10, 9),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(BoxLook.chat.radius),
        border: Border.all(color: palette.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 7),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.line)),
            ),
            child: _TitleField(
              controller: title,
              focus: titleFocus,
              hint: 'Title (optional)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
              onSubmitted: box.requestFocus,
            ),
          ),
          Flexible(
            child: BoxInRoom(
              child: MessageBox(
                draft: draft,
                look: BoxLook.note,
                ground: palette.page,
                focus: box,
                hint: 'Start a thread…',
                onSend: (text, images, chips) {
                  final topic = title.text.trim();
                  final container = ProviderScope.containerOf(
                    context,
                    listen: false,
                  );
                  return sendsBeside(
                    ref,
                    draft,
                    () => startThreadIn(
                      container,
                      chat,
                      text,
                      written: draft,
                      title: topic,
                      images: images,
                      chips: chips,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ✓ with its tip, which resolves [thread], as on its card (navigation.md,
/// *Doors, menus and keys*, rule 1), or Resolved once it is: at the end of
/// a whole thread's bar, and of the phone's app bar over a thread's own
/// screen (design page 23, The phone), at its buttons' size.
class ThreadResolve extends StatelessWidget {
  const ThreadResolve({super.key, required this.thread});

  final ChatThread thread;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    if (!thread.open) {
      return Text(
        resolvedLabel,
        style: TextStyle(
          fontSize: phone ? FontSizes.s : FontSizes.xs,
          color: palette.ink3,
        ),
      );
    }
    return ResolveButton(
      small: !phone,
      onResolve: () => unawaited(
        resolveThread(
          ProviderScope.containerOf(context, listen: false),
          thread.chat,
          thread.id,
        ),
      ),
    );
  }
}

/// A thread given the whole panel (design page 11, *Given the whole
/// panel*): ‹ Threads, its topic, how many replies and Resolve at its top;
/// where it started, from your message or its agent's, then its messages
/// drawn as its card draws them, following what comes in at its foot
/// (L69), and while they're on their way, coming in under its agent's
/// face, in its middle with none of them drawn yet, else at their top
/// ([useThreadFace]); its box at the foot. ‹ Threads and Escape fold it
/// back into its card. Showing, its replies are read. Without its [bar], as on the
/// phone, whose app bar says its topic and Back folds it.
class ThreadWhole extends HookConsumerWidget {
  const ThreadWhole({
    super.key,
    required this.chat,
    required this.thread,
    this.bar = true,
  });

  final ChatId chat;
  final ChatThread thread;
  final bool bar;

  /// How far apart its messages stand, and the room around them all.
  static const _gap = 10.0;
  static const _padding = EdgeInsets.fromLTRB(16, 14, 16, 12);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final items = ref.watch(chatThreadItemsProvider((chat, thread.id)));
    // A dot before each reply you hadn't read as it showed, as its card
    // marks them (A187).
    final marks = useUnreadMarks(
      shows: true,
      unread: unreadRepliesOf(thread, items),
      sinceYours: repliesSinceYours(thread, items),
    );
    final away = useState(false);
    final (:notes, :live, :held, :seesLatest) = useThreadNotes(
      ref,
      chat,
      thread,
      unread: marks,
      away: away.value,
      gap: _gap,
    );
    final face = useThreadFace(ref, chat, thread.id, [...notes, ...live]);
    // Read once it shows its agent's words up to its latest drawn, never
    // before you could see them, nor while they wait below what you read,
    // nor while you're away or it's off show (A450).
    final toRead = thread.unread && seesLatest;
    final read = useSeen(listens: toRead) && toRead;
    useReadThread(ref, thread, reads: read, open: true, drawn: seesLatest);
    final yours = ref.watch(
      chatThreadItemsProvider((chat, thread.id)).select(
        (shown) => shown.atStart && shown.items.firstOrNull is YourMessage,
      ),
    );
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final from = thread.fromItem == null
        ? null
        : yours
        ? 'From your message'
        : 'From its message';
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            panel.openThread(chat, thread.id),
      },
      child: ColoredBox(
        color: palette.page,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (bar)
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: palette.line)),
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    BackToThreads(
                      onTap: () => panel.collapseOr(
                        () => panel.openThread(chat, thread.id),
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ThreadTitle(
                          chat: chat,
                          thread: thread,
                          style: TextStyle(
                            fontSize: FontSizes.m,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                    if (thread.replies > 0)
                      Text(repliesLabel(thread.replies), style: small),
                    ThreadResolve(thread: thread),
                  ],
                ),
              ),
            // Its box on its foot, as tall as it needs up to all the room,
            // and its thread in what it leaves, as the chat's composer
            // stands under its thread: over a keyboard that leaves little,
            // what you write scrolls inside the box, and why a reply didn't
            // go stays above the keyboard (A228).
            Expanded(
              child: CustomMultiChildLayout(
                delegate: ComposerUnder(),
                children: [
                  LayoutId(
                    id: ComposerPart.above,
                    // With none of its messages drawn yet, its agent's face
                    // stands in its middle while they come, and they rise in
                    // under it as it rises ahead of them; else at their top
                    // while older ones come (design page 57; L324).
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: WaitsFor(
                            wait: face.middle,
                            chat: chat,
                            rises: true,
                            builder: (_) => FollowsFoot(
                              entries: notes.length + live.length,
                              calls: {...arrivedCalls(items), ...held},
                              sends: (
                                box: threadDraft(thread.id),
                                times: items.sends,
                              ),
                              padding: _padding,
                              onAway: (stands) => away.value = stands,
                              // It rests on its newest message as the chat
                              // does, so that what comes at its foot opens
                              // there (motion.md, The thread).
                              child: RestsOnFoot(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (face.top case final top?)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: _gap,
                                        ),
                                        child: top,
                                      ),
                                    KeyList.whole(
                                      newest: true,
                                      child: GlideColumn(
                                        gap: _gap,
                                        still: true,
                                        children: [
                                          if (from != null)
                                            Stamp(
                                              thread.fromAt ?? thread.openedAt,
                                              key: const ValueKey('from'),
                                              says: (at, now, hours) =>
                                                  '$from · '
                                                  '${stampLabel(at, now, hours)}',
                                              style: small,
                                            ),
                                          ...risenIn(notes, face),
                                          ...risenIn(live, face),
                                          if (!thread.open)
                                            ResolvedBand(
                                              key: const ValueKey('resolved'),
                                              chat: chat,
                                              thread: thread,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(child: face.leaving),
                      ],
                    ),
                  ),
                  LayoutId(
                    id: ComposerPart.composer,
                    child: BoxAtFoot(
                      under: 12,
                      // What you answer keeps its last line in sight over
                      // the box, as a chat's does.
                      leaves: BubbleView.lastLineIn(
                        context,
                        under: _padding.bottom,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: ThreadBox(
                          chat: chat,
                          thread: thread,
                          look: BoxLook.chat,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
