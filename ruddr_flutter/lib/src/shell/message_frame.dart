import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/glyph.dart';
import 'copy_button.dart';

/// What a message in the thread draws past the edges of its piece, whose fold
/// (a SizeTransition) would cut it (chat.md, *Hover and copy*): its Copy,
/// floating beside its time, toward the middle of the chat, and on the phone
/// a tap's mark, drawn under the message and out past it.
///
/// Its Copy shows on the desktop while the pointer is over the message or
/// over the Copy, and on the phone once a tap marks the message, until a tap
/// anywhere else; a scroll keeps it. The message inside tells it of the
/// pointer and the tap through [MessageFrame.of], leads its Copy from where
/// it draws its time ([MessageFrameState.time]), and keys what the mark goes
/// around ([MessageFrameState.marks]). Its code blocks show their own Copy
/// with it ([CopyShown]).
class MessageFrame extends StatefulWidget {
  const MessageFrame({
    super.key,
    required this.text,
    this.ring,
    this.onReply,
    this.copyGround,
    required this.child,
  });

  /// What its Copy stands on where it floats over the message's words, as
  /// over the end of your first line in a thread's card; none in the chat,
  /// where it floats beside them.
  final Color? copyGround;

  /// Reply in thread, which opens a thread from the message, shown
  /// beside its Copy as Copy shows (threads.md; the coordinator's p3);
  /// none where it can't, as in a thread's own messages.
  final VoidCallback? onReply;

  /// What its Copy copies.
  final String text;

  /// The corners of your bubble, which a tap's mark rings, its Copy before
  /// your time; or null for the agent's words, which a tap's mark grounds,
  /// its Copy after its time.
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
    with SingleTickerProviderStateMixin {
  /// Where the message draws its time, which its Copy floats beside.
  final time = LayerLink();

  /// What a tap's mark goes around: the agent's words, or your bubble.
  final marks = GlobalKey();

  late final _mark = AnimationController(vsync: this);
  late final _marking = Motion.curved(_mark);

  /// Whether the pointer is over the message, and over its Copy.
  var _over = false;
  var _overCopy = false;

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

  /// Marks it, on the phone, for a tap on the message.
  void tap() {
    if (FormFactor.of(context) != FormFactor.phone) return;
    setState(() => _marked = true);
    _mark.forward();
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
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final copying = phone ? _marked : _over || _overCopy;
    final yours = widget.ring != null;
    return _Scope(
      frame: this,
      marked: _marked,
      child: CopyShown(
        shown: copying,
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
            Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: time,
                targetAnchor: yours
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                followerAnchor: yours
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                offset: Offset(yours ? -_apart : _apart, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: phone ? 6 : 2,
                  children: [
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
                      _tipped(
                        phone,
                        CopyButton.action(
                          glyph: Glyphs.thread,
                          label: 'Reply in thread',
                          onPressed: reply,
                          shown: copying,
                          chip: phone,
                          group: this,
                          onHover: (over) => setState(() => _overCopy = over),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [button] with its tip on the desktop, as an item's actions have
  /// (shell.md, *An item's actions are icons*); the phone's chip says its
  /// word.
  static Widget _tipped(bool phone, Widget button) =>
      phone ? button : Tooltip(message: 'Reply in thread', child: button);

  /// How far its Copy floats from its time (the chat page's `.cpy`, past the
  /// time's own room).
  static const _apart = 4.0;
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
          const Radius.circular(_agents * 2),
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
