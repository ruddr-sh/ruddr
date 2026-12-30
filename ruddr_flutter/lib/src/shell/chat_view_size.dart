import 'dart:math' as math;
import 'dart:ui' show PlatformDispatcher, Size;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat_model.dart';
import '../theme/form_factor.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';

/// This device's largest view of a chat (A170): what the first view of its
/// chat panel holds at its largest supported width, which it tells the
/// server as it opens the chats' models, for each model's history above
/// its turn to fill it. The server can't lay the thread out, so these are
/// the app's own measures it estimates each piece's height by: the
/// desktop's thread column at its widest, as tall as its largest display;
/// the phone's screen upright, as tall as it is.
final largestChatViewProvider = Provider<LargestChatView>(
  (ref) => largestChatViewOf(
    phone: ref.watch(onPhoneProvider),
    display: largestDisplay(),
  ),
);

/// The largest of the device's displays, in logical pixels; a desktop's
/// common one where none is known, as under a test.
Size largestDisplay() {
  var largest = Size.zero;
  for (final display in PlatformDispatcher.instance.displays) {
    final size = display.size / display.devicePixelRatio;
    if (size.width * size.height > largest.width * largest.height) {
      largest = size;
    }
  }
  return largest.isEmpty ? const Size(1920, 1080) : largest;
}

/// The largest view of a chat on a device whose largest display is
/// [display]: the phone's when [phone], upright, else the desktop's.
LargestChatView largestChatViewOf({
  required bool phone,
  required Size display,
}) {
  final sizes = phone ? Sizes.tablet : Sizes.desktop;
  // The phone's screen upright; the thread keeps to its column, which only a
  // tablet's is wider than (A655).
  final across = math.min(
    phone ? display.shortestSide : display.width,
    sizes.threadColumn!,
  );
  final tall = phone ? math.max(display.width, display.height) : display.height;
  // A bubble's words: the agent's span the column, in from its sides.
  final textWidth = across - sizes.threadPadding.horizontal - 24;
  final text = TextStyle(
    fontFamily: Fonts.ui,
    fontSize: sizes.bubbleText,
    height: 1.5,
  );
  final measured = TextPainter(
    text: TextSpan(text: _sample, style: text),
    textDirection: TextDirection.ltr,
  )..layout();
  final glyphWidth = measured.width > 0
      ? measured.width / _sample.length
      : sizes.bubbleText / 2;
  measured.dispose();
  // What a bubble adds to its lines: its time's line over it, its padding,
  // and the gap under it.
  const timeLine = FontSizes.xs * Fonts.height + 3;
  final row = FontSizes.s * Fonts.height + sizes.threadGap;
  return LargestChatView(
    form: phone ? 'phone' : 'desktop',
    height: tall,
    textWidth: textWidth,
    lineHeight: sizes.bubbleText * 1.5,
    glyphWidth: glyphWidth,
    bubbleExtra: timeLine + 8 + 11 + sizes.threadGap,
    rowHeight: row,
    cardHeight: row * 2,
  );
}

/// Words as an agent's reply holds them, which a glyph's width is measured
/// by on average.
const _sample =
    'The parser reads each line once, and the tests cover the cases we '
    'found: an empty file, a line too long, and a run that ends early.';
