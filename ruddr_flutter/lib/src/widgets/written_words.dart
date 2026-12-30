import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'selection_lines.dart';

/// Words drawn in parts of their [text], as code whose long lines go on in
/// rows under themselves (scroll.md, *What's wider than its room*): each part
/// a [WrittenPart] somewhere in [child], in the text's order down it. What's
/// among them, as a line's number, is none of the text.
///
/// They're read as they were written: a selection copies the text between
/// where it starts and where it ends, its line breaks and its blank lines with
/// it and no other, and a Find looks in the text whole, so that words a row
/// cuts are found (`FoundWords`).
class WrittenWords extends StatefulWidget {
  const WrittenWords({super.key, required this.text, required this.child});

  final String text;
  final Widget child;

  @override
  State<WrittenWords> createState() => _WrittenWordsState();
}

class _WrittenWordsState extends State<WrittenWords> {
  final _held = SelectionHeld();

  /// The text the selection holds; null while it holds none.
  String? _says() {
    final drawn = context.findRenderObject();
    if (drawn is! RenderWrittenWords) return null;
    // The selection's parts are the ones that hold letters, in their order.
    final parts = [
      for (final part in drawn.parts)
        if (part.length > 0) part,
    ];
    int? from;
    var to = 0;
    for (final (at, part) in _held.parts.indexed) {
      final held = part.words;
      if (held == null || at >= parts.length) continue;
      from ??= parts[at].from + held.from;
      to = parts[at].from + held.to;
    }
    return from == null
        ? null
        : widget.text.substring(from, math.min(to, widget.text.length));
  }

  @override
  Widget build(BuildContext context) => _WordsBox(
    text: widget.text,
    child: SelectionContainer.maybeOf(context) == null
        ? widget.child
        : SelectionLines(held: _held, says: _says, child: widget.child),
  );
}

class _WordsBox extends SingleChildRenderObjectWidget {
  const _WordsBox({required this.text, required super.child});

  final String text;

  @override
  RenderWrittenWords createRenderObject(BuildContext context) =>
      RenderWrittenWords(text);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderWrittenWords renderObject,
  ) => renderObject.text = text;
}

/// The box of a [WrittenWords], which tells its text and where each part of it
/// is drawn.
class RenderWrittenWords extends RenderProxyBox {
  RenderWrittenWords(this.text);

  String text;

  /// Its parts, in the text's order.
  List<RenderWrittenPart> get parts {
    final parts = <RenderWrittenPart>[];
    void visit(RenderObject object) => object is RenderWrittenPart
        ? parts.add(object)
        : object.visitChildren(visit);
    visitChildren(visit);
    return parts;
  }

  /// Each paragraph that draws some of the text, and where in the text its
  /// first letter stands.
  List<({RenderParagraph paragraph, int from})> get paragraphs {
    final found = <({RenderParagraph paragraph, int from})>[];
    for (final part in parts) {
      var from = part.from;
      void visit(RenderObject object) {
        if (object is! RenderParagraph) return object.visitChildren(visit);
        found.add((paragraph: object, from: from));
        from += object.text.toPlainText(includeSemanticsLabels: false).length;
      }

      part.visitChildren(visit);
    }
    return found;
  }
}

/// The [length] letters from [from] on of the [WrittenWords] around it, all
/// that [child] draws: some of its lines, or one of them in the rows it takes.
class WrittenPart extends SingleChildRenderObjectWidget {
  const WrittenPart({
    super.key,
    required this.from,
    required this.length,
    required super.child,
  });

  final int from;
  final int length;

  @override
  RenderWrittenPart createRenderObject(BuildContext context) =>
      RenderWrittenPart(from, length);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderWrittenPart renderObject,
  ) => renderObject
    ..from = from
    ..length = length;
}

/// The box of a [WrittenPart].
class RenderWrittenPart extends RenderProxyBox {
  RenderWrittenPart(this.from, this.length);

  int from;
  int length;
}
