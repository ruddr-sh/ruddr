import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/touch_target.dart';

/// How many lines a run shows while open, or while its lines arrive.
const passingLines = 4;

/// A run of information lines (shell.md, *Information lines pass by*). It
/// rests collapsed into its last line, which opens it. Open, or while its
/// lines arrive, it shows the last four passing by, with ⋯ above for the
/// rest, which shows them all. Open, it closes again from its lines. While
/// its lines pass by, a tap does nothing, and once they stop it folds into
/// its last line, however it was opened before.
class InfoRun extends StatefulWidget {
  const InfoRun({super.key, required this.run, this.live = false});

  final Run run;

  /// Whether its lines are arriving: it ends the thread while the agent
  /// works.
  final bool live;

  @override
  State<InfoRun> createState() => _InfoRunState();
}

class _InfoRunState extends State<InfoRun> with SingleTickerProviderStateMixin {
  /// Whether you opened it.
  var _open = false;

  /// Whether you asked for all of it.
  var _all = false;

  /// How far its frame, the line down its side, has come in.
  late final _frame = AnimationController(
    vsync: this,
    value: _expanded ? 1 : 0,
  );
  late final _framing = Motion.curved(_frame);

  /// Whether it shows more than its last line.
  bool get _expanded => (_open || widget.live) && widget.run.lines.length > 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _frame.duration = Motion.of(context).medium;
  }

  @override
  void didUpdateWidget(InfoRun oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.live && !oldWidget.live) {
      // Its lines pass by now, and it rests when they stop.
      _open = false;
      _all = false;
    }
    _frameIt();
  }

  void _frameIt() {
    if (_expanded) {
      _frame.forward();
    } else {
      _frame.reverse();
    }
  }

  @override
  void dispose() {
    _framing.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.run.lines;
    final expanded = _expanded;
    final shown = switch ((expanded, _all)) {
      (false, _) => [lines.last],
      (true, true) => lines,
      (true, false) => lines.sublist(math.max(0, lines.length - passingLines)),
    };
    final resting = !expanded && lines.length > 1;
    // Lines that arrive pass by on their own; otherwise the run opens and
    // closes from its lines. The column stays put either way, so that its
    // lines fold and open as the run does.
    final toggles = !widget.live && lines.length > 1;
    final column = TouchTarget(
      active: toggles,
      child: MouseRegion(
        cursor: toggles ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggles
              ? () => setState(() {
                  _open = !_open;
                  _all = false;
                  _frameIt();
                })
              : null,
          child: GlideColumn(
            gap: 5,
            children: [
              if (expanded && shown.length < lines.length)
                _Rest(
                  key: const ValueKey(_Rest),
                  onTap: widget.live ? null : () => setState(() => _all = true),
                ),
              for (final line in shown)
                InfoLine(
                  key: ValueKey(line.id),
                  item: line,
                  resting: resting,
                  passing: widget.live,
                ),
            ],
          ),
        ),
      ),
    );
    final line = Palette.of(context).line2;
    return AnimatedBuilder(
      animation: _framing,
      builder: (context, column) {
        final shown = _framing.value;
        return CustomPaint(
          painter: _Side(line.withValues(alpha: line.a * shown)),
          // Its frame takes room above and beside its lines only, so that
          // nothing under them changes height and they keep their foot in
          // the thread (motion.md). Open, it sits 4 px closer to what follows
          // than app.css's `.info-run`.
          child: Padding(
            padding: EdgeInsets.fromLTRB(12 * shown, 4 * shown, 0, 0),
            child: column,
          ),
        );
      },
      child: column,
    );
  }
}

/// The line down an open run's side (app.css's `.info-run`).
class _Side extends CustomPainter {
  _Side(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, 1.5, size.height),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Side old) => old.color != color;
}

/// The ⋯ above the lines a run shows, standing for the rest (app.css's
/// `.info-fold`).
class _Rest extends StatelessWidget {
  const _Rest({super.key, required this.onTap});

  /// Shows the rest; null while the lines pass by.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      active: onTap != null,
      child: Tooltip(
        message: 'Show the rest',
        child: MouseRegion(
          cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Row(
              children: [
                Glyph(Glyphs.chevronDown, size: 12, color: palette.ink4),
                const SizedBox(width: 6),
                // The page's ⋯ at 15 px, drawn: the app's fonts have no such
                // character.
                CustomPaint(
                  size: const Size(16, 15),
                  painter: _Dots(palette.ink3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Three dots across the middle of a 15 px line, as the page's ⋯ draws.
class _Dots extends CustomPainter {
  _Dots(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final x in const [3.0, 8.0, 13.0]) {
      canvas.drawCircle(Offset(x, 8.5), 1, paint);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}

/// An information line (app.css's `.info`) for [item]: its icon, what
/// happened, and its detail, on one muted line. A thinking line with words
/// to show opens them under it.
class InfoLine extends StatefulWidget {
  const InfoLine({
    super.key,
    required this.item,
    this.resting = false,
    this.passing = false,
  });

  final ThreadItem item;

  /// Whether it stands for its whole run, which it opens: a chevron takes
  /// its icon's place.
  final bool resting;

  /// Whether it passes by in a run whose lines arrive, where a tap does
  /// nothing.
  final bool passing;

  @override
  State<InfoLine> createState() => _InfoLineState();
}

class _InfoLineState extends State<InfoLine> {
  /// Whether its thinking shows.
  var _unfolded = false;

  @override
  Widget build(BuildContext context) {
    final thought = switch (widget.item) {
      Thinking(:final text) when text.trim().isNotEmpty => text.trim(),
      _ => null,
    };
    final line = InfoLineRow(
      glyph: widget.resting ? Glyphs.chevronRight : _glyphOf(widget.item),
      what: _whatOf(widget.item),
      detail: _detailOf(widget.item),
    );
    if (thought == null || widget.resting) return line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TouchTarget(
          active: !widget.passing,
          child: MouseRegion(
            cursor: widget.passing
                ? MouseCursor.defer
                : SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.passing
                  ? null
                  : () => setState(() => _unfolded = !_unfolded),
              child: line,
            ),
          ),
        ),
        Fold(
          child: _unfolded
              ? Padding(
                  padding: const EdgeInsets.only(left: 22, top: 4),
                  child: Text(thought, style: InfoLineRow.quoted(context)),
                )
              : null,
        ),
      ],
    );
  }

  static GlyphData _glyphOf(ThreadItem item) => switch (item) {
    ToolCall() => Glyphs.terminal,
    Thinking() => Glyphs.note,
    Artifact() => Glyphs.web,
    Compaction() => Glyphs.compact,
    _ => Glyphs.alert,
  };

  static String _whatOf(ThreadItem item) => switch (item) {
    ToolCall(:final name) => name,
    Thinking() => 'Thinking',
    Notice(:final text) => text,
    TooLarge() => 'Too large to show',
    Artifact(:final title) => title,
    Compaction() => 'Compacted',
    YourMessage(:final text) || AgentMessage(:final text) => text,
    // Never in a run: each is a piece of its own.
    Asked() => 'Allow? sent to you',
    Stopped() => 'Stopped',
  };

  static InfoDetail? _detailOf(ThreadItem item) => switch (item) {
    ToolCall(summary: final summary?) => InfoDetail.code(summary),
    Thinking(:final text) when text.trim().isNotEmpty => InfoDetail.quote(
      text.trim().split('\n').first,
    ),
    _ => null,
  };
}

/// What an information line says after what happened: code, a quote, or
/// plain words (app.css's `.info code`, `q` and `span`).
@immutable
class InfoDetail {
  const InfoDetail.code(this.text) : _kind = _Detail.code;
  const InfoDetail.quote(this.text) : _kind = _Detail.quote;
  const InfoDetail.plain(this.text) : _kind = _Detail.plain;

  final String text;
  final _Detail _kind;
}

enum _Detail { code, quote, plain }

/// An information line's parts, laid out as app.css's `.info`: a 14 px icon,
/// what happened in medium weight, and the detail, which is cut short first.
class InfoLineRow extends StatelessWidget {
  const InfoLineRow({
    super.key,
    required this.glyph,
    required this.what,
    this.detail,
    this.when,
    this.warn = false,
  });

  final GlyphData glyph;
  final String what;
  final InfoDetail? detail;

  /// When it happened, after the detail.
  final String? when;

  /// Whether it is a line about something that needed you (app.css's
  /// `.info.warn`): its icon on the accent, and what happened darker.
  final bool warn;

  /// The style of quoted words: Literata, italic (app.css's `.info q`).
  static TextStyle quoted(BuildContext context) => TextStyle(
    fontFamily: Fonts.read,
    fontStyle: FontStyle.italic,
    fontSize: FontSizes.s,
    height: 1.3,
    color: Palette.of(context).ink3,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    return DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: FontSizes.s,
        height: 1.35,
        color: palette.ink3,
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: LineBox(
        fontSize: FontSizes.s,
        height: 1.35,
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Glyph(
                glyph,
                size: 14,
                color: warn ? palette.accent : palette.ink4,
              ),
              const SizedBox(width: 8),
              // What happened keeps its room; the detail is cut short first.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(0, constraints.maxWidth - 22),
                ),
                child: Text(
                  what,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: warn ? palette.ink2 : null,
                  ),
                ),
              ),
              if (detail != null)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      detail.text,
                      style: switch (detail._kind) {
                        _Detail.code => const TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 11.5,
                        ),
                        _Detail.quote => quoted(context),
                        _Detail.plain => null,
                      },
                    ),
                  ),
                ),
              if (when case final time?)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(time),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
