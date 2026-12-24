import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A line of text whose end fades by itself: what [child] says from its
/// character [from] on is drawn as far as [shown] says, the rest whole. A
/// step of [shown] paints the line again and nothing around it, and neither
/// builds it nor lays it out, as a row's project fades off its name with
/// every row's in sight (A421). For a line outside any selection, which
/// draws more than its words.
class TailFade extends SingleChildRenderObjectWidget {
  const TailFade({
    super.key,
    required this.shown,
    required this.from,
    required Text super.child,
  });

  /// How far its end shows, from 0 to 1.
  final Animation<double> shown;

  /// Where its end starts, in the text's characters.
  final int from;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTailFade(shown, from);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderTailFade)
      ..shown = shown
      ..from = from;
  }
}

class _RenderTailFade extends RenderProxyBox {
  _RenderTailFade(this._shown, this._from);

  Animation<double> _shown;
  set shown(Animation<double> value) {
    if (value == _shown) return;
    if (attached) _shown.removeListener(_stepped);
    _shown = value;
    if (attached) _shown.addListener(_stepped);
    _stepped();
  }

  /// Whether it's partway, as it was at its last step: it paints alone
  /// then, so that a step paints none of the row it stands in, as an
  /// opacity between none and whole does.
  late bool _partway = _isPartway;
  bool get _isPartway => _shown.value > 0 && _shown.value < 1;

  @override
  bool get isRepaintBoundary => _partway;

  void _stepped() {
    if (_partway != _isPartway) {
      _partway = _isPartway;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  int _from;
  set from(int value) {
    if (value == _from) return;
    _from = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _shown.addListener(_stepped);
    if (_partway != _isPartway) _stepped();
  }

  @override
  void detach() {
    _shown.removeListener(_stepped);
    super.detach();
  }

  /// Where its end stands in the line, as tall as it and to its own end;
  /// none while the line is cut before it.
  Rect? get _tail {
    final line = child! as RenderParagraph;
    final boxes = line.getBoxesForSelection(
      TextSelection(
        baseOffset: _from,
        extentOffset: line.text.toPlainText().length,
      ),
    );
    if (boxes.isEmpty) return null;
    return Rect.fromLTRB(boxes.first.left, 0, size.width, size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final shown = _shown.value;
    final tail = shown < 1 ? _tail : null;
    if (tail == null) return super.paint(context, offset);
    final canvas = context.canvas..saveLayer(offset & size, Paint());
    super.paint(context, offset);
    canvas
      ..drawRect(
        tail.shift(offset),
        Paint()
          ..blendMode = BlendMode.dstIn
          ..color = Color.fromRGBO(0, 0, 0, shown),
      )
      ..restore();
  }
}
