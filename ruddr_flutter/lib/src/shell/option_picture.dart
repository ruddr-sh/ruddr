import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/form_factor.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/width_builder.dart';

/// Where an option's picture stands and how large it shows (decisions.md,
/// *You see an option's picture whole*): [beside] its words, or under them.
typedef PictureStand = ({bool beside, Size size});

/// The room between an option's words and the picture [PictureStand.beside]
/// them.
const _between = 26.0;

/// How wide an option's words stay at the least beside its picture, before
/// the system's text size.
const _leastWords = 340.0;

/// How wide an option is that isn't a narrow column: about where a phone's
/// screen has room beside its words, whatever the system's text size.
const _wide = 480.0;

/// The room over and under a picture as tall as the decision you see, the
/// two together.
const _around = 26.0;

/// Where a picture stands, [own] in size, in an option [across] wide, of a
/// decision you see [seen] of: always whole, never taller than two thirds of
/// what you see, nor larger than its own size.
///
/// It stands beside words that keep [words] at the least, half the width at
/// most, where that shows it at least two thirds as large as under them;
/// else under them, as wide as they are at most, as one [alone], with no
/// words by it, does. In a narrow column, as a page's margin or the side
/// panel as it opens, a tall one that [fills] it takes the height you see.
PictureStand pictureStand(
  Size own, {
  required double across,
  required double seen,
  required double words,
  required bool alone,
  required bool fills,
}) {
  Size within(double wide, double tall) =>
      own * [1.0, wide / own.width, tall / own.height].reduce(math.min);
  final most = seen * 2 / 3;
  final room = across - _between - words;
  final under = within(across, most);
  if (!alone && room > 0) {
    final beside = within(math.min(across / 2, room), most);
    if (beside.width * 3 >= under.width * 2) {
      return (beside: true, size: beside);
    }
  }
  return (
    beside: false,
    size: fills && across < _wide
        ? within(across, math.max(most, seen - _around))
        : under,
  );
}

/// Around a decision's scroll, tells what's in it how much of the decision
/// you see ([of]), for a picture to be sized by.
///
/// That's the tallest its scroll has stood since the window last changed its
/// size: what grows at its foot as you write or pick, or the phone's
/// keyboard, takes some of the scroll and leaves the pictures you're
/// comparing as they are.
class DecisionSight extends StatefulWidget {
  const DecisionSight({super.key, required this.child});

  final Widget child;

  /// How tall the decision around [context] is seen; endless with none.
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Seen>()?.height ??
      double.infinity;

  @override
  State<DecisionSight> createState() => _DecisionSightState();
}

class _DecisionSightState extends State<DecisionSight> {
  Size? _window;
  var _tallest = 0.0;

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    if (window != _window) {
      _window = window;
      _tallest = 0;
    }
    return LayoutBuilder(
      builder: (context, room) {
        _tallest = math.max(_tallest, room.maxHeight);
        return _Seen(height: _tallest, child: widget.child);
      },
    );
  }
}

class _Seen extends InheritedWidget {
  const _Seen({required this.height, required super.child});

  final double height;

  @override
  bool updateShouldNotify(_Seen oldWidget) => height != oldWidget.height;
}

/// An option's [words] and its [picture], where [pictureStand] has it: in
/// the same tree beside them or under them, so that its words keep what you
/// selected in them as the window is dragged past where it turns.
///
/// Its picture folds away in place as the decision settles on another, its
/// words widening where it stood beside them, and one that comes opens the
/// same way (motion.md).
class WordsAndPicture extends StatefulWidget {
  const WordsAndPicture({
    super.key,
    required this.words,
    required this.own,
    required this.picture,
    required this.gap,
  });

  /// Null for an option of a title alone.
  final Widget? words;

  /// Its picture's own size, in pixels, or its well's while that isn't known.
  final Size own;

  /// Null for none, or once its decision settled on another.
  final Widget? picture;

  /// The room over a picture under its words.
  final double gap;

  @override
  State<WordsAndPicture> createState() => _WordsAndPictureState();
}

class _WordsAndPictureState extends State<WordsAndPicture> {
  /// Where the picture last stood, which it folds away from.
  PictureStand _stood = (beside: false, size: Size.zero);

  /// How many times its size the text is drawn, so that larger words keep as
  /// much of a line.
  static double _larger(BuildContext context) => math.max(
    1,
    MediaQuery.textScalerOf(context).scale(FontSizes.m) / FontSizes.m,
  );

  @override
  Widget build(BuildContext context) => WidthBuilder(
    builder: (context, across) {
      final WordsAndPicture(:words, :own, :picture, :gap) = widget;
      if (picture != null) {
        _stood = pictureStand(
          own / MediaQuery.devicePixelRatioOf(context),
          across: across,
          seen: DecisionSight.of(context),
          words: _leastWords * _larger(context),
          alone: words == null,
          // The phone's sheet pulls up over its page, and a tall one keeps
          // to two thirds of it.
          fills: FormFactor.of(context) != FormFactor.phone,
        );
      }
      final (:beside, :size) = _stood;
      return Flex(
        direction: beside ? Axis.horizontal : Axis.vertical,
        mainAxisSize: beside ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: beside
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: [
          Flexible(
            flex: beside ? 1 : 0,
            fit: FlexFit.tight,
            child: words ?? const SizedBox.shrink(),
          ),
          Fold(
            axis: beside ? Axis.horizontal : Axis.vertical,
            corner: true,
            cutsOpen: false,
            fades: true,
            child: picture == null
                ? null
                : Padding(
                    padding: beside
                        ? const EdgeInsetsDirectional.only(start: _between)
                        : EdgeInsets.only(top: words == null ? 0 : gap),
                    child: SizedBox.fromSize(size: size, child: picture),
                  ),
          ),
        ],
      );
    },
  );
}
