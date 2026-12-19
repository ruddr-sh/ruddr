import 'package:flutter/painting.dart';

// The app's colours and shadows as CSS writes them, for what draws them in
// a page: the kit's tokens (tool/kit_tokens.dart) and the app's layer on a
// page (page_script.dart).

/// [colour] as CSS writes it: `#RRGGBB` when opaque, else `rgba()`.
String cssColour(Color colour) {
  int channel(double value) => (value * 255).round();
  final (r, g, b) = (channel(colour.r), channel(colour.g), channel(colour.b));
  if (colour.a == 1) {
    return '#${[r, g, b].map((c) => c.toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
  }
  final alpha = ((colour.a * 1000).round() / 1000).toString();
  return 'rgba($r, $g, $b, ${alpha.startsWith('0.') ? alpha.substring(1) : alpha})';
}

/// [shadows] as CSS writes them, each blur as the palette's `cssBoxShadow`
/// took it.
String cssShadow(List<BoxShadow> shadows) => [
  for (final shadow in shadows)
    [
      _length(shadow.offset.dx),
      _length(shadow.offset.dy),
      _length(2 * (shadow.blurRadius * 0.57735 + 0.5)),
      if (shadow.spreadRadius != 0) _length(shadow.spreadRadius),
      cssColour(shadow.color),
    ].join(' '),
].join(', ');

String _length(double value) {
  final rounded = (value * 100).round() / 100;
  if (rounded == 0) return '0';
  final text = rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
  return '${text}px';
}
