import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import 'info_run.dart';
import 'thread_state.dart';
import 'time.dart';

/// The room between two pieces of the thread.
const _gap = 12.0;

/// The thread column's width at most (app.css's `.thread`).
const _column = 760.0;

/// How near the top of what's read the page before it is read.
const _reach = 600.0;

/// An open chat's thread: your bubbles and the agent's, and the information
/// lines between them, in one column with the newest at the foot. Older pages
/// are read as you scroll up to them, and what arrives opens in at the end
/// as the thread glides up (motion.md). What arrives while you read further
/// up waits for you to come back to the end, so nothing moves under you.
class ThreadView extends HookConsumerWidget {
  const ThreadView({super.key, required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thread = ref.watch(threadProvider(chat.id));
    final scroll = useScrollController();
    bool atEnd() =>
        !scroll.hasClients ||
        scroll.position.pixels <= scroll.position.minScrollExtent + .5;

    // What arrived and is shown. Coming back to the end shows the rest.
    final shown = useMemoized(() => <String>{});
    final wasAtEnd = useRef(true);
    final cameBack = useState(0);
    if (atEnd()) shown.addAll(thread.arrived);
    final waiting = thread.arrived.difference(shown);
    final entries = entriesOf([
      for (final item in thread.items)
        if (!waiting.contains(item.id)) item,
    ]);

    // What each piece is known by: the key it was first drawn with, which it
    // keeps as older items join it from a page or newer ones arrive, and with
    // it what it shows, such as an open run.
    final keys = useMemoized(() => <String, String>{});
    String keyOf(ThreadEntry entry) {
      final key =
          entry.items.map((item) => keys[item.id]).nonNulls.firstOrNull ??
          entry.id;
      for (final item in entry.items) {
        keys[item.id] = key;
      }
      return key;
    }

    final keyed = [for (final entry in entries) (keyOf(entry), entry)];

    // The agent's bubbles are stamped with when they came.
    final stamps = [
      for (final entry in entries)
        if (entry case Bubble(yours: false, :final blocks)) blocks.first.at,
    ];
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? next;
      for (final at in stamps) {
        final change = stampLabelChanges(at, now);
        if (change != null && (next == null || change.isBefore(next))) {
          next = change;
        }
      }
      return next;
    });

    // What arrived and has opened in, so it doesn't open again when it is
    // built anew after scrolling far from it.
    final opened = useMemoized(() => <String>{});

    void readOlder() {
      if (!context.mounted || !scroll.hasClients) return;
      final position = scroll.position;
      if (position.maxScrollExtent - position.pixels < _reach) {
        // A page that fails is read again at the next scroll.
        ref.read(threadProvider(chat.id).notifier).loadOlder().ignore();
      }
    }

    useEffect(() {
      void scrolled() {
        readOlder();
        final end = atEnd();
        if (end && !wasAtEnd.value) cameBack.value++;
        wasAtEnd.value = end;
      }

      scroll.addListener(scrolled);
      return () => scroll.removeListener(scrolled);
    }, [scroll]);
    // Until what's read fills the window, or the history ends, read the
    // page before it, even after one that brought nothing new.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) => readOlder());
      return null;
    }, [thread.pages, thread.items.length]);

    final last = keyed.length - 1;
    final places = {
      for (final (index, (key, _)) in keyed.indexed) key: last - index,
    };
    final working = chat.state == AgentState.working;
    return ShaderMask(
      // Older messages fade out above (app.css's `.thread`).
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0x00000000), Color(0xFF000000)],
        stops: [0, math.min(1, 28 / bounds.height)],
      ).createShader(bounds),
      child: CustomScrollView(
        controller: scroll,
        reverse: true,
        slivers: [
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final side = math.max(
                24.0,
                (constraints.crossAxisExtent - _column) / 2,
              );
              return SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 14, side, 12),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, place) {
                      final (key, entry) = keyed[last - place];
                      final arrived =
                          thread.arrived.contains(entry.id) && opened.add(key);
                      return _Entry(
                        key: ValueKey(key),
                        entry: entry,
                        arrived: arrived,
                        first: place == last,
                        live: place == 0 && working,
                        now: now,
                        arrivals: thread.arrived,
                      );
                    },
                    childCount: keyed.length,
                    findChildIndexCallback: (key) =>
                        places[(key as ValueKey<String>).value],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One piece of the thread, which opens in when it [arrived] while the chat
/// was open.
class _Entry extends StatefulWidget {
  const _Entry({
    super.key,
    required this.entry,
    required this.arrived,
    required this.first,
    required this.live,
    required this.now,
    required this.arrivals,
  });

  final ThreadEntry entry;
  final bool arrived;

  /// The items that arrived while the chat was open.
  final Set<String> arrivals;

  /// Whether it is the oldest read, with nothing above it.
  final bool first;

  /// Whether it ends the thread while the agent works.
  final bool live;

  final DateTime now;

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> with SingleTickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    value: widget.arrived ? 0 : 1,
  );
  late final _opening = Motion.curved(_open);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open.duration = Motion.of(context).medium;
    if (_open.isDismissed) _open.forward();
  }

  @override
  void dispose() {
    _opening.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _opening,
      alignment: Alignment.topLeft,
      // Each piece is the column's width (app.css's `.thread > *`).
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.only(top: widget.first ? 0 : _gap),
        child: switch (widget.entry) {
          final Bubble bubble => BubbleView(
            bubble: bubble,
            now: widget.now,
            arrivals: widget.arrivals,
          ),
          final Run run => InfoRun(run: run, live: widget.live),
          CompactionLine(:final item) => InfoLineRow(
            glyph: Glyphs.compact,
            // Why it ran, as the page's line says (shell page, compaction).
            // The idle rule and Pause all, and the context it freed, come
            // with step 2.
            what: switch (item.cause) {
              CompactionCause.you => 'Compacted by you',
              CompactionCause.fullWindow => 'Compacted as the window filled',
              null => 'Compacted',
            },
          ),
        },
      ),
    );
  }
}

/// A message's bubble: yours at the right, the agent's at the left under the
/// time it came (app.css's `.msg`). A block that arrives for it opens in
/// under the others; one from an older page is just there.
class BubbleView extends StatefulWidget {
  const BubbleView({
    super.key,
    required this.bubble,
    required this.now,
    this.arrivals = const {},
  });

  final Bubble bubble;
  final DateTime now;

  /// The items that arrived while the chat was open.
  final Set<String> arrivals;

  @override
  State<BubbleView> createState() => _BubbleViewState();
}

class _BubbleViewState extends State<BubbleView> {
  /// The blocks it has shown, which don't open in again.
  late final _shown = {for (final block in widget.bubble.blocks) block.id};

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final bubble = widget.bubble;
    final yours = bubble.yours;
    const round = Radius.circular(14);
    const tail = Radius.circular(4);
    const text = TextStyle(fontSize: FontSizes.m, height: 1.5);
    final paragraphs = [
      for (final (index, block) in bubble.blocks.indexed)
        _Paragraph(
          key: ValueKey(block.id),
          text: switch (block) {
            YourMessage(:final text) || AgentMessage(:final text) => text,
            _ => '',
          },
          // A blank line between blocks, as between a block's paragraphs.
          gap: index == 0 ? 0 : text.fontSize! * text.height!,
          joins:
              widget.arrivals.contains(block.id) && !_shown.contains(block.id),
        ),
    ];
    _shown.addAll(bubble.blocks.map((block) => block.id));
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: yours
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (!yours) ...[
            // Its role comes with step 2; until then, its time alone.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: LineBox(
                fontSize: FontSizes.xs,
                child: Text(
                  stampLabel(bubble.blocks.first.at, widget.now),
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                ),
              ),
            ),
            const SizedBox(height: 3),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * .78),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: yours ? palette.me : palette.surface,
                borderRadius: BorderRadius.only(
                  topLeft: round,
                  topRight: round,
                  bottomLeft: yours ? round : tail,
                  bottomRight: yours ? tail : round,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: DefaultTextStyle.merge(
                  style: text.copyWith(color: palette.ink),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: paragraphs,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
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
    required this.joins,
  });

  final String text;

  /// The room above it.
  final double gap;

  final bool joins;

  @override
  State<_Paragraph> createState() => _ParagraphState();
}

class _ParagraphState extends State<_Paragraph>
    with SingleTickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    value: widget.joins ? 0 : 1,
  );
  late final _opening = Motion.curved(_open);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open.duration = Motion.of(context).medium;
    if (_open.isDismissed) _open.forward();
  }

  @override
  void dispose() {
    _opening.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _opening,
      // It grows downward at its own width, so the bubble keeps its width.
      builder: (context, paragraph) => ClipRect(
        child: Align(
          alignment: Alignment.topLeft,
          widthFactor: 1,
          heightFactor: _opening.value,
          child: paragraph,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: widget.gap),
        child: Text(widget.text),
      ),
    );
  }
}
