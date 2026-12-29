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
/// doesn't list it ([listed]). Each chip stands as a word of its own in
/// whatever it holds ([chipsApart]).
class ComposerText extends TextEditingController {
  ComposerText({String? text, this.mentions})
    : super.fromValue(
        text == null
            ? null
            : chipsApart(TextEditingValue.empty, TextEditingValue(text: text)),
      );

  /// The mentions whose marks it draws as their chips.
  final MentionMarks? mentions;

  /// What it holds, as [next] has it, each chip a word of its own
  /// ([chipsApart]): the keyboard's writes, a paste, a pick and a draft
  /// brought back alike.
  @override
  set value(TextEditingValue next) =>
      super.value = chipsApart(value, next, pressed: pressed);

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
    // for each of its (A85).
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
      } else if (i > start && styles[i] != styles[start]) {
        runTo(i);
        start = i;
      }
    }
    runTo(text.length);
    return TextSpan(style: style, children: spans);
  }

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
      } else if (char == _tilde || char == _caret) {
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

/// Whether [unit], a UTF-16 code unit of a box's words, is a chip's mark:
/// an image's (A66), or a mention's or a pick's (A85, A175).
bool isChipMark(int unit) => isImageMark(unit) || isMentionMark(unit);

/// [next], what a box's field is to hold after [had], each chip in it a
/// word of its own (A343). A phone's keyboard takes what stands between
/// the whitespace on each side of the caret for the word you type, a chip's
/// mark with it, and offers it back, the mark drawn as a letter of its own
/// font (L173). So, whatever makes the change:
/// - a space stands on each side of every chip's mark, at the start and the
///   end of the words and of a line too, put back where an edit took it;
/// - a backspace or a delete that takes the space beside a chip, leaving
///   it against what follows or comes before it, takes the chip with it
///   ([chipTaken]): a chip and its spaces are one piece;
/// - the caret never rests beside a mark: where a key or a tap puts it
///   there, it goes on past the mark's space, to the side nearer, or, by a
///   key, past the chip where that side is where it came from. One [pressed]
///   there stays on that side, as a press on the end of a file's chip just
///   dropped, the caret after it, means to write on (A541).
TextEditingValue chipsApart(
  TextEditingValue had,
  TextEditingValue next, {
  bool pressed = false,
}) {
  final spaced = _spaced(_spaceTaken(had, next));
  return _caretAside(
    spaced,
    from: !pressed && next.text == had.text && had.selection.isValid
        ? had.selection.extentOffset
        : null,
  );
}

/// [text], a box's words, each chip in them a word of its own
/// ([chipsApart]).
String chipsApartIn(String text) =>
    chipsApart(TextEditingValue.empty, TextEditingValue(text: text)).text;

/// [parts], each a chip's mark or some words, as they go in a box after
/// [before]: a space on each side of the words, as [chipsApart] puts one
/// beside each mark, so that a link never runs into what's by it (A541).
String wordsApart(String before, List<String> parts) {
  final out = StringBuffer();
  var last = before;
  for (final part in parts) {
    final words = part.length > 1 || !isChipMark(part.codeUnitAt(0));
    if (words && last.isNotEmpty && last.trimRight() == last) out.write(' ');
    out.write(last = words ? '$part ' : part);
  }
  return out.toString();
}

/// [next] without the chip whose own space the edit from [had] took, the
/// one right beside its mark, as a backspace or a delete takes one, with
/// the space on its other side where that would be left doubled
/// ([chipTaken]); else [next] as it is.
TextEditingValue _spaceTaken(TextEditingValue had, TextEditingValue next) {
  final was = had.text, now = next.text;
  final gone = was.length - now.length;
  if (gone <= 0) return next;
  bool takenAt(int at) =>
      at >= 0 &&
      at <= now.length &&
      was.startsWith(now.substring(0, at)) &&
      was.endsWith(now.substring(at));
  // Where it took them: at the caret it leaves, as a backspace and a delete
  // leave it, or else after all the two share at their start.
  final caret = next.selection;
  var at = caret.isValid && caret.isCollapsed ? caret.baseOffset : -1;
  if (!takenAt(at)) {
    at = 0;
    while (at < now.length && was.codeUnitAt(at) == now.codeUnitAt(at)) {
      at++;
    }
    if (!takenAt(at)) return next;
  }
  if (!was.substring(at, at + gone).codeUnits.every(_spacing)) return next;
  // The space right after a chip's mark, as a backspace takes it, or right
  // before it, as a delete does, whatever spaces stand past it.
  if (at > 0 && isChipMark(now.codeUnitAt(at - 1))) {
    return chipTaken(next, at - 1);
  }
  if (at < now.length && isChipMark(now.codeUnitAt(at))) {
    return chipTaken(next, at);
  }
  return next;
}

/// [value] without the chip whose mark stands at [at], and without the
/// space beside it that would be left doubled, or alone at its line's
/// start; its caret where it was among what stays.
TextEditingValue chipTaken(TextEditingValue value, int at) {
  final text = value.text;
  bool startsLine(int index) =>
      index == 0 || text.codeUnitAt(index - 1) == _newline;
  final spaceBefore = at > 0 && _spacing(text.codeUnitAt(at - 1));
  final spaceAfter = at + 1 < text.length && _spacing(text.codeUnitAt(at + 1));
  return withoutUnits(value, {
    at,
    if (spaceAfter && (spaceBefore || startsLine(at))) at + 1,
    if (spaceBefore && startsLine(at - 1)) at - 1,
  });
}

/// [value] with a space on each side of every chip's mark where none is,
/// its caret and its composing region where they were among its words, a
/// caret right after a mark past the space put there.
TextEditingValue _spaced(TextEditingValue value) {
  final text = value.text;
  if (!text.codeUnits.any(isChipMark)) return value;
  final spaced = StringBuffer();
  final before = <int>[], after = <int>[];
  int? last;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    final mark = isChipMark(unit);
    if (mark && (last == null || !_spacing(last))) {
      spaced.write(' ');
      before.add(i);
    }
    spaced.writeCharCode(unit);
    last = unit;
    if (mark && (i + 1 == text.length || !_spacing(text.codeUnitAt(i + 1)))) {
      spaced.write(' ');
      after.add(i + 1);
      last = _space;
    }
  }
  if (before.isEmpty && after.isEmpty) return value;
  int moved(int offset) =>
      offset +
      before.where((at) => at < offset).length +
      after.where((at) => at <= offset).length;
  final selection = value.selection, composing = value.composing;
  return TextEditingValue(
    text: spaced.toString(),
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

/// [value] with its caret, where it rests beside a chip's mark, past the
/// mark's space: on the side nearer, or past the chip where that side is
/// where it came [from], as a key moving it a step goes on.
TextEditingValue _caretAside(TextEditingValue value, {int? from}) {
  final selection = value.selection;
  if (!selection.isValid || !selection.isCollapsed) return value;
  final text = value.text;
  bool markAt(int index) =>
      index >= 0 && index < text.length && isChipMark(text.codeUnitAt(index));
  var at = selection.baseOffset;
  int? way;
  while (markAt(at - 1) || markAt(at)) {
    final behind = markAt(at - 1);
    final nearer = behind ? 1 : -1;
    final going = way ??= at + nearer == from ? -nearer : nearer;
    final to = switch ((going > 0, behind)) {
      (true, true) => at + 1,
      (true, false) => at + 2,
      (false, true) => at - 2,
      (false, false) => at - 1,
    };
    if (to < 0 || to > text.length) break;
    at = to;
  }
  return at == selection.baseOffset
      ? value
      : value.copyWith(
          selection: TextSelection.collapsed(
            offset: at,
            affinity: selection.affinity,
          ),
        );
}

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

/// Whether [unit] is a space or a tab: what stands between a chip's mark
/// and the words beside it on its line.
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
