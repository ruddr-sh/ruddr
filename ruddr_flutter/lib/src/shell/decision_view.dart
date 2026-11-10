import 'dart:typed_data';

import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/whole_pixels.dart';
import 'decision_text.dart';
import 'decisions_state.dart';
import 'team.dart';
import 'time.dart';

/// A decision as the side panel shows it (the decisions page's card,
/// several, embeds, goes, settled and built states): its header, with its
/// code, topic and version and where it stands, then a band for an agent
/// that goes on meanwhile or a settle, its question, its context, the
/// capture bar, its options and, once settled, its commits. [expanded], it
/// has the whole window, with its options side by side, a column each, the
/// bar above them (the expanded state). Nothing can be picked yet, and it
/// has no thread or field (decisions-app.md, A37). Its captures are read as
/// it opens, so that the bar switches them all at once.
class DecisionPane extends HookConsumerWidget {
  const DecisionPane({super.key, required this.id, this.expanded = false});

  final DecisionId id;

  final bool expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    final view = ref.watch(decisionViewProvider(id)).value;
    if (decision == null || view == null) {
      return ColoredBox(color: palette.page);
    }
    final chat = ref.watch(
      chatsProvider.select((chats) {
        final all = chats.value ?? const <Chat>[];
        final chat = all.where((each) => each.id == decision.chat).firstOrNull;
        return chat == null ? '' : listedChatOf(chat, all).name;
      }),
    );
    final captures = [for (final name in view.captures) ?Capture.of(name)];
    // Every capture, read as the panel opens, and again as the view says
    // they changed.
    final read = {
      for (final capture in captures)
        capture.name: ref
            .watch(
              captureBytesProvider((id, capture.name, view.capturesReading)),
            )
            .value,
    };
    final parts = CaptureParts.of(captures);
    final choice = ref.watch(captureChoiceProvider(id));
    final shown = parts.isEmpty
        ? null
        : parts.shownOf(choice, Theme.of(context).brightness);
    final options = view.options;
    // The shape of a capture the agent didn't make, or one not read yet: its
    // siblings' at the bar's choice, or any other's.
    final shape =
        [
          for (final option in options)
            if (shown != null) read[shown.nameOf(option.id)],
          ...read.values,
        ].map(_pngSizeOf).nonNulls.firstOrNull ??
        const Size(16, 10);
    final look = _Look(
      decision: decision,
      view: view,
      chat: chat,
      captures: captures,
      shown: shown,
      read: read,
      shape: shape,
    );
    final sides = expanded ? 28.0 : 16.0;
    final band = _Band.of(look);
    return ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(decision: decision, expanded: expanded),
          Expanded(
            child: SingleChildScrollView(
              child: expanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(sides, 16, sides, 10),
                          // The band opens in over the question as the
                          // decision settles (motion.md); each keeps its
                          // own width.
                          child: GlideColumn(
                            gap: 4,
                            children: [
                              if (band != null)
                                Padding(
                                  key: const ValueKey('band'),
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: band,
                                ),
                              Align(
                                key: const ValueKey('question'),
                                alignment: AlignmentDirectional.topStart,
                                child: _Question(view.question),
                              ),
                              if (view.context.isNotEmpty)
                                Align(
                                  key: const ValueKey('context'),
                                  alignment: AlignmentDirectional.topStart,
                                  child: _Context(
                                    view.context,
                                    code: view.codeIn('ctx'),
                                    measure: true,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_switches(parts))
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: sides),
                            child: _CaptureBar(
                              id: id,
                              parts: parts,
                              shown: shown!,
                            ),
                          ),
                        if (options.isNotEmpty)
                          Padding(
                            padding: EdgeInsets.fromLTRB(sides, 12, sides, 14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 16,
                              children: [
                                for (final option in options)
                                  Expanded(
                                    child: _Option(
                                      look: look,
                                      option: option,
                                      column: true,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        // The commits open in as the decision settles.
                        Fold(
                          child: _settled(decision)
                              ? Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    sides,
                                    0,
                                    sides,
                                    18,
                                  ),
                                  child: _Commits(view.commits),
                                )
                              : null,
                        ),
                      ],
                    )
                  : Padding(
                      padding: EdgeInsets.fromLTRB(sides, 14, sides, 18),
                      // As the decision settles, its band opens in over the
                      // question and its commits at the end, while the rest
                      // glides aside (motion.md).
                      child: GlideColumn(
                        gap: 12,
                        children: [
                          if (band != null)
                            KeyedSubtree(
                              key: const ValueKey('band'),
                              child: band,
                            ),
                          KeyedSubtree(
                            key: const ValueKey('question'),
                            child: _Question(view.question),
                          ),
                          if (view.context.isNotEmpty)
                            KeyedSubtree(
                              key: const ValueKey('context'),
                              child: _Context(
                                view.context,
                                code: view.codeIn('ctx'),
                              ),
                            ),
                          if (_switches(parts))
                            KeyedSubtree(
                              key: const ValueKey('bar'),
                              child: _CaptureBar(
                                id: id,
                                parts: parts,
                                shown: shown!,
                              ),
                            ),
                          if (options.isNotEmpty)
                            Column(
                              key: const ValueKey('options'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 8,
                              children: [
                                for (final option in options)
                                  _Option(look: look, option: option),
                              ],
                            ),
                          if (_settled(decision))
                            KeyedSubtree(
                              key: const ValueKey('commits'),
                              child: _Commits(view.commits),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// Whether the bar has anything to switch: a part with more than one
  /// value. One with a single value is left out (decisions-app.md, A36's
  /// answer 6).
  static bool _switches(CaptureParts parts) =>
      parts.states.length > 1 ||
      parts.widths.length > 1 ||
      parts.themes.length > 1;
}

/// Whether [decision] is settled, built or not.
bool _settled(Decision decision) =>
    decision.state == DecisionState.settled ||
    decision.state == DecisionState.built;

/// What a decision's parts draw from.
@immutable
class _Look {
  const _Look({
    required this.decision,
    required this.view,
    required this.chat,
    required this.captures,
    required this.shown,
    required this.read,
    required this.shape,
  });

  final Decision decision;
  final DecisionView view;

  /// The name of the chat that lists its agent's.
  final String chat;

  final List<Capture> captures;

  /// What the capture bar shows, or null without captures.
  final CaptureShown? shown;

  /// Each capture's bytes, by its name, once read.
  final Map<String, Uint8List?> read;

  /// The shape of a capture not made or not read yet.
  final Size shape;

  /// How many captures [option] has.
  int capturesOf(DecisionBlock option) => captures
      .where((capture) => capture.option == option.id.toLowerCase())
      .length;

  /// Whether the settle chose [option].
  bool chose(DecisionBlock option) =>
      view.settle?.options.any(
        (chosen) => chosen.toLowerCase() == option.id.toLowerCase(),
      ) ??
      false;
}

/// The decision's header (the decisions page's `.dec-h`): its code, its
/// topic and its version, then where it stands, as a pill.
class _Header extends StatelessWidget {
  const _Header({required this.decision, required this.expanded});

  final Decision decision;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (words, look) = switch (decision) {
      Decision(state: DecisionState.waiting) => ('Waiting', _Stands.waits),
      Decision(state: DecisionState.notBlocking, :final goesOnWith?)
          when decision.kind != DecisionKind.check =>
        ('Goes on with $goesOnWith', _Stands.goes),
      Decision(state: DecisionState.notBlocking) => (
        'Not blocking',
        _Stands.goes,
      ),
      Decision(state: DecisionState.settled, kind: DecisionKind.check) => (
        'Done',
        _Stands.done,
      ),
      Decision(state: DecisionState.settled) => ('Settled', _Stands.done),
      Decision(state: DecisionState.built) => ('Built', _Stands.done),
    };
    return Container(
      height: 40,
      padding: EdgeInsets.only(
        left: expanded ? 26 : 16,
        right: expanded ? 28 : 16,
      ),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Row(
              spacing: 8,
              children: [
                Text(
                  decision.codeLabel,
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1,
                    color: palette.ink,
                  ),
                ),
                Flexible(
                  child: Text(
                    decision.topicLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
                Text(
                  'v${decision.latestVersion}',
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    height: 1,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
          _Pill(words: words, look: look),
        ],
      ),
    );
  }
}

/// How a decision's pill looks for where it stands.
enum _Stands {
  /// Its agent waits for it: on the accent.
  waits,

  /// Its agent goes on without it: an outline, with a hollow dot.
  goes,

  /// It is settled: on the positive colour.
  done,
}

/// Where a decision stands, as its header's pill shows it (the decisions
/// page's `.dst`): its words after a dot.
class _Pill extends StatelessWidget {
  const _Pill({required this.words, required this.look});

  final String words;
  final _Stands look;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (ground, dot, ring) = switch (look) {
      _Stands.waits => (palette.accentSoft, palette.accent, null),
      _Stands.done => (palette.positiveSoft, palette.positive, null),
      _Stands.goes => (null, null, palette.line2),
    };
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(999),
        border: ring == null ? null : PixelBorder.allOf(context, color: ring),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dot,
              border: dot == null
                  ? Border.all(color: palette.ink3, width: 1.5)
                  : null,
            ),
          ),
          Text(
            words,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              height: 1,
              color: ground == null ? palette.ink2 : palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// The band over the question (the decisions page's `.dband`): the option
/// an agent that goes on meanwhile goes on with, or the settle, with its
/// time and, once built, its commits.
class _Band extends HookConsumerWidget {
  const _Band({required this.look});

  /// [look]'s band, or null for a decision with none to show.
  static Widget? of(_Look look) {
    final decision = look.decision;
    return switch (decision.state) {
      DecisionState.notBlocking when decision.goesOnWith != null => _Band(
        look: look,
      ),
      DecisionState.settled ||
      DecisionState.built when look.view.settle != null => _Band(look: look),
      _ => null,
    };
  }

  final _Look look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final decision = look.decision;
    final settle = look.view.settle;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => settle == null ? null : _whenChanges(settle.at, now),
    );
    final goes = decision.state == DecisionState.notBlocking;
    final String words;
    if (goes) {
      final option = decision.goesOnWith;
      words =
          '${look.chat} goes on with $option. '
          'Another answer redoes what it built on $option.';
    } else {
      final when = _when(settle!.at, now);
      final settled = decision.kind == DecisionKind.check
          ? 'Done $when'
          : 'Settled on ${settle.options.isEmpty ? 'none' : settle.options.join(', ')} $when';
      final commits = look.view.commits.length;
      words = decision.state == DecisionState.built
          ? '$settled, built by $commits ${commits == 1 ? 'commit' : 'commits'}'
          : settled;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: goes ? palette.hoverRaised : palette.positiveSoft,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Glyph(
              goes ? Glyphs.start : Glyphs.check,
              size: 14,
              color: goes ? palette.ink3 : palette.positive,
            ),
          ),
          Expanded(
            child: Text(
              words,
              style: TextStyle(
                fontSize: FontSizes.s,
                height: 1.35,
                color: goes ? palette.ink2 : palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// When [at] was, as a settle's band says it: `at 14:44` on its day, and
  /// `on Nov 5` after it.
  static String _when(DateTime at, DateTime now) {
    final day = at.toLocal();
    if (daysUntil(at, now) == 0) {
      String two(int n) => n.toString().padLeft(2, '0');
      return 'at ${two(day.hour)}:${two(day.minute)}';
    }
    return 'on ${dayLabel(at, now)}';
  }

  /// When [_when] of [at] next changes after [now]: at the midnight that
  /// ends its day, and on New Year's Day when its date takes the year.
  static DateTime? _whenChanges(DateTime at, DateTime now) {
    if (daysUntil(at, now) == 0) {
      final day = at.toLocal();
      return DateTime(day.year, day.month, day.day + 1);
    }
    return dayLabelChanges(at, now);
  }
}

/// The question (the decisions page's `.dq`).
class _Question extends StatelessWidget {
  const _Question(this.question);

  final String question;

  @override
  Widget build(BuildContext context) => Text(
    question,
    style: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: Palette.of(context).ink,
    ),
  );
}

/// The context, its embeds where the agent wrote them (the decisions page's
/// `.dctx` and `.embeds`).
class _Context extends StatelessWidget {
  const _Context(this.text, {required this.code, this.measure = false});

  final String text;

  /// The lines the server read of its code references.
  final List<DecisionCode> code;

  /// Whether its lines keep a reading measure, 96 of its type's figures
  /// (the expanded decision's `.dctx`, `max-width: 96ch`).
  final bool measure;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(fontSize: 13, height: 1.5, color: Palette.of(context).ink2),
    );
    final words = DefaultTextStyle(
      style: style,
      child: DecisionText(text, code: code),
    );
    if (!measure) return words;
    final figure = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = figure.width * 96;
    figure.dispose();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: words,
    );
  }
}

/// The capture bar (the decisions page's `.capbar`): one switch for each
/// part of the captures' names with more than one value, the states, the
/// widths and the themes, which shows every option's capture at once.
class _CaptureBar extends ConsumerWidget {
  const _CaptureBar({
    required this.id,
    required this.parts,
    required this.shown,
  });

  final DecisionId id;
  final CaptureParts parts;
  final CaptureShown shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final choose = ref.read(captureChoiceProvider(id).notifier);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 2),
          child: Text(
            'Captures',
            style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
          ),
        ),
        if (parts.states.length > 1)
          _Switch<String>(
            values: parts.states,
            chosen: shown.state,
            label: (state) => '${state[0].toUpperCase()}${state.substring(1)}',
            onChosen: choose.chooseState,
          ),
        if (parts.widths.length > 1)
          _Switch<int>(
            values: parts.widths,
            chosen: shown.width,
            label: (width) => '$width',
            onChosen: choose.chooseWidth,
          ),
        if (parts.themes.length > 1)
          _Switch<String>(
            values: parts.themes,
            chosen: shown.theme,
            label: (theme) => '${theme[0].toUpperCase()}${theme.substring(1)}',
            glyph: (theme) => switch (theme) {
              'light' => Glyphs.sun,
              'dark' => Glyphs.moon,
              _ => null,
            },
            onChosen: choose.chooseTheme,
          ),
      ],
    );
  }
}

/// One switch of the capture bar (app.css's `.tabs`, small as the bar's):
/// its values side by side, the chosen one raised on the page's ground, each
/// its words, or its icon, as the themes' sun and moon, named for screen
/// readers.
class _Switch<T> extends StatelessWidget {
  const _Switch({
    required this.values,
    required this.chosen,
    required this.label,
    required this.onChosen,
    this.glyph,
  });

  final List<T> values;
  final T chosen;
  final String Function(T value) label;
  final GlyphData? Function(T value)? glyph;
  final ValueChanged<T> onChosen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          for (final value in values)
            Semantics(
              button: true,
              selected: value == chosen,
              label: label(value),
              excludeSemantics: true,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => onChosen(value),
                  child: StateFade(
                    on: value == chosen,
                    builder: (context, t, _) {
                      final icon = glyph?.call(value);
                      return Container(
                        height: 22,
                        width: icon == null ? null : 24,
                        padding: icon == null
                            ? const EdgeInsets.symmetric(horizontal: 8)
                            : null,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.page.withValues(alpha: t),
                          borderRadius: BorderRadius.circular(Radii.control),
                          boxShadow: [
                            for (final shadow in Shadows.raised(brightness))
                              BoxShadow(
                                color: shadow.color.withValues(
                                  alpha: shadow.color.a * t,
                                ),
                                offset: shadow.offset,
                                blurRadius: shadow.blurRadius,
                              ),
                          ],
                        ),
                        child: icon != null
                            ? Glyph(
                                icon,
                                size: 13,
                                color: Color.lerp(palette.ink2, palette.ink, t),
                              )
                            : Text(
                                label(value),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  height: 1,
                                  color: Color.lerp(
                                    palette.ink2,
                                    palette.ink,
                                    t,
                                  ),
                                ),
                              ),
                      );
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// An option (the decisions page's `.dopt`, and `.dx-col` in a [column]):
/// a radio button, a checkbox, or, once settled, a tick for the chosen one;
/// its letter or number, its title with Recommended as a tag, its words, its
/// capture at the bar's choice, and what it has: its captures, kept or
/// deleted at the settle, and whether its agent goes on with it. Nothing
/// picks it yet (decisions-app.md, A37).
class _Option extends StatelessWidget {
  const _Option({
    required this.look,
    required this.option,
    this.column = false,
  });

  final _Look look;
  final DecisionBlock option;

  /// Whether it is a column of the expanded decision.
  final bool column;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final decision = look.decision;
    // It turns settled once the thread has the settle, which names the
    // choice, however the decision's row and its thread come in.
    final settled = _settled(decision) && look.view.settle != null;
    final chosen = settled && look.chose(option);
    // Once settled, every other option keeps its words, muted, and its
    // captures are deleted.
    final gone = settled && !chosen;
    final had = look.capturesOf(option);
    final shown = look.shown;
    final capture = shown == null || gone ? null : shown.nameOf(option.id);
    final hasCaptures = look.captures.isNotEmpty;
    final goesOn =
        decision.state == DecisionState.notBlocking &&
        decision.goesOnWith?.toLowerCase() == option.id.toLowerCase();
    final what = [
      if (gone && hasCaptures)
        'Its captures were deleted at settle'
      else if (had > 0)
        '$had ${had == 1 ? 'capture' : 'captures'}${settled ? ', frozen' : ''}',
      if (goesOn) '${look.chat} goes on with this one',
    ];
    final ink = gone ? palette.ink3 : palette.ink;
    final mark = Padding(
      padding: EdgeInsets.only(top: chosen ? 3 : 2),
      child: SizedBox.square(
        dimension: 16,
        child: switch ((settled, chosen)) {
          (_, true) => Glyph(Glyphs.check, size: 14, color: palette.positive),
          (true, false) => null,
          _ => _Unpicked(several: decision.kind == DecisionKind.several),
        },
      ),
    );
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        mark,
        const SizedBox(width: 8),
        // Its letter and title are its label already.
        SizedBox(
          width: 14,
          child: ExcludeSemantics(
            child: Text(
              option.id,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 20 / 12,
                color: palette.ink2,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ExcludeSemantics(
                child: Text(
                  option.title ?? '',
                  style: TextStyle(
                    fontSize: column ? FontSizes.l : FontSizes.m,
                    fontWeight: FontWeight.w600,
                    height: 20 / (column ? FontSizes.l : FontSizes.m),
                    color: ink,
                  ),
                ),
              ),
              if (option.recommended) const _Recommended(),
            ],
          ),
        ),
      ],
    );
    // Under its title, in a column across its whole width.
    final indent = EdgeInsets.only(left: column ? 0 : 46);
    // A radio button or a checkbox, which nothing picks yet, and once
    // settled, the choice made, with what it holds read after it.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: '${option.id}. ${option.title ?? ''}',
      checked: chosen,
      inMutuallyExclusiveGroup: decision.kind == DecisionKind.one,
      enabled: false,
      child: Container(
        padding: column
            ? const EdgeInsets.fromLTRB(16, 14, 16, 16)
            : const EdgeInsets.fromLTRB(12, 10, 12, 11),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(
            column ? Radii.float : Radii.card,
          ),
        ),
        // Its capture folds away in place as the decision settles on
        // another (motion.md).
        child: GlideColumn(
          gap: column ? 8 : 5,
          children: [
            KeyedSubtree(key: const ValueKey('head'), child: head),
            if (option.text.isNotEmpty)
              Padding(
                key: const ValueKey('words'),
                padding: indent,
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: column ? FontSizes.m : FontSizes.s,
                    height: 1.45,
                    color: gone ? palette.ink3 : palette.ink2,
                  ),
                  child: DecisionText(
                    option.text,
                    code: look.view.codeIn(option.id),
                  ),
                ),
              ),
            if (capture != null)
              Padding(
                key: const ValueKey('capture'),
                padding: indent,
                child: _CaptureWell(
                  name: look.view.captures.contains(capture) ? capture : null,
                  label:
                      '${option.id}, ${shown!.state}, ${shown.width}, '
                      '${shown.theme}',
                  bytes: look.read[capture],
                  read: look.view.capturesReading,
                  shape: look.shape,
                ),
              ),
            if (what.isNotEmpty)
              Padding(
                key: const ValueKey('what'),
                padding: indent,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    for (final words in what)
                      Text(
                        words,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: palette.ink3,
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

/// An option's radio button, or its checkbox with [several], with nothing
/// picked (app.css's `input.ui`).
class _Unpicked extends StatelessWidget {
  const _Unpicked({required this.several});

  final bool several;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.page,
        shape: several ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: several ? BorderRadius.circular(4) : null,
        border: Border.all(color: palette.ink4, width: 1.5),
      ),
    );
  }
}

/// Recommended, as an option's tag (the decisions page's `.rtag`): never a
/// choice made for you.
class _Recommended extends StatelessWidget {
  const _Recommended();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.accent,
          ),
        ),
        Text(
          'RECOMMENDED',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            height: 1,
            letterSpacing: .06 * 10,
            color: palette.ink3,
          ),
        ),
      ],
    );
  }
}

/// An option's capture at the bar's choice (the decisions page's `.cap`),
/// as wide as the option's words, in its own shape; one the agent didn't
/// make, [name] null, is an empty well of its siblings' shape that says so.
/// Another choice, or the capture read again, cross-fades in, every
/// option's at once (motion.md, *A decision*). Screen readers find it by
/// its option and the bar's choice, [label].
class _CaptureWell extends StatelessWidget {
  const _CaptureWell({
    required this.name,
    required this.label,
    required this.bytes,
    required this.read,
    required this.shape,
  });

  final String? name;
  final String label;
  final Uint8List? bytes;

  /// The reading of the captures its bytes are of.
  final (int, int) read;
  final Size shape;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final bytes = this.bytes;
    final size = bytes == null ? shape : _pngSizeOf(bytes) ?? shape;
    return Semantics(
      container: true,
      image: true,
      label: name == null ? '$label, missing' : label,
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(6),
          boxShadow: [BoxShadow(color: palette.line2, spreadRadius: 1)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: AspectRatio(
            aspectRatio: size.width / size.height,
            child: AnimatedSwitcher(
              duration: motion.medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.reverseCurve,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: switch ((name, bytes)) {
                (null, _) => Center(
                  key: const ValueKey('missing'),
                  child: Text(
                    'Missing',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
                ),
                (final name?, final bytes?) => Image.memory(
                  bytes,
                  key: ValueKey((name, read)),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  semanticLabel: name,
                ),
                (final name?, null) => SizedBox.expand(
                  key: ValueKey(('reading', name, read)),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The commits that build a settled decision (the decisions page's
/// `.dcom`), the newest linked first (decisions-app.md, A36's answer 3):
/// each one's short sha, its subject and the day it was written; one the
/// repository doesn't hold, its sha alone. None yet says so.
class _Commits extends StatelessWidget {
  const _Commits(this.commits);

  /// In the order they were linked.
  final List<DecisionCommit> commits;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          'COMMITS',
          style: TextStyle(
            fontSize: FontSizes.xs,
            fontWeight: FontWeight.w600,
            height: 1.3,
            letterSpacing: .08 * FontSizes.xs,
            color: palette.ink3,
          ),
        ),
        if (commits.isEmpty)
          Text(
            'None yet.',
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          )
        else
          for (final commit in commits.reversed) _CommitRow(commit),
      ],
    );
  }
}

/// A commit's row (the decisions page's `.crow`): its short sha, its
/// subject and the day it was written, which takes its year once that is
/// past.
class _CommitRow extends HookConsumerWidget {
  const _CommitRow(this.commit);

  final DecisionCommit commit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final at = commit.at;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => at == null ? null : dayLabelChanges(at, now),
    );
    return SizedBox(
      height: 26,
      child: Row(
        spacing: 8,
        children: [
          SizedBox(
            width: 14,
            child: Glyph(Glyphs.commit, size: 13, color: palette.ink3),
          ),
          SizedBox(
            width: 64,
            child: Text(
              commit.short,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: palette.ink2,
              ),
            ),
          ),
          Expanded(
            child: Text(
              commit.subject ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
            ),
          ),
          if (at != null)
            Text(
              dayLabel(at, now),
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11,
                color: palette.ink3,
              ),
            ),
        ],
      ),
    );
  }
}

/// The size [bytes], a PNG, says it is, from its header, or null for bytes
/// that aren't a PNG's.
Size? _pngSizeOf(Uint8List? bytes) {
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (bytes == null || bytes.length < 24) return null;
  for (var at = 0; at < signature.length; at++) {
    if (bytes[at] != signature[at]) return null;
  }
  final header = ByteData.sublistView(bytes, 16, 24);
  final width = header.getUint32(0);
  final height = header.getUint32(4);
  if (width == 0 || height == 0) return null;
  return Size(width.toDouble(), height.toDouble());
}
