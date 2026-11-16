import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/chat_map.dart';
import '../widgets/quiet_scrollbar.dart';

/// A chat's whole history as its thread's scrollbar measures it (scroll.md,
/// *It measures the whole chat*; scroll/p1 A): what the thread has read,
/// as it's laid out, under the height it hasn't read yet, which the chat's
/// [map] estimates from what each stretch draws, its bubbles, runs and
/// lines, at the heights what's read shows them to have.
@immutable
class WholeChat {
  const WholeChat({
    required this.map,
    required this.oldest,
    required this.atStart,
  });

  final ChatMap map;

  /// When the oldest item the thread holds came; null before it holds any.
  final DateTime? oldest;

  /// Whether the thread holds the chat back to its start.
  final bool atStart;

  /// What a stretch's bubble, folded run and line alone take, as the thread
  /// draws them, about: the map's counts weighed so, before what's read
  /// says how tall they are.
  static const bubble = 96.0, run = 56.0, line = 32.0;

  /// How tall [stretch] would be drawn, by the weights alone.
  static double _weighed(MapStretch stretch) =>
      stretch.messages * bubble + stretch.runs * run + stretch.lines * line;

  /// How much of [stretch] the thread hasn't read: all of it before
  /// [oldest], none after, and in the stretch it reaches into, its time's
  /// share before it.
  double _unreadShare(MapStretch stretch) {
    final oldest = this.oldest;
    if (atStart || oldest == null) return atStart ? 0 : 1;
    if (!stretch.to.isAfter(oldest)) return 1;
    if (!stretch.from.isBefore(oldest)) return 0;
    final span = stretch.to.difference(stretch.from).inMilliseconds;
    if (span <= 0) return 0;
    return oldest.difference(stretch.from).inMilliseconds / span;
  }

  /// By how much what's read is drawn taller than the weights say, from
  /// [read], how tall it's laid out: a quarter to four times.
  double _scaleFor(double read) {
    var weighed = 0.0;
    for (final stretch in map.stretches) {
      weighed += _weighed(stretch) * (1 - _unreadShare(stretch));
    }
    if (weighed <= 0 || read <= 0) return 1;
    return (read / weighed).clamp(.25, 4).toDouble();
  }

  /// How tall what the thread hasn't read is, about, above [read] laid out.
  double unread(double read) {
    if (atStart) return 0;
    var weighed = 0.0;
    for (final stretch in map.stretches) {
      weighed += _weighed(stretch) * _unreadShare(stretch);
    }
    return weighed * _scaleFor(read);
  }

  /// Where [metrics]' view stands in the whole chat.
  ScrollPlace measure(ScrollMetrics metrics) {
    final read = ScrollPlace.of(metrics);
    final above = unread(read.whole);
    return ScrollPlace(
      whole: read.whole + above,
      at: read.at + above,
      view: read.view,
    );
  }

  /// The scroll offset at which the view's top stands at [at] in the whole
  /// chat: at what's read's top when [at] is above it.
  double toPixels(ScrollMetrics metrics, double at) {
    final read = ScrollPlace.of(metrics);
    return pixelsAt(metrics, math.max(0, at - unread(read.whole)));
  }

  /// Where [at], a time before what's read, stands in the whole chat, its
  /// stretch's share of the unread height by its time, above [read] laid
  /// out.
  double unreadAt(DateTime at, double read) {
    final scale = _scaleFor(read);
    var y = 0.0;
    for (final stretch in map.stretches) {
      final height = _weighed(stretch) * scale;
      if (stretch.to.isAfter(at)) {
        final span = stretch.to.difference(stretch.from).inMilliseconds;
        final share = span <= 0
            ? 0.0
            : at.difference(stretch.from).inMilliseconds / span;
        y += height * share.clamp(0, 1);
        break;
      }
      y += height;
    }
    return math.min(y, unread(read));
  }

  /// When the message at [at] in the whole chat came, about, by the
  /// stretches' times, above [read] laid out: in what's read, by its share
  /// of what's read.
  DateTime? timeAt(double at, double read) {
    final stretches = map.stretches;
    if (stretches.isEmpty) return null;
    final scale = _scaleFor(read);
    final above = unread(read);
    final inRead = at >= above;
    // Along the stretches unread, or along those read by their share of
    // what's read.
    var weighed = 0.0;
    for (final stretch in stretches) {
      weighed += _weighed(stretch) * (1 - _unreadShare(stretch));
    }
    final readScale = weighed <= 0 ? scale : read / weighed;
    var y = 0.0;
    for (final stretch in stretches) {
      final unreadPart = _unreadShare(stretch);
      final part = inRead ? 1 - unreadPart : unreadPart;
      final height = _weighed(stretch) * part * (inRead ? readScale : scale);
      final from = inRead ? above : 0.0;
      if (part <= 0) continue;
      if (at < from + y + height || identical(stretch, stretches.last)) {
        final share = height <= 0
            ? 0.0
            : ((at - from - y) / height).clamp(0, 1).toDouble();
        final span = stretch.to.difference(stretch.from);
        final start = inRead
            ? stretch.from.add(span * unreadPart)
            : stretch.from;
        final length = inRead ? span * (1 - unreadPart) : span * unreadPart;
        return start.add(length * share);
      }
      y += height;
    }
    return stretches.last.to;
  }

  @override
  bool operator ==(Object other) =>
      other is WholeChat &&
      other.map == map &&
      other.oldest == oldest &&
      other.atStart == atStart;

  @override
  int get hashCode => Object.hash(map, oldest, atStart);
}
