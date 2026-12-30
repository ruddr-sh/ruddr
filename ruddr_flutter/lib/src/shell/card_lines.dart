import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart'
    show ChatNames, chatNumbers, firstLineOf, messageWordsOf;

import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart' show OwnRoom;
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf, spanWidthOf;
import '../widgets/state_fade.dart';
import '../widgets/still_list.dart' show StillOpens;
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/view_swap.dart';
import '../widgets/width_builder.dart';
import 'chat_draws.dart' show drawnOf, useDrawn;
import 'margin.dart' show NoteFace, OwnClick, ThreadCardBody, noteWords;
import 'mentions.dart' show chatNamesProvider;
import 'message_frame.dart';
import 'message_text.dart' show MessageLine, messageLineSpans;
import 'thread_view.dart' show MessageWords, ThreadNote;
import 'time.dart';

// A long thread, at a glance (threads.md; design page 144; thread-lines/p1
// A): in the one card of a thread, a page's note's, GitHub's and a chat's
// alike, each earlier message stands as a line, which a click opens where it
// stands.

/// An entry of a thread's card ([ThreadCardBody]), as its thread draws it.
@immutable
class CardEntry {
  CardEntry(
    this.child, {
    this.note,
    bool? asks,
    bool stands = false,
    this.shown = false,
    this.around,
    this.over,
  }) : asks = asks ?? note?.bubble.yours ?? false,
       stands =
           stands ||
           (note != null &&
               (note.bubble.queued || note.bubble.sending != null));

  /// The same, never as a line, whatever comes after it.
  CardEntry inSight() => CardEntry(
    child,
    note: note,
    asks: asks,
    stands: true,
    shown: shown,
    around: around,
    over: over,
  );

  /// It drawn whole, by a key of its own.
  final Widget child;

  /// The message it is; null for what is none, as a run of commands or a
  /// version, which is a line already.
  final ThreadNote? note;

  /// Whether it's a question of yours: words you wrote, on GitHub too.
  final bool asks;

  /// Whether it never stands as a line: it's new to you, for GitHub, or on
  /// its way.
  final bool stands;

  /// Whether something leads to it, as Find, so that its line stands open.
  final bool shown;

  /// What draws it, whole or its line, in its place among its thread's.
  final Widget Function(Widget drawn)? around;

  /// What heads it and those after it that share it, over the first of them
  /// that shows, as what says that a GitHub thread's are here only.
  final Widget? over;

  Key get key => child.key!;

  /// It, standing in its thread as [around] draws it, headed by [over].
  CardEntry standing({
    required Widget Function(Widget drawn) around,
    required Widget over,
  }) => CardEntry(
    child,
    note: note,
    asks: asks,
    stands: stands,
    shown: shown,
    around: around,
    over: over,
  );

  /// Whether it's a message that answers what you asked before it: anyone's
  /// but yours, and none that an agent says between its steps.
  bool get answers =>
      note != null &&
      !asks &&
      !note!.bubble.blocks.every(
        (block) => block is AgentMessage && block.progress,
      );
}

/// The keys of those of [entries] that are yours ([CardEntry.asks];
/// [ThreadCardBody.said]).
Set<Object> yoursAmong(List<CardEntry> entries) => {
  for (final entry in entries)
    if (entry.asks) entry.key,
};

/// Which of a thread's entries stand as lines, by their places; and the oldest
/// of them, which go into the one row, from which of its entries up to which
/// ([earlierOf]); null for no row.
typedef CardEarlier = ({Set<int> lines, ({int from, int to})? row});

/// How many lines stand before the oldest go into one row, and how far apart
/// they do.
const _mostLines = 4;
const _linesApart = 2.0;

/// Which of [entries] stand as lines (threads.md, *A long thread, at a
/// glance*): each message between the first, which says what the thread is
/// about, and your last question that was answered, with those you asked just
/// before it, which the one answer is to as well; or, where none of yours was
/// answered, its newest answer. But never one that [CardEntry.stands] whole,
/// nor one of [held], those that stood whole as you came into the thread.
///
/// Past four lines, the oldest go into one row, with what stands between them,
/// but only those older than any that stands whole among them, so that nothing
/// is out of its order, and never one alone.
///
/// Its first is its first message, whatever stands over that, as the line that
/// you asked for a draft; there's none yet while the thread's older messages
/// are still to come, not [fromStart].
CardEarlier earlierOf(
  List<CardEntry> entries, {
  required Set<Key> held,
  required bool fromStart,
}) {
  final start = fromStart
      ? entries.indexWhere((entry) => entry.note != null) + 1
      : 0;
  final answered = entries.lastIndexWhere((entry) => entry.answers);
  var from = answered < 0 ? start : answered;
  for (var at = answered - 1; at >= 0; at--) {
    final entry = entries[at];
    if (entry.asks) {
      from = at;
    } else if (entry.note != null && from < answered) {
      break;
    }
  }
  bool whole(CardEntry entry) => entry.stands || held.contains(entry.key);
  final lines = {
    for (var at = start; at < from; at++)
      if (entries[at].note != null && !whole(entries[at])) at,
  };
  var older = from;
  for (var at = from - 1; at >= start; at--) {
    if (whole(entries[at])) older = at;
  }
  final oldest = [
    for (final at in lines)
      if (at < older) at,
  ].take(math.max(0, lines.length - _mostLines)).toList();
  return (
    lines: lines,
    row: oldest.length < 2 ? null : (from: start, to: oldest.last),
  );
}

/// What you opened of a thread's earlier messages: their [lines], by their
/// keys, and the one [row] its oldest are in.
@immutable
class OpenedLines {
  const OpenedLines({this.lines = const {}, this.row = false});

  final Set<Key> lines;
  final bool row;

  @override
  bool operator ==(Object other) =>
      other is OpenedLines && row == other.row && setEquals(lines, other.lines);

  @override
  int get hashCode => Object.hash(row, Object.hashAllUnordered(lines));
}

/// What you opened in each thread, by what the thread is known by: it stays
/// open through any scroll, and as you go to another thread, a file or a chat,
/// until you fold it, while the app runs.
final openedLinesProvider =
    NotifierProvider<OpenedLinesNotifier, Map<Object, OpenedLines>>(
      OpenedLinesNotifier.new,
    );

class OpenedLinesNotifier extends Notifier<Map<Object, OpenedLines>> {
  @override
  Map<Object, OpenedLines> build() => const {};

  /// Opens [line] in [thread], or folds it. The row of its oldest, [inRow],
  /// which stands open for what you opened in it, stays open as you fold that:
  /// its own click alone folds it.
  void turns(
    Object thread,
    Key line, {
    required bool open,
    required Set<Key> inRow,
  }) => _put(
    thread,
    (was) => OpenedLines(
      lines: open ? {...was.lines, line} : was.lines.difference({line}),
      row: was.row || was.lines.any(inRow.contains),
    ),
  );

  /// Opens the row of [thread]'s oldest, [inRow], or folds it, with each of
  /// them that you opened.
  void turnsRow(Object thread, {required bool open, required Set<Key> inRow}) =>
      _put(
        thread,
        (was) => OpenedLines(
          lines: open ? was.lines : was.lines.difference(inRow),
          row: open,
        ),
      );

  /// Opens each of [lines] in [thread], or folds them all, its row standing
  /// open or not by [row].
  void turnsAll(
    Object thread,
    Set<Key> lines, {
    required bool open,
    required bool row,
  }) => _put(
    thread,
    (_) => OpenedLines(lines: open ? lines : const {}, row: row),
  );

  void _put(Object thread, OpenedLines Function(OpenedLines was) makes) =>
      state = {...state, thread: makes(state[thread] ?? const OpenedLines())};
}

/// What stands whole in each thread you're in, by its key: nothing folds there
/// while you are, as when you send your next words. It's kept apart from the
/// card, which the code's scroll builds again as it comes back to it.
final heldWholeProvider = Provider<Map<Object, Set<Key>>>((ref) => {});

/// [entries], those of the thread known as [thread], as its card stands them:
/// each earlier message a line ([earlierOf]), the oldest under one row.
/// The row stands open while one of them does, so that what you opened never
/// goes out of sight with it. While you're [inIt], none that stood whole there
/// folds. One with no [thread], as a new one's first message, stands whole;
/// one not [fromStart] has older messages still to come.
List<Widget> cardLinesOf(
  WidgetRef ref,
  List<CardEntry> entries, {
  required Object? thread,
  required bool inIt,
  required bool fromStart,
}) {
  final opened = ref.watch(
    openedLinesProvider.select((opened) => opened[thread]),
  );
  final holds = ref.watch(heldWholeProvider);
  if (thread == null) return [for (final entry in entries) entry.child];
  if (!inIt) holds.remove(thread);
  final (:lines, :row) = earlierOf(
    entries,
    held: holds[thread] ?? const {},
    fromStart: fromStart,
  );
  if (inIt && fromStart) {
    holds[thread] = {
      ...?holds[thread],
      for (final (at, entry) in entries.indexed)
        if (entry.note != null && !lines.contains(at)) entry.key,
    };
  }
  final turns = ref.read(openedLinesProvider.notifier);
  final all = {for (final at in lines) entries[at].key};
  bool isOpen(CardEntry entry) =>
      entry.shown || (opened?.lines.contains(entry.key) ?? false);
  final inRow = row == null
      ? const <CardEntry>[]
      : entries.sublist(row.from, row.to + 1);
  final rowOpen = (opened?.row ?? false) || inRow.any(isOpen);
  final rowKeys = {for (final entry in inRow) entry.key};
  // A click opens or folds its own, and with Alt them all, the row too, but
  // where you fold them from a line in it, which stays under the pointer.
  void turnLine(Key line, {required bool open}) =>
      HardwareKeyboard.instance.isAltPressed
      ? turns.turnsAll(
          thread,
          all,
          open: !open,
          row: !open || rowKeys.contains(line),
        )
      : turns.turns(thread, line, open: !open, inRow: rowKeys);
  void turnRow() => HardwareKeyboard.instance.isAltPressed
      ? turns.turnsAll(thread, all, open: !rowOpen, row: !rowOpen)
      : turns.turnsRow(thread, open: !rowOpen, inRow: rowKeys);
  Widget? headed;
  Widget drawnOf(int at) {
    final entry = entries[at];
    final around = entry.around ?? (drawn) => drawn;
    final open = isOpen(entry);
    var drawn = around(
      entry.note == null
          ? entry.child
          : ViewSwap(
              rise: 0,
              expand: false,
              child: lines.contains(at)
                  ? EarlierLine(
                      key: const ValueKey(EarlierLine),
                      note: entry.note!,
                      open: open,
                      onTurn: () => turnLine(entry.key, open: open),
                    )
                  : KeyedSubtree(
                      key: const ValueKey(CardEntry),
                      child: entry.child,
                    ),
            ),
    );
    if (entry.over case final over? when !identical(over, headed)) {
      headed = over;
      drawn = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ThreadCardBody.gap,
        children: [over, drawn],
      );
    }
    // A line stands closer under a line, or under the row of the oldest, than
    // a message under another.
    final near =
        lines.contains(at) && (lines.contains(at - 1) || at == row?.from);
    return OwnRoom(
      key: entry.key,
      room: switch (entry.child) {
        OwnRoom(:final room) => room,
        _ when near => _linesApart,
        _ => ThreadCardBody.gap,
      },
      child: drawn,
    );
  }

  return [
    for (var at = 0; at < entries.length; at++) ...[
      if (at == row?.from)
        KeyedSubtree(
          key: const ValueKey(EarlierRow),
          child: EarlierRow(
            notes: [for (final entry in inRow) ?entry.note],
            open: rowOpen,
            onTurn: turnRow,
          ),
        ),
      if (row == null || at < row.from || at > row.to || rowOpen) drawnOf(at),
    ],
  ];
}

/// An earlier message of a thread as a line (design page 144's `.ln`), as the
/// message is drawn: yours its words alone, in your ink, an agent's by its
/// face, someone's on GitHub by theirs; its first words, cut at the line, as a
/// chat's row reads its latest ([MessageLine]), and when, on a ground of its
/// own. A click opens it where it stands, [onTurn]: its first line stays, the
/// rest comes under it, and a click on that line folds it. One whose words
/// all fit the line has nothing to open, and stands as its words do.
class EarlierLine extends HookConsumerWidget {
  const EarlierLine({
    super.key,
    required this.note,
    required this.open,
    required this.onTurn,
  });

  final ThreadNote note;
  final bool open;
  final VoidCallback onTurn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final bubble = note.bubble;
    final yours = bubble.yours;
    final line = note.lineWords;
    final chats = chatNumbers.hasMatch(line)
        ? ref.watch(chatNamesProvider)
        : ChatNames.none;
    final agent = useDrawn(
      ref,
      drawnOf(yours ? null : note.face, (chat) => chat.agentName),
    );
    final style = noteWords.copyWith(
      fontWeight: yours ? FontWeight.w500 : null,
      color: yours ? palette.ink : palette.ink2,
    );
    final face = yours
        ? null
        : switch (note.avatar) {
            final avatar? => SizedBox.square(
              dimension: _LineRow._mark,
              child: avatar,
            ),
            null => NoteFace(chat: note.face),
          };
    final when = stampLabel(bubble.blocks.last.at, note.now, Hours.of(context));
    final spans = useMemoized(
      () => messageLineSpans(
        line,
        palette: palette,
        fontSize: noteWords.fontSize!,
        chats: chats,
      ),
      [line, palette, chats],
    );
    // Whether its first line is all it says.
    final short = useMemoized(
      () =>
          !note.pictured &&
          messageWordsOf(line).trim() == firstLineOf(line).trim(),
      [line, note.pictured],
    );
    return WidthBuilder(
      builder: (context, width) {
        final fits =
            short &&
            spanWidthOf(context, TextSpan(children: spans), style: style) <=
                width - _LineRow.around(context, when: when, marked: !yours);
        final whole = open || fits;
        final says = [
          if (yours) 'You' else note.name ?? agent ?? 'Its agent',
          spans.map((run) => run.text).join(),
          when,
        ].join(', ');
        return MessageFrame(
          text: note.words,
          ring: yours ? BorderRadius.circular(Radii.card) : null,
          actions: note.actions,
          copyGround: palette.page,
          copyAfter: false,
          copies: whole,
          child: Builder(
            builder: (context) {
              final frame = MessageFrame.of(context);
              final tall = _LineRow.tallOf(context);
              // How far down it its first line stands, whole or not.
              final over = (tall - _LineRow.wordsOf(context)) / 2;
              return FramedMessage(
                says: fits ? null : says,
                child: _LineRow(
                  lead: face,
                  when: KeyedSubtree(key: frame?.time, child: Text(when)),
                  open: open,
                  grounded: !open || fits,
                  onTurn: fits ? null : onTurn,
                  says: says,
                  child: DefaultTextStyle.merge(
                    style: style,
                    child: ViewSwap(
                      rise: 0,
                      expand: false,
                      atOnce: true,
                      child: whole
                          ? Padding(
                              key: const ValueKey(MessageWords),
                              padding: EdgeInsets.symmetric(vertical: over),
                              child: KeyedSubtree(
                                key: frame?.marks,
                                child: MessageWords(
                                  chat: note.chat,
                                  blocks: bubble.blocks,
                                  onPage: true,
                                  drawnAs: note.drawnAs,
                                ),
                              ),
                            )
                          : Unselected(
                              key: const ValueKey(MessageLine),
                              child: Container(
                                height: tall,
                                padding: EdgeInsets.only(top: over),
                                alignment: AlignmentDirectional.topStart,
                                child: MessageLine(
                                  line,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  chats: chats,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// The oldest of a thread's earlier messages, [notes], past those that stand
/// as lines (design page 144's `.ln.many`): how many, and when. A click opens
/// it into their lines, which stand under it, and folds them back.
class EarlierRow extends StatelessWidget {
  const EarlierRow({
    super.key,
    required this.notes,
    required this.open,
    required this.onTurn,
  });

  final List<ThreadNote> notes;
  final bool open;
  final VoidCallback onTurn;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    String whenOf(ThreadNote note) =>
        stampLabel(note.bubble.blocks.last.at, note.now, hours);
    final when = {whenOf(notes.first), whenOf(notes.last)}.join(' – ');
    final label = '${notes.length} earlier messages';
    return _LineRow(
      lead: Glyph(Glyphs.moreAcross, size: 14, color: palette.ink3),
      when: Text(when),
      open: open,
      grounded: !open,
      onTurn: onTurn,
      says: '$label, $when',
      child: Unselected(
        child: SizedBox(
          height: _LineRow.tallOf(context),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: noteWords.copyWith(
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How an earlier message's line stands, and the row of the oldest: [lead],
/// its words, [child], and [when], its chevron after them where it opens,
/// turned down once [open]; on its ground while [grounded], which reaches past
/// its thread's words on both sides, darker under the pointer. A click on its
/// first line is its own, [onTurn], never its card's; what stands under that
/// line, once open, is the message's words, as any other's.
class _LineRow extends HookWidget {
  const _LineRow({
    required this.lead,
    required this.when,
    required this.open,
    required this.grounded,
    required this.onTurn,
    required this.says,
    required this.child,
  });

  final Widget? lead;
  final Widget when;
  final bool open;
  final bool grounded;
  final VoidCallback? onTurn;
  final String says;
  final Widget child;

  /// How large what leads it and its chevron stand, how far apart its parts
  /// do, how far its ground reaches past them, and what's left of that at its
  /// end.
  static const _mark = 16.0;
  static const _chevron = 14.0;
  static const _apart = 8.0;
  static const _out = 6.0;
  static const _end = 2.0;
  static const _tall = 30.0;

  /// How tall it stands, and a line of its words.
  static double tallOf(BuildContext context) => TextSize.box(
    context,
    _tall,
    fontSize: noteWords.fontSize!,
    height: noteWords.height!,
  );
  static double wordsOf(BuildContext context) =>
      TextSize.line(context, noteWords.fontSize!, height: noteWords.height!);

  /// How much of its width what stands around its words takes, saying [when],
  /// with a face or none before them, [marked].
  static double around(
    BuildContext context, {
    required String when,
    required bool marked,
  }) =>
      (marked ? _mark + _apart : 0) +
      _apart +
      lineWidthOf(context, when, style: _whenStyle) +
      _apart +
      _chevron +
      _end;

  static const _whenStyle = TextStyle(
    fontSize: FontSizes.xs,
    fontWeight: FontWeight.w400,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final under = useState(false);
    final tall = tallOf(context);
    final onTurn = this.onTurn;
    return StillOpens(
      moves: motion.medium,
      child: Builder(
        builder: (context) {
          final turn = onTurn == null
              ? null
              : () {
                  StillOpens.opens(context);
                  onTurn();
                };
          final row = Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -_out,
                right: -_out,
                top: 0,
                bottom: 0,
                child: StateFade.two(
                  on: grounded,
                  also: grounded && turn != null && under.value,
                  builder: (context, on, over, _) => DecoratedBox(
                    decoration: ControlDecoration(
                      color: palette.ink.withValues(
                        alpha: .07 * on + .04 * over,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: _end),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: _apart,
                  children: [
                    if (lead case final lead?)
                      SizedBox(
                        width: _mark,
                        height: tall,
                        child: Center(child: lead),
                      ),
                    Expanded(child: child),
                    SizedBox(
                      height: tall,
                      child: Center(
                        widthFactor: 1,
                        child: DefaultTextStyle.merge(
                          style: _whenStyle.copyWith(color: palette.ink3),
                          child: when,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: _chevron,
                      height: tall,
                      child: turn == null
                          ? null
                          : Center(
                              child: AnimatedRotation(
                                turns: open ? .25 : 0,
                                duration: motion.short,
                                curve: Motion.curve,
                                child: Glyph(
                                  Glyphs.chevronRight,
                                  size: _chevron,
                                  color: palette.ink3,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              // Over its first line, whose click is its own: it never folds
              // its card, and puts you in one you aren't in.
              if (turn != null)
                Positioned(
                  left: -_out,
                  right: -_out,
                  top: 0,
                  height: tall,
                  child: OwnClick(
                    opens: true,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      opaque: false,
                      hitTestBehavior: HitTestBehavior.translucent,
                      onEnter: (_) => under.value = true,
                      onExit: (_) => under.value = false,
                    ),
                  ),
                ),
            ],
          );
          return TouchTarget(
            active: turn != null && !open,
            // With nothing to open, it's its message's words, which name what
            // a tap marks on the phone ([FramedMessage]).
            apart: turn != null || FormFactor.of(context) != FormFactor.phone,
            child: Semantics(
              button: turn == null ? null : true,
              expanded: turn == null ? null : open,
              label: open ? null : says,
              onTap: turn,
              excludeSemantics: !open && turn != null,
              child: RawGestureDetector(
                behavior: HitTestBehavior.translucent,
                excludeFromSemantics: true,
                gestures: {
                  if (turn != null)
                    _FirstLineTap:
                        GestureRecognizerFactoryWithHandlers<_FirstLineTap>(
                          _FirstLineTap.new,
                          (tap) => tap
                            ..tall = tall
                            ..onTap = turn,
                        ),
                },
                child: row,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A tap on the first line of what it's on, [tall] from its top: what's under
/// that keeps its own, as the words it selects.
class _FirstLineTap extends TapGestureRecognizer {
  double tall = 0;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      event.localPosition.dy < tall && super.isPointerAllowed(event);
}
