import 'dart:convert' show utf8;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

// An SVG that's a picture's bytes, as a README's logo or a badge (A764), drawn by
// Flutter's own package: it reads the shapes, their text and the pictures written
// whole in them, runs nothing of what they bring, and fetches nothing they name.

/// Whether [bytes], of no picture's kind, begin as an SVG does: its element, past
/// what a file of XML may say first.
bool isSvgIn(Uint8List bytes) {
  final head = utf8.decode(
    Uint8List.sublistView(bytes, 0, math.min(bytes.length, _headed)),
    allowMalformed: true,
  );
  var at = 0;
  for (
    var said = _before.matchAsPrefix(head);
    said != null;
    said = _before.matchAsPrefix(head, at)
  ) {
    at = said.end;
  }
  return _begins.matchAsPrefix(head, at) != null;
}

/// How far down its bytes an SVG's own element is looked for.
const _headed = 4096;

/// One thing a file of XML may say before its element, taken by itself: a comment
/// is read to its own end, never past it.
final _before = RegExp(
  r'\uFEFF|\s+|<\?[^>]*>|<!--[\s\S]*?-->|<!DOCTYPE[^>\[]*(?:\[[^\]]*\]\s*)?>',
  caseSensitive: false,
);
final _begins = RegExp(r'<svg[\s>]', caseSensitive: false);

/// How large the SVG that [bytes] are says it is; null for one that can't be read,
/// or is of no size.
Future<Size?> svgSizeOf(Uint8List bytes) async {
  try {
    final info = await vg.loadPicture(SvgBytesLoader(bytes), null);
    final size = info.size;
    info.picture.dispose();
    return size.isEmpty || !size.isFinite ? null : size;
  } on Object {
    return null;
  }
}

/// The SVG that [bytes] are, as large as its place.
class SvgDrawn extends StatelessWidget {
  const SvgDrawn(
    this.bytes, {
    super.key,
    this.fit = BoxFit.contain,
    this.label,
  });

  final Uint8List bytes;
  final BoxFit fit;

  /// What a screen reader says of it; none finds it with none.
  final String? label;

  @override
  Widget build(BuildContext context) => SvgPicture(
    SvgBytesLoader(bytes),
    fit: fit,
    semanticsLabel: label,
    excludeFromSemantics: label == null,
  );
}
