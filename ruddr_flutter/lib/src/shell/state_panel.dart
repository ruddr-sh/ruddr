import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/state.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'message_text.dart';
import 'open_chat.dart';
import 'queue_link.dart';
import 'state_strip.dart';
import 'team.dart';
import 'time.dart';

/// [child], a chat's thread, with the chat's state over its top while it's
/// open (quiet.md, *The state under the header*; the quiet page's
/// `.st-panel`): it slides down from under the strip over the thread, its
/// content on it, and the chat stays where it was, and it slides back up
/// under the strip as it closes (motion.md, *The state and the team strip*),
/// on the strip, Escape, or a tap on the thread. Taller than the thread, it
/// scrolls. Escape and a tap on the thread close the team's strip too
/// (quiet.md, *One under the header at a time*).
class StateOverThread extends HookConsumerWidget {
  const StateOverThread({super.key, required this.chat, required this.child});

  final Chat chat;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openStateProvider) == chat.id;
    // Whether this chat's state or its team's strip shows under its header.
    final under = open || ref.watch(openTeamStripProvider) == chat.id;
    void close() {
      ref.read(openStateProvider.notifier).close();
      ref.read(openTeamStripProvider.notifier).close();
    }

    final state = ref.watch(stateViewProvider(chat.id));
    final shows = open && state != null && !state.isEmpty;
    final duration = Motion.of(context).medium;
    final controller = useAnimationController(
      duration: duration,
      initialValue: shows ? 1 : 0,
    );
    // Reduced motion reaches a fold that starts after it.
    controller.duration = duration;
    final growth = useMemoized(() => Motion.curved(controller), [controller]);
    useEffect(() => growth.dispose, [growth]);
    // Its status, so that it goes once it has folded away.
    final status = useState(controller.status);
    useEffect(() {
      void heard(AnimationStatus now) => status.value = now;
      controller.addStatusListener(heard);
      return () => controller.removeStatusListener(heard);
    }, [controller]);
    useEffect(() {
      shows ? controller.forward() : controller.reverse();
      return null;
    }, [shows]);
    // What it showed last, kept while it folds away.
    final last = useRef<StateView?>(null);
    if (shows) last.value = state;
    final shown = !shows && status.value.isDismissed ? null : last.value;
    useEffect(() {
      if (!under) return null;
      bool escape(KeyEvent event) {
        if (event is! KeyDownEvent ||
            event.logicalKey != LogicalKeyboardKey.escape) {
          return false;
        }
        close();
        return true;
      }

      HardwareKeyboard.instance.addHandler(escape);
      return () => HardwareKeyboard.instance.removeHandler(escape);
    }, [under]);
    return Stack(
      children: [
        Positioned.fill(
          child: Listener(
            onPointerDown: under ? (_) => close() : null,
            child: child,
          ),
        ),
        if (shown != null)
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              // Its foot at the fold's, which brings the state down.
              child: SizeTransition(
                sizeFactor: growth,
                alignment: Alignment.bottomCenter,
                child: StatePanel(chat: chat, state: shown, open: shows),
              ),
            ),
          ),
      ],
    );
  }
}

/// Marks chat [chat]'s state seen up to [newest], the time of the newest
/// version it shows, while it is [showing] it, and again as a newer one
/// shows: nothing is seen on its way out (state.md's answer 6).
void useStateSeen(
  WidgetRef ref,
  ChatId chat, {
  required DateTime? newest,
  required bool showing,
}) {
  final sent = useRef<DateTime?>(null);
  useEffect(() {
    if (!showing || newest == null) return null;
    if (sent.value case final last? when !newest.isAfter(last)) return null;
    sent.value = newest;
    unawaited(_see(ref, chat, newest));
    return null;
  }, [showing, newest]);
}

/// Tells the server you saw chat [chat]'s state up to [at]: a call it
/// doesn't take leaves the mark, and is reported.
Future<void> _see(WidgetRef ref, ChatId chat, DateTime at) async {
  try {
    await ref.read(backendProvider).seeState(chat, at);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while marking a chat's state seen"),
      ),
    );
  }
}

/// The state open: Where things stand and when it was last updated, then
/// each open block, then Done. A dot marks a block changed since you
/// last looked as it opened, until it closes.
class StatePanel extends HookConsumerWidget {
  const StatePanel({
    super.key,
    required this.chat,
    required this.state,
    required this.open,
  });

  final Chat chat;
  final StateView state;

  /// Whether it shows open, rather than on its way out.
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    // When you last looked as it opened, which its dots keep to.
    final mark = useMemoized(() => state.seenAt);
    final updated = state.updatedAt;
    useStateSeen(ref, chat.id, newest: updated, showing: open);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => lineTimeLabelChanges(updated ?? now, now),
    );
    final done = state.done;
    // The members' avatars take one place down the panel, as wide as the
    // block with the most of them needs.
    final most = state.blocks.fold(
      1,
      (most, block) => math.max(most, block.members.length),
    );
    final avatars = _Members.widthOf(most);
    return Container(
      decoration: BoxDecoration(
        color: palette.page,
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: SingleChildScrollView(
        primary: false,
        padding: phone
            ? const EdgeInsets.fromLTRB(4, 2, 4, 10)
            : const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 1,
          children: [
            _Head(updated: updated, now: now),
            GlideColumn(
              gap: 1,
              children: [
                for (final block in state.open)
                  _Block(
                    key: ValueKey(block.id),
                    chat: chat,
                    block: block,
                    changed: block.changedSince(mark),
                    now: now,
                    avatars: avatars,
                  ),
                if (done.isNotEmpty)
                  _Done(
                    key: const ValueKey(_Done),
                    chat: chat,
                    done: done,
                    mark: mark,
                    now: now,
                    avatars: avatars,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks the server to clear chat [chat]'s Done, which its watch then tells
/// gone: a call it doesn't take leaves Done as it was, and is reported.
Future<void> _clearDone(WidgetRef ref, ChatId chat) async {
  try {
    await ref.read(backendProvider).clearDone(chat);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while clearing a chat's Done"),
      ),
    );
  }
}

/// The panel's head (the page's `.st-ph`): Where things stand, and when it
/// was last updated.
class _Head extends StatelessWidget {
  const _Head({required this.updated, required this.now});

  final DateTime? updated;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final updated = this.updated;
    final style = TextStyle(
      fontSize: FontSizes.xs,
      height: 1.3,
      color: palette.ink3,
    );
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(12, 8, 12, 4)
          : const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Row(
        children: [
          Text(
            'WHERE THINGS STAND',
            style: style.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: .08 * FontSizes.xs,
            ),
          ),
          const Spacer(),
          if (updated != null)
            Text('updated ${lineTimeLabel(updated, now)}', style: style),
        ],
      ),
    );
  }
}

/// A block (quiet.md, *A block is its title over a timeline*; the page's
/// `.blk`): a dot while it [changed] since you last looked, its title, how
/// many lines came before the latest, and its members' avatars, each
/// opening that member's chat, the counts and avatars in fixed places down
/// the panel; under it its timeline, folded to its latest line until a tap
/// unfolds it all. Its thread of questions sits under its lines, folded or
/// not, and on the phone only unfolded, where the count names it while
/// folded. Unfolded, an open block ends with the field to ask about it.
class _Block extends HookConsumerWidget {
  const _Block({
    super.key,
    required this.chat,
    required this.block,
    required this.changed,
    required this.now,
    required this.avatars,
    this.done = false,
  });

  final Chat chat;
  final StateBlock block;
  final bool changed;
  final DateTime now;

  /// How wide its avatars' place is.
  final double avatars;

  /// Whether it was dropped, under Done: muted, and with no field.
  final bool done;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final unfolded = useState(false);
    final earlier = block.lines.length - 1;
    final questions = block.questions;
    final count = unfolded.value
        ? ''
        : [
            if (earlier > 0) '$earlier earlier',
            if (phone && questions > 0)
              '$questions question${questions == 1 ? '' : 's'}',
          ].join(' · ');
    final thread = block.thread.isNotEmpty && (!phone || unfolded.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Row(
          title: block.title ?? block.name,
          changed: changed,
          count: count,
          muted: done,
          members: block.members,
          avatars: avatars,
          onTap: () => unfolded.value = !unfolded.value,
        ),
        GlideColumn(
          children: [
            _Timeline(
              key: const ValueKey(_Timeline),
              lines: unfolded.value ? block.lines : [?block.latest],
              now: now,
              muted: done,
            ),
            if (thread)
              _Thread(
                key: const ValueKey(_Thread),
                chat: chat,
                thread: block.thread,
              ),
            if (unfolded.value && !done)
              _Ask(key: const ValueKey(_Ask), chat: chat.id, block: block),
          ],
        ),
      ],
    );
  }
}

/// Done (page 8's P3, settled as B): the work dropped, each whole, however
/// long ago, until Clear all at its right takes it out; a fact or a flag
/// dropped shows nowhere. Folded, it shows
/// the last line of the latest drop, and how many came before; unfolded,
/// each dropped block as a block, the latest drop first, folded to its last
/// line.
class _Done extends HookConsumerWidget {
  const _Done({
    super.key,
    required this.chat,
    required this.done,
    required this.mark,
    required this.now,
    required this.avatars,
  });

  final Chat chat;

  /// The dropped blocks, the latest drop first.
  final List<StateBlock> done;

  /// When you last looked as the panel opened.
  final DateTime? mark;
  final DateTime now;
  final double avatars;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unfolded = useState(false);
    final earlier = done.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Row(
          title: 'Done',
          changed: done.any((block) => block.changedSince(mark)),
          count: !unfolded.value && earlier > 0 ? '$earlier earlier' : '',
          muted: true,
          // The page's `.lk`.
          action: QueueLink(
            label: 'Clear all',
            style: const TextStyle(
              fontSize: FontSizes.s,
              fontWeight: FontWeight.w500,
            ),
            onTap: () => unawaited(_clearDone(ref, chat.id)),
          ),
          members: const [],
          avatars: avatars,
          onTap: () => unfolded.value = !unfolded.value,
        ),
        GlideColumn(
          gap: 1,
          children: [
            if (!unfolded.value)
              // The latest drop's line, which folds away as a newer drop's
              // opens in: two blocks' lines can share a version.
              _Timeline(
                key: ValueKey((_Timeline, done.first.id)),
                lines: [?done.first.latest],
                now: now,
                muted: true,
              )
            else
              for (final block in done)
                _Block(
                  key: ValueKey(block.id),
                  chat: chat,
                  block: block,
                  changed: block.changedSince(mark),
                  now: now,
                  avatars: avatars,
                  done: true,
                ),
          ],
        ),
      ],
    );
  }
}

/// A block's row (the page's `.blk`): its dot, its title, its count and its
/// members' avatars, on the ground of the pointer over it, and a tap folds
/// or unfolds what's under it.
class _Row extends HookWidget {
  const _Row({
    required this.title,
    required this.changed,
    required this.count,
    required this.muted,
    this.action,
    required this.members,
    required this.avatars,
    required this.onTap,
  });

  final String title;

  /// Whether its dot shows.
  final bool changed;

  /// How many lines came before the latest, and questions on the phone; none
  /// unfolded.
  final String count;

  /// Whether it is muted, as under Done.
  final bool muted;

  /// What stands in its members' place, as Done's Clear all; their avatars
  /// without it.
  final Widget? action;

  final List<Member> members;
  final double avatars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    return Semantics(
      button: true,
      child: TouchTarget(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: StateFade(
              on: hovered.value && !phone,
              builder: (context, t, child) => Container(
                constraints: BoxConstraints(minHeight: phone ? 0 : 28),
                padding: phone
                    ? const EdgeInsets.fromLTRB(12, 7, 12, 3)
                    : const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: palette.hover.withValues(alpha: palette.hover.a * t),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: child,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 8,
                    child: ShownFade(
                      shown: changed,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: phone ? 14 : FontSizes.s,
                        fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
                        color: muted ? palette.ink3 : palette.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  AnimatedSwitcher(
                    duration: motion.short,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.reverseCurve,
                    child: Text(
                      count,
                      key: ValueKey(count),
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        color: palette.ink3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  action ?? _Members(members: members, width: avatars),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The members on a block (the page's `.bm`): each one's avatar, moving
/// while it works, which opens its chat, overlapping as the team's do, and
/// opening in or folding away as the block's members change; one whose chat
/// the window doesn't have shows none.
class _Members extends ConsumerWidget {
  const _Members({required this.members, required this.width});

  final List<Member> members;

  /// How wide its place is down the panel.
  final double width;

  /// The avatars' size.
  static const _size = 16.0;

  /// How far each one overlaps the one before (app.css's `.minis`).
  static const _overlap = 4.0;

  /// How wide [count] avatars are, one at least.
  static double widthOf(int count) =>
      _size + (math.max(count, 1) - 1) * (_size - _overlap);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    return SizedBox(
      width: width,
      height: _size,
      child: Align(
        alignment: Alignment.centerLeft,
        child: TeamAvatars(
          members: [
            for (final member in members)
              ?chats.where((chat) => chat.id == member.chat).firstOrNull,
          ],
          ring: Palette.of(context).page,
          dimRest: false,
          onTap: (member) =>
              ref.read(openChatIdProvider.notifier).open(member.id),
        ),
      ),
    );
  }
}

/// A block's timeline (the page's `.hist`): each line, the newest first,
/// with its time on its left and a small dot on the line, the newest's
/// darker. A line that comes opens in at its place, and one that goes folds
/// away.
class _Timeline extends StatelessWidget {
  const _Timeline({
    super.key,
    required this.lines,
    required this.now,
    required this.muted,
  });

  /// The lines it shows, the newest first.
  final List<StateLine> lines;
  final DateTime now;

  /// Whether it is muted, as under Done.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(30, 0, 12, 4)
          : const EdgeInsets.fromLTRB(28, 0, 10, 2),
      child: GlideColumn(
        children: [
          for (final (index, line) in lines.indexed)
            _Line(
              key: ValueKey(line.version),
              line: line,
              now: now,
              newest: index == 0,
              last: index == lines.length - 1,
              muted: muted,
            ),
        ],
      ),
    );
  }
}

/// One line of a timeline: its time, its dot on the line, and its words.
class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.line,
    required this.now,
    required this.newest,
    required this.last,
    required this.muted,
  });

  final StateLine line;
  final DateTime now;

  /// Whether it is the newest, whose dot is darker.
  final bool newest;

  /// Whether it is the last shown, where the line ends at its dot.
  final bool last;

  final bool muted;

  /// The room between the time, the line's place and the words.
  static const _gap = 10.0;

  /// How wide the line's place is.
  static const _rail = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final time = phone ? 40.0 : 44.0;
    return CustomPaint(
      painter: _Rail(
        at: time + _gap,
        last: last,
        line: palette.line2,
        dot: newest ? palette.ink2 : palette.ink4,
        ground: palette.page,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: time,
            child: Text(
              lineTimeLabel(line.at, now),
              textAlign: TextAlign.right,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: FontSizes.xs,
                height: 1.6,
                color: palette.ink3,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: _gap + _rail + _gap),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                line.text,
                style: TextStyle(
                  fontSize: phone ? 13 : FontSizes.s,
                  height: 1.4,
                  color: muted ? palette.ink3 : palette.ink2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A timeline's line down a line's place [at] from its left, to its foot or,
/// on the [last] line, to its dot, and the dot, ringed by the [ground]
/// (the page's `.hist i`).
class _Rail extends CustomPainter {
  const _Rail({
    required this.at,
    required this.last,
    required this.line,
    required this.dot,
    required this.ground,
  });

  final double at;
  final bool last;
  final Color line;
  final Color dot;
  final Color ground;

  /// Where the dot's middle is, down from the line's top.
  static const _dotAt = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(at + 5, 0, 1.5, last ? _dotAt : size.height),
      Paint()..color = line,
    );
    final middle = Offset(at + 5.75, _dotAt);
    canvas
      ..drawCircle(middle, 4.5, Paint()..color = ground)
      ..drawCircle(middle, 2.5, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_Rail old) =>
      old.at != at ||
      old.last != last ||
      old.line != line ||
      old.dot != dot ||
      old.ground != ground;
}

/// A block's thread (quiet.md, *Questions on a block*; the page's `.bnote`):
/// your questions on your own ground, and its agent's answers led by its
/// avatar, under the block's lines, each opening in as it comes.
class _Thread extends StatelessWidget {
  const _Thread({super.key, required this.chat, required this.thread});

  final Chat chat;
  final List<StateEntry> thread;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(102, 0, 12, 8)
          : const EdgeInsets.fromLTRB(104, 0, 10, 8),
      child: GlideColumn(
        gap: 6,
        children: [
          for (final entry in thread)
            _Entry(key: ValueKey(entry.id), chat: chat, entry: entry),
        ],
      ),
    );
  }
}

/// One entry of a block's thread (the page's `.nt`).
class _Entry extends StatelessWidget {
  const _Entry({super.key, required this.chat, required this.entry});

  final Chat chat;
  final StateEntry entry;

  /// The answer's avatar's size, and the room yours leaves for it.
  static const _face = 18.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final yours = entry.kind == StateEntryKind.question;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (yours)
          const SizedBox(width: _face)
        else
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: ChatAvatar(
              chat: chat,
              size: _face,
              dot: false,
              ring: palette.page,
            ),
          ),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: yours ? palette.me : palette.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: FontSizes.s,
                color: yours ? palette.ink : palette.ink2,
              ),
              // As wide as its words are, as your messages' are.
              child: IntrinsicWidth(child: MessageText(entry.text)),
            ),
          ),
        ),
      ],
    );
  }
}

/// The field to ask about an open block (quiet.md, *Questions on a block*):
/// Enter sends your question, which the block's thread gains as the server
/// takes it, and which then leaves the field, while what you wrote as it
/// went stays; one the server refuses, or that doesn't reach it, stays in
/// the field, with why under it.
class _Ask extends HookConsumerWidget {
  const _Ask({super.key, required this.chat, required this.block});

  final ChatId chat;
  final StateBlock block;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final controller = useTextEditingController();
    final sending = useState(false);
    final refusal = useState<String?>(null);
    Future<void> ask() async {
      final sent = controller.text;
      final text = sent.trim();
      if (text.isEmpty || sending.value) return;
      sending.value = true;
      refusal.value = null;
      try {
        await ref.read(backendProvider).askState(chat, block.id, text);
        if (context.mounted) _takeOut(controller, sent);
      } on Refused catch (refused) {
        if (context.mounted) refusal.value = refused.reason;
      } catch (error, stack) {
        // As a decision's words that don't reach the server.
        if (context.mounted) refusal.value = "the server didn't take it";
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription("while asking about a chat's state"),
          ),
        );
      } finally {
        if (context.mounted) sending.value = false;
      }
    }

    final refused = refusal.value;
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(102, 0, 12, 8)
          : const EdgeInsets.fromLTRB(104, 0, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: palette.well,
              borderRadius: BorderRadius.circular(10),
            ),
            // Material's field asks for a Material over it; the well is the
            // field's ground.
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                controller: controller,
                onSubmitted: (_) => unawaited(ask()),
                maxLines: 1,
                cursorColor: palette.ink,
                cursorWidth: 1.5,
                // Material's field starts from its own type, so the window's
                // is set again in full.
                style: TextStyle(
                  fontSize: FontSizes.s,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0,
                  height: Fonts.height,
                  leadingDistribution: TextLeadingDistribution.even,
                  color: palette.ink,
                ),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  floatingLabelBehavior: FloatingLabelBehavior.never,
                  hintText: 'Ask about ${block.name}…',
                  hintStyle: TextStyle(color: palette.ink3),
                  hintFadeDuration: Duration.zero,
                ),
              ),
            ),
          ),
          // Why it didn't go opens in under your words, and folds away as
          // you send again.
          Fold(
            child: refused == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Not sent: $refused',
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        color: palette.ink3,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Takes [sent], the question that went, out of [controller]'s field: the
/// field empties if it still holds just that, keeps what you wrote after it,
/// and keeps whole what you wrote in its place.
void _takeOut(TextEditingController controller, String sent) {
  final text = controller.text;
  if (!text.startsWith(sent)) return;
  final rest = text.substring(sent.length).trimLeft();
  controller.value = TextEditingValue(
    text: rest,
    selection: TextSelection.collapsed(offset: rest.length),
  );
}
