import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import 'centred_column.dart';
import 'follows_foot.dart';
import 'glyph.dart';
import 'in_view.dart';
import 'jump_button.dart';
import 'quiet_scrollbar.dart' show ThumbFoot;
import 'wheel_glide.dart' show WheelGlidePosition;

/// Where the newest message of the card you're in stands, in a list that
/// scrolls cards as tall as what they hold (threads.md, *One core*; L748): what
/// the chat's To the latest over that list goes by ([LatestOver]), as one over
/// a card with a scroll of its own goes by that ([FollowsFoot]). It speaks for
/// that card alone, never for another with something new.
class LatestBelow extends ChangeNotifier {
  /// The card you're in, by its key; null in none.
  Object? _card;

  /// What draws that card and its newest message, once it told where that
  /// stands.
  BuildContext? _at;
  BuildContext? _message;

  /// How far up from the list's foot what shows it reaches ([LatestOver]).
  var _reach = 0.0;

  /// Whether that message ends under the list's view with the card's head clear
  /// of what shows this; whether it ended in sight since you came into the card;
  /// whether it has an answer you haven't seen; and whether a press is taking
  /// the list there.
  var _under = false;
  var _footSeen = false;
  var _news = false;
  var _heading = false;

  var _gone = false;

  /// Whether it shows: with that message under the view, once you've scrolled
  /// up from it, or an answer you haven't seen in it, and never over the card's
  /// head, whose Resolve and Open in the panel stand where it does.
  bool get shown => _under && (_footSeen || _news) && !_heading;

  /// Whether it wears its dot.
  bool get news => _news;

  /// You're in the card [card] names, none for null, as for one the list leaves
  /// out: another starts anew, as one that comes back does. Told as the list is
  /// built, over what shows it.
  void isIn(Object? card) {
    if (card == _card) return;
    _card = card;
    _at = _message = null;
    _under = _footSeen = _news = _heading = false;
  }

  /// Card [card], which [at] draws under its [head], has its newest [message] at
  /// [share] now, as it was last laid out, with an answer in it you haven't seen
  /// or none, [news].
  void stands(
    Object? card,
    ViewShare share, {
    required BuildContext at,
    required BuildContext? head,
    required BuildContext message,
    required bool news,
  }) {
    if (card == null || card != _card) return;
    final view = share.view;
    final was = (shown, _news);
    _at = at;
    _message = message;
    _news = news;
    _footSeen |= view != null && share.foot;
    // An empty view shows none of its messages: the card is out of sight, or its
    // head alone stands at the list's foot.
    _under =
        view != null &&
        !view.isEmpty &&
        share.child.bottom > view.bottom + footNear &&
        _clearOf(head);
    if ((shown, _news) != was) notifyListeners();
  }

  /// Whether what shows this, at the list's foot, would leave the card's [head]
  /// uncovered: with the head's foot no lower than where that reaches up to, in
  /// sight or not.
  bool _clearOf(BuildContext? head) {
    if (head == null || !head.mounted) return false;
    final view = Scrollable.maybeOf(
      head,
      axis: Axis.vertical,
    )?.context.findRenderObject();
    if (view is! RenderBox) return false;
    final place = _placeIn(view, head);
    return place != null && place.foot <= view.size.height - _reach;
  }

  /// Takes the list to the end of that card's newest message, and to the box
  /// under it as far as there's room, the card's foot [under] over the view's at
  /// the most ([_landsAt]). It goes as To the latest does in a thread: a jump from
  /// far, then a glide over [glide] ([WheelGlidePosition.glideToFoot]).
  Future<void> go(Duration glide, {required double under}) async {
    final card = _card;
    final at = _at;
    if (at == null || !at.mounted) return;
    final position = Scrollable.maybeOf(at, axis: Axis.vertical)?.position;
    if (position is! WheelGlidePosition) return;
    _heading = true;
    notifyListeners();
    await position.glideToFoot(
      glide,
      foot: () => _landsAt(position, under: under),
    );
    if (_gone || card != _card) return;
    // Where the glide left it, so that it never shows again for the frame
    // before the card tells it.
    _heading = _under = false;
    notifyListeners();
  }

  /// Where [position] stands as it lands ([go]), by where what it goes to was
  /// last laid out: no further down than leaves the message in sight whole, or
  /// the last of one taller than half the view, as over a draft as tall as that.
  double _landsAt(ScrollPosition position, {required double under}) {
    final view = position.context.storageContext.findRenderObject();
    if (view is! RenderBox) return position.pixels;
    final card = _placeIn(view, _at);
    final message = _placeIn(view, _message);
    if (card == null || message == null) return position.pixels;
    final tall = view.size.height;
    return position.pixels +
        math.min(
          card.foot + under - tall,
          math.max(message.top, message.foot - tall / 2),
        );
  }

  /// Where what draws [at] stands down [view]; null once it's gone.
  static ({double top, double foot})? _placeIn(
    RenderBox view,
    BuildContext? at,
  ) {
    final box = at == null || !at.mounted ? null : at.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    final place = MatrixUtils.transformRect(
      box.getTransformTo(view),
      Offset.zero & box.size,
    );
    return (top: place.top, foot: place.bottom);
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// [child], a list of cards, under the chat's To the latest ([JumpButton];
/// chat.md, *Scrolled up*), still at its foot's right as it scrolls, over its
/// column, [column] wide at the most with [padding] around it, as that stands
/// in the list ([SliverCentredColumn]). It shows as [latest] says, which it tells
/// how far up it reaches.
class LatestOver extends HookWidget {
  const LatestOver({
    super.key,
    required this.latest,
    required this.width,
    required this.padding,
    required this.column,
    required this.child,
  });

  final LatestBelow latest;

  /// How wide the list stands.
  final double width;
  final EdgeInsets padding;
  final double? column;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Built once it first shows, fading as it comes and goes from then on.
    final built = useRef(false);
    latest._reach = JumpButton.reachOf(context, above: FollowsFoot.jumpInset);
    final column = this.column;
    final right = column == null
        ? padding.right
        : math.max(
            padding.right,
            width -
                column -
                SliverCentredColumn.startIn(
                  width,
                  padding: padding,
                  column: column,
                  ratio: MediaQuery.devicePixelRatioOf(context),
                  across: ColumnAcross.of(context),
                ),
          );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        ThumbFoot(
          room: JumpButton.footOf(context, above: FollowsFoot.jumpInset),
          child: child,
        ),
        Positioned(
          right: right + FollowsFoot.jumpInset,
          bottom: FollowsFoot.jumpInset,
          child: ListenableBuilder(
            listenable: latest,
            builder: (context, _) {
              final shown = latest.shown;
              built.value |= shown;
              if (!built.value) return const SizedBox.shrink();
              return JumpButton(
                glyph: Glyphs.chevronsDown,
                label: 'To the latest',
                shown: shown,
                dot: latest.news,
                onPressed: () => unawaited(
                  latest.go(Motion.of(context).medium, under: padding.bottom),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
