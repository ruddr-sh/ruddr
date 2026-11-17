import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/chat_map.dart';
import '../widgets/quiet_scrollbar.dart';

/// A chat's whole history as its thread's scrollbar measures it (scroll.md,
/// *It measures the whole chat*; scroll/p1 A): what the thread has read,
/// as it's laid out, under the height it hasn't read yet, and over what it
/// hasn't read below while it draws a part of the chat away from its foot
/// (A106), which the chat's [map] estimates from what each stretch draws,
/// its bubbles, runs and lines, at the heights what's read shows them to
/// have.
@immutable
class WholeChat {
  const WholeChat({
    required this.map,
    required this.oldest,
    required this.atStart,
    this.newest,
  });

  final ChatMap map;

  /// When the oldest item the thread holds came; null before it holds any.
  final DateTime? oldest;

  /// Whether the thread holds the chat back to its start.
  final bool atStart;

  /// When the newest item the thread draws came, while it draws a part of
  /// the chat away from its foot (A106); null while it draws the foot.
  final DateTime? newest;

  /// What a stretch's bubble, folded run and line alone take, as the thread
  /// draws them, about: the map's counts weighed so, before what's read
  /// says how tall they are.
  static const bubble = 96.0, run = 56.0, line = 32.0;

  /// How tall [stretch] would be drawn, by the weights alone.
  static double _weighed(MapStretch stretch) =>
      stretch.messages * bubble + stretch.runs * run + stretch.lines * line;

  /// How much of [stretch] the thread hasn't read above what it draws: all
  /// of it before [oldest], none after, and in the stretch it reaches into,
  /// its time's share before it.
  double _unreadShare(MapStretch stretch) {
    final oldest = this.oldest;
    if (atStart || oldest == null) return atStart ? 0 : 1;
    if (!stretch.to.isAfter(oldest)) return 1;
    if (!stretch.from.isBefore(oldest)) return 0;
    final span = stretch.to.difference(stretch.from).inMilliseconds;
    if (span <= 0) return 0;
    return oldest.difference(stretch.from).inMilliseconds / span;
  }

  /// How much of [stretch] lies below what the thread draws away from its
  /// foot ([newest]): all of it after [newest], none before, and in the
  /// stretch it reaches into, its time's share after it; none at the foot.
  double _belowShare(MapStretch stretch) {
    final newest = this.newest;
    if (newest == null) return 0;
    if (!stretch.from.isBefore(newest)) return 1;
    if (!stretch.to.isAfter(newest)) return 0;
    final span = stretch.to.difference(stretch.from).inMilliseconds;
    if (span <= 0) return 0;
    return stretch.to.difference(newest).inMilliseconds / span;
  }

  /// How much of [stretch] the thread draws.
  double _readShare(MapStretch stretch) =>
      math.max(0, 1 - _unreadShare(stretch) - _belowShare(stretch));

  /// By how much what's read is drawn taller than the weights say, from
  /// [read], how tall it's laid out: a quarter to four times.
  double _scaleFor(double read) {
    var weighed = 0.0;
    for (final stretch in map.stretches) {
      weighed += _weighed(stretch) * _readShare(stretch);
    }
    if (weighed <= 0 || read <= 0) return 1;
    return (read / weighed).clamp(.25, 4).toDouble();
  }

  /// How tall what the thread doesn't draw below what it draws away from
  /// its foot is, about, by [read] laid out; none at the foot.
  double below(double read) {
    if (newest == null) return 0;
    var weighed = 0.0;
    for (final stretch in map.stretches) {
      weighed += _weighed(stretch) * _belowShare(stretch);
    }
    return weighed * _scaleFor(read);
  }

  /// Where [at], a time after what the thread draws away from its foot,
  /// stands in the whole chat, below what's read: its stretch's share of
  /// the height below by its time, by [read] laid out.
  double belowAt(DateTime at, double read) {
    final scale = _scaleFor(read);
    var y = unread(read) + read;
    for (final stretch in map.stretches) {
      final share = _belowShare(stretch);
      if (share <= 0) continue;
      final height = _weighed(stretch) * share * scale;
      final from = stretch.to.subtract(
        stretch.to.difference(stretch.from) * share,
      );
      if (stretch.to.isAfter(at)) {
        final span = stretch.to.difference(from).inMilliseconds;
        final part = span <= 0
            ? 0.0
            : at.difference(from).inMilliseconds / span;
        return y + height * part.clamp(0, 1);
      }
      y += height;
    }
    return y;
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
      whole: read.whole + above + below(read.whole),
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
  /// of what's read, and below it, away from the foot, as above.
  DateTime? timeAt(double at, double read) {
    final stretches = map.stretches;
    if (stretches.isEmpty) return null;
    final scale = _scaleFor(read);
    final above = unread(read);
    // Along the stretches unread above, those read by their share of
    // what's read, or those below it, where each part begins.
    final inRead = at >= above && (newest == null || at < above + read);
    final isBelow = at >= above && !inRead;
    double partOf(MapStretch stretch) => inRead
        ? _readShare(stretch)
        : isBelow
        ? _belowShare(stretch)
        : _unreadShare(stretch);
    double beginsAt(MapStretch stretch) => inRead
        ? _unreadShare(stretch)
        : isBelow
        ? 1 - _belowShare(stretch)
        : 0;
    final from = inRead
        ? above
        : isBelow
        ? above + read
        : 0.0;
    var partScale = scale;
    if (inRead) {
      var weighed = 0.0;
      for (final stretch in stretches) {
        weighed += _weighed(stretch) * _readShare(stretch);
      }
      if (weighed > 0) partScale = read / weighed;
    }
    var y = 0.0;
    for (final stretch in stretches) {
      final share = partOf(stretch);
      if (share <= 0) continue;
      final height = _weighed(stretch) * share * partScale;
      if (at < from + y + height || identical(stretch, stretches.last)) {
        final through = height <= 0
            ? 0.0
            : ((at - from - y) / height).clamp(0, 1).toDouble();
        final span = stretch.to.difference(stretch.from);
        return stretch.from
            .add(span * beginsAt(stretch))
            .add(span * share * through);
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
      other.atStart == atStart &&
      other.newest == newest;

  @override
  int get hashCode => Object.hash(map, oldest, atStart, newest);
}
