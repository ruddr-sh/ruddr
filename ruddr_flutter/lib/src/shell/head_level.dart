import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../widgets/out_of_sight.dart';
import 'chat_area.dart' show ChatArea;

/// Where a chat's head and its side panel's head end, on one line across
/// the panel's edge (L99; A249): the window's body lays both out, the
/// view's first, and the panel's head, docked beside it, takes the height
/// the view's head took in the same layout, on one line or in two rows
/// (L188), so that in no frame does one border stand apart from the other.
///
/// The view's head chooses its form as it lays out (A131). Whatever asks
/// it to lay out again, a name, a door or a view that comes, asks the body
/// too, all the way down to it ([ViewHeadBox]), so that it lays out only
/// as the body does, before the panel's head ([PanelHeadBox]).
class HeadLevel {
  /// The body that lays both heads out ([HeadLevelLayout]).
  RenderHeadLevelLayout? _body;

  /// Whether the body is laying out now.
  var _laying = false;

  /// The views' heads, by what their panel belongs to, the last that came
  /// last: the one in sight, as a chat's screen comes over its chat.
  final _heads = <Object?, List<RenderViewHead>>{};

  /// The panel's heads, the one in sight and those fading or kept.
  final _panelHeads = <RenderPanelHead>{};

  /// How far the panel stands docked beside the view: 1 beside it, 0 over
  /// the whole body or in the view's place.
  var _docked = 0.0;

  /// How tall the head of the panel of [owner] stands: as tall as the head
  /// of its view beside it, gliding back to a header's height as the panel
  /// grows over the whole body.
  double panelHeadOf(Object? owner) {
    final head = _heads[owner]?.lastOrNull?._height ?? ChatArea.header;
    return ChatArea.header + (head - ChatArea.header) * _docked;
  }

  /// Takes [docked] as how far the panel stands docked beside the view,
  /// once the body has laid the view out, and has each panel's head whose
  /// height that changes lay out again before the panel does.
  void levelPanels({required double docked}) {
    _docked = docked;
    _body?._levelPanels();
  }

  void _add(RenderViewHead head) {
    (_heads[head._owner] ??= []).add(head);
    _layOutFrom(head);
  }

  void _remove(RenderViewHead head) {
    final heads = _heads[head._owner];
    if (heads == null || !heads.remove(head)) return;
    if (heads.isEmpty) _heads.remove(head._owner);
    if (!_laying) _body?.markNeedsLayout();
  }

  /// Has the body lay out again, and with it everything from it down to
  /// [head], so that [head] lays out as the body does: never while the body
  /// lays out already, which lays it out.
  void _layOutFrom(RenderObject head) {
    final body = _body;
    if (body == null || _laying) return;
    for (var node = head.parent; node != null; node = node.parent) {
      node.markNeedsLayout();
      if (identical(node, body)) return;
    }
  }
}

/// The [HeadLevel] of the window's body over [child], whose views' heads
/// and panel's heads end on one line; none on the phone.
class HeadLevelScope extends InheritedWidget {
  const HeadLevelScope({super.key, required this.level, required super.child});

  final HeadLevel? level;

  static HeadLevel? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeadLevelScope>()?.level;

  @override
  bool updateShouldNotify(HeadLevelScope oldWidget) => level != oldWidget.level;
}

/// The head of a view of the chat area, [child]: a chat's, on one line or
/// in two rows, or its agent's screen's. The panel of what [owner] is, the
/// chat's, stands as tall as it beside it ([HeadLevel]).
class ViewHeadBox extends SingleChildRenderObjectWidget {
  const ViewHeadBox({super.key, required this.owner, super.child});

  /// What the panel beside it belongs to ([panelOwnerProvider]'s).
  final Object? owner;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderViewHead(HeadLevelScope.of(context), owner);

  @override
  void updateRenderObject(BuildContext context, RenderViewHead renderObject) =>
      renderObject.levelAs(HeadLevelScope.of(context), owner);
}

/// A [ViewHeadBox]'s box.
class RenderViewHead extends RenderProxyBox {
  RenderViewHead(this._level, this._owner);

  HeadLevel? _level;
  Object? _owner;

  /// How tall it stands, as it last laid out.
  double? _height;

  /// Takes [level] as the body's it ends level in, as the head of the view
  /// of what [owner] is.
  void levelAs(HeadLevel? level, Object? owner) {
    if (identical(level, _level) && owner == _owner) return;
    if (attached) _level?._remove(this);
    _level = level;
    _owner = owner;
    if (attached) _level?._add(this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _level?._add(this);
  }

  @override
  void detach() {
    _level?._remove(this);
    super.detach();
  }

  @override
  void markNeedsLayout() {
    super.markNeedsLayout();
    _level?._layOutFrom(this);
  }

  @override
  void performLayout() {
    super.performLayout();
    _height = size.height;
  }
}

/// The side panel's head, [child], as tall as the head of its view beside
/// it, of what [owner] is, as the window's body laid that out
/// ([HeadLevel.panelHeadOf]), a header's height without one. Held as it
/// stood, its panel out of sight or on its way out ([OutOfSight.holdsOf]),
/// it stands as tall as it stood, whatever the view on show beside it
/// takes (A280).
class PanelHeadBox extends SingleChildRenderObjectWidget {
  const PanelHeadBox({super.key, required this.owner, super.child});

  /// What the panel belongs to.
  final Object? owner;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderPanelHead(
    HeadLevelScope.of(context),
    owner,
    OutOfSight.holdsOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderPanelHead renderObject) =>
      renderObject
        ..levelAs(HeadLevelScope.of(context), owner)
        ..holds = OutOfSight.holdsOf(context);
}

/// A [PanelHeadBox]'s box.
class RenderPanelHead extends RenderProxyBox {
  RenderPanelHead(this._level, this._owner, [this._holds = false]);

  HeadLevel? _level;
  Object? _owner;

  /// How tall it was laid out.
  double? _height;

  /// Whether it stands as tall as it stood, held out of sight or on its
  /// way out.
  bool _holds;

  set holds(bool holds) {
    if (holds == _holds) return;
    _holds = holds;
    // Let go, it takes the height its view's head has now.
    if (!holds && _height != _wanted) markNeedsLayout();
  }

  double get _wanted => switch ((_holds, _height)) {
    (true, final stood?) => stood,
    _ => _level?.panelHeadOf(_owner) ?? ChatArea.header,
  };

  /// Takes [level] as the body's it ends level in, as the head of the panel
  /// of what [owner] is.
  void levelAs(HeadLevel? level, Object? owner) {
    if (identical(level, _level) && owner == _owner) return;
    if (attached) _level?._panelHeads.remove(this);
    _level = level;
    _owner = owner;
    if (attached) _level?._panelHeads.add(this);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _level?._panelHeads.add(this);
  }

  @override
  void detach() {
    _level?._panelHeads.remove(this);
    super.detach();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _wanted;

  @override
  double computeMaxIntrinsicHeight(double width) => _wanted;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      child?.getDryLayout(constraints.tighten(height: _wanted)) ??
      constraints.constrain(Size(0, _wanted));

  @override
  void performLayout() {
    final height = _height = _wanted;
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(0, height));
      return;
    }
    child.layout(constraints.tighten(height: height), parentUsesSize: true);
    size = constraints.constrain(child.size);
  }
}

/// The window's body, or a chat's warm place, laid out by [delegate]: the
/// view's head first, then, as [HeadLevel.levelPanels] asks, the panel's,
/// as tall as the view's beside it ([level]).
class HeadLevelLayout extends CustomMultiChildLayout {
  const HeadLevelLayout({
    super.key,
    required this.level,
    required super.delegate,
    super.children,
  });

  final HeadLevel level;

  @override
  RenderCustomMultiChildLayoutBox createRenderObject(BuildContext context) =>
      RenderHeadLevelLayout(level, delegate: delegate);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHeadLevelLayout renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.level = level;
  }
}

/// A [HeadLevelLayout]'s box.
class RenderHeadLevelLayout extends RenderCustomMultiChildLayoutBox {
  RenderHeadLevelLayout(this._level, {required super.delegate});

  HeadLevel _level;

  set level(HeadLevel level) {
    if (identical(level, _level)) return;
    if (identical(_level._body, this)) _level._body = null;
    _level = level;
    if (attached) level._body = this;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    // Before what it holds attaches, whose views' heads ask it to lay out.
    _level._body = this;
    super.attach(owner);
  }

  @override
  void detach() {
    if (identical(_level._body, this)) _level._body = null;
    super.detach();
  }

  @override
  void performLayout() {
    _level._laying = true;
    try {
      super.performLayout();
    } finally {
      _level._laying = false;
    }
  }

  /// Has each panel's head whose height the view's head laid out changes
  /// lay out again, as the body lays the panel out next.
  void _levelPanels() => invokeLayoutCallback<BoxConstraints>((_) {
    for (final head in _level._panelHeads) {
      if (head._height != head._wanted) head.markNeedsLayout();
    }
  });
}
