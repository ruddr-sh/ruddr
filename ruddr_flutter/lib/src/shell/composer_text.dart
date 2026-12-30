import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:textf/textf.dart';

import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import 'image_marks.dart';
import 'mentions.dart';

/// What you write in a composer, styled as you type (shell.md, *Formatted
/// messages*): textf styles bold, italics, strikethrough, inline code and
/// links as it reads them, and keeps their marks visible, muted (app.css's
/// `.cmp-field .mk`). Its marks that aren't Markdown, `++underline++`,
/// `==highlight==`, `^super^` and `~sub~`, stay plain, as do underscores
/// inside a word, as in snake_case, and a fenced code block's lines, where
/// `**` and `_` mean something else. Its text is what you typed, which Send
/// sends. An image's mark is drawn as its numbered marker (A66), and a
/// chip's, of [mentions], as its chip: a mention's (A85), and a skill's, a
/// command's or a file's you picked (A175), muted where the box's agent
/// doesn't list it ([listed]). A chip and its edges, drawn with no width,
/// are one piece in whatever it holds ([chipsApart]).
class ComposerText extends TextEditingController {
  ComposerText({String? text, this.mentions})
    : super.fromValue(
        text == null ? null : TextEditingValue(text: chipsApartIn(text)),
      );

  /// The mentions whose marks it draws as their chips.
  final MentionMarks? mentions;

  /// What it holds, as [next] has it, each chip one piece with its edges
  /// ([chipsApart]): the keyboard's writes, a paste, a pick and a draft
  /// brought back alike.
  @override
  set value(TextEditingValue next) =>
      super.value = chipsApart(value, next, marks: mentions, pressed: pressed);

  /// Whether you're pressing on its field: where the caret goes meanwhile is
  /// where you put it, and no key's step.
  bool pressed = false;

  /// The @ you are typing and what you typed after it, while the list it
  /// opens shows, which it draws semibold (design page 16's `.typing`); as
  /// for a `$`, a `/` or a `#`.
  TextRange? mentioning;

  /// Whether the agent the words are for takes a pick's chip as its chip,
  /// given what the field holds [before] it; one it doesn't is drawn muted,
  /// and goes as its words (design page 39, `#lists-codex`). Each takes it
  /// while none is set, and while it isn't known yet (null).
  bool? Function(ShortcutChip pick, String before)? listed;

  /// The project whose worktrees a file's chip shows its path inside
  /// ([shortPathOf]); none for its whole path.
  ProjectId? project;

  /// textf's own controller, which styles the text as [_readable] gives it.
  final _textf = TextfEditingController();

  /// The styles last drawn, one for each character, and what they were
  /// drawn from.
  List<TextStyle?>? _styles;
  (String, TextStyle, Palette, TextfOptionsData?)? _drawnFrom;

  @override
  void dispose() {
    _textf.dispose();
    super.dispose();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final field = style ?? const TextStyle();
    final palette = Palette.of(context);
    final from = (text, field, palette, TextfOptions.maybeOf(context));
    if (_styles == null || _drawnFrom != from) {
      _styles = _style(context, field, palette);
      _drawnFrom = from;
    }
    final styles = [..._styles!];
    if (mentioning case final typed?
        when typed.isValid && typed.end <= text.length) {
      for (var i = typed.start; i < typed.end; i++) {
        styles[i] = (styles[i] ?? const TextStyle()).copyWith(
          fontWeight: FontWeight.w600,
        );
      }
    }
    final composing = value.composing;
    // Only a range inside the text, as Flutter's own controller has it.
    if (withComposing &&
        value.isComposingRangeValid &&
        !composing.isCollapsed) {
      for (var i = composing.start; i < composing.end; i++) {
        final style = styles[i] ?? const TextStyle();
        styles[i] = style.copyWith(
          decoration: TextDecoration.combine([
            ?style.decoration,
            TextDecoration.underline,
          ]),
        );
      }
    }
    // One span for each run of characters drawn alike, an image's marker for
    // each of its marks, numbered in their order (A66), and a mention's chip
    // for each of its (A85), each between its edges (A698).
    final spans = <InlineSpan>[];
    var start = 0;
    var images = 0;
    void runTo(int end) {
      if (end <= start) return;
      spans.add(
        TextSpan(text: text.substring(start, end), style: styles[start]),
      );
    }

    for (var i = 0; i < text.length; i++) {
      if (isImageMark(text.codeUnitAt(i))) {
        runTo(i);
        spans.add(
          AmongWords(
            alignment: PlaceholderAlignment.middle,
            child: ImageMarker(number: ++images),
          ),
        );
        start = i + 1;
      } else if (mentions?.chipOf(text.codeUnitAt(i)) case final chip?) {
        runTo(i);
        spans.add(
          AmongWords(
            alignment: PlaceholderAlignment.middle,
            child: switch (chip) {
              final Mention mention => MentionChip(
                mention: mention,
                fontSize: field.fontSize,
              ),
              final ShortcutChip pick => ShortcutChipView(
                chip: pick,
                fontSize: field.fontSize,
                off: listed?.call(pick, text.substring(0, i)) == false,
                project: project,
              ),
            },
          ),
        );
        start = i + 1;
      } else if (_isEdgeAt(i)) {
        runTo(i);
        spans.add(_edge);
        start = i + 1;
      } else if (i > start && styles[i] != styles[start]) {
        runTo(i);
        start = i;
      }
    }
    runTo(text.length);
    return TextSpan(style: style, children: spans);
  }

  /// A chip's edge ([chipEdge]) as it's drawn: too narrow to see.
  static final _edge = TextSpan(
    text: String.fromCharCode(chipEdge),
    style: const TextStyle(fontSize: .01, letterSpacing: 0),
  );

  /// Whether what stands at [at] is a chip's edge.
  bool _isEdgeAt(int at) =>
      text.codeUnitAt(at) == chipEdge &&
      (at > 0 && isChipMark(text.codeUnitAt(at - 1)) ||
          at + 1 < text.length && isChipMark(text.codeUnitAt(at + 1)));

  /// The style of each character: textf's, its marks muted, and the field's
  /// own, null, where textf adds none and on a fenced code block's lines.
  List<TextStyle?> _style(
    BuildContext context,
    TextStyle field,
    Palette palette,
  ) => _stylesOf(_textf, context, text, field, palette);

  /// The style of each of [text]'s characters as a composer draws it, in
  /// [context]'s textf options ([ComposerMarks]): textf's, read by
  /// [textf], its marks muted, and [field]'s own, null, where textf adds
  /// none and on a fenced code block's lines.
  static List<TextStyle?> _stylesOf(
    TextfEditingController textf,
    BuildContext context,
    String text,
    TextStyle field,
    Palette palette,
  ) {
    textf.value = TextEditingValue(text: _readable(text));
    final drawn = _each(
      textf.buildTextSpan(context: context, style: field, withComposing: false),
      text.length,
    );
    final code = _codeOf(text);
    // textf draws a mark in the field's colour at 40%.
    final muted = field.color?.withValues(alpha: .4);
    return [
      for (var i = 0; i < text.length; i++)
        switch (drawn[i]) {
          _ when code[i] => null,
          final style? when muted != null && style.color == muted => TextStyle(
            color: palette.ink4,
          ),
          final style => style == field ? null : style,
        },
    ];
  }

  /// What textf drew each of [length] characters in, from [span]'s leaves.
  static List<TextStyle?> _each(InlineSpan span, int length) {
    final styles = List<TextStyle?>.filled(length, null);
    var at = 0;
    void visit(InlineSpan span, TextStyle? outer) {
      final style = span.style ?? outer;
      switch (span) {
        case TextSpan(:final text, :final children):
          for (var i = 0; i < (text?.length ?? 0) && at < length; i++) {
            styles[at++] = style;
          }
          for (final child in children ?? const <InlineSpan>[]) {
            visit(child, style);
          }
        default:
          // A widget takes one place.
          at++;
      }
    }

    visit(span, null);
    return styles;
  }

  /// [text] as textf should read it, the same length: its marks that aren't
  /// Markdown made plain, `++`, `==`, `^` and a single `~`, found as textf's
  /// own reading finds them, left to right, after its escapes; and so are
  /// underscores between two letters or digits, as in snake_case, which
  /// GitHub's Markdown reads as no mark.
  static String _readable(String text) {
    final chars = List.of(text.codeUnits);
    var i = 0;
    while (i < chars.length) {
      final char = chars[i];
      final next = i + 1 < chars.length ? chars[i + 1] : null;
      if (char == _backslash && _escapes.contains(next)) {
        i += 2;
      } else if (char == _underscore) {
        var end = i + 1;
        while (end < chars.length && chars[end] == _underscore) {
          end++;
        }
        // The whole characters on each side, one UTF-16 unit or two.
        if (i > 0 &&
            end < chars.length &&
            _endsInLetterOrDigit.hasMatch(
              text.substring(math.max(0, i - 2), i),
            ) &&
            _startsWithLetterOrDigit.hasMatch(
              text.substring(end, math.min(text.length, end + 2)),
            )) {
          chars.fillRange(i, end, _plain);
        }
        i = end;
      } else if (char == _tilde && next == _tilde) {
        // Strikethrough, which is Markdown's.
        i += 2;
      } else if (char == _tilde || char == _caret || char == chipEdge) {
        // A chip's edge is no space of yours, which would keep the marks
        // around the chip from styling it.
        chars[i++] = _plain;
      } else if ((char == _plus || char == _equals) && next == char) {
        chars[i++] = _plain;
        chars[i++] = _plain;
      } else {
        i++;
      }
    }
    return String.fromCharCodes(chars);
  }

  /// Whether each of [text]'s characters is on a fenced code block's line:
  /// from a line that, after any quote's marks and up to three spaces, opens
  /// with three backticks or tildes or more, through the one that closes it
  /// with as many of the same or more and nothing after them, or the text's
  /// end. A backtick fence's words hold no backtick, as Markdown's don't.
  static List<bool> _codeOf(String text) {
    final code = List.filled(text.length, false);
    String? fence;
    var start = 0;
    for (final line in text.split('\n')) {
      final end = start + line.length;
      final mark = _fence.firstMatch(line.replaceFirst(_quotes, ''));
      if (fence != null) {
        code.fillRange(start, end, true);
        if (mark != null &&
            mark[1]!.startsWith(fence) &&
            mark[2]!.trim().isEmpty) {
          fence = null;
        }
      } else if (mark != null &&
          !(mark[1]!.startsWith('`') && mark[2]!.contains('`'))) {
        code.fillRange(start, end, true);
        fence = mark[1];
      }
      start = end + 1;
    }
    return code;
  }
}

/// A line's quotes' marks: each `>`, after up to three spaces, with the space
/// or tab after it.
final _quotes = RegExp(r'^(?: {0,3}>[ \t]?)*');

/// A fence, after up to three spaces: three backticks or more, or three
/// tildes or more, and what follows on its line.
final _fence = RegExp(r'^ {0,3}(`{3,}|~{3,})([^\r]*)\r?$');

/// What textf escapes after a backslash.
final _escapes = r'*_~`+=^\[](){}'.codeUnits.toSet();

/// A whole letter or digit, in any script, ending or starting a run of
/// text: one UTF-16 unit, or two for one past the Basic Multilingual Plane.
final _endsInLetterOrDigit = RegExp(r'[\p{L}\p{M}\p{N}]$', unicode: true);
final _startsWithLetterOrDigit = RegExp(r'^[\p{L}\p{M}\p{N}]', unicode: true);

const _backslash = 0x5C, _underscore = 0x5F, _tilde = 0x7E, _caret = 0x5E;
const _plus = 0x2B, _equals = 0x3D;

/// A character textf reads as no mark of its own, in place of one.
const _plain = 0xE000;

/// The style of each of [text]'s characters as a composer draws it (shell.md,
/// *Formatted messages*), its marks muted ([ComposerText]), for words a
/// composer doesn't hold, as a Markdown page's block open where you read it
/// (A268): [context] stands under a [ComposerMarks], and [field] is the
/// style of the words around them, in their colour.
List<TextStyle?> composerStylesOf(
  BuildContext context,
  String text,
  TextStyle field,
) {
  final textf = TextfEditingController();
  try {
    return ComposerText._stylesOf(
      textf,
      context,
      text,
      field,
      Palette.of(context),
    );
  } finally {
    textf.dispose();
  }
}

/// [next], what a box's field is to hold after [had], with an edge on each
/// side of every chip's mark ([chipEdge]), whatever makes the change: the
/// keyboard, a pick, a paste, a drop or a draft (A698). A chip and its edges
/// are one piece, and every space beside it is one of yours, or one its pick
/// put there ([putIn]):
/// - a backspace or a delete that takes an edge, or the mark, takes the chip
///   whole, and nothing else of the words;
/// - the caret never stands inside it, nor does a selection end there: put
///   there, each goes to the side nearer, or, as a key steps in from one
///   side, out on the other. One [pressed] there stays on the side it's put;
/// - a chip never stands right against what would keep it from coming back as
///   itself, by [marks] ([chipsSpaced]).
TextEditingValue chipsApart(
  TextEditingValue had,
  TextEditingValue next, {
  MentionMarks? marks,
  bool pressed = false,
}) {
  if (next.text == had.text) {
    return _besideChips(next, from: pressed ? null : had.selection);
  }
  final edged = _isEdged(next.text) ? next : _edged(_withoutCut(had, next));
  return _besideChips(
    marks == null ? edged : chipsSpaced(edged, marks, had: had),
  );
}

/// [value], a field's, with a space beside each chip that the words right
/// against it would keep from coming back as itself, on that side
/// ([MentionMarks.spacesFor]; A698). A backspace or a delete on such a space
/// passes over it so: the space is back, and the caret, which [had] tells the
/// one from the other by, stands on its other side.
TextEditingValue chipsSpaced(
  TextEditingValue value,
  MentionMarks marks, {
  TextEditingValue? had,
}) {
  final text = value.text;
  if (!text.codeUnits.any(isMentionMark)) return value;
  // The words with no chip's edges, and where each of their units, or its
  // edge, starts in the field.
  final words = StringBuffer();
  final starts = <int>[];
  for (var at = 0; at < text.length; at++) {
    starts.add(at);
    if (at + 2 < text.length &&
        text.codeUnitAt(at) == chipEdge &&
        isChipMark(text.codeUnitAt(at + 1))) {
      words.write(text[at + 1]);
      at += 2;
    } else {
      words.write(text[at]);
    }
  }
  final spaces = {
    for (final at in marks.spacesFor(words.toString()))
      at < starts.length ? starts[at] : text.length,
  };
  if (spaces.isEmpty) return value;
  final spaced = StringBuffer();
  for (var at = 0; at <= text.length; at++) {
    if (spaces.contains(at)) spaced.write(' ');
    if (at < text.length) spaced.write(text[at]);
  }
  // One right where a space goes in stays before it, or goes [past] it.
  int moved(int offset, {bool past = false}) =>
      offset + spaces.where((at) => past ? at <= offset : at < offset).length;
  final selection = value.selection, composing = value.composing;
  final deletes =
      had != null &&
      text.length < had.text.length &&
      selection.isCollapsed &&
      had.selection == selection;
  return TextEditingValue(
    text: spaced.toString(),
    selection: selection.isValid
        ? selection.copyWith(
            baseOffset: moved(selection.baseOffset, past: deletes),
            extentOffset: moved(selection.extentOffset, past: deletes),
          )
        : selection,
    composing: composing.isValid && !composing.isCollapsed
        ? TextRange(
            start: moved(composing.start, past: true),
            end: moved(composing.end),
          )
        : TextRange.empty,
  );
}

/// [text], words with their chips' marks and no edge of theirs, as a field
/// holds them ([chipsApart]): each mark with edges of its own, a hair space
/// of yours beside it staying yours.
String chipsApartIn(String text) {
  if (!text.codeUnits.any(isChipMark)) return text;
  return String.fromCharCodes([
    for (final unit in text.codeUnits)
      if (isChipMark(unit)) ...[chipEdge, unit, chipEdge] else unit,
  ]);
}

/// Where what comes into a box goes in [value]: in place of what you
/// selected, or where you write, or after the words where you're not in it.
TextRange whereYouWrite(TextEditingValue value) => value.selection.isValid
    ? value.selection
    : TextRange.collapsed(value.text.length);

/// [value] with [came], a pick, a paste or a drop, in place of what's [at],
/// the caret after it (A698): one space before a chip it begins with, where a
/// letter or a digit stands right there, as an agent reads a file's name only
/// apart from a word; and one after a chip it ends with, or yours where one
/// follows, the caret past it. Each is a space like any of yours.
TextEditingValue putIn(TextEditingValue value, TextRange at, String came) {
  final before = at.textBefore(value.text);
  final after = at.textAfter(value.text);
  final lead =
      came.isNotEmpty &&
          isChipMark(came.codeUnitAt(0)) &&
          _endsInLetterOrDigit.hasMatch(
            before.substring(math.max(0, before.length - 2)),
          )
      ? ' '
      : '';
  final chip = came.isNotEmpty && isChipMark(came.codeUnitAt(came.length - 1));
  final space = chip && !after.startsWith(' ') ? ' ' : '';
  final put = '$lead${chipsApartIn(came)}';
  return TextEditingValue(
    text: '$before$put$space$after',
    selection: TextSelection.collapsed(
      offset: at.start + put.length + (chip ? 1 : 0),
    ),
  );
}

/// [parts], each a chip's mark or some words, as they go in a box after
/// [before]: a space between each and the next, and on each side of the
/// words, so that a link never runs into what's by it (A541).
String wordsApart(String before, List<String> parts) {
  final out = StringBuffer();
  var last = withoutChipEdges(before);
  for (final part in parts) {
    final words = part.length > 1 || !isChipMark(part.codeUnitAt(0));
    if ((words || out.isNotEmpty) &&
        last.isNotEmpty &&
        last.trimRight() == last) {
      out.write(' ');
    }
    out.write(last = words ? '$part ' : part);
  }
  return out.toString();
}

/// Whether each chip's mark in [text] has its edges, and no edge stands
/// without one: as a field's words stand, which nothing cut into.
bool _isEdged(String text) {
  final units = text.codeUnits;
  for (var at = 0; at < units.length; at++) {
    if (isChipMark(units[at])) return false;
    if (units[at] != chipEdge) continue;
    if (at + 2 >= units.length ||
        !isChipMark(units[at + 1]) ||
        units[at + 2] != chipEdge) {
      return false;
    }
    at += 2;
  }
  return true;
}

/// [next] without what the edit from [had] left of each chip it cut into: a
/// backspace or a delete that took an edge of one takes the whole of it, and
/// where one's mark went, its edges go. Words written in an edge's place, as
/// a keyboard's full stop, leave the chip whole.
TextEditingValue _withoutCut(TextEditingValue had, TextEditingValue next) {
  final was = had.text.codeUnits;
  if (!was.contains(chipEdge)) return next;
  final (:start, :end, :to) = _editOf(had.text, next);
  final gone = <int>{};
  for (final (mark, unit) in was.indexed) {
    // Whether the edit reached the chip, its edges with it.
    if (!isChipMark(unit) || start >= mark + 2 || end <= mark - 1) continue;
    final goes = to == start || (mark >= start && mark < end);
    for (final at in [mark - 1, if (goes) mark, mark + 1]) {
      if (at < start) gone.add(at);
      if (at >= end) gone.add(at - end + to);
    }
  }
  return gone.isEmpty ? next : withoutUnits(next, gone);
}

/// The edit that makes [next] of [was]: what stood from [start] to [end]
/// gave way to what stands from [start] to [to]. What follows the caret
/// followed it before, as a key, a pick and a paste leave it; else it's all
/// the two share at their ends.
({int start, int end, int to}) _editOf(String was, TextEditingValue next) {
  final now = next.text;
  final caret = next.selection;
  var after = caret.isValid && caret.isCollapsed
      ? now.length - caret.baseOffset
      : -1;
  if (after < 0 || !was.endsWith(now.substring(now.length - after))) {
    after = 0;
    while (after < math.min(was.length, now.length) &&
        was.codeUnitAt(was.length - after - 1) ==
            now.codeUnitAt(now.length - after - 1)) {
      after++;
    }
  }
  final most = math.min(was.length, now.length) - after;
  var start = 0;
  while (start < most && was.codeUnitAt(start) == now.codeUnitAt(start)) {
    start++;
  }
  return (start: start, end: was.length - after, to: now.length - after);
}

/// [value], what an edit left of a field's words, with an edge on each side of
/// every chip's mark where it took one, its selection and its composing region
/// where they were among its words, an end right after a mark past the edge put
/// there.
TextEditingValue _edged(TextEditingValue value) {
  final units = value.text.codeUnits;
  final edged = StringBuffer();
  final before = <int>[], after = <int>[];
  // Whether the unit before is an edge that no mark before it has.
  var free = false;
  for (var i = 0; i < units.length; i++) {
    final unit = units[i];
    if (!isChipMark(unit)) {
      edged.writeCharCode(unit);
      free = unit == chipEdge;
      continue;
    }
    if (!free) {
      edged.writeCharCode(chipEdge);
      before.add(i);
    }
    edged
      ..writeCharCode(unit)
      ..writeCharCode(chipEdge);
    if (i + 1 < units.length && units[i + 1] == chipEdge) {
      i++;
    } else {
      after.add(i + 1);
    }
    free = false;
  }
  if (before.isEmpty && after.isEmpty) return value;
  int moved(int offset) =>
      offset +
      before.where((at) => at < offset).length +
      after.where((at) => at <= offset).length;
  final selection = value.selection, composing = value.composing;
  return TextEditingValue(
    text: edged.toString(),
    selection: selection.isValid
        ? selection.copyWith(
            baseOffset: moved(selection.baseOffset),
            extentOffset: moved(selection.extentOffset),
          )
        : selection,
    composing: composing.isValid
        ? TextRange(start: moved(composing.start), end: moved(composing.end))
        : composing,
  );
}

/// [value] with each end of its selection that stands inside a chip, between
/// its mark and an edge, beside it: on the side nearer, or, one step in
/// [from] a side, as a key moves it, on the other.
TextEditingValue _besideChips(TextEditingValue value, {TextSelection? from}) {
  final selection = value.selection;
  if (!selection.isValid) return value;
  final text = value.text;
  bool markAt(int at) =>
      at >= 0 && at < text.length && isChipMark(text.codeUnitAt(at));
  int beside(int at, int? from) {
    final ahead = markAt(at);
    if (!ahead && !markAt(at - 1)) return at;
    final start = ahead ? at - 1 : at - 2;
    if (from == at - 1) return start + 3;
    if (from == at + 1) return start;
    return ahead ? start : start + 3;
  }

  final base = beside(selection.baseOffset, from?.baseOffset);
  final extent = beside(selection.extentOffset, from?.extentOffset);
  if (base == selection.baseOffset && extent == selection.extentOffset) {
    return value;
  }
  return value.copyWith(
    selection: selection.copyWith(baseOffset: base, extentOffset: extent),
  );
}

/// [value] without the chip whose mark stands at [at], as its × takes it, and
/// without the space beside it that would be left doubled, or alone at its
/// line's start; its caret where it was among what stays.
TextEditingValue chipTaken(TextEditingValue value, int at) {
  final text = value.text;
  bool startsLine(int index) =>
      index == 0 || text.codeUnitAt(index - 1) == _newline;
  final start = at - 1, end = at + 2;
  final spaceBefore = start > 0 && _spacing(text.codeUnitAt(start - 1));
  final spaceAfter = end < text.length && _spacing(text.codeUnitAt(end));
  return withoutUnits(value, {
    start,
    at,
    at + 1,
    if (spaceAfter && (spaceBefore || startsLine(start))) end,
    if (spaceBefore && startsLine(start - 1)) start - 1,
  });
}

/// [value], a field's, without the chips whose marks stand at [marks], their
/// edges with them.
TextEditingValue withoutChips(TextEditingValue value, Set<int> marks) =>
    withoutUnits(value, {
      for (final mark in marks) ...[mark - 1, mark, mark + 1],
    });

/// [value] without the characters at [indexes], its selection and its
/// composing region where they were among those that stay.
TextEditingValue withoutUnits(TextEditingValue value, Set<int> indexes) {
  int moved(int offset) =>
      offset - indexes.where((index) => index < offset).length;
  final text = StringBuffer();
  for (final (index, unit) in value.text.codeUnits.indexed) {
    if (!indexes.contains(index)) text.writeCharCode(unit);
  }
  final selection = value.selection, composing = value.composing;
  return TextEditingValue(
    text: text.toString(),
    selection: selection.isValid
        ? selection.copyWith(
            baseOffset: moved(selection.baseOffset),
            extentOffset: moved(selection.extentOffset),
          )
        : selection,
    composing: composing.isValid
        ? TextRange(start: moved(composing.start), end: moved(composing.end))
        : TextRange.empty,
  );
}

/// Whether [unit] is a space or a tab.
bool _spacing(int unit) => unit == _space || unit == _tab;

const _space = 0x20, _tab = 0x09, _newline = 0x0A;

/// A [ComposerText] for as long as the widget that uses it, holding what
/// [text] gives as it's made.
ComposerText useComposerText({
  required String Function() text,
  MentionMarks? mentions,
}) {
  final controller = useMemoized(
    () => ComposerText(text: text(), mentions: mentions),
  );
  useEffect(() => controller.dispose, [controller]);
  return controller;
}

/// The styles textf gives what [child]'s composer holds: app.css's
/// `.cmp-field` strong and code, its code in a bubble's type and colour, and a
/// bubble's italics, strikethrough and links.
class ComposerMarks extends StatelessWidget {
  const ComposerMarks({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TextfOptions(
      boldStyle: const TextStyle(fontWeight: FontWeight.w600),
      italicStyle: const TextStyle(fontStyle: FontStyle.italic),
      boldItalicStyle: const TextStyle(
        fontWeight: FontWeight.w600,
        fontStyle: FontStyle.italic,
      ),
      strikethroughStyle: const TextStyle(
        decoration: TextDecoration.lineThrough,
      ),
      // Its own weight and slant, as CSS's `font` resets them.
      codeStyle: TextStyle(
        fontFamily: Fonts.code,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        fontStyle: FontStyle.normal,
        color: palette.code,
      ),
      linkStyle: TextStyle(
        decoration: TextDecoration.underline,
        decorationColor: palette.accent,
      ),
      child: child,
    );
  }
}
