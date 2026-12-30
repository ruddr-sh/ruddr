import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import 'window_keys.dart' show Keys;
import 'window_place.dart';

// Whether the code's long lines wrap (review-speed/p4 n3), as an editor's
// word wrap does: on, a line longer than the room after the gutter goes on
// in rows under it, each past its first under the line's own indent, cut
// after a space or a mark where it can be, else at the room's end; off,
// each line is one row and the code scrolls sideways. One choice for the
// review's code and Files', on the desktop and the phone, which this device
// keeps, on until you turn it off: Wrap in the code's head, or Alt+Z on the
// desktop, as VS Code's key.

/// How a pane's lines of code stand across it: wrapped at [width], the room
/// after its gutter, or not, as [wraps] has it; a column of its type
/// [advance] wide, both in a line's own pixels; and its type, [style] at
/// [scaler], which a line with a character outside [isOneColumn]'s is
/// measured in; and how many of its pane's pixels a line's pixel stands,
/// [zoom]: the desktop's at the review's real size ([codeScale]), the
/// phone's at its own.
@immutable
class CodeWrap {
  const CodeWrap({
    required this.wraps,
    required this.width,
    required this.advance,
    this.style,
    this.scaler = TextScaler.noScaling,
    this.zoom = 1,
    this.hangs = 0,
  });

  /// Before its pane is laid out: each line one row, none measured.
  static const none = CodeWrap(
    wraps: false,
    width: double.infinity,
    advance: 0,
  );

  final bool wraps;
  final double width;
  final double advance;
  final TextStyle? style;
  final TextScaler scaler;
  final double zoom;

  /// How many letters past its line's own indent a row that goes on stands:
  /// none beside a gutter, whose numbers tell a line from a row, and two where
  /// nothing else does, as in a message's code (scroll.md, *What's wider than
  /// its room*).
  final int hangs;

  /// How far in the rows after its first stand, in letters, of a line that
  /// starts with [indent] of them: past half the room, as far as they'd stand
  /// with none, if any does.
  int hangOf(int indent) {
    for (final hang in [indent + hangs, hangs]) {
      if (hang * 2 <= columns) return hang;
    }
    return 0;
  }

  /// How many columns of its type a row holds: one at least.
  int get columns => advance <= 0 || !width.isFinite
      ? 1 << 30
      : math.max(1, (width / advance + 1e-6).floor());

  /// As it stands with its lines wrapped, whichever way they are.
  CodeWrap get wrapped => wraps ? this : wrappedAt(width);

  /// As it stands with its lines wrapped at [width].
  CodeWrap wrappedAt(double width) => CodeWrap(
    wraps: true,
    width: width,
    advance: advance,
    style: style,
    scaler: scaler,
    zoom: zoom,
    hangs: hangs,
  );

  /// As it wraps a row standing [inset] in from its pane's sides, in the
  /// pane's pixels ([CodeLine.inset]; A365): at the room the row leaves.
  CodeWrap within(EdgeInsets inset) => inset.horizontal <= 0 || !width.isFinite
      ? this
      : CodeWrap(
          wraps: wraps,
          width: math.max(0, width - inset.horizontal / zoom),
          advance: advance,
          style: style,
          scaler: scaler,
          zoom: zoom,
          hangs: hangs,
        );

  @override
  bool operator ==(Object other) =>
      other is CodeWrap &&
      other.wraps == wraps &&
      other.width == width &&
      other.advance == advance &&
      other.style == style &&
      other.scaler == scaler &&
      other.zoom == zoom &&
      other.hangs == hangs;

  @override
  int get hashCode =>
      Object.hash(wraps, width, advance, style, scaler, zoom, hangs);
}

/// A line's rows as its pane wraps it ([CodeWrap]): where each after its
/// first starts, by its text's code units; how far in those stand, under
/// the line's own indent; and how wide the line stands whole, unwrapped,
/// both in a line's own pixels.
@immutable
class CodeRows {
  const CodeRows(this.starts, {required this.width, this.hang = 0});

  final List<int> starts;
  final double width;
  final double hang;

  /// How many rows it takes.
  int get count => starts.length + 1;

  /// Where row [row] of [text] starts and ends, by its code units.
  (int, int) rangeOf(int row, String text) => (
    row == 0 ? 0 : starts[row - 1],
    row < starts.length ? starts[row] : text.length,
  );

  /// The row the code unit [at] stands in.
  int rowOf(int at) {
    var row = 0;
    while (row < starts.length && starts[row] <= at) {
      row++;
    }
    return row;
  }

  @override
  bool operator ==(Object other) =>
      other is CodeRows &&
      listEquals(other.starts, starts) &&
      other.width == width &&
      other.hang == hang;

  @override
  int get hashCode => Object.hash(Object.hashAll(starts), width, hang);
}

/// Whether [unit], a code unit of a line, takes one column of the code's
/// type, as its font draws it: a tab, which Flutter draws as a space, and
/// the printable characters of ASCII and of Latin-1 and Latin Extended-A.
/// A line with any other, a wide character as a CJK one or an emoji, is
/// measured ([lineRowsOf]).
bool isOneColumn(int unit) =>
    unit == 0x09 ||
    (unit >= 0x20 && unit < 0x7F) ||
    (unit >= 0xA0 && unit < 0x180);

/// [text]'s rows as [wrap] has them: worked out in its type's columns, or,
/// for a line with a character outside them ([isOneColumn]), measured as
/// its type lays it out.
CodeRows lineRowsOf(String text, CodeWrap wrap) {
  for (var at = 0; at < text.length; at++) {
    if (!isOneColumn(text.codeUnitAt(at))) return _measuredRows(text, wrap);
  }
  final width = text.length * wrap.advance;
  if (!wrap.wraps || text.length <= wrap.columns) {
    return CodeRows(const [], width: width);
  }
  final columns = wrap.columns;
  final indent = _indentOf(text);
  final hang = wrap.hangOf(indent);
  final starts = <int>[];
  var start = 0;
  var room = columns;
  while (text.length - start > room) {
    start = _breakIn(
      text,
      starts.isEmpty ? math.max(start, indent) : start,
      start + room,
    );
    starts.add(start);
    room = columns - hang;
  }
  return CodeRows(starts, width: width, hang: hang * wrap.advance);
}

/// [rows], [text]'s as [wrap] has them, with [ends] of room past its
/// text on its last row, as show diff takes on its check's line (A150): a
/// row more, holding none of its text, once its last row hasn't that room.
/// Unwrapped, as they are: its pane scrolls sideways past its text to it.
CodeRows withEndsRoom(CodeRows rows, String text, CodeWrap wrap, double ends) {
  if (!wrap.wraps || ends <= 0 || !wrap.width.isFinite) return rows;
  final last = rows.count - 1;
  final (from, to) = rows.rangeOf(last, text);
  final width =
      (last > 0 ? rows.hang : 0) + widthIn(text.substring(from, to), wrap);
  if (width + ends <= wrap.width) return rows;
  return CodeRows(
    [...rows.starts, text.length],
    width: rows.width,
    hang: rows.hang,
  );
}

/// How wide [text], a row of a line, stands in [wrap]'s type: in its
/// columns, or measured as its type lays it out ([isOneColumn]).
double widthIn(String text, CodeWrap wrap) {
  if (text.codeUnits.every(isOneColumn)) return text.length * wrap.advance;
  final style = wrap.style;
  if (style == null) return 0;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: wrap.scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The place between [text]'s characters, a row of a line, nearest
/// [along] across it in [wrap]'s type, as [widthIn] measures it: in its
/// columns, or as its type lays it out ([isOneColumn]).
int offsetNear(String text, double along, CodeWrap wrap) {
  if (along <= 0 || text.isEmpty) return 0;
  final style = wrap.style;
  if (text.codeUnits.every(isOneColumn) || style == null) {
    if (wrap.advance <= 0) return 0;
    return (along / wrap.advance).round().clamp(0, text.length);
  }
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: wrap.scaler,
    maxLines: 1,
  )..layout();
  final offset = painter.getPositionForOffset(Offset(along, 0)).offset;
  painter.dispose();
  return offset.clamp(0, text.length);
}

/// [text]'s rows as its type lays it out, for a line with a character
/// outside the columns ([isOneColumn]): as Flutter's own paragraph breaks
/// it at the row's room, whatever way its words run, as an Arabic line's
/// do, and never between a character's two halves; its first row at the
/// whole room, the rest at the room past its indent.
CodeRows _measuredRows(String text, CodeWrap wrap) {
  final style = wrap.style;
  if (style == null) return const CodeRows([], width: 0);
  TextPainter laidOut(String text, double room) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: wrap.scaler,
  )..layout(maxWidth: room);
  final whole = laidOut(text, double.infinity);
  final width = whole.width;
  whole.dispose();
  if (!wrap.wraps || width <= wrap.width) {
    return CodeRows(const [], width: width);
  }
  final hang = wrap.hangOf(_indentOf(text)) * wrap.advance;
  // Where each of [painter]'s lines after its first starts, [from] on.
  Iterable<int> breaks(TextPainter painter, String text, int from) sync* {
    var at = 0;
    while (true) {
      final end = painter.getLineBoundary(TextPosition(offset: at)).end;
      if (end <= at || end >= text.length) return;
      yield from + end;
      at = end;
    }
  }

  final first = laidOut(text, wrap.width);
  final second = breaks(first, text, 0).firstOrNull;
  first.dispose();
  if (second == null) return CodeRows(const [], width: width);
  final rest = text.substring(second);
  final after = laidOut(rest, math.max(1, wrap.width - hang));
  final starts = [second, ...breaks(after, rest, second)];
  after.dispose();
  return CodeRows(starts, width: width, hang: hang);
}

/// How many spaces and tabs [text] starts with.
int _indentOf(String text) {
  var at = 0;
  while (at < text.length &&
      (text.codeUnitAt(at) == 0x20 || text.codeUnitAt(at) == 0x09)) {
    at++;
  }
  return at;
}

/// Where a row that can reach [end] ends: at the last place past [from] a
/// row can start at ([_startsRow]), else at [end], cutting a word.
int _breakIn(String text, int from, int end) {
  if (end >= text.length) return end;
  for (var at = end; at > from; at--) {
    if (_startsRow(text, at)) return at;
  }
  return end;
}

/// The marks a row can end after, as an editor's word wrap breaks after
/// them (VS Code's `wordWrapBreakAfterCharacters`, its ASCII ones), and
/// those it can start before.
const _endsAfter = {
  0x20, 0x09, 0x7D, 0x29, 0x5D, 0x3F, 0x7C, 0x2F, 0x26, 0x2E, 0x2C, 0x3B, //
};
const _startsBefore = {0x28, 0x5B, 0x7B, 0x2B};

/// Whether a row can start at [at] of [text]: after a space or a mark it
/// can end after, or before a mark it can start before, never before a
/// space, which ends the row before it.
bool _startsRow(String text, int at) {
  final last = text.codeUnitAt(at - 1), next = text.codeUnitAt(at);
  if (next == 0x20 || next == 0x09) return false;
  return _endsAfter.contains(last) || _startsBefore.contains(next);
}

/// How wide a column of the code's type stands, [style] at [scaler].
double codeAdvanceOf(TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: '0' * 64, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final advance = painter.width / 64;
  painter.dispose();
  return advance;
}

/// The part of [span] from code unit [range]'s first to its last, each
/// piece of it in its own style: a row of a wrapped line (A134).
TextSpan codeSliceOf(InlineSpan span, (int, int) range) {
  final (from, to) = range;
  var at = 0;
  InlineSpan? cut(InlineSpan each) {
    if (each is! TextSpan) {
      // A placeholder stands for one code unit.
      at++;
      return at > from && at <= to ? each : null;
    }
    String? text;
    if (each.text case final own?) {
      final start = at;
      at += own.length;
      if (at > from && start < to) {
        text = own.substring(
          math.max(from, start) - start,
          math.min(to, at) - start,
        );
      }
    }
    final children = [
      for (final child in each.children ?? const <InlineSpan>[]) ?cut(child),
    ];
    if (text == null && children.isEmpty) return null;
    return TextSpan(
      text: text,
      style: each.style,
      children: children.isEmpty ? null : children,
      recognizer: each.recognizer,
      mouseCursor: each.mouseCursor,
      onEnter: each.onEnter,
      onExit: each.onExit,
    );
  }

  return switch (cut(span)) {
    final TextSpan whole => whole,
    final other? => TextSpan(children: [other]),
    null => TextSpan(text: '', style: span.style),
  };
}

/// [child], a pane of code whose lines don't wrap, scrolled sideways by
/// [controller] as far as its widest line, [width] across with its gutter,
/// stands past it (review-speed/p4 n3): by a drag across, the wheel with
/// Shift held, or a trackpad's swipe. Its lines follow it as they paint
/// ([CodeAcross]), with no layout, their gutter standing where it is.
class CodeSideways extends StatelessWidget {
  const CodeSideways({
    super.key,
    required this.controller,
    required this.width,
    required this.child,
  });

  final ScrollController controller;
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scrollable(
    axisDirection: AxisDirection.right,
    controller: controller,
    viewportBuilder: (context, position) =>
        _SidewaysPort(position: position, width: width, child: child),
  );
}

/// The sideways scroll's viewport. As every viewport does, it counts one
/// level deeper what scrolls inside it, the code's list down, so that the
/// bar across its foot hears its own scroll alone, never how far down the
/// code stands (L294).
class _SidewaysPort extends SingleChildRenderObjectWidget {
  const _SidewaysPort({
    required this.position,
    required this.width,
    required super.child,
  });

  final ViewportOffset position;
  final double width;

  @override
  SingleChildRenderObjectElement createElement() => _SidewaysPortElement(this);

  @override
  _RenderSidewaysPort createRenderObject(BuildContext context) =>
      _RenderSidewaysPort(position, width);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSidewaysPort renderObject,
  ) {
    renderObject
      ..position = position
      ..width = width;
  }
}

class _SidewaysPortElement extends SingleChildRenderObjectElement
    with NotifiableElementMixin, ViewportElementMixin {
  _SidewaysPortElement(_SidewaysPort super.widget);
}

/// Lays [child] out where it stands, and tells its scroll how far it
/// reaches across past it.
///
/// Where it stood across as a wider room left it less to scroll, it stands
/// again once the room narrows, until a scroll moves it: so a review given
/// the window, whose lines it then holds whole, docks back as far across
/// as it stood (A353), as the same code in both.
class _RenderSidewaysPort extends RenderProxyBox {
  _RenderSidewaysPort(this._position, this._width);

  ViewportOffset _position;
  set position(ViewportOffset value) {
    if (identical(value, _position)) return;
    if (attached) {
      _position.removeListener(_scrolled);
      value.addListener(_scrolled);
    }
    _position = value;
    _held = null;
    markNeedsLayout();
  }

  double _width;
  set width(double value) {
    if (value == _width) return;
    _width = value;
    markNeedsLayout();
  }

  /// How far across it stood as the room it's laid out in last left it
  /// less to scroll, cut to what that room reaches as it's laid out; none
  /// once it stands there again, or a scroll moved it. Its layout's cuts
  /// tell no listener, and bring the scroll into its range at once, so
  /// that it never glides back into it: only a scroll tells its listeners.
  double? _held;

  void _scrolled() => _held = null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position.addListener(_scrolled);
  }

  @override
  void detach() {
    _position.removeListener(_scrolled);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    final reach = math.max(0.0, _width - size.width);
    if (_position case final ScrollPosition position when position.hasPixels) {
      final at = position.pixels;
      if (at > reach) {
        _held = math.max(_held ?? at, at);
        position.correctBy(reach - at);
      } else if (_held case final held? when held > at && reach > at) {
        position.correctBy(math.min(held, reach) - at);
        if (held <= reach) _held = null;
      }
    }
    _position.applyViewportDimension(size.width);
    _position.applyContentDimensions(0, reach);
  }
}

/// [child], a line's text, laid out whole across, as long as it is, and
/// drawn as far across as [controller] scrolls it, cut at its own edges:
/// [factor] of its own pixels for each of the scroll's (review-speed/p4
/// n3). It follows the scroll as it paints, with no layout.
class CodeAcross extends SingleChildRenderObjectWidget {
  const CodeAcross({
    super.key,
    required this.controller,
    this.factor = 1,
    required super.child,
  });

  final ScrollController controller;
  final double factor;

  @override
  RenderCodeAcross createRenderObject(BuildContext context) =>
      RenderCodeAcross(controller, factor);

  @override
  void updateRenderObject(BuildContext context, RenderCodeAcross renderObject) {
    renderObject
      ..controller = controller
      ..factor = factor;
  }
}

class RenderCodeAcross extends RenderProxyBox {
  RenderCodeAcross(this._controller, this._factor);

  ScrollController _controller;
  set controller(ScrollController value) {
    if (identical(value, _controller)) return;
    if (attached) {
      _controller.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _controller = value;
    markNeedsPaint();
  }

  double _factor;
  set factor(double value) {
    if (value == _factor) return;
    _factor = value;
    markNeedsPaint();
  }

  /// How far across its text stands scrolled, in its own pixels.
  double get across =>
      _controller.hasClients ? _controller.offset * _factor : 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _controller.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(
      BoxConstraints(
        minHeight: constraints.minHeight,
        maxHeight: constraints.maxHeight,
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(Size(constraints.maxWidth, child.size.height));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final height = child
        .getDryLayout(
          BoxConstraints(
            minHeight: constraints.minHeight,
            maxHeight: constraints.maxHeight,
          ),
        )
        .height;
    return constraints.constrain(Size(constraints.maxWidth, height));
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final across = this.across;
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) =>
          context.paintChild(child, offset.translate(-across, 0)),
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: Offset(-across, 0),
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(-across, 0, 0, 1);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// Wrap, in a code view's head (review-speed/p4 n3): pressed while the
/// code's long lines wrap, on the raised ground, as Whole file is beside it
/// (page 93, rule 24: the accent is for what needs you); a click, or Alt+Z
/// from the code on
/// the desktop ([codeWrapKey]), turns it off or on again, for every code
/// view on this device. Its tip names its key on the desktop, not on the
/// [phone].
class CodeWrapButton extends ConsumerWidget {
  const CodeWrapButton({super.key, this.phone = false, this.onPage = false});

  final bool phone;

  /// Whether what shows is a Markdown file's page (design page 143): faded, in
  /// its place, its tip saying why ([onPageTip]).
  final bool onPage;

  static const label = 'Wrap long lines';
  static const onPageTip = 'A page always wraps';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wraps = ref.watch(codeWrapsProvider);
    return IconButtonGhost(
      glyph: Glyphs.wrap,
      label: label,
      tip: onPage ? onPageTip : null,
      keys: phone || onPage ? null : Keys.wrap,
      pressed: wraps,
      onPressed: onPage ? null : ref.read(codeWrapsProvider.notifier).toggle,
    );
  }
}

/// Whether [event], a key the code heard, is Wrap's ([Keys.wrap]), which it
/// then turns off or on, but [onPage], a Markdown file's, which always wraps.
bool codeWrapKey(WidgetRef ref, KeyEvent event, {bool onPage = false}) {
  if (event is! KeyDownEvent ||
      !Keys.wrap.accepts(event, HardwareKeyboard.instance)) {
    return false;
  }
  if (!onPage) ref.read(codeWrapsProvider.notifier).toggle();
  return true;
}

/// The file this device keeps whether code wraps in, beside the window's
/// other files ([keptFileHere]).
class CodeWrapFile with KeptWhole<bool> {
  CodeWrapFile(this.file);

  final File file;

  /// `code_wrap.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static CodeWrapFile? here() => switch (keptFileHere('code_wrap.json')) {
    final file? => CodeWrapFile(file),
    null => null,
  };

  /// Whether code wraps, as kept; on while nothing is, or what's kept
  /// can't be read as it.
  @override
  Future<bool> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return true;
    }
  }

  /// Keeps [wraps], whole or not at all ([writeWhole]).
  @override
  Future<void> write(bool wraps) => writeWhole(file, encode(wraps));

  /// [kept] as whether code wraps; on for what says neither.
  static bool decode(String kept) {
    try {
      if (jsonDecode(kept) case {'wraps': final bool wraps}) return wraps;
    } on FormatException {
      // Not a choice.
    }
    return true;
  }

  static String encode(bool wraps) => jsonEncode({'wraps': wraps});
}

/// Where this device keeps whether code wraps, which `main` sets; none in
/// tests, unless one gives it.
final codeWrapFileProvider = Provider<CodeWrapFile?>((ref) => null);

/// Whether code wrapped as the window starts, as kept ([CodeWrapFile]),
/// which `main` sets: on until you turn it off.
final codeWrapsAtStartProvider = Provider<bool>((ref) => true);

/// Whether the code's long lines wrap, on this device, kept for the next
/// window.
final codeWrapsProvider = NotifierProvider<CodeWraps, bool>(CodeWraps.new);

class CodeWraps extends Notifier<bool> {
  @override
  bool build() => ref.read(codeWrapsAtStartProvider);

  /// Wraps the code's long lines, or no longer does, kept for the next
  /// window.
  void toggle() {
    final wraps = state = !state;
    ref.read(codeWrapFileProvider)?.keep(wraps);
  }

  /// Once every change so far is kept.
  @visibleForTesting
  Future<void> kept() =>
      ref.read(codeWrapFileProvider)?.written ?? Future.value();
}
