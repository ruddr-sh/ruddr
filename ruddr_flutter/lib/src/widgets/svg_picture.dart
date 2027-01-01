import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

// An SVG that's a picture's bytes, as a README's logo or a badge (A764), drawn by
// Flutter's own package: it reads the shapes, their text and the pictures written
// whole in them, runs nothing of what they bring, and fetches nothing they name.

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
