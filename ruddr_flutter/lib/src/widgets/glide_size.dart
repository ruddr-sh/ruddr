import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// Its child, whose size glides from the last one as what the child shows
/// changes (motion.md: what changes moves from where it was to where it
/// goes), on a small change's short motion, or for its [duration]. Given other
/// room, it takes the child's size at once, since nothing else moves; under
/// reduced motion it always does. What the child shows past the size, as it
/// grows, is cut. With [glidesOn], it glides only what changes as that does.
///
/// Flutter's AnimatedSize, which this stands for, runs again each time its
/// room changes, and fails on reduced motion's zero duration.
class GlideSize extends StatefulWidget {
  const GlideSize({
    super.key,
    this.alignment = Alignment.centerLeft,
    this.glidesOn,
    this.duration,
    required this.child,
  });

  /// Where the child sits in the size as it glides.
  final Alignment alignment;

  /// What, as it changes, opens a short motion in which a change of the
  /// child's size glides, as a chat's foot does from Reopen to the
  /// composer, which already glides its own growth (design page 17,
  /// archived); every other change it takes at once, and while it glides,
  /// what the child shows past the size is cut. Null glides every change.
  final Object? glidesOn;

  /// How long it glides; null as long as a small change does.
  final Duration? duration;

  final Widget child;

  /// The room the [GlideSize] around [child], its child's, shows of it as it
  /// glides, from [child]'s own corner, once laid out; [child]'s size with
  /// none around it.
  static Rect roomOf(RenderBox child) => switch (child.parent) {
    final _RenderGlide glide =>
      -(child.parentData! as BoxParentData).offset & glide.size,
    _ => Offset.zero & child.size,
  };

  @override
  State<GlideSize> createState() => _GlideSizeState();
}

class _GlideSizeState extends State<GlideSize>
    with SingleTickerProviderStateMixin {
  late final _glide = AnimationController(vsync: this);
  late final _gliding = Motion.curved(_glide);

  @override
  void dispose() {
    _gliding.dispose();
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _glide.duration = widget.duration ?? Motion.of(context).short;
    return _Glide(
      glide: _glide,
      gliding: _gliding,
      alignment: widget.alignment,
      gated: widget.glidesOn != null,
      glidesOn: widget.glidesOn,
      child: widget.child,
    );
  }
}

class _Glide extends SingleChildRenderObjectWidget {
  const _Glide({
    required this.glide,
    required this.gliding,
    required this.alignment,
    required this.gated,
    required this.glidesOn,
    super.child,
  });

  final AnimationController glide;
  final Animation<double> gliding;
  final Alignment alignment;
  final bool gated;
  final Object? glidesOn;

  @override
  _RenderGlide createRenderObject(BuildContext context) =>
      _RenderGlide(glide, gliding, alignment, glidesOn, gated: gated);

  @override
  void updateRenderObject(BuildContext context, _RenderGlide renderObject) {
    renderObject
      ..alignment = alignment
      ..gated = gated
      ..glidesOn = glidesOn;
  }
}

class _RenderGlide extends RenderAligningShiftedBox {
  _RenderGlide(
    this._glide,
    this._gliding,
    Alignment alignment,
    this._glidesOn, {
    required this.gated,
  }) : super(alignment: alignment, textDirection: null);

  final AnimationController _glide;
  final Animation<double> _gliding;

  /// Whether it glides only a change that comes in the short motion its
  /// [glidesOn] opens as it changes.
  bool gated;

  Object? _glidesOn;
  set glidesOn(Object? value) {
    if (value == _glidesOn) return;
    _glidesOn = value;
    if (!gated || _to == null) return;
    // The motion a change of size then glides in, from where it is.
    _from = _to = _glided;
    _glide.forward(from: 0);
  }

  /// The room it was last given.
  BoxConstraints? _room;

  /// The sizes it glides from and to.
  Size? _from;
  Size? _to;

  /// Whether it is laying itself out, which reads the glide it starts there.
  var _laying = false;

  final _clip = LayerHandle<ClipRectLayer>();

  Size get _glided => Size.lerp(_from, _to, _gliding.value)!;

  void _moved() {
    if (!_laying) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _gliding.addListener(_moved);
  }

  @override
  void detach() {
    _gliding.removeListener(_moved);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    final now = child.size;
    _laying = true;
    try {
      if (_to == null ||
          constraints != _room ||
          (gated && now != _to && !_glide.isAnimating)) {
        // Its first size, another room's, or one that comes with no change
        // of what it glides on: at once.
        _glide.stop();
        _from = _to = now;
      } else if (now != _to) {
        // From where it is, on the way to the last size or at it.
        _from = _glided;
        _to = now;
        _glide.forward(from: 0);
      }
    } finally {
      _laying = false;
    }
    _room = constraints;
    size = constraints.constrain(_glided);
    alignChild();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => switch (child) {
    final child? => constraints.constrain(child.getDryLayout(constraints)),
    null => constraints.smallest,
  };

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child != null &&
        (child.size.width > size.width ||
            child.size.height > size.height ||
            (gated && _glide.isAnimating))) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        super.paint,
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      super.paint(context, offset);
    }
  }
}
