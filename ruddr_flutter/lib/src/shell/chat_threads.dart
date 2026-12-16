import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart'
    show InputBorder, InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/files.dart' show FilesLines;
import '../model/quoted_words.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart' show RestsOnFoot;
import '../widgets/follows_foot.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/marked_words.dart';
import '../widgets/selection_lines.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import 'box_lists.dart';
import 'chat_composer.dart' show ComposerPart, ComposerUnder;
import 'composer.dart';
import 'composer_images.dart' show pullBackFrom;
import 'decisions_state.dart';
import 'find_field.dart';
import 'chat_models.dart';
import 'history_wait.dart';
import 'on_its_way.dart';
import 'info_run.dart';
import 'list_groups.dart';
import 'margin.dart';
import 'mentions.dart';
import 'message_text.dart' show MessageText;
import 'open_chat.dart' show typeInProvider;
import 'thread_state.dart';
import 'live_line.dart' show LiveLine;
import 'thread_view.dart' show ThreadNote, pressStopKey;
import 'chat_name.dart' show NameInPlace, foldedName;
import 'warm_chat.dart' show WarmScope;
import 'time.dart';
import '../widgets/unselected.dart';
import 'read_selection.dart';

// The looks a [ThreadCard] takes, the one card's (A187), with it.
export 'margin.dart' show ThreadCardLook;

// A chat's own threads (design page 11, lane B; threads.md; S94): each one
// line in the chat under what started it, and behind the chat's Threads
// door a page's margin of their cards (L57, L113, L116), in every list's
// three groups, its box at the foot starting one; a card's messages drawn
// as a page's notes are, its box the chat's (A70), what comes in it the
// chat's thread in another place (AGENTS.md, Code, one core).

/// Chat [ChatId]'s threads, in the order they were started (S94), as its
/// model holds them (A131), which the store keeps current; none for a chat
/// the store holds no model of.
final chatThreadsProvider = Provider.autoDispose
    .family<List<ChatThread>, ChatId>(
      (ref, chat) => ref.watch(
        chatModelProvider(
          chat,
        ).select((model) => model?.threads ?? const <ChatThread>[]),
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
/// it is open otherwise, and settled once resolved. One [held] still waits
/// once read, its agent's still the last word: the panel keeps a card you
/// read in its place while it shows it ([heldWaitingProvider]).
Standing threadStanding(ChatThread thread, {bool held = false}) => !thread.open
    ? Standing.settled
    : thread.waitsOnYou || (held && thread.yoursIn && thread.lastByAgent)
    ? Standing.waiting
    : Standing.answered;

/// The threads of chat [ChatId] that have waited on you while its Threads
/// shows them, in the side panel or on the phone's screen, until it no
/// longer does (threads.md, *The panel is a page's margin*; L163): a card
/// read as it shows whole keeps its group, and doesn't fold into
/// Answered's line under your eyes; leave the panel or the chat, and it
/// stands under Answered when you come back. The door counts it no more
/// at once.
final heldWaitingProvider =
    NotifierProvider.family<HeldWaiting, Set<ChatThreadId>, ChatId>(
      HeldWaiting.new,
    );

class HeldWaiting extends Notifier<Set<ChatThreadId>> {
  HeldWaiting(this.chat);

  final ChatId chat;

  @override
  Set<ChatThreadId> build() {
    final showing = ref.watch(
      sidePanelProvider.select(
        (panel) => panel.open && panel.threadsShown == chat,
      ),
    );
    if (!showing) return const {};
    Set<ChatThreadId> waitingIn(List<ChatThread> threads) => {
      for (final thread in threads)
        if (threadStanding(thread) == Standing.waiting) thread.id,
    };
    ref.listen(chatThreadsProvider(chat), (_, threads) {
      final waiting = waitingIn(threads);
      if (!state.containsAll(waiting)) state = {...state, ...waiting};
    });
    return waitingIn(ref.read(chatThreadsProvider(chat)));
  }
}

/// How many replies [thread] has, as its line and its card say it.
String repliesLabel(ChatThread thread) =>
    thread.replies == 1 ? '1 reply' : '${thread.replies} replies';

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
/// words*), and its field renames its title all the same.
class ThreadTitle extends ConsumerWidget {
  const ThreadTitle({
    super.key,
    required this.chat,
    required this.thread,
    required this.style,
  });

  final ChatId chat;
  final ChatThread thread;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = titleOf(ref, chat, thread);
    final id = thread.id;
    return NameInPlace(
      name: switch (thread.words) {
        final words? => onWordsLabel(words),
        null => title,
      },
      opening: title,
      style: style,
      onKeep: (typed) =>
          ref.read(keptTitlesProvider(chat).notifier).keep(id, typed),
      asked: ref.watch(threadRenameAskProvider.select((ask) => ask == id)),
      onAskTaken: () => ref.read(threadRenameAskProvider.notifier).taken(id),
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
class ChatThreadLine extends ConsumerWidget {
  const ChatThreadLine({
    super.key,
    required this.line,
    required this.chat,
    required this.now,
    required this.gap,
  });

  final ThreadLine line;
  final Chat chat;
  final DateTime now;
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final thread = ref.watch(chatThreadProvider((chat.id, line.thread)));
    if (thread == null) return const SizedBox(width: double.infinity);
    final from = thread.fromItem;
    final yours = from == null
        ? !thread.byAgent
        : ref.watch(
            threadProvider(chat.id).select(
              (shown) =>
                  shown.items.where((item) => item.id == from).firstOrNull
                      is YourMessage,
            ),
          );
    final selected = ref.watch(
      sidePanelProvider.select(
        (panel) =>
            panel.threadsShown == chat.id &&
            switch (panel.threadShows) {
              ThreadFocus(:final thread) => thread == line.thread,
              _ => false,
            },
      ),
    );
    final pill = LayoutBuilder(
      builder: (context, room) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: room.maxWidth * .78),
        child: _LinePill(
          thread: thread,
          selected: selected,
          now: now,
          onTap: () => ref
              .read(sidePanelProvider.notifier)
              .openThread(chat.id, thread.id),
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
              if (!yours)
                Avatar(
                  seed: chat.avatarSeed,
                  colors: AvatarPalettes.of(chat.palette),
                  size: 16,
                  ring: palette.page,
                ),
              Text(
                yours
                    ? 'You started a thread'
                    : '${chat.memberName ?? 'coordinator'} started a thread',
                style: small,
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
class _LinePill extends HookWidget {
  const _LinePill({
    required this.thread,
    required this.selected,
    required this.now,
    required this.onTap,
  });

  final ChatThread thread;
  final bool selected;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final hovered = useState(false);
    final done = !thread.open;
    final muted = done ? palette.ink4 : palette.ink3;
    final words = Row(
      key: ValueKey(done),
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Glyph(done ? Glyphs.check : Glyphs.thread, size: 14, color: muted),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                if (done) const TextSpan(text: 'Resolved · '),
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
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (thread.unread && !done) ...[
              const UnreadDot(),
              const SizedBox(width: UnreadDot.gap),
            ],
            Text(repliesLabel(thread)),
          ],
        ),
        if (!done && thread.lastAt != null)
          Text(stampLabel(thread.lastAt!, now)),
      ],
    );
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: selected,
        label: done
            ? 'Resolved thread ${thread.topic}, ${repliesLabel(thread)}'
            : 'Thread ${thread.topic}, ${repliesLabel(thread)}',
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: Unselected(
            child: GestureDetector(
              onTap: onTap,
              child: StateFade(
                on: hovered.value || selected,
                builder: (context, ground, child) => Container(
                  height: 28,
                  padding: EdgeInsets.fromLTRB(done ? 4 : 8, 0, 10, 0),
                  decoration: BoxDecoration(
                    color: palette.hoverRaised.withValues(
                      alpha: palette.hoverRaised.a * ground,
                    ),
                    borderRadius: BorderRadius.circular(Radii.control(28)),
                    // Its ring gives way to its ground, as `.tl.sel` has it.
                    border: done
                        ? null
                        : Border.all(
                            color: palette.line.withValues(
                              alpha: palette.line.a * (1 - ground),
                            ),
                          ),
                  ),
                  child: child,
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    height: 1,
                    color: muted,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    // Resolved, it folds to its one line in place; at once
                    // under reduced motion, as an AnimatedSize given no time
                    // lays itself out again as it lays out.
                    child: motion.medium == Duration.zero
                        ? words
                        : AnimatedSize(
                            duration: motion.medium,
                            curve: Motion.curve,
                            alignment: Alignment.centerLeft,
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
              ),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final held = useMemoized(SelectionHeld.new);
    final messages = ReadSelection.quotablesOf(context);
    useEffect(() {
      final message = (chat: chat, item: item, held: held);
      messages?.add(message);
      return () => messages?.remove(message);
    }, [messages, chat, item, held]);
    // What it reads of the panel and of the thread open, its own words and
    // no more, so that nothing else of them builds it again.
    final shows = ref.watch(
      sidePanelProvider.select(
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
      ),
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
    // The words it marked last, which it keeps as the mark fades out.
    final last = useRef<QuotedWords?>(null);
    if (words != null) last.value = words;
    return SelectionLines(
      held: held,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: words == null ? 0 : 1),
        duration: Motion.of(context).short,
        curve: Motion.curve,
        builder: (context, shown, child) => MarkedWords(
          words: last.value,
          ground: palette.accentSoft,
          line: palette.accent,
          shown: shown,
          child: child,
        ),
        child: child,
      ),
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
Object newThreadDraft(ChatId chat) => ('new thread', chat);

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
/// page 11, lane B; threads.md, *The panel is a page's margin*): on the
/// margin's ground, the cards in their two groups under the filter at
/// their head, a thread given the whole panel in their place; and the box
/// that starts one at the foot. A chat with no thread yet has the margin's
/// ground alone over its box, no group's head on it (L159). Find is its
/// first row in the side panel, and on the phone in its screen's app bar
/// ([ThreadsFind]; navigation.md, *Doors, menus and keys*, rule 4), and
/// while it looks, the cards it finds alone, every one, as All shows them.
class ChatThreads extends ConsumerWidget {
  const ChatThreads({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shows = ref.watch(sidePanelProvider.select((p) => p.threadShows));
    final threads = ref.watch(chatThreadsProvider(chat));
    final phone = FormFactor.of(context) == FormFactor.phone;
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
    // Until the chat's model is in, as an archived chat's is read as it
    // opens, its agent's face once it has been on its way a while, and no
    // empty list (loading.md).
    final modeled = ref.watch(
      chatModelProvider(chat).select((model) => model != null),
    );
    final row = ref.watch(drawnChatOf(chat)).chats.firstOrNull;
    return MentionsFor(
      chat: chat,
      child: ReadSelection(
        chat: chat,
        child: ColoredBox(
          color: palette.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!phone)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                  child: ThreadsFind(chat: chat),
                ),
              Expanded(
                child: WaitsFor(
                  wait: modeled
                      ? null
                      : const ViewReading('Reading the threads'),
                  chat: row,
                  builder: (_) => phone
                      ? _PhoneCards(
                          chat: chat,
                          threads: listed,
                          shows: shows,
                          finding: find.isNotEmpty,
                        )
                      : _MarginThreads(
                          chat: chat,
                          threads: listed,
                          shows: shows,
                          finding: find.isNotEmpty,
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: NewThreadBox(chat: chat),
              ),
            ],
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

/// Find, the first row of a chat's Threads in the side panel, and in the
/// phone's app bar over them (navigation.md, *Doors, menus and keys*, rule
/// 4): "Find a thread", which looks among them by their titles and their
/// words as you type, how many it found while it looks, and × or Escape
/// clearing it, as wide as the list, or as the bar leaves it.
class ThreadsFind extends ConsumerWidget {
  const ThreadsFind({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(threadsFindProvider(chat));
    final threads = ref.watch(chatThreadsProvider(chat));
    return FindField(
      hint: 'Find a thread',
      text: find,
      onChanged: ref.read(threadsFindProvider(chat).notifier).look,
      found: find.trim().isEmpty
          ? null
          : _threadsFound(ref, chat, threads, find.trim()).length,
      maxWidth: double.infinity,
    );
  }
}

/// Where the thread you read stood as it opened: its group and its time,
/// by which it keeps its place ([_grouped]).
typedef _ReadPlace = ({ChatThreadId id, Standing standing, DateTime movedAt});

/// The place of [focused], the thread you read among [threads], as it
/// stood when it opened, until it folds: a reply that comes in as you read
/// changes its dot, never its place (patches/c6, rule 11).
_ReadPlace? _useReadPlace(
  List<ChatThread> threads,
  ChatThreadId? focused,
  Set<ChatThreadId> held,
) {
  final place = useRef<_ReadPlace?>(null);
  if (place.value?.id != focused) {
    final thread = focused == null
        ? null
        : threads.where((each) => each.id == focused).firstOrNull;
    place.value = thread == null
        ? null
        : (
            id: thread.id,
            standing: threadStanding(thread, held: held.contains(thread.id)),
            movedAt: thread.movedAt,
          );
  }
  return place.value;
}

/// [threads] by where they stand, those [held] still waiting, the latest
/// moved first in each; the one you read where it stood as it opened
/// ([reading]), while it's open, or resolved, as it was: resolving it or
/// opening it again moves it.
Map<Standing, List<ChatThread>> _grouped(
  List<ChatThread> threads,
  Set<ChatThreadId> held, {
  _ReadPlace? reading,
}) {
  final groups = <Standing, List<ChatThread>>{};
  Standing standingOf(ChatThread thread) {
    final standing = threadStanding(thread, held: held.contains(thread.id));
    if (reading == null || reading.id != thread.id) return standing;
    final settles =
        (standing == Standing.settled) !=
        (reading.standing == Standing.settled);
    return settles ? standing : reading.standing;
  }

  for (final thread in threads) {
    (groups[standingOf(thread)] ??= []).add(thread);
  }
  for (final group in groups.values) {
    _latestFirst(group, reading);
  }
  return groups;
}

/// Sorts [threads] the latest moved first, the one you read at the time
/// it stood at as it opened ([reading]).
List<ChatThread> _latestFirst(List<ChatThread> threads, _ReadPlace? reading) {
  DateTime movedAt(ChatThread thread) =>
      reading != null && reading.id == thread.id
      ? reading.movedAt
      : thread.movedAt;
  return threads..sort((a, b) => movedAt(b).compareTo(movedAt(a)));
}

/// The look of [thread]'s card in its group: Waiting on you stands open,
/// one [held] there too, the others at their line, and the one focused,
/// rested on or given the whole card shows whole (L116).
ThreadCardLook _lookOf(
  ChatThread thread, {
  required bool whole,
  required Set<ChatThreadId> held,
}) => whole
    ? ThreadCardLook.whole
    : threadStanding(thread, held: held.contains(thread.id)) == Standing.waiting
    ? ThreadCardLook.open
    : ThreadCardLook.line;

/// A margin of [threads]' cards (the page margin's, L57, L113, L116; the
/// coordinator's p4), with the page margin's card rules (patches/c6): each
/// group under its head, a card each stacked down from the top, piles at
/// the top and foot when they don't fit, a card you rest on peeking where
/// it stands, around the pointer, by the margin's one rule; under its
/// filter (rule 10), Open, Resolved and All, Open each time it opens: Open
/// shows Waiting on you and Answered, Resolved the resolved threads with
/// no group's head, the latest first, and All the resolved ones among
/// Answered by their time; every thread while Find looks ([finding]), as
/// All does; a new thread's card from a message on top, Reply in
/// thread's.
class _MarginThreads extends HookConsumerWidget {
  const _MarginThreads({
    required this.chat,
    required this.threads,
    required this.shows,
    this.finding = false,
  });

  final ChatId chat;
  final List<ChatThread> threads;
  final ThreadShows shows;
  final bool finding;

  static const _top = 2.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rects = useMemoized(() => ValueNotifier<Map<String, Rect>>({}));
    useEffect(() => rects.dispose, [rects]);
    final filter = useState(ThreadsFilter.open);
    final panel = ref.read(sidePanelProvider.notifier);
    final held = ref.watch(heldWaitingProvider(chat));
    final shown = finding ? ThreadsFilter.all : filter.value;
    final focused = switch (shows) {
      ThreadFocus(:final thread) => thread,
      _ => null,
    };
    final reading = _useReadPlace(threads, focused, held);
    final groups = _grouped(threads, held, reading: reading);
    final (reply, quoted) = switch (shows) {
      ThreadReply(:final from, :final words) => (from, words),
      _ => (null, null),
    };
    String keyOf(ChatThread thread) => 'thread:${thread.id.value}';
    MarginCard cardOf(ChatThread thread) => MarginCard(
      keyOf(thread),
      (resting) => ThreadCard(
        chat: chat,
        thread: thread,
        // The others fold while a new thread is written, as a page's cards
        // do while a note is (design page 73, #chat-c).
        look: reply != null
            ? (resting ? ThreadCardLook.whole : ThreadCardLook.line)
            : _lookOf(
                thread,
                whole: thread.id == focused || resting,
                held: held,
              ),
        focused: thread.id == focused,
        raised: resting && thread.id != focused,
        // Waiting on you stands open with its box, to answer in place.
        restsBoxed:
            reply == null &&
            _lookOf(thread, whole: false, held: held) == ThreadCardLook.open,
      ),
    );
    final cards = [
      // A new thread's card stands under New, over the others (#chat-c).
      if (reply != null) ...[
        MarginCard('group:new', (_) => const _NewHead(), rests: false),
        MarginCard(
          _replyKey(reply, quoted),
          (_) => ReplyCard(chat: chat, from: reply, quoted: quoted),
          rests: false,
        ),
      ],
      for (final (head, group) in _filtered(
        groups,
        shown,
        focused: focused,
        reading: reading,
      )) ...[
        if (head case final standing?)
          MarginCard(
            'group:${standing.name}',
            (_) => ListSection(
              standing.label,
              group.length,
              padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
            ),
            rests: false,
          ),
        for (final thread in group) cardOf(thread),
      ],
    ];
    final whole = switch ((reply, focused)) {
      (final from?, _) => _replyKey(from, quoted),
      (_, final thread?) => 'thread:${thread.value}',
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!finding)
          _FilterHead(filter: filter, threads: threads, focused: focused),
        Expanded(
          child: MarginCards(
            top: _top,
            elementOf: (_) => const Rect.fromLTWH(0, _top, 0, 1),
            levels: _MarginThreads,
            rects: rects,
            cards: cards,
            whole: whole,
            onTapAround: shows is ThreadList
                ? null
                : () => panel.showThreads(const ThreadList()),
            empty: shown == ThreadsFilter.resolved ? const _NoResolved() : null,
          ),
        ),
      ],
    );
  }
}

/// The head of a new thread's card, over it, as a group's (design page
/// 73's #chat-c `.grp`): New, with no count.
class _NewHead extends StatelessWidget {
  const _NewHead({super.key});

  @override
  Widget build(BuildContext context) =>
      const ListSection('New', null, padding: EdgeInsets.fromLTRB(2, 10, 2, 0));
}

/// A chat's Threads' filter at its head (patches/c6, rule 10), in the
/// side panel and on the phone's screen alike: Open, Resolved and All,
/// [filter] the one chosen. The thread [focused] folds as you choose a
/// filter that doesn't show it; one that leaves its filter as it's open,
/// resolved under Open, stays until it folds.
class _FilterHead extends ConsumerWidget {
  const _FilterHead({
    required this.filter,
    required this.threads,
    required this.focused,
  });

  final ValueNotifier<ThreadsFilter> filter;
  final List<ChatThread> threads;
  final ChatThreadId? focused;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ThreadsFilterTabs(
    chosen: filter.value,
    onChosen: (chosen) {
      final open = threads
          .where((thread) => thread.id == focused)
          .firstOrNull
          ?.open;
      if (open != null && !chosen.shows(open: open)) {
        ref.read(sidePanelProvider.notifier).showThreads(const ThreadList());
      }
      filter.value = chosen;
    },
  );
}

/// What a chat's Threads shows under Resolved with no resolved thread.
class _NoResolved extends StatelessWidget {
  const _NoResolved({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
    child: Text(
      'No resolved threads',
      style: TextStyle(
        fontSize: FontSizes.xs,
        height: 1.4,
        color: Palette.of(context).ink3,
      ),
    ),
  );
}

/// The groups of a chat's threads [filter] shows, each with its head, by
/// where it stands ([_grouped]): Waiting on you and Answered for the open
/// ones; the resolved ones alone with no head; or the resolved ones among
/// Answered by their time, the latest moved first. The thread [focused]
/// shows wherever it stands, its filter's or not: one resolved as it's
/// open under Open stays until it folds, and choosing a filter that
/// doesn't show it folds it first.
List<(Standing?, List<ChatThread>)> _filtered(
  Map<Standing, List<ChatThread>> groups,
  ThreadsFilter filter, {
  required ChatThreadId? focused,
  _ReadPlace? reading,
}) {
  final waiting = groups[Standing.waiting] ?? const <ChatThread>[];
  final answered = groups[Standing.answered] ?? const <ChatThread>[];
  final settled = groups[Standing.settled] ?? const <ChatThread>[];
  List<ChatThread> latestFirst(Iterable<ChatThread> threads) =>
      _latestFirst(threads.toList(), reading);
  final parts = switch (filter) {
    ThreadsFilter.open => [
      (Standing.waiting, waiting),
      (
        Standing.answered,
        latestFirst([
          ...answered,
          ...settled.where((thread) => thread.id == focused),
        ]),
      ),
    ],
    ThreadsFilter.resolved => [
      (
        null,
        latestFirst([
          ...settled,
          ...[...waiting, ...answered].where((thread) => thread.id == focused),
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

/// [threads]' cards on the phone's screen (design page 11, *Phone*, lane
/// B): the same cards in their groups, scrolling, Answered at its line
/// until a tap opens it whole in its card; under the margin's filter at
/// its head, Open, Resolved and All, Open each time it opens, every thread
/// while Find looks ([finding]), as the margin's are ([_filtered]; L269).
class _PhoneCards extends HookConsumerWidget {
  const _PhoneCards({
    required this.chat,
    required this.threads,
    required this.shows,
    this.finding = false,
  });

  final ChatId chat;
  final List<ChatThread> threads;
  final ThreadShows shows;
  final bool finding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = useState(ThreadsFilter.open);
    final held = ref.watch(heldWaitingProvider(chat));
    final shown = finding ? ThreadsFilter.all : filter.value;
    final focused = switch (shows) {
      ThreadFocus(:final thread) => thread,
      _ => null,
    };
    final reading = _useReadPlace(threads, focused, held);
    final parts = _filtered(
      _grouped(threads, held, reading: reading),
      shown,
      focused: focused,
      reading: reading,
    );
    final (reply, quoted) = switch (shows) {
      ThreadReply(:final from, :final words) => (from, words),
      _ => (null, null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!finding)
          _FilterHead(filter: filter, threads: threads, focused: focused),
        Expanded(
          child: GlideScrollView(
            padding: const EdgeInsets.fromLTRB(marginSide, 2, marginSide, 10),
            child: GlideColumn(
              gap: marginGap,
              children: [
                if (reply != null) ...[
                  const _NewHead(key: ValueKey('group:new')),
                  ReplyCard(
                    key: ValueKey(_replyKey(reply, quoted)),
                    chat: chat,
                    from: reply,
                    quoted: quoted,
                  ),
                ],
                if (parts.isEmpty &&
                    reply == null &&
                    shown == ThreadsFilter.resolved)
                  const _NoResolved(key: ValueKey('no resolved')),
                for (final (head, group) in parts) ...[
                  if (head case final standing?)
                    ListSection(
                      standing.label,
                      group.length,
                      key: ValueKey(standing),
                      padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
                    ),
                  for (final thread in group)
                    ThreadCard(
                      key: ValueKey(thread.id),
                      chat: chat,
                      thread: thread,
                      // The others fold while a new thread is written.
                      look: reply != null
                          ? ThreadCardLook.line
                          : _lookOf(
                              thread,
                              whole: thread.id == focused,
                              held: held,
                            ),
                      focused: thread.id == focused,
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A thread's card (design page 11's `.tc`): the margin's one card
/// ([MarginThreadCard]; threads.md, *One core*; A187) with a chat's
/// thread's parts. Its head: its topic, how many replies and when, a dot for
/// one you haven't read. Open, its first message and its last, those
/// between folded under N more, and its box; whole, every message, who
/// resolved it once resolved, and its box, its head's Resolve and Open in
/// the panel shown; or its line alone. Its messages are the chat's in a
/// page note's look ([ThreadNote]), a dot before each reply you hadn't read
/// as it showed whole ([useUnreadMarks]), what its turns ran folded as the
/// chat folds a run. A click anywhere on it shows it whole, focused, ringed
/// while you're in it, and on the desktop a click anywhere on it focused
/// folds it, but on its box, a link or an icon ([CardClicks]; patches/c6,
/// rule 5); [raised] alone, as the pointer rests on it, it rises over the
/// others. Showing whole, its replies are read, and a reply that comes in
/// grows it to hold it, the card you rest on or clicked staying where it
/// stands (L310).
///
/// In the chat's Threads, focusing it opens it in the side panel. Elsewhere,
/// as in Files' margin (A118), [onFocus] focuses it and [onUnfocus] lets it
/// go where it is, with no Open in the panel; [under] stands under its head,
/// as the lines it's on, and [foot] under its box, as the chat that answers
/// it. In the chat's Threads, one on a file's lines names them under its
/// head ([ThreadOnFile]). Whole as it peeks, it shows no box until a click opens it
/// (patches/c6, rule 2), but one that stands open with its box,
/// [restsBoxed], as Waiting on you does, keeps it to answer in place.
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
  });

  final ChatId chat;
  final ChatThread thread;
  final ThreadCardLook look;
  final bool focused;
  final bool raised;
  final bool restsBoxed;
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
    void focus() {
      if (focused) return;
      if (onFocus case final onFocus?) return onFocus();
      panel.openThread(chat, thread.id);
    }

    // A click on it focused folds it to the form it rests in, as Escape
    // does, and it stays folded under the pointer (L170).
    void fold() {
      if (!focused) return;
      if (onUnfocus case final onUnfocus?) return onUnfocus();
      panel.showThreads(const ThreadList());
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
      inPanel: inPanel,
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
      label: 'Thread ${thread.topic}',
      look: look,
      focused: focused,
      raised: raised,
      onOpen: focus,
      onFold: fold,
      line: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: headed,
      ),
      body: _CardBody(
        chat: chat,
        thread: thread,
        whole: whole,
        // Whole as it peeks, it shows no box until a click opens it
        // (patches/c6, rule 2), as a page note's field waits (L127), but
        // for one that stands open with it.
        boxed: !whole || focused || restsBoxed,
        head: headed,
        foot: foot,
        onMore: focus,
      ),
    );
  }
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
/// [inPanel], Open in the panel. Its title renames on a click, and its
/// icons take theirs, never its card's ([OwnClick]).
class _CardHead extends ConsumerWidget {
  const _CardHead({
    required this.chat,
    required this.thread,
    required this.look,
    required this.actions,
    this.inPanel = true,
  });

  final ChatId chat;
  final ChatThread thread;
  final ThreadCardLook look;
  final bool actions;
  final bool inPanel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = ref.watch(clockProvider).now();
    final at = thread.lastAt ?? thread.openedAt;
    final count = look == ThreadCardLook.open
        ? stampLabel(at, now)
        : '${repliesLabel(thread)} · ${stampLabel(at, now)}';
    final panel = ref.read(sidePanelProvider.notifier);
    return CardHead(
      apart: actions,
      lead: Glyph(
        thread.open ? Glyphs.thread : Glyphs.check,
        size: 13,
        color: palette.ink3,
      ),
      // One on words you selected quotes them in its topic's place (docs.md,
      // *A note on words*), its line in the chat keeping the topic.
      title: OwnClick(
        opens: true,
        child: ThreadTitle(
          chat: chat,
          thread: thread,
          style: TextStyle(
            fontSize: FontSizes.s,
            fontWeight: FontWeight.w500,
            color: palette.ink,
          ),
        ),
      ),
      stands: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (thread.unread) ...[
            const UnreadDot(),
            const SizedBox(width: UnreadDot.gap),
          ],
          Text(
            count,
            style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
          ),
        ],
      ),
      actions: [
        if (actions && thread.open)
          ResolveButton(
            onResolve: () => unawaited(
              resolveThread(
                ProviderScope.containerOf(context, listen: false),
                thread.id,
              ),
            ),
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

/// Resolves [thread] as you, as its agent's `ruddr thread resolve` does;
/// one the server refuses is let be, the thread standing as it was. Read
/// through [container], as the card that asked moves to Settled meanwhile.
Future<void> resolveThread(
  ProviderContainer container,
  ChatThreadId thread,
) async {
  try {
    await container.read(backendProvider).resolveThread(thread);
  } on Object catch (_) {
    // The thread stays open, its card where it stood.
  }
}

/// An open or whole card's thread (`.tc` open and `.tc.focus`), as the
/// one card draws it ([ThreadCardBody]): [head], then its messages, a dot
/// before each reply you hadn't read as it showed whole, the first and the
/// last with N more between unless [whole], under them the line of a turn
/// its agent runs in it ([LiveLine]), a band saying who resolved it
/// once resolved, the box while [boxed], and [foot] under it. While they're
/// on their way, its agent's face heads them, and they rise in under it as
/// it leaves ([useThreadFace]).
class _CardBody extends HookConsumerWidget {
  const _CardBody({
    required this.chat,
    required this.thread,
    required this.whole,
    required this.boxed,
    required this.head,
    required this.onMore,
    this.foot,
  });

  final ChatId chat;
  final ChatThread thread;
  final bool whole;
  final bool boxed;
  final Widget head;
  final VoidCallback onMore;
  final Widget? foot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(chatThreadItemsProvider((chat, thread.id)));
    final marks = useUnreadMarks(
      shows: whole,
      unread: unreadRepliesOf(thread, items),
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
    // It is read once it shows whole with its agent's words up to its
    // latest drawn, never before you could see them, nor while they wait
    // below what you read.
    final read = whole && seesLatest && thread.unread;
    useEffect(() {
      if (read) {
        unawaited(
          ref
              .read(backendProvider)
              .readThread(thread.id)
              .then<void>((_) {}, onError: (_) {}),
        );
      }
      return null;
    }, [read]);
    return ThreadCardBody(
      head: head,
      above: face.top,
      over: face.leaving,
      entries: risenIn(notes, face),
      live: risenIn(live, face),
      onAway: (stands) => away.value = stands,
      calls: {...arrivedCalls(items), ...held},
      whole: whole,
      onMore: onMore,
      band: thread.open
          ? null
          : ResolvedBand(
              key: const ValueKey('resolved'),
              chat: chat,
              thread: thread,
            ),
      box: boxed ? ThreadBox(chat: chat, thread: thread) : null,
      foot: foot,
    );
  }
}

/// The replies of [thread] you haven't read, among [items], its messages
/// as the window holds them: its agent's words since you last read it
/// ([ChatThread.readAt]), all of them while you never have; none once it's
/// read.
List<String> unreadRepliesOf(ChatThread thread, Thread items) {
  if (!thread.unread) return const [];
  final read = thread.readAt;
  return [
    for (final item in items.items)
      if (item is AgentMessage &&
          !item.progress &&
          (read == null || item.at.isAfter(read)))
        item.id,
  ];
}

/// Who resolved [thread] and when (`.band`): Writing opens it again, as a
/// page's note does.
class ResolvedBand extends ConsumerWidget {
  const ResolvedBand({super.key, required this.chat, required this.thread});

  final ChatId chat;
  final ChatThread thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = ref.watch(clockProvider).now();
    final agent = ref.watch(
      chatsProvider.select(
        (chats) => chats.value
            ?.where((each) => each.id == chat)
            .firstOrNull
            ?.memberName,
      ),
    );
    final who = thread.resolvedByAgent ?? false
        ? agent ?? 'coordinator'
        : 'you';
    final at = thread.resolvedAt;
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
            child: Text(
              at == null
                  ? 'Resolved by $who. Writing opens it again.'
                  : 'Resolved by $who at ${stampLabel(at, now)}. '
                        'Writing opens it again.',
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
  final row = ref.watch(drawnChatOf(chat)).chats.firstOrNull;
  final now = useTime(ref.watch(clockProvider), (now) {
    DateTime? soonest;
    for (final item in items.items) {
      final next = stampLabelChanges(item.at, now);
      if (next != null && (soonest == null || next.isBefore(soonest))) {
        soonest = next;
      }
    }
    return soonest;
  });
  // A turn run in this thread draws its line here, under its latest
  // message, as the chat's view draws its own, from the step the server
  // decides, through the same line (S336; chat.md, *One machine decides
  // it*, 6): while its agent works on that turn, nothing underway. Away
  // from the foot, it stands as it stood there, and says what the agent
  // does now: nothing once that turn is over.
  final step = row?.step;
  final turn =
      row != null &&
      row.atWork &&
      row.underway == null &&
      step != null &&
      step.thread == thread;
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
    atWork: turn,
    latest: items.items,
    step: step,
    sideThread: thread,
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
          face: row,
          now: now,
          arrivals: items.arrived,
          drawnAs: items.fromQueue,
          unread: bubble.blocks.any((block) => unread.contains(block.id)),
        ),
        (final Run run, final first?) when row != null => OwnRoom(
          key: ValueKey(first.id),
          child: InfoRun(
            run: run,
            chat: row,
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
      QuotedMessage(key: ValueKey(from), text: quotedWordsOf(words)),
    for (final entry in shown.take(above)) ?note(entry),
  ];
  final live = [
    if (liveRun >= 0) ?note(shown[liveRun], live: true),
    if (nowAt >= 0 ? shown[nowAt] : null case NowLine(
      :final thinking,
      :final call,
      :final waitsOn,
      :final waitsOnCode,
      :final words,
    ) when row != null)
      LiveLine(
        key: const ValueKey(LiveLine),
        chat: row,
        thinking: thinking,
        call: call,
        waitsOn: waitsOn,
        waitsOnCode: waitsOnCode,
        words: words,
        // Its turn over or another thread's, as it stands while you read
        // above the foot, it says nothing and stops nothing.
        stepping: turn,
        onTap: liveRun >= 0 ? () => liveClicks.value++ : null,
        onStop: turn ? () => unawaited(pressStopKey(ref, chat)) : null,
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
  final row = ref.watch(drawnChatOf(chat)).chats.firstOrNull;
  return useHistoryFace(
    chat: row,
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
    // What comes back to it refused says why under it, as the chat's
    // composer does (A228).
    return SaysWhyNotSent(
      draft: draft,
      box: (notSent) => MessageBox(
        draft: draft,
        look: look,
        send: BoxSend.whileWritten,
        growsUp: look != BoxLook.card,
        focus: focus,
        hint: 'Reply in ${thread.topic}…',
        // Its words reach the agent inside the thread's note: `$`, `#` and
        // @ list, `/` doesn't (shortcuts.md, *Whose lists*).
        lists: listsForChat(ref, chat),
        onSend: (text, images, chips) => ref
            .read(chatThreadItemsProvider((chat, thread.id)).notifier)
            .send(text, images: images, chips: chips),
        onNotSent: notSent,
        // Up takes back what you queued in it, as the chat's composer's
        // does, with the rest of the agent's queue, the chat's messages
        // too: Claude's Up takes them as one.
        queued: () => ref
            .read(chatThreadItemsProvider((chat, thread.id)))
            .items
            .any((item) => item is YourMessage && item.queued && !item.held),
        pull: () => pullBackFrom(ref.read(backendProvider), chat),
        // A queued reply taken back on the phone puts you in it.
        typeIn: ref.watch(
          typeInProvider.select((ask) => ask?.thread == thread.id ? ask : null),
        ),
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
  });

  final ChatId chat;
  final String from;
  final QuotedWords? quoted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(
      threadProvider(chat).select(
        (shown) => shown.items.where((each) => each.id == from).firstOrNull,
      ),
    );
    final words = switch (item) {
      YourMessage(:final text) || AgentMessage(:final text) => text,
      _ => '',
    };
    final title = useTextEditingController(text: firstWordsOf(words));
    final titleFocus = useFocusNode();
    final box = useFocusNode();
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (box.context != null) box.requestFocus();
      });
      return null;
    }, [from, quoted]);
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
    final panel = ref.read(sidePanelProvider.notifier);
    final row = ref.watch(drawnChatOf(chat)).chats.firstOrNull;
    final now = ref.watch(clockProvider).now();
    // The chat's message, as the thread's own are drawn, or, on words in it,
    // those words alone, quoted under the head (thread-words/p1 B).
    final message = switch (item) {
      final ThreadItem _ when quoted != null && words.isNotEmpty =>
        QuotedMessage(key: ValueKey(from), text: quotedWordsOf(quoted!)),
      final ThreadItem shown
          when shown is YourMessage || shown is AgentMessage =>
        ThreadNote(
          key: ValueKey(from),
          chat: chat,
          thread: null,
          bubble: Bubble([shown]),
          face: row,
          now: now,
        ),
      _ => null,
    };
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            panel.showThreads(const ThreadList()),
      },
      child: Semantics(
        container: true,
        label: 'A new thread',
        child: CardGround(
          focused: true,
          child: ThreadCardBody(
            head: switch (quoted) {
              final quoted? => ThreadOnWords(words: quoted),
              null => NewThreadTitle(
                controller: title,
                focus: titleFocus,
                onSubmitted: box.requestFocus,
              ),
            },
            entries: [?message],
            opensAtFoot: false,
            box: MessageBox(
              draft: ('reply in thread', chat, from, quoted),
              look: BoxLook.card,
              send: BoxSend.whileWritten,
              growsUp: false,
              focus: box,
              hint: quoted == null
                  ? 'Start the thread…'
                  : 'Your thread on these words…',
              lists: listsForChat(ref, chat),
              onSend: (text, images, chips) async {
                final topic = quoted == null ? title.text.trim() : '';
                final started = await ref
                    .read(backendProvider)
                    .startThread(
                      chat,
                      text,
                      topic: topic.isEmpty ? null : topic,
                      fromItem: from,
                      images: images,
                      chips: chips,
                      quoted: quoted,
                    );
                panel.openThread(chat, started.id);
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// What a new thread's card is known by: the message it's from, and the
/// words in it it's on, so that a new thread on other words of the same
/// message is a card of its own, its box taking the keyboard.
String _replyKey(String from, QuotedWords? quoted) => switch (quoted) {
  final quoted? => 'reply:$from:${quoted.start}:${quoted.text}',
  null => 'reply:$from',
};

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
  const QuotedMessage({super.key, required this.text});

  final String text;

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
          child: MessageText(text, onPage: true),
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
    return Row(
      spacing: 8,
      children: [
        Glyph(Glyphs.thread, size: 13, color: palette.ink3),
        Expanded(
          child: Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.control(26)),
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
class _TitleField extends StatelessWidget {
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
    return Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: controller,
        focusNode: focus,
        selectionWidthStyle: BoxWidthStyle.tight,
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
    final title = useTextEditingController();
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
    final panel = ref.read(sidePanelProvider.notifier);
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
          MessageBox(
            draft: newThreadDraft(chat),
            look: BoxLook.note,
            ground: palette.page,
            focus: box,
            hint: 'Start a thread…',
            lists: listsForChat(ref, chat),
            onSend: (text, images, chips) async {
              final topic = title.text.trim();
              final started = await ref
                  .read(backendProvider)
                  .startThread(
                    chat,
                    text,
                    topic: topic.isEmpty ? null : topic,
                    images: images,
                    chips: chips,
                  );
              title.clear();
              panel.openThread(chat, started.id);
            },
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
        'Resolved',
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

  /// How far apart its messages stand.
  static const _gap = 10.0;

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
    final row = ref.watch(drawnChatOf(chat)).chats.firstOrNull;
    // Read once it shows its agent's words up to its latest drawn, never
    // before you could see them, nor while they wait below what you read.
    final read = thread.unread && seesLatest;
    useEffect(() {
      if (read) {
        unawaited(
          ref
              .read(backendProvider)
              .readThread(thread.id)
              .then<void>((_) {}, onError: (_) {}),
        );
      }
      return null;
    }, [read]);
    final now = ref.watch(clockProvider).now();
    final yours = ref.watch(
      chatThreadItemsProvider((chat, thread.id)).select(
        (shown) => shown.atStart && shown.items.firstOrNull is YourMessage,
      ),
    );
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final from = thread.fromItem == null
        ? null
        : '${yours ? 'From your message' : 'From its message'} · '
              '${stampLabel(thread.fromAt ?? thread.openedAt, now)}';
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
                    Text(repliesLabel(thread), style: small),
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
                            chat: row,
                            rises: true,
                            builder: (_) => FollowsFoot(
                              entries: notes.length + live.length,
                              calls: {...arrivedCalls(items), ...held},
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                14,
                                16,
                                12,
                              ),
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
                                    GlideColumn(
                                      gap: _gap,
                                      children: [
                                        if (from != null)
                                          Text(
                                            from,
                                            key: const ValueKey('from'),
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
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: ThreadBox(
                        chat: chat,
                        thread: thread,
                        look: BoxLook.chat,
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
