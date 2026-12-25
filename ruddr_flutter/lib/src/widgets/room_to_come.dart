import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [words] with a part of them still on its way, which show at once, as
/// tall as [room], the words with that part at its longest, stands: as it
/// comes, it goes into that room, and what's under them stays where it was
/// (S745). Once they stood so tall, they keep it while they show, whatever
/// came: none of it moves what you're about to press. Given another width,
/// they take the height they need there.
class RoomToCome extends StatelessWidget {
  const RoomToCome(
    this.words, {
    super.key,
    required this.room,
    required this.style,
  });

  final String words;

  /// The words with what's on its way at its longest; null with nothing on
  /// its way.
  final String? room;

  final TextStyle style;

  @override
  Widget build(BuildContext context) => _Room(
    longer: switch (room) {
      final room? => TextSpan(
        text: room,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      null => null,
    },
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
    child: Text(words, style: style),
  );
}

/// [child] as tall as [longer] would stand, while there is one, and never
/// less tall than it stood.
class _Room extends SingleChildRenderObjectWidget {
  const _Room({
    required this.longer,
    required this.textScaler,
    required this.textDirection,
    required Widget super.child,
  });

  final TextSpan? longer;
  final TextScaler textScaler;
  final TextDirection textDirection;

  @override
  _RenderRoom createRenderObject(BuildContext context) =>
      _RenderRoom(longer, textScaler, textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderRoom renderObject) =>
      renderObject.told(longer, textScaler, textDirection);
}

class _RenderRoom extends RenderProxyBox {
  _RenderRoom(this._longer, this._textScaler, this._textDirection);

  TextSpan? _longer;
  TextScaler _textScaler;
  TextDirection _textDirection;

  void told(
    TextSpan? longer,
    TextScaler textScaler,
    TextDirection textDirection,
  ) {
    if (longer == _longer &&
        textScaler == _textScaler &&
        textDirection == _textDirection) {
      return;
    }
    _longer = longer;
    _textScaler = textScaler;
    _textDirection = textDirection;
    markNeedsLayout();
  }

  /// How tall it stood at the most, at [_width].
  var _stood = 0.0;
  double? _width;

  /// How tall it stands at [width] with [child] [height] tall.
  double _tall(double width, double height) {
    final stood = math.max(height, width == _width ? _stood : 0.0);
    final longer = _longer;
    if (longer == null) return stood;
    final painter = TextPainter(
      text: longer,
      textScaler: _textScaler,
      textDirection: _textDirection,
    )..layout(maxWidth: width);
    final room = painter.height;
    painter.dispose();
    return math.max(stood, room);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tall(width, super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tall(width, super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final size = child!.getDryLayout(constraints);
    return constraints.constrain(
      Size(size.width, _tall(constraints.maxWidth, size.height)),
    );
  }

  @override
  void performLayout() {
    final child = this.child!..layout(constraints, parentUsesSize: true);
    _stood = _tall(constraints.maxWidth, child.size.height);
    _width = constraints.maxWidth;
    size = constraints.constrain(Size(child.size.width, _stood));
  }
}
