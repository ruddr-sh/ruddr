import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/buttons.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/toggle_switch.dart';
import '../widgets/touch_target.dart';
import '../widgets/view_swap.dart';
import '../widgets/whole_pixels.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'time.dart';
import '../widgets/tip.dart';

// A chat's context and its compaction (SPEC §22; the shell page's
// compaction state): the donut beside Send, its popover, and the words of
// the marker a compaction leaves.

/// [tokens] as the donut and the compaction marker say them: in thousands,
/// rounded down, so that the figure passes 150k only as the context does;
/// under a thousand, as they are.
String tokensLabel(int tokens) =>
    tokens < 1000 ? '$tokens' : '${tokens ~/ 1000}k';

/// How many tokens a subagent used, as its line says it with its time (page
/// 150): `36.6k`, or `1.2M` from a million on.
String usedTokensLabel(int tokens) => switch (tokens) {
  < 1000 => '$tokens',
  < 1000000 => '${(tokens ~/ 100 / 10).toStringAsFixed(1)}k',
  _ => '${(tokens ~/ 100000 / 10).toStringAsFixed(1)}M',
};

/// An agent's context as its team's strip says it after its step (design
/// page 1's `.ctxv`): its tokens as the donut says them, at the row's end in figures that line up; nothing while the
/// server doesn't know it.
class ContextFigure extends StatelessWidget {
  const ContextFigure(this.agentContext, {super.key});

  final AgentContext? agentContext;

  @override
  Widget build(BuildContext context) => switch (agentContext) {
    final held? => Text(
      tokensLabel(held.tokens),
      textAlign: TextAlign.right,
      style: const TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 11.5,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ),
    null => const SizedBox.shrink(),
  };
}

/// Why a compaction with [cause] ran, as its marker says it (compaction.md,
/// Each compactor), a unit's naming its [unit].
String compactionLabel(CompactionCause? cause, {String? unit}) =>
    switch (_causeWords(cause, unit: unit)) {
      final words? => 'Compacted $words',
      null => 'Compacted',
    };

/// What a compaction ran for, as its line's words say it after
/// "Compacted" or "Compaction"; null for a cause unknown.
String? _causeWords(CompactionCause? cause, {String? unit}) => switch (cause) {
  CompactionCause.idle => 'after ${AgentContext.idle.inMinutes} min idle',
  CompactionCause.pause => 'before a pause',
  CompactionCause.you => 'by you',
  CompactionCause.agent => 'by the coordinator',
  CompactionCause.fullWindow => 'as the window filled',
  CompactionCause.unit =>
    unit == null ? 'before its next unit' : 'before $unit',
  CompactionCause.pick => 'to change model',
  CompactionCause.role => 'to change role',
  CompactionCause.resume => 'to resume',
  null => null,
};

/// The longest a coordinator's focus shows in its compaction's line.
const _focusShown = 60;

/// [compaction]'s coordinator's focus as its line quotes it: on one line,
/// cut with `…` past [_focusShown] characters; null for none.
String? compactionFocus(Compaction compaction) {
  final focus = compaction.focus?.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (compaction.cause != CompactionCause.agent ||
      focus == null ||
      focus.isEmpty) {
    return null;
  }
  final cut = focus.length > _focusShown
      ? '${focus.substring(0, _focusShown).trimRight()}…'
      : focus;
  return '“$cut”';
}

/// The context [compaction] freed, as its marker gives it after why it ran:
/// before and after, from before alone when Codex gives no after, and
/// nothing when the transcript tells neither.
String? compactionFigures(Compaction compaction) =>
    switch ((compaction.before, compaction.after)) {
      (final before?, final after?) =>
        '${tokensLabel(before)} → ${tokensLabel(after)}',
      (final before?, null) => 'from ${tokensLabel(before)}',
      _ => null,
    };

/// What [compaction]'s marker says, in one shape whatever its day and cause:
/// when it ran, as a message's time says it, why, its coordinator's focus
/// in quotes, and the context it freed when that is known (chat.md, *Build
/// notes*, Compaction), such as `16:20 · Compacted after 50 min idle ·
/// 212k → 31k` or `16:20 · Compacted by the coordinator · “keep the plan” ·
/// 212k → 31k`. One not seen within its limit says so, with no focus and
/// no figures (compaction-path/p2 A): `16:20 · Compaction for a pick not
/// seen`.
String compactionWords(Compaction compaction, DateTime now, Hours hours) {
  final at = stampLabel(compaction.at, now, hours);
  if (!compaction.seen) {
    final words = _causeWords(compaction.cause, unit: compaction.unit);
    return '$at · ${words == null ? 'Compaction' : 'Compaction $words'} '
        'not seen';
  }
  return [
    at,
    compactionLabel(compaction.cause, unit: compaction.unit),
    ?compactionFocus(compaction),
    ?compactionFigures(compaction),
  ].join(' · ');
}

/// How many minutes [left] is, rounded up.
int _minutesIn(Duration left) {
  const minute = Duration(minutes: 1);
  return (left.inMicroseconds + minute.inMicroseconds - 1) ~/
      minute.inMicroseconds;
}

/// When a countdown to [at] next says another minute after [now], in
/// minutes rounded up as [_minutesIn] gives them.
DateTime _nextMinute(DateTime at, DateTime now) =>
    at.subtract(Duration(minutes: _minutesIn(at.difference(now)) - 1));

/// [chat]'s cache, as its popover says it after Cache: warm, with the
/// minutes left, rounded up; then cold since it went, or cold alone before
/// Claude's first turn has ended.
String cacheLabel(Chat chat, DateTime now, Hours hours) {
  final until = chat.cacheWarmUntil;
  if (until == null) return 'cold';
  if (now.isBefore(until)) {
    return 'warm, ${_minutesIn(until.difference(now))} min left';
  }
  return _coldSince(until, now, hours);
}

/// When [cacheLabel] of [chat] next changes after [now]: at each minute
/// while it is warm, then as the day it went is said again.
DateTime? cacheLabelChanges(Chat chat, DateTime now) {
  final until = chat.cacheWarmUntil;
  if (until == null) return null;
  if (now.isBefore(until)) return _nextMinute(until, now);
  return stampLabelChanges(until, now);
}

/// When the idle rule compacts [chat]'s agent, as its row says the server
/// timed it (SPEC §22), while that is still to come: the app keeps no copy
/// of the rule. Null while it isn't due.
DateTime? _compactsAt(Chat chat, DateTime now) => switch (chat.compactsAt) {
  final at? when now.isBefore(at) => at,
  _ => null,
};

/// What the idle rule's switch tells on hover (the compaction state, note
/// 3): the rule, and while it's on, whether it is due, with its countdown,
/// in minutes rounded up, once the server timed it. Past its time with no
/// compaction, the rule's was dropped until the next idle stretch (SPEC
/// §22), so it isn't due.
String ruleTip(Chat chat, DateTime now) {
  final rule =
      'Compacts after ${AgentContext.idle.inMinutes} minutes idle, once the '
      'context is over ${tokensLabel(AgentContext.rule)} tokens.';
  if (!chat.autoCompact) return rule;
  final at = _compactsAt(chat, now);
  if (at == null) return rule;
  final left = _minutesIn(at.difference(now));
  return '$rule Compacts in ${countLabel(left, 'minute')}.';
}

/// When [ruleTip] of [chat] next changes after [now]: at each minute of its
/// countdown, and at its end.
DateTime? ruleTipChanges(Chat chat, DateTime now) =>
    switch (_compactsAt(chat, now)) {
      final at? => _nextMinute(at, now),
      null => null,
    };

/// When a cache warm [until] went cold, as of [now]: at its time that day,
/// then yesterday, then its date.
String _coldSince(DateTime until, DateTime now, Hours hours) {
  final when = stampLabel(until, now, hours);
  return 'cold since ${when == 'Yesterday' ? 'yesterday' : when}';
}

/// What [chat]'s donut and its card say of a compaction of its agent
/// (A519): that it compacts, or, asked while its turn runs, when it will;
/// null with none.
String? compactingLabel(Chat chat) => switch (chat) {
  Chat(compactingSince: _?) ||
  Chat(underway: Underway.compacting) => 'Compacting',
  Chat(compactAsked: true) => 'Compacts at its next rest',
  _ => null,
};

/// The context donut beside Send (app.css's `.ctxd`): [agentContext] in
/// figures, then a ring that fills as it does against its window, with a
/// tick at the idle rule's 150k (the compaction state, note 1); without a
/// window, the figures alone (SPEC §22). From your Compact now, and while
/// its agent compacts, the compaction's glyph stands in the ring's place,
/// its tip saying so ([compactingLabel]; A519). It opens
/// [chat]'s context over it, or as the phone's sheet on the phone.
class ContextDonut extends ConsumerWidget {
  const ContextDonut({
    super.key,
    required this.chat,
    required this.agentContext,
  });

  final ChatId chat;
  final AgentContext agentContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compacting = ref.watch(
      chatsProvider.select(
        (chats) =>
            switch (chats.value?.where((each) => each.id == chat).firstOrNull) {
              final row? => compactingLabel(row),
              null => null,
            },
      ),
    );
    return Popover(
      over: true,
      anchor: (_, toggle) => _DonutButton(
        agentContext: agentContext,
        compacting: compacting,
        onTap: toggle,
      ),
      panel: (_, close) => ContextPanel(chat: chat, onCompact: close),
    );
  }
}

/// The donut's control: its figure and its ring, on no ground until
/// hovered.
class _DonutButton extends HookWidget {
  const _DonutButton({
    required this.agentContext,
    required this.compacting,
    required this.onTap,
  });

  final AgentContext agentContext;

  /// What its tip says while a compaction is asked or goes on
  /// ([compactingLabel]), its glyph in the ring's place; null for none.
  final String? compacting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final figure = tokensLabel(agentContext.tokens);
    final window = agentContext.window;
    final compacting = this.compacting;
    // The same as its tip comes and goes around it, so that the glyph and
    // the ring take each other's place.
    final kept = useMemoized(GlobalKey.new);
    final content = Row(
      key: kept,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          figure,
          style: TextStyle(
            fontFamily: Fonts.mono,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: palette.ink3,
          ),
        ),
        // The ring needs the window: without one, the count
        // alone.
        if (window != null || compacting != null) ...[
          const SizedBox(width: 6),
          SwapInPlace(
            child: compacting != null
                ? Glyph(
                    Glyphs.compact,
                    key: const ValueKey(#compacting),
                    size: Donut.size,
                    color: palette.ink3,
                  )
                : Donut(key: const ValueKey(#ring), agentContext: agentContext),
          ),
        ],
      ],
    );
    return TouchTarget(
      child: Semantics(
        button: true,
        label: 'Context',
        value: [
          window == null ? figure : '$figure of ${tokensLabel(window)}',
          ?compacting,
        ].join(', '),
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            onTap: onTap,
            child: StateFade(
              on: hovered.value,
              builder: (context, t, content) => Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: palette.hoverRaised.withValues(
                    alpha: palette.hoverRaised.a * t,
                  ),
                  borderRadius: BorderRadius.circular(Radii.control(24)),
                ),
                child: content,
              ),
              child: switch (compacting) {
                final words? => Tip(
                  tip: words,
                  onPhone: true,
                  excludeFromSemantics: true,
                  child: content,
                ),
                null => content,
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// An agent's context as its donut draws it: its figure, and how far its ring
/// goes, of the [pixels] around it. It's the same as another that draws the
/// same, so that a context that grows by less asks for no frame (A738); what its
/// [agentContext] says beyond that may be behind.
@immutable
class DrawnContext {
  const DrawnContext(this.agentContext, {required this.pixels});

  final AgentContext agentContext;
  final int pixels;

  Object get _draws {
    final AgentContext(:tokens, :window, :filled, :mark) = agentContext;
    return (
      tokensLabel(tokens),
      window,
      (filled * pixels).floor(),
      filled > mark,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DrawnContext && other._draws == _draws;

  @override
  int get hashCode => _draws.hashCode;
}

/// The donut's ring, 16 px across (app.css's `.donut`): [agentContext]
/// against its window, from the top around, darker once over 150k, and a
/// tick across it at 150k. It sweeps to a new value, as a value that
/// changes does (motion.md), and is there at once where no more than a pixel of
/// it moves, as no frame between would show another. What tells it a new one
/// says when it draws another ([DrawnContext]; A738).
class Donut extends HookWidget {
  const Donut({super.key, required this.agentContext});

  final AgentContext agentContext;

  /// How wide and tall it is.
  static const size = 16.0;

  /// How far from its centre its ring goes around.
  static const _reach = 6.0;

  /// How many of the screen's pixels its ring is around at [context].
  static int pixelsIn(BuildContext context) =>
      (2 * math.pi * _reach * MediaQuery.devicePixelRatioOf(context)).ceil();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final pixels = pixelsIn(context);
    final AgentContext(:filled, :mark) = agentContext;
    // Where it stands on its way to what it's told.
    final stands = useRef(filled);
    final sweeps = (filled - stands.value).abs() * pixels >= 2;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: filled),
      duration: sweeps ? Motion.of(context).medium : Duration.zero,
      curve: Motion.curve,
      builder: (context, filled, _) {
        stands.value = filled;
        return CustomPaint(
          size: const Size.square(size),
          painter: DonutPainter(
            filled: filled,
            mark: mark,
            ring: palette.line2,
            // Darker past 150k: as the sweep passes the tick.
            fill: filled > mark ? palette.ink2 : palette.ink3,
            tick: palette.ink,
          ),
        );
      },
    );
  }
}

/// Paints the donut as the page's `#i-donut` draws it in its 16 px: the
/// ring, the context [filled] along it in [fill], and the tick at [mark].
class DonutPainter extends CustomPainter {
  const DonutPainter({
    required this.filled,
    required this.mark,
    required this.ring,
    required this.fill,
    required this.tick,
  });

  /// How much of the ring the context fills, from none to all of it.
  final double filled;

  /// Where along the ring the idle rule's 150k is.
  final double mark;

  final Color ring;
  final Color fill;
  final Color tick;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / Donut.size);
    const center = Offset(8, 8);
    const radius = Donut._reach;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    canvas.drawCircle(center, radius, stroke..color = ring);
    if (filled > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        filled * 2 * math.pi,
        false,
        stroke..color = fill,
      );
    }
    // Across the ring and out past it, as the page's tick at 3 o'clock is
    // for 150k of 600k.
    final angle = -math.pi / 2 + mark * 2 * math.pi;
    final along = Offset(math.cos(angle), math.sin(angle));
    canvas.drawLine(
      center + along * 4.2,
      center + along * 7.6,
      Paint()
        ..color = tick
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(DonutPainter oldDelegate) =>
      oldDelegate.filled != filled ||
      oldDelegate.mark != mark ||
      oldDelegate.ring != ring ||
      oldDelegate.fill != fill ||
      oldDelegate.tick != tick;
}

/// A chat's context popover (the compaction state, notes 2 and 3): its
/// context against its window, on a meter ticked at 150k; its agent's
/// cache, where its descriptor keeps one warm (A147), as Claude's; Compact
/// when idle, whose tip is the rule; and Compact now at its foot. One with
/// no warm cache, as Codex's, has the meter and Compact now alone: its idle
/// rule stays off. Without a window, its context is the count alone, and
/// [noWindowWords]
/// stand in the meter's place (SPEC §22). It reads the chat's row itself,
/// as a sheet's panel does, and shows what it last held once that holds none.
class ContextPanel extends HookConsumerWidget {
  const ContextPanel({super.key, required this.chat, required this.onCompact});

  /// What the popover says in the meter's place when [agent]'s context
  /// has no window to be measured by, as a Grok model that takes no window
  /// setting. Claude's always has one: its `auto` where its settings set
  /// none (S596).
  static String noWindowWords(String agent) =>
      "$agent's settings set no window for this model.";

  final ChatId chat;

  /// What else Compact now does: it closes the popover.
  final VoidCallback onCompact;

  /// Its width, as the page gives it.
  static const width = 296.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final row = ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.where((each) => each.id == chat).firstOrNull,
      ),
    );
    // The row as shown: with the idle rule as you last turned it, from the
    // frame you turn it (A426).
    final shown = useAsItStood(row, leaving: row?.context == null);
    final now = useTime(ref.watch(clockProvider), (now) {
      if (shown == null) return null;
      final changes = [
        ?cacheLabelChanges(shown, now),
        ?ruleTipChanges(shown, now),
      ];
      return changes.isEmpty
          ? null
          : changes.reduce((a, b) => a.isBefore(b) ? a : b);
    });
    final held = shown?.context;
    if (shown == null || held == null) return const SizedBox.shrink();
    final agent = ref.watch(agentProvider(shown.kind));
    final warm = agent.can.contains(AgentCan.warmCache);

    void turn(bool on) =>
        ref.read(chatActionsProvider).turnIdleRule(chat, on: on);

    void compact() {
      ref.read(chatActionsProvider).compactNow(chat);
      onCompact();
    }

    // What your Compact now does stands in its place until the compaction
    // starts, taking no press (A519).
    final compactNow = SwapInPlace(
      axis: Axis.horizontal,
      child: shown.compactAsked
          ? Text(
              compactingLabel(shown)!,
              key: const ValueKey(#compactAsked),
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            )
          : IconButtonGhost(
              key: const ValueKey(#compactNow),
              glyph: Glyphs.compact,
              label: 'Compact now',
              onPressed: compact,
            ),
    );
    return PopPanel(
      width: width,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const RouteTitle(
              child: Text(
                'Context',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const Spacer(),
            Text(
              switch (held.window) {
                final window? =>
                  '${tokensLabel(held.tokens)} of ${tokensLabel(window)}',
                null => tokensLabel(held.tokens),
              },
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 12,
                color: palette.ink3,
              ),
            ),
          ],
        ),
        // The meter needs the window; without one, it says why there is
        // none.
        if (held.window != null)
          ContextMeter(agentContext: held)
        else
          Text(
            noWindowWords(agent.name),
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
        if (warm)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: 64 * TextSize.times(context, FontSizes.s),
                    child: const Text('Cache'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(cacheLabel(shown, now, hours))),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          // Under the switch where the card is too narrow for both, as for
          // the words that take Compact now's place.
          child: GlideSize(
            alignment: Alignment.topCenter,
            glidesOn: shown.compactAsked,
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: warm
                    ? WrapAlignment.spaceBetween
                    : WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  // The rule tells itself on a hover, and on the phone on a
                  // long press, as a tip does there.
                  if (warm)
                    Tip(
                      tip: ruleTip(shown, now),
                      onPhone: true,
                      child: ToggleSwitch(
                        on: shown.autoCompact,
                        label: 'Compact when idle',
                        onChanged: turn,
                      ),
                    ),
                  compactNow,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The popover's meter (app.css's `.meter.lg` and its `.ticks`):
/// [agentContext] along its window, darker once over 150k, with the tick at
/// 150k across it, and 0 and 150k under it.
class ContextMeter extends StatelessWidget {
  const ContextMeter({super.key, required this.agentContext});

  final AgentContext agentContext;

  /// How tall its bar is, and how far its tick reaches over and under it.
  static const _bar = 8.0;
  static const _past = 3.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final figures = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 10.5,
      height: 1,
      color: palette.ink3,
    );
    final mark = agentContext.mark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _bar,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.well,
                        borderRadius: BorderRadius.circular(Radii.meterMark),
                        border: PixelBorder.allOf(context, color: palette.line),
                      ),
                    ),
                  ),
                  // It moves to a new value as the donut sweeps to it,
                  // darker past the tick.
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: agentContext.filled),
                    duration: Motion.of(context).medium,
                    curve: Motion.curve,
                    builder: (context, filled, _) => Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: width * filled,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: filled > mark ? palette.ink2 : palette.ink3,
                          borderRadius: BorderRadius.circular(Radii.meterMark),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: width * mark,
                    top: -_past,
                    bottom: -_past,
                    width: 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.ink,
                        borderRadius: BorderRadius.circular(Radii.round),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 14,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(left: 0, top: 0, child: Text('0', style: figures)),
                  Positioned(
                    left: width * mark,
                    top: 0,
                    child: FractionalTranslation(
                      translation: const Offset(-.5, 0),
                      child: Text(
                        tokensLabel(AgentContext.rule),
                        style: figures,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
