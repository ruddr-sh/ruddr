import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/form_factor.dart';
import '../widgets/thread_keyboard.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show HeardStop, KeysWithin, TapShows;
import 'copy_button.dart';

/// What a message in the thread draws past the edges of its piece, whose fold
/// (a SizeTransition) would cut it (chat.md, *Hover and copy*): its Copy,
/// floating beside its time, toward the middle of the chat, and on the phone
/// a tap's mark, drawn under the message and out past it.
///
/// Its Copy shows on the desktop while the pointer is over the message or
/// over the Copy, and on the phone once a tap marks the message, until a tap
/// anywhere else; a scroll keeps it. The message inside tells it of the
/// pointer and the tap through [MessageFrame.of], keys where it draws its
/// time, which its Copy stands beside ([MessageFrameState.time]), and keys
/// what the mark goes around ([MessageFrameState.marks]). Its code blocks
/// show their own Copy with it ([CopyShown]).
class MessageFrame extends StatefulWidget {
  const MessageFrame({
    super.key,
    required this.text,
    this.ring,
    this.onReply,
    this.actions = const [],
    this.copyGround,
    bool? copyAfter,
    this.copies = true,
    required this.child,
  }) : copyAfter = copyAfter ?? ring == null;

  /// Whether its Copy and its other actions show with it, as none do while
  /// its message stands as a line (A722).
  final bool copies;

  /// What its Copy stands on where it floats over the message's words, as
  /// over the end of your first line in a thread's card; none in the chat,
  /// where it floats beside them.
  final Color? copyGround;

  /// Whether its Copy stands after what it draws its time in: after the
  /// agent's name and when, and after the line over your words where they
  /// have one, as in a decision's thread, else before your bubble's time.
  final bool copyAfter;

  /// Reply in thread, which opens a thread from the message, shown
  /// beside its Copy as Copy shows (threads.md; the coordinator's p3);
  /// none where it can't, as in a thread's own messages.
  final VoidCallback? onReply;

  /// Its other actions, each before its Copy and shown as its Copy shows,
  /// as a GitHub comment's Ask about it (review.md, *A GitHub thread*).
  final List<MessageAction> actions;

  /// What its Copy copies.
  final String text;

  /// The corners of your bubble, which a tap's mark rings; or null for the
  /// agent's words, which a tap's mark grounds.
  final BorderRadius? ring;

  /// The piece of the thread the message is in.
  final Widget child;

  /// The frame of the message around [context], if any.
  static MessageFrameState? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Scope>()?.frame;

  @override
  State<MessageFrame> createState() => MessageFrameState();
}

class MessageFrameState extends State<MessageFrame>
    with SingleTickerProviderStateMixin
    implements KeysWithin {
  /// What the message draws its time in, which its Copy stands beside,
  /// found from its key as [marks] is.
  final time = GlobalKey();

  /// What a tap's mark goes around: the agent's words, or your bubble.
  final marks = GlobalKey();

  late final _mark = AnimationController(vsync: this);
  late final _marking = Motion.curved(_mark);

  /// Whether the pointer is over the message, and over its Copy.
  var _over = false;
  var _overCopy = false;

  /// Whether the keyboard is on the message, or on what it holds.
  var _keyed = false;

  var _marked = false;

  /// Where a touch outside it went down, which a tap lifts near.
  Offset? _outside;

  /// Whether a tap marked it, on the phone.
  bool get marked => _marked;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion reaches a mark that starts after it.
    _mark.duration = Motion.of(context).short;
  }

  @override
  void dispose() {
    _marking.dispose();
    _mark.dispose();
    super.dispose();
  }

  /// Tells it whether the pointer is [over] the message.
  void hover(bool over) {
    if (over != _over) setState(() => _over = over);
  }

  @override
  bool get keyIsRow => true;

  @override
  void keysWithin({required bool within}) {
    if (mounted && within != _keyed) setState(() => _keyed = within);
  }

  /// Marks it, on the phone, for a tap on the message.
  void tap() {
    if (FormFactor.of(context) != FormFactor.phone) return;
    setState(() => _marked = true);
    _mark.forward();
    const MessageMarked(true).dispatch(context);
  }

  /// A touch went down outside the message and its Copy.
  void downOutside(PointerDownEvent event) => _outside = event.position;

  /// A touch that went down outside the message lifted: a tap, if it lifts
  /// near where it went down, puts the mark away.
  void upOutside(PointerUpEvent event) {
    final down = _outside;
    _outside = null;
    if (down == null || (event.position - down).distance >= kTouchSlop) {
      return;
    }
    setState(() => _marked = false);
    _mark.reverse();
    const MessageMarked(false).dispatch(context);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final copying =
        widget.copies && (_keyed || (phone ? _marked : _over || _overCopy));
    final yours = widget.ring != null;
    final after = widget.copyAfter;
    return _Scope(
      frame: this,
      marked: _marked,
      child: CopyShown(
        shown: copying,
        child: HeardStop(
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: _marking,
                  child: TapMark(
                    around: marks,
                    ring: widget.ring,
                    colour: yours ? palette.line2 : palette.surface,
                  ),
                ),
              ),
              widget.child,
              if (widget.copies)
                Positioned(
                  left: 0,
                  top: 0,
                  // In the frame, which the thread cuts as it cuts the message,
                  // and where its buttons show their tips (A112).
                  child: _Beside(
                    anchor: time,
                    anchorAt: after
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    childAt: after
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    offset: Offset(after ? _apart : -_apart, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: phone ? 6 : 2,
                      children: [
                        for (final action in widget.actions)
                          CopyButton.action(
                            glyph: action.glyph,
                            label: action.label,
                            also: action.also,
                            onPressed: action.onPressed,
                            shown: copying,
                            chip: phone && !action.iconAlone,
                            group: this,
                            onHover: (over) => setState(() => _overCopy = over),
                          ),
                        CopyButton(
                          text: widget.text,
                          label: 'Copy',
                          shown: copying,
                          chip: phone,
                          group: this,
                          ground: widget.copyGround,
                          onHover: (over) => setState(() => _overCopy = over),
                        ),
                        if (widget.onReply case final reply?)
                          CopyButton.action(
                            glyph: Glyphs.thread,
                            label: 'Reply in thread',
                            onPressed: reply,
                            shown: copying,
                            chip: phone,
                            group: this,
                            onHover: (over) => setState(() => _overCopy = over),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// [button] with its tip on the desktop, as an item's actions have
  /// (shell.md, *An item's actions are icons*); the phone's chip says its
  /// word.
  /// How far its Copy floats from its time (the chat page's `.cpy`, past the
  /// time's own room).
  static const _apart = 4.0;
}

/// One of a message's actions beside its Copy ([MessageFrame.actions]):
/// its [glyph], what it does, [label], its tip and what screen readers say,
/// and what a press does. On the phone it's a chip with its word, or, with
/// [iconAlone], its icon still, whose tip a long press shows, so that three beside
/// a message's name leave that in sight.
@immutable
class MessageAction {
  const MessageAction({
    required this.glyph,
    required this.label,
    required this.onPressed,
    this.also,
    this.iconAlone = false,
  });

  final GlyphData glyph;
  final String label;

  /// What a click on it does with a key held, in its tip ([Tip.also]).
  final String? also;
  final VoidCallback onPressed;
  final bool iconAlone;
}

/// [child], a message's whole row in the [MessageFrame] around it, as the
/// chat page's `.msg` is: the pointer hovers it on the desktop, showing its
/// Copy, and a tap marks it on the phone, a tap outside putting the mark
/// away. With no frame around it, it is [child] alone. The chat's bubbles,
/// a thread's notes and a decision's thread's words are framed alike.
class FramedMessage extends StatelessWidget {
  const FramedMessage({super.key, this.says, required this.child});

  /// What a screen reader names it where a tap marks it, for one whose words
  /// are all in a button of their own, as an earlier message's opened from its
  /// line; none for one named by its words.
  final String? says;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final frame = MessageFrame.of(context);
    if (frame == null) return child;
    // A message that stands as a line has nothing a tap shows.
    final phone =
        FormFactor.of(context) == FormFactor.phone && frame.widget.copies;
    // The finger's tap and the screen reader's do the same.
    void taps() {
      ThreadKeyboard.tappedWords(context);
      frame.tap();
    }

    return MouseRegion(
      onEnter: (_) => frame.hover(true),
      onExit: (_) => frame.hover(false),
      child: TapRegion(
        groupId: frame,
        enabled: frame.marked,
        onTapOutside: frame.downOutside,
        onTapUpOutside: frame.upOutside,
        child: TapShows(
          button: phone ? true : null,
          label: phone ? says : null,
          onTap: phone ? taps : null,
          child: GestureDetector(
            behavior: phone ? HitTestBehavior.opaque : null,
            onTap: phone ? taps : null,
            excludeFromSemantics: true,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// That a tap marked the message in a [MessageFrame], on the phone, or that
/// a tap elsewhere put its mark away, told to what stands around it: your
/// words that wait for Send notes show their Edit and Delete with its Copy
/// ([WaitingToSend]), the one tap showing the message's actions.
class MessageMarked extends Notification {
  const MessageMarked(this.marked);

  final bool marked;
}

class _Scope extends InheritedWidget {
  const _Scope({
    required this.frame,
    required this.marked,
    required super.child,
  });

  final MessageFrameState frame;
  final bool marked;

  @override
  bool updateShouldNotify(_Scope oldWidget) => marked != oldWidget.marked;
}

/// Its child at its own size, stood beside what [anchor] keys, wherever the
/// frame it stands at the top left of draws that: the point [childAt] of it
/// at the point [anchorAt] of the keyed piece, moved by [offset], as Copy
/// stands beside its message's time. With nothing keyed, it stands at the
/// frame's top left.
///
/// It finds the piece from its key as the tap's mark does ([TapMark]), as
/// it paints, once everything has its place; but where the mark only
/// paints, this places a child that takes clicks and shows tips, so it
/// stands it there for its hits and its transform too. A
/// [CompositedTransformFollower] did this before A112, but no tip can show
/// under one: a tip's overlay can't reckon its place through it.
class _Beside extends SingleChildRenderObjectWidget {
  const _Beside({
    required this.anchor,
    required this.anchorAt,
    required this.childAt,
    required this.offset,
    required Widget super.child,
  });

  final GlobalKey anchor;
  final Alignment anchorAt;
  final Alignment childAt;
  final Offset offset;

  @override
  _RenderBeside createRenderObject(BuildContext context) =>
      _RenderBeside(anchor, anchorAt, childAt, offset);

  @override
  void updateRenderObject(BuildContext context, _RenderBeside render) => render
    ..anchor = anchor
    ..anchorAt = anchorAt
    ..childAt = childAt
    ..offset = offset;
}

class _RenderBeside extends RenderProxyBox {
  _RenderBeside(this._anchor, this._anchorAt, this._childAt, this._offset);

  GlobalKey _anchor;
  set anchor(GlobalKey value) {
    if (value == _anchor) return;
    _anchor = value;
    markNeedsPaint();
  }

  Alignment _anchorAt;
  set anchorAt(Alignment value) {
    if (value == _anchorAt) return;
    _anchorAt = value;
    markNeedsPaint();
  }

  Alignment _childAt;
  set childAt(Alignment value) {
    if (value == _childAt) return;
    _childAt = value;
    markNeedsPaint();
  }

  Offset _offset;
  set offset(Offset value) {
    if (value == _offset) return;
    _offset = value;
    markNeedsPaint();
  }

  /// Where its child stands, from its own top left, as it last painted.
  Offset _at = Offset.zero;

  /// Where its child stands beside the keyed piece, as it is drawn now,
  /// within the frame's width, which it stands at the top left of: where
  /// the piece's line ends too near the frame's edge for it, as a long name
  /// can leave it, it stands against that edge, over the line's end, never
  /// past it, out of reach.
  Offset _place(RenderBox child) {
    final piece = _anchor.currentContext?.findRenderObject();
    if (piece is! RenderBox || !piece.attached || !piece.hasSize) {
      return Offset.zero;
    }
    final rect = MatrixUtils.transformRect(
      piece.getTransformTo(this),
      Offset.zero & piece.size,
    );
    final at =
        rect.topLeft +
        _anchorAt.alongSize(rect.size) -
        _childAt.alongSize(child.size) +
        _offset;
    final frame = parent;
    if (frame is! RenderBox || !frame.hasSize) return at;
    final room = frame.size.width - child.size.width;
    return Offset(room <= 0 ? 0 : clampDouble(at.dx, 0, room), at.dy);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    _at = _place(child);
    context.paintChild(child, offset + _at);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_at.dx, _at.dy, 0, 1);

  // Its child stands outside its own box, so a hit is its child's alone.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _at,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}

/// A tap's mark (the chat page's `.tapped`), under a message: a ring of the
/// stronger line around your bubble, or the surface under the agent's words,
/// out past them and rounded as much again. It goes [around] what the key
/// keys, wherever that is drawn in the box it fills.
class TapMark extends StatefulWidget {
  const TapMark({
    super.key,
    required this.around,
    required this.ring,
    required this.colour,
  });

  final GlobalKey around;

  /// The corners of your bubble, or null for the agent's words.
  final BorderRadius? ring;

  final Color colour;

  @override
  State<TapMark> createState() => _TapMarkState();
}

class _TapMarkState extends State<TapMark> {
  /// Where the mark is drawn.
  final _ground = GlobalKey();

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: _ground,
    painter: _MarkPainter(
      around: widget.around,
      ground: _ground,
      ring: widget.ring,
      colour: widget.colour,
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.around,
    required this.ground,
    required this.ring,
    required this.colour,
  });

  final GlobalKey around;
  final GlobalKey ground;
  final BorderRadius? ring;
  final Color colour;

  /// How far the mark reaches past your bubble, and past the agent's words.
  static const _yours = 2.0;
  static const _agents = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    final box = around.currentContext?.findRenderObject();
    final self = ground.currentContext?.findRenderObject();
    if (box is! RenderBox || self is! RenderBox) return;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(self),
      Offset.zero & box.size,
    );
    final paint = Paint()..color = colour;
    if (ring case final corners?) {
      final bubble = corners.toRRect(rect);
      canvas.drawDRRect(bubble.inflate(_yours), bubble, paint);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(_agents),
          // A ground around a message, a box in the page (look.md).
          const Radius.circular(Radii.card),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.around != around ||
      oldDelegate.ring != ring ||
      oldDelegate.colour != colour;
}
