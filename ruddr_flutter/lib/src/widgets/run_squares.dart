import 'dart:math' as math;

import 'package:flutter/services.dart' show KeyUpEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/review_checks.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart' show Radii;
import 'tip.dart';
import 'width_builder.dart';

/// A square for each of a job's [runs], in their order (github.md, *The Checks list
/// says how far they are, then each job*; design page 163's `.jm`), so that each
/// keeps its place as it ends: green for one that passed, hollow while it runs,
/// faint while it waits its turn, red for one that failed, hollow and red for one
/// cancelled, and a dot for one that was skipped or says nothing. One turns in its
/// place (motion.md, *The rule*), from where it stands where it hadn't got there.
///
/// It's one thing drawn, however many it has. Resting on one says it, [said], in a
/// tip, and a click tells [onRun] its id. They're one stop for the keyboard, whose
/// arrows go through them and Enter clicks, and for a screen reader, which hears
/// each by [said] as it goes on or back. On the phone, where one is too small for a
/// finger, a tap on any does what [onWhole] does.
class RunSquares extends StatefulWidget {
  const RunSquares({
    super.key,
    required this.job,
    required this.runs,
    required this.said,
    required this.onRun,
    this.onWhole,
  });

  /// The job's name.
  final String job;
  final List<ReviewChecksRow> runs;

  /// What it says of a run, built where it's shown, as its time goes on.
  final String Function(
    BuildContext context,
    WidgetRef ref,
    ReviewChecksRow run,
  )
  said;
  final ValueChanged<String>? onRun;
  final VoidCallback? onWhole;

  @override
  State<RunSquares> createState() => _RunSquaresState();
}

class _RunSquaresState extends State<RunSquares>
    with SingleTickerProviderStateMixin {
  late final _turns = AnimationController(vsync: this, value: 1);
  late final _turned = Motion.curved(_turns);

  /// How each that turns looked as it began to, by its id and by its name, which one
  /// asked again keeps under another id; empty at rest.
  var _from = const <String, _Look>{};

  /// The one the arrows are at.
  String? _at;

  /// Where the pointer is on them, or last was, and whether it still is: what stands
  /// there is the one it's on, whichever run that is by now.
  Offset? _pointed;
  var _hovers = false;
  var _focused = false;

  @override
  void didUpdateWidget(RunSquares old) {
    super.didUpdateWidget(old);
    if (identical(old.runs, widget.runs)) return;
    // One asked again comes under another id, and by its name it's the same.
    if (_at != null && widget.runs.every((run) => run.id != _at)) {
      final name = old.runs.where((run) => run.id == _at).firstOrNull?.name;
      _at = widget.runs.where((run) => run.name == name).firstOrNull?.id;
    }
    final palette = Palette.of(context);
    final looks = {
      for (final run in old.runs) ...{
        run.name: _lookOf(run, palette),
        run.id: _lookOf(run, palette),
      },
    };
    final turns = widget.runs.any(
      (run) => (looks[run.id] ?? looks[run.name]) != _Look.of(run, palette),
    );
    if (!turns) return;
    _from = looks;
    _turns
      ..duration = Motion.of(context).short
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _turned.dispose();
    _turns.dispose();
    super.dispose();
  }

  /// How [run] looks now, on its way to how it stands.
  _Look _lookOf(ReviewChecksRow run, Palette palette) {
    final to = _Look.of(run, palette);
    if (_turns.isCompleted) return to;
    return _Look.lerp(
      _from[run.id] ?? _from[run.name] ?? const _Look(),
      to,
      _turned.value,
    );
  }

  /// Where the arrows are: at the first that failed or was cancelled until they
  /// move, else the first that goes, else the first.
  int get _here {
    final runs = widget.runs;
    final at = runs.indexWhere((run) => run.id == _at);
    if (at >= 0) return at;
    final failed = runs.indexWhere((run) => run.notSuccessful);
    if (failed >= 0) return failed;
    return math.max(
      0,
      runs.indexWhere(
        (run) => run.state == ReviewChecksState.running && !run.waiting,
      ),
    );
  }

  void _goes(int by) {
    final at = _here + by;
    if (at < 0 || at >= widget.runs.length) return;
    setState(() => _at = widget.runs[at].id);
  }

  KeyEventResult _onKey(KeyEvent event, int columns) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final last = widget.runs.length - 1;
    final here = _here;
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => here + 1,
      LogicalKeyboardKey.arrowLeft => here - 1,
      LogicalKeyboardKey.arrowDown => here + columns,
      LogicalKeyboardKey.arrowUp => here - columns,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => last,
      LogicalKeyboardKey.enter ||
      LogicalKeyboardKey.numpadEnter ||
      LogicalKeyboardKey.space => null,
      _ => -1,
    };
    if (to == null) {
      widget.onRun?.call(widget.runs[here].id);
      return KeyEventResult.handled;
    }
    // Past its first and its last, an arrow is the list's.
    if (to < 0 || to > last) return KeyEventResult.ignored;
    _goes(to - here);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final palette = Palette.of(context);
    final size = phone ? _Squares.onPhone : _Squares.onDesktop;
    final runs = widget.runs;
    return WidthBuilder(
      builder: (context, width) {
        final columns = size.columnsIn(width);
        int? indexAt(Offset? at) {
          final index = at == null ? null : size.at(at, columns);
          return index != null && index < runs.length ? index : null;
        }

        final pointed = indexAt(_pointed);
        final over = _hovers ? pointed : null;
        final squares = CustomPaint(
          size: Size(width, size.heightOf(runs.length, columns)),
          painter: _SquaresPainter(
            runs: runs,
            lookOf: (run) => _lookOf(run, palette),
            size: size,
            columns: columns,
            marked: _focused ? _here : over ?? -1,
            mark: palette.ink,
            turned: _turned,
          ),
        );
        if (phone) {
          return _Heard(
            job: widget.job,
            run: runs[_here],
            said: widget.said,
            before: _here > 0 ? runs[_here - 1] : null,
            after: _here < runs.length - 1 ? runs[_here + 1] : null,
            onGo: _goes,
            onTap: widget.onWhole,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: widget.onWhole,
              child: squares,
            ),
          );
        }
        return Focus(
          onFocusChange: (focused) => setState(
            () => _focused =
                focused &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional,
          ),
          onKeyEvent: (_, event) => _onKey(event, columns),
          child: _Heard(
            job: widget.job,
            run: runs[_here],
            said: widget.said,
            before: _here > 0 ? runs[_here - 1] : null,
            after: _here < runs.length - 1 ? runs[_here + 1] : null,
            onGo: _goes,
            onTap: () => widget.onRun?.call(runs[_here].id),
            child: MouseRegion(
              cursor: over == null
                  ? MouseCursor.defer
                  : SystemMouseCursors.click,
              // As a list's rows, it takes the pointer as that moves over it, not
              // as the list scrolls under it.
              onHover: (event) {
                final at = event.localPosition;
                final same = _hovers && indexAt(at) == indexAt(_pointed);
                _pointed = at;
                if (!same) setState(() => _hovers = true);
              },
              onExit: (_) => setState(() {
                _hovers = false;
                // Its tip goes on saying the one it left, while it goes.
                if (indexAt(_pointed) == null) _pointed = null;
              }),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapUp: (tap) {
                  if (indexAt(tap.localPosition) case final index?) {
                    widget.onRun?.call(runs[index].id);
                  }
                },
                child: Consumer(
                  builder: (context, ref, child) => Tip(
                    // Past the last of them it says none.
                    tip: _pointed != null && pointed == null
                        ? ''
                        : widget.said(context, ref, runs[pointed ?? _here]),
                    excludeFromSemantics: true,
                    clears: true,
                    child: child!,
                  ),
                  child: squares,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The squares as a screen reader hears them: their [job], then the [run] it's at,
/// and the ones [before] and [after] it as it goes to them.
class _Heard extends ConsumerWidget {
  const _Heard({
    required this.job,
    required this.run,
    required this.said,
    required this.before,
    required this.after,
    required this.onGo,
    required this.onTap,
    required this.child,
  });

  final String job;
  final ReviewChecksRow run;
  final String Function(
    BuildContext context,
    WidgetRef ref,
    ReviewChecksRow run,
  )
  said;
  final ReviewChecksRow? before;
  final ReviewChecksRow? after;
  final ValueChanged<int> onGo;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String? says(ReviewChecksRow? run) =>
        run == null ? null : said(context, ref, run);
    return Semantics(
      container: true,
      label: '$job, each run',
      value: says(run),
      decreasedValue: says(before),
      increasedValue: says(after),
      onDecrease: before == null ? null : () => onGo(-1),
      onIncrease: after == null ? null : () => onGo(1),
      onTap: onTap,
      child: child,
    );
  }
}

/// How large the squares stand, and how far apart.
enum _Squares {
  onDesktop(across: 6, apart: 2, corner: Radii.runSquare),
  onPhone(across: 9, apart: 3, corner: Radii.runSquareOnPhone);

  const _Squares({
    required this.across,
    required this.apart,
    required this.corner,
  });

  final double across;
  final double apart;
  final double corner;

  double get _step => across + apart;

  int columnsIn(double width) => math.max(1, (width + apart) ~/ _step);

  double heightOf(int count, int columns) =>
      (count / columns).ceil() * _step - apart;

  Rect squareOf(int index, int columns) =>
      Offset(index % columns * _step, index ~/ columns * _step) &
      Size.square(across);

  /// The one [at] is on, with half of what's between it and the next, so that the
  /// pointer is always on one; null past the last of a row.
  int? at(Offset at, int columns) {
    final column = math.max(0, (at.dx + apart / 2) ~/ _step);
    final row = math.max(0, (at.dy + apart / 2) ~/ _step);
    return column < columns ? row * columns + column : null;
  }
}

/// What a square is drawn with: what fills it, the line round its inside, and the
/// dot in its middle; none of what's null.
@immutable
class _Look {
  const _Look({this.fill, this.line, this.dot});

  factory _Look.of(ReviewChecksRow run, Palette palette) => switch (run.state) {
    ReviewChecksState.passed => _Look(
      fill: Color.lerp(palette.page, palette.positive, .58),
    ),
    ReviewChecksState.running when run.waiting => _Look(fill: palette.line2),
    ReviewChecksState.running => _Look(line: palette.ink2),
    ReviewChecksState.failed => _Look(fill: palette.negative),
    ReviewChecksState.cancelled => _Look(line: palette.negative),
    ReviewChecksState.skipped ||
    ReviewChecksState.neutral => _Look(dot: palette.ink3),
  };

  final Color? fill;
  final Color? line;
  final Color? dot;

  static _Look lerp(_Look from, _Look to, double t) => _Look(
    fill: _between(from.fill, to.fill, t),
    line: _between(from.line, to.line, t),
    dot: _between(from.dot, to.dot, t),
  );

  /// One that comes or goes fades in its own colour.
  static Color? _between(Color? from, Color? to, double t) => Color.lerp(
    from ?? to?.withValues(alpha: 0),
    to ?? from?.withValues(alpha: 0),
    t,
  );

  @override
  bool operator ==(Object other) =>
      other is _Look &&
      other.fill == fill &&
      other.line == line &&
      other.dot == dot;

  @override
  int get hashCode => Object.hash(fill, line, dot);
}

class _SquaresPainter extends CustomPainter {
  _SquaresPainter({
    required this.runs,
    required this.lookOf,
    required this.size,
    required this.columns,
    required this.marked,
    required this.mark,
    required Animation<double> turned,
  }) : super(repaint: turned);

  final List<ReviewChecksRow> runs;
  final _Look Function(ReviewChecksRow run) lookOf;
  final _Squares size;
  final int columns;

  /// The one with a line round it, as the pointer or the arrows are on it; less than
  /// none for none.
  final int marked;
  final Color mark;

  static const _line = 1.5;
  static const _dot = 1.2;

  @override
  void paint(Canvas canvas, Size _) {
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _line;
    final corner = Radius.circular(size.corner);
    for (final (index, run) in runs.indexed) {
      final look = lookOf(run);
      final square = size.squareOf(index, columns);
      if (look.fill case final color? when color.a > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(square, corner),
          fill..color = color,
        );
      }
      if (look.line case final color? when color.a > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            square.deflate(_line / 2),
            Radius.circular(Radii.inside(size.corner, _line / 2)),
          ),
          line..color = color,
        );
      }
      if (look.dot case final color? when color.a > 0) {
        canvas.drawCircle(square.center, _dot, fill..color = color);
      }
    }
    if (marked >= 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          size.squareOf(marked, columns).inflate(1 + _line / 2),
          Radius.circular(Radii.around(size.corner, 1 + _line / 2)),
        ),
        line..color = mark,
      );
    }
  }

  @override
  bool shouldRepaint(_SquaresPainter old) =>
      old.runs != runs ||
      old.size != size ||
      old.columns != columns ||
      old.marked != marked ||
      old.mark != mark;
}
