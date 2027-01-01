import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/pictures.dart' show isSvg;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart' show PageId;
import '../model/phone_platform.dart';
import '../model/picture.dart';
import '../model/picture_size.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/coming_picture.dart';
import '../widgets/control.dart';
import '../widgets/glyph.dart';
import '../widgets/ios_back_edge.dart';
import '../widgets/lent_keys.dart';
import '../widgets/pending_dim.dart';
import '../widgets/svg_picture.dart';
import '../widgets/swipe_away.dart';
import '../widgets/system_bars.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'composer_images.dart' show boxPictureOf, thereOf;
import 'image_marks.dart';
import 'message_text.dart';

/// A picture you sent, by its id and where it is, as large as the room it
/// covers takes, or whole with none.
typedef PictureOf = ({String id, PictureAt at, PictureRoom? room});

/// A picture you sent, as this device has it, or as the server gives it
/// ([Backend.readPicture]).
final pictureProvider = FutureProvider.autoDispose.family<Picture, PictureOf>(
  (ref, of) =>
      ref.watch(backendProvider).readPicture(of.id, of.at, room: of.room),
  retry: (_, _) => null,
);

/// Where the images of the messages under it are a page's notes': page
/// [page]'s, which the server reads wherever it keeps them
/// ([OnPage]), never by its chat, which can change, or be
/// none, as a PR's review's before an agent joins (S567; A392). A page's
/// pane and its card stand under it.
class PageImages extends InheritedWidget {
  const PageImages({super.key, required this.page, required super.child});

  final PageId page;

  /// The page whose notes' images [context] draws, if any.
  static PageId? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageImages>()?.page;

  @override
  bool updateShouldNotify(PageImages old) => old.page != page;
}

/// The images a message of yours carried, under its words (the shell page's
/// chat drawing, its `.shot`): each in a box as the drawing's, which its
/// image covers, in a row that wraps. One on its way shows its own; one the
/// server brought reads each by its id. Each whose marker the words draw
/// shows the marker's number on it, so the marker reads (A66). A click
/// opens one whole ([openImageWhole]).
class MessageImages extends StatelessWidget {
  const MessageImages({super.key, required this.chat, required this.message});

  /// The chat whose message it is, which keeps its images: null while
  /// its place doesn't know it yet, when the boxes of those the server
  /// keeps stand empty until it does, as until their bytes come. A page's
  /// note's read by its page instead ([PageImages]).
  final ChatId? chat;

  final YourMessage message;

  /// Whether [message] shows any.
  static bool any(YourMessage message) =>
      (message.ownImages ?? message.images).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final count = (message.ownImages ?? message.images).length;
    final marked = markedImagesIn(message.text, count);
    int? numberOf(int index) => marked.contains(index + 1) ? index + 1 : null;
    return MessageShots(
      shots: [
        if (message.ownImages case final images?)
          for (final (index, image) in images.indexed)
            YourShot(
              key: ValueKey(index),
              image: image,
              number: numberOf(index),
            )
        else
          for (final (index, id) in message.images.indexed)
            _KeptShot(
              key: ValueKey(index),
              chat: chat,
              id: id,
              number: numberOf(index),
            ),
      ],
    );
  }
}

/// Images under words, as your bubble's are (the shell page's `.shot`): in
/// a row that wraps, as wide at its widest as they are side by side. A
/// note's at rest too (L114).
class MessageShots extends StatelessWidget {
  const MessageShots({super.key, required this.shots});

  final List<Widget> shots;

  @override
  Widget build(BuildContext context) =>
      _SpacedWrap(spacing: 6, runSpacing: 6, children: shots);
}

/// A [Wrap] as wide at its widest as its children side by side with the
/// [spacing] between them, which Flutter's own leaves out (wrap.dart's
/// `computeMaxIntrinsicWidth`): your bubble, as wide as what it holds
/// (`IntrinsicWidth`), then has room for two images in a row, as the
/// window has.
class _SpacedWrap extends Wrap {
  const _SpacedWrap({super.spacing, super.runSpacing, super.children});

  @override
  RenderWrap createRenderObject(BuildContext context) => _RenderSpacedWrap(
    direction: direction,
    alignment: alignment,
    spacing: spacing,
    runAlignment: runAlignment,
    runSpacing: runSpacing,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection ?? Directionality.maybeOf(context),
    verticalDirection: verticalDirection,
    clipBehavior: clipBehavior,
  );
}

class _RenderSpacedWrap extends RenderWrap {
  _RenderSpacedWrap({
    super.direction,
    super.alignment,
    super.spacing,
    super.runAlignment,
    super.runSpacing,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.clipBehavior,
  });

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height) +
      (direction == Axis.horizontal && childCount > 1
          ? spacing * (childCount - 1)
          : 0);
}

/// An image of yours that this device has, as one of a message on its way,
/// or that another put up (A533), whose box stands empty until it's read.
class YourShot extends ConsumerWidget {
  const YourShot({super.key, required this.image, required this.number});

  final YourImage image;
  final int? number;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PendingDim(
    on: image.refused != null,
    child: MessageShot(
      picture: boxPictureOf(ref, image, MessageShot.roomIn(context)),
      whole: thereOf(image),
      label: image.name,
      number: number,
    ),
  );
}

/// An image of a message of yours that the server keeps, read by its [id]:
/// its box stands empty until its bytes come, and stays so if they can't.
class _KeptShot extends ConsumerWidget {
  const _KeptShot({
    super.key,
    required this.chat,
    required this.id,
    required this.number,
  });

  final ChatId? chat;
  final String id;
  final int? number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = switch ((PageImages.of(context), chat)) {
      (final page?, _) => OnPage(page),
      (null, final chat?) => InChat(chat),
      (null, null) => null,
    };
    PictureOf? of(PictureRoom? room) =>
        at == null ? null : (id: id, at: at, room: room);
    return MessageShot(
      picture: switch (of(MessageShot.roomIn(context))) {
        final small? => ref.watch(pictureProvider(small)).value,
        null => null,
      },
      whole: of(null),
      label: imageNameOf(id),
      number: number,
    );
  }
}

/// An image in your bubble (app.css's `.shot`): 160 by 80, rounded and
/// ringed as the page draws it, on the page's ground, which its image
/// covers once its [picture] is there, fading in ([ComingPicture]), with
/// its marker's [number] in its corner when the words draw its marker. A
/// click opens it whole.
class MessageShot extends StatelessWidget {
  const MessageShot({
    super.key,
    required this.picture,
    required this.whole,
    required this.label,
    this.number,
  });

  /// Its picture, as large as it's drawn at least: null until it comes.
  final Picture? picture;

  /// What it is opened whole, where [picture] may be smaller.
  final PictureOf? whole;

  /// What a screen reader calls it: its name.
  final String label;

  /// The number of its marker in the words, which it shows: null when they
  /// draw none.
  final int? number;

  /// The drawing's box.
  static const size = Size(160, 80);

  /// The room it covers on the screen, which a chip's picture asks for too,
  /// so that one read for either is there for both (A585).
  static PictureRoom roomIn(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return (
      width: (size.width * ratio).ceil(),
      height: (size.height * ratio).ceil(),
    );
  }

  /// Its corners: a picture's inside your bubble or a note, 12 in from
  /// their side, their corner less that (look.md, *Corners*), so square.
  static final _radius = Radii.inside(Radii.card, 12);

  /// How far its marker stands in from its top left corner.
  static const _inset = 5.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final picture = this.picture;
    final shot = Container(
      width: size.width,
      height: size.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(_radius),
      ),
      // Its ring inside its edge, as the page's inset shadow, over its image.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      // Empty until its bytes come, then it fades in (loading.md).
      child: ComingPicture(
        of: label,
        bytes: picture?.bytes,
        decodeWidth: roomIn(context).width,
      ),
    );
    final number = this.number;
    final open = picture == null
        ? null
        : () => openImageWhole(
            context,
            picture: picture,
            whole: whole,
            label: label,
          );
    return TouchTarget.heard(
      apart: open != null,
      child: Semantics(
        image: true,
        button: open != null,
        label: number == null ? label : 'Image $number, $label',
        onTap: open,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: picture == null
              ? MouseCursor.defer
              : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: open,
            child: number == null
                ? shot
                : Stack(
                    children: [
                      shot,
                      Positioned(
                        left: _inset - ImageMarker.room,
                        top: _inset,
                        child: ImageMarker(number: number),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Opens [picture], an image in your bubble that [context] draws, whole: it
/// grows from its place over the scrim, as large as the window leaves it
/// with [_margin] around it and never past its own size; on the phone, as
/// wide as the screen. A click, Escape or Back folds it back into its
/// place, as motion.md's sheets and popovers row moves (A59's answers).
///
/// One drawn smaller in its place opens at once as it is there, and [whole]
/// fades in over it as it comes (A585).
///
/// [fromBox], from its chip over a box's words as you write, the box keeps
/// the keys while it shows, its caret where it was, and the phone's
/// keyboard stays up: it takes no focus, yet every key is its own while it
/// shows, as a dialog's are, Escape closing it, and a tap on it is no tap
/// outside the box (A343).
Future<void> openImageWhole(
  BuildContext context, {
  required Picture picture,
  required PictureOf? whole,
  required String label,
  bool fromBox = false,
}) {
  final shot = context.findRenderObject()! as RenderBox;
  return _openWhole(
    context,
    [
      WholePicture(
        picture: picture,
        whole: whole,
        label: label,
        place: () => shot,
      ),
    ],
    at: 0,
    named: false,
    fromBox: fromBox,
  );
}

/// Opens [pictures] whole, as [openImageWhole] does one, the one [at] first:
/// ← and →, by key and by button, go from one to the next, each in the same
/// place in the window, so that you see what differs (decisions.md, *You see
/// an option's picture whole*). Its name stands over it. It folds back into
/// the place of the one it shows.
Future<void> openImagesWhole(
  BuildContext context,
  List<WholePicture> pictures, {
  required int at,
}) => _openWhole(context, pictures, at: at, named: true, fromBox: false);

/// A picture opened whole, one of those it goes between ([openImagesWhole]).
@immutable
class WholePicture {
  const WholePicture({
    required this.picture,
    this.whole,
    required this.label,
    required this.place,
  });

  /// It as its place draws it.
  final Picture picture;

  /// The whole one, where [picture] may be smaller.
  final PictureOf? whole;

  /// Its name.
  final String label;

  /// The box that draws it, which it grows from and folds back into; null
  /// once that has gone.
  final RenderBox? Function() place;

  /// How large it is whole, in pixels.
  Size get size => picture.whole ?? _here ?? MessageShot.size;

  Size? get _here => imageSizeOf(picture.bytes);

  /// What fades in over [picture] once it's read: none where it's whole.
  PictureOf? get comes => _here == size ? null : whole;
}

Future<void> _openWhole(
  BuildContext context,
  List<WholePicture> pictures, {
  required int at,
  required bool named,
  required bool fromBox,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  Rect? rectOf(RenderBox? shot) {
    if (shot == null || !overlay.attached || !shot.attached) return null;
    return MatrixUtils.transformRect(
      shot.getTransformTo(overlay),
      Offset.zero & shot.size,
    );
  }

  return navigator.push(
    _WholeImageRoute(
      pictures: pictures,
      at: at,
      named: named,
      from: rectOf(pictures[at].place())!,
      rectOf: rectOf,
      scrim: Palette.of(context).scrim,
      motion: Motion.of(context),
      phone: FormFactor.of(context) == FormFactor.phone,
      fromBox: fromBox,
    ),
  );
}

/// The room the desktop leaves around an image opened whole.
const _margin = 24.0;

/// The room at each side of one of several, for the arrow there.
const _besideArrows = _TurnButton.inset + _TurnButton.size + 12;

/// Where an image of [size], in pixels, stands opened whole in [area]: in
/// its middle, as large as [area] leaves it with [_margin] around it and
/// never past its own size at [ratio] pixels a point; on the [phone], as
/// wide as [area], or as tall when that is less. One of [several] leaves the
/// desktop's arrows their room beside it.
Rect wholeImageRect(
  Rect area,
  Size size, {
  required double ratio,
  required bool phone,
  bool several = false,
}) {
  final room = phone
      ? area
      : EdgeInsets.symmetric(
          horizontal: several ? _besideArrows : _margin,
          vertical: _margin,
        ).deflateRect(area);
  final own = size / ratio;
  final fit = [
    room.width / own.width,
    room.height / own.height,
    if (!phone) 1.0,
  ].reduce((least, each) => each < least ? each : least);
  return Rect.fromCenter(
    center: area.center,
    width: own.width * fit,
    height: own.height * fit,
  );
}

/// An image opened whole, over the scrim, which a click anywhere closes.
class _WholeImageRoute extends PopupRoute<void> {
  _WholeImageRoute({
    required this.pictures,
    required this._at,
    required this.named,
    required this.from,
    required this.rectOf,
    required this.scrim,
    required this.motion,
    required this.phone,
    this.fromBox = false,
  }) : super(requestFocus: fromBox ? false : null);

  /// What it goes between, one alone for a message's.
  final List<WholePicture> pictures;

  /// Which of them it shows.
  int _at;
  WholePicture get _shown => pictures[_at];

  /// Whether the name of the one it shows stands over it.
  final bool named;

  /// Where it grows from and folds back into: its place in what draws it.
  Rect from;
  final Rect? Function(RenderBox? shot) rectOf;
  Rect? get _place => rectOf(_shown.place());

  final Color scrim;
  final Motion motion;
  final bool phone;

  /// Whether it opened from a chip over a box's words, which keeps the keys
  /// ([openImageWhole]).
  final bool fromBox;

  /// Whether it takes the keys before the box it shows over, which keeps
  /// them ([_keys]).
  var _takesKeys = false;

  /// The keys, lent to it on the desktop by what had them, where no box
  /// keeps them.
  late final _lent = LentKeys(within: null);

  // Start folding at fit on the first tap and keep the route's input alive
  // until the same recognizer can tell whether it was the start of a pair.
  late final AnimationController _tapFold;
  late final CurvedAnimation _folding;
  late final CurvedAnimation _opening;
  late final Animation<double> _visible;
  Timer? _singleTap;

  @override
  void install() {
    super.install();
    _tapFold = AnimationController(vsync: navigator!, value: 1);
    _folding = Motion.curved(_tapFold);
    _opening = Motion.curved(animation!);
    _visible = AnimationMin(_opening, _folding);
  }

  void _tapped({required bool atFit, required Motion motion}) {
    if (!isCurrent || _singleTap != null) return;
    if (atFit) {
      from = _place ?? from;
      _tapFold
        ..duration = motion.medium
        ..reverse();
    }
    _singleTap = Timer(kDoubleTapTimeout, () {
      if (!isCurrent) return;
      // The fitted picture already folded while the route held the input.
      if (atFit) controller!.value = 0;
      _close();
    });
  }

  void _holdClose() {
    // A second tap in the same series has landed. Keep the cancelled timer
    // as the pending close until the recognizer reports a tap or a cancel.
    _singleTap?.cancel();
    _tapFold.stop();
  }

  void _restore(Motion motion) {
    _singleTap?.cancel();
    _singleTap = null;
    _tapFold
      ..duration = motion.medium
      ..forward();
  }

  void _close() {
    if (isCurrent) navigator!.pop();
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    if (nextRoute != null && _singleTap != null) _restore(motion);
    super.didChangeNext(nextRoute);
  }

  @override
  TickerFuture didPush() {
    if (fromBox) {
      FocusManager.instance.addEarlyKeyEventHandler(_keys);
      _takesKeys = true;
    } else if (!phone) {
      _lent.borrow();
    }
    return super.didPush();
  }

  /// Every key while it shows over a box that keeps the keys, before the
  /// box's own, as a dialog's are: Escape closes it, and none reaches the
  /// box under it, its Enter sending nothing. What stands over it takes
  /// its own.
  KeyEventResult _keys(KeyEvent event) {
    if (!isCurrent) return KeyEventResult.ignored;
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      navigator?.pop();
    }
    return KeyEventResult.handled;
  }

  @override
  bool didPop(void result) {
    _singleTap?.cancel();
    _singleTap = null;
    from = _place ?? from;
    _letKeysGo();
    _lent.giveBack();
    return super.didPop(result);
  }

  @override
  void dispose() {
    _singleTap?.cancel();
    _letKeysGo();
    _lent.leave();
    _folding.dispose();
    _opening.dispose();
    _tapFold.dispose();
    super.dispose();
  }

  void _letKeysGo() {
    if (_takesKeys) FocusManager.instance.removeEarlyKeyEventHandler(_keys);
    _takesKeys = false;
  }

  /// Over a box that keeps the keys, it and its scrim stand in the text
  /// fields' tap group, so that a tap that closes it is no tap outside
  /// the box.
  Widget _ofBox(Widget child) =>
      fromBox ? TextFieldTapRegion(child: child) : child;

  @override
  Widget buildModalBarrier() {
    final fade = _visible.drive(
      ColorTween(begin: scrim.withValues(alpha: 0), end: scrim),
    );
    final barrier = _ofBox(
      AnimatedModalBarrier(
        color: fade,
        semanticsLabel: barrierLabel,
        onDismiss: _close,
      ),
    );
    if (!isPhone(defaultTargetPlatform)) return barrier;
    return ListenableBuilder(
      listenable: fade,
      builder: (context, barrier) =>
          StatusBarGround(color: fade.value!, child: barrier!),
      child: barrier,
    );
  }

  @override
  Color get barrierColor => scrim;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close';

  @override
  Duration get transitionDuration => motion.medium;

  @override
  Duration get reverseTransitionDuration => motion.medium;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _ofBox(WholeImage._(this));
}

/// The picture opened from its place in a message or composer.
class WholeImage extends ConsumerStatefulWidget {
  const WholeImage._(this._route);

  final _WholeImageRoute _route;

  @override
  ConsumerState<WholeImage> createState() => _WholeImageState();
}

// The point of the picture at the viewport's centre, in fractions of the
// full picture, survives a change of viewport size.
typedef _PictureView = ({double scale, Offset focus});
const _fitView = (scale: 1.0, focus: Offset(.5, .5));

class _PictureBounds {
  const _PictureBounds(this.area, this.fit, this.maxScale);

  final Rect area;
  final Rect fit;
  final double maxScale;

  Rect rectOf(_PictureView view) {
    if (view == _fitView) return fit;
    final size = fit.size * view.scale;
    final offset = const Offset(.5, .5) - view.focus;
    return Rect.fromCenter(
      center: fit.center + offset.scale(size.width, size.height),
      width: size.width,
      height: size.height,
    );
  }

  _PictureView within(_PictureView view, {bool dragging = false}) {
    final scale = view.scale.clamp(1.0, maxScale);
    if (scale == 1) return _fitView;
    final size = fit.size * scale;
    double limit(double focus, double drawn, double room) {
      if (drawn <= room) return .5;
      final reach = (drawn - room) / 2;
      final overrun = dragging ? room / 6 : 0.0;
      final half = (reach + overrun) / drawn;
      return focus.clamp(.5 - half, .5 + half);
    }

    return (
      scale: scale,
      focus: Offset(
        limit(view.focus.dx, size.width, area.width),
        limit(view.focus.dy, size.height, area.height),
      ),
    );
  }

  _PictureView around(
    _PictureView view,
    Offset from,
    Offset to,
    double scale, {
    bool dragging = false,
  }) {
    final nextScale = scale.clamp(1.0, maxScale);
    final rect = rectOf(view);
    final offset = from - rect.topLeft;
    final delta = to - fit.center;
    return within((
      scale: nextScale,
      focus: Offset(
        offset.dx / rect.width - delta.dx / (fit.width * nextScale),
        offset.dy / rect.height - delta.dy / (fit.height * nextScale),
      ),
    ), dragging: dragging);
  }
}

class _WholeImageState extends ConsumerState<WholeImage>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this, value: 1);
  _PictureView _from = _fitView;
  _PictureView _to = _fitView;
  late _PictureBounds _bounds;
  Offset? _lastFocal;
  var _lastScale = 1.0;
  var _edgeDistance = 0.0;

  /// How each you went on from stood as you did, which it fades out at.
  final _left = <int, _PictureView>{};

  _WholeImageRoute get _route => widget._route;
  bool get _ready => _route.isCurrent && _route.animation!.isCompleted;

  _PictureView get _view {
    final step = Motion.curve.transform(_motion.value);
    final view = (
      scale: lerpDouble(_from.scale, _to.scale, step)!,
      focus: Offset.lerp(_from.focus, _to.focus, step)!,
    );
    return _lastFocal != null || _motion.isAnimating
        ? view
        : _bounds.within(view);
  }

  bool get _atFit => _view.scale == 1 && _to.scale == 1;

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _show(_PictureView to, {bool glide = false}) {
    final from = _view;
    _from = from;
    _to = to;
    final duration = Motion.of(context).short;
    if (glide && from != to && duration != Duration.zero) {
      _motion
        ..duration = duration
        ..forward(from: 0);
    } else {
      _motion.value = 1;
    }
  }

  bool _holdsClose(int count) =>
      count.isEven && _route.isCurrent && _route._singleTap != null;

  void _tapDown(SerialTapDownDetails tap) {
    if (_holdsClose(tap.count)) _route._holdClose();
  }

  void _tapCancel(SerialTapCancelDetails tap) {
    if (_holdsClose(tap.count)) _route._restore(Motion.of(context));
  }

  void _tap(SerialTapUpDetails tap) {
    if (!_route.isCurrent) return;
    if (!_route.animation!.isCompleted) {
      _route._close();
      return;
    }
    final motion = Motion.of(context);
    if (_holdsClose(tap.count)) {
      _route._restore(motion);
      final point = tap.localPosition;
      _show(
        _atFit ? _bounds.around(_fitView, point, point, 2.5) : _fitView,
        glide: true,
      );
    } else if (_atFit && !_bounds.fit.contains(tap.localPosition)) {
      _route._close();
    } else {
      _route._tapped(atFit: _atFit, motion: motion);
    }
  }

  /// Goes on to the next, or back [by] one, which fades in at fit where the
  /// other fades out.
  void _turn(int by) {
    final to = _route._at + by;
    if (to < 0 || to >= _route.pictures.length) return;
    if (!_route.isCurrent || _route._singleTap != null) return;
    setState(() {
      _left[_route._at] = _view;
      _left.remove(to);
      _route._at = to;
      _lastFocal = null;
      _from = _to = _fitView;
      _motion.value = 1;
    });
  }

  void _scaleStart(ScaleStartDetails details) {
    if (!_ready || _route._singleTap != null) return;
    _show(_view);
    _lastFocal = details.localFocalPoint;
    _lastScale = 1;
  }

  void _scaleUpdate(ScaleUpdateDetails details) {
    final last = _lastFocal;
    if (last == null || details.scale <= 0) return;
    final point = details.localFocalPoint;
    _show(
      _bounds.around(
        _view,
        last,
        point,
        _view.scale * details.scale / _lastScale,
        dragging: true,
      ),
    );
    _lastFocal = point;
    _lastScale = details.scale;
  }

  void _scaleEnd(ScaleEndDetails details) {
    if (_lastFocal == null) return;
    _show(_bounds.within(_view), glide: true);
    _lastFocal = null;
  }

  /// The wheel with Ctrl held, which zooms it on the desktop.
  ScrollTaker? _zoomed() =>
      isPhone(defaultTargetPlatform) ||
          !HardwareKeyboard.instance.isControlPressed ||
          !_ready ||
          _route._singleTap != null
      ? null
      : WheelTaker(
          this,
          onTurn: (notch, point) {
            final factor = math.exp(
              -notch.scrollDelta.dy / kDefaultMouseScrollToScaleFactor,
            );
            _show(_bounds.around(_view, point, point, _view.scale * factor));
          },
        );

  @override
  Widget build(BuildContext context) {
    final _WholeImageRoute(:pictures, _shown: shown, _at: at) = _route;
    final comes = shown.comes;
    final came = comes == null ? null : ref.watch(pictureProvider(comes)).value;
    final bars = MediaQuery.viewPaddingOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final several = pictures.length > 1;
    final image = TouchTarget.heard(
      child: Semantics(
        image: true,
        label: shown.label,
        onTap: _route._close,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(MessageShot._radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (isSvg(shown.picture.bytes))
                SvgDrawn(shown.picture.bytes)
              else
                Image.memory(
                  shown.picture.bytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              if (comes != null) ComingPicture(of: comes, bytes: came?.bytes),
            ],
          ),
        ),
      ),
    );
    final viewer = LayoutBuilder(
      builder: (context, constraints) {
        final area = bars.deflateRect(Offset.zero & constraints.biggest);
        if (area.isEmpty) return const SizedBox.expand();
        final fit = wholeImageRect(
          area,
          shown.size,
          ratio: ratio,
          phone: _route.phone,
          several: several,
        );
        final bounds = _bounds = _PictureBounds(
          area,
          fit,
          math.max(4, shown.size.width / (ratio * fit.width)),
        );
        final drawn = AnimatedBuilder(
          animation: Listenable.merge([_route._visible, _motion]),
          child: image,
          builder: (context, image) {
            if (_route._tapFold.isDismissed) return const SizedBox.expand();
            final visible = _route._visible.value;
            // One you went on from stands as it stood while it fades out.
            final left = at != _route._at;
            final standing = bounds.rectOf(
              left ? _left[at] ?? _fitView : _view,
            );
            final rect = visible == 1 || left
                ? standing
                : Rect.lerp(_route.from, standing, visible)!;
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: rect.shift(-area.topLeft),
                  child: image!,
                ),
              ],
            );
          },
        );
        return IosBackEdge(
          canStart: () => _ready && _atFit && _route._singleTap == null,
          onStart: (_) => _edgeDistance = 0,
          onUpdate: (details) => _edgeDistance += details.primaryDelta!,
          onEnd: (details) {
            if (SwipeAway.sideOf(
                  at: _edgeDistance / constraints.maxWidth,
                  velocity: details.primaryVelocity ?? 0,
                ) >
                0) {
              _route._close();
            }
          },
          child: ScrollMark(
            taker: _zoomed,
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              gestures: {
                SerialTapGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      SerialTapGestureRecognizer
                    >(
                      () => SerialTapGestureRecognizer(
                        allowedButtonsFilter: (buttons) =>
                            buttons == kPrimaryButton,
                      ),
                      (recognizer) => recognizer
                        ..onSerialTapDown = _tapDown
                        ..onSerialTapCancel = _tapCancel
                        ..onSerialTapUp = _tap,
                    ),
                ScaleGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      ScaleGestureRecognizer
                    >(
                      () => ScaleGestureRecognizer(
                        dragStartBehavior: DragStartBehavior.start,
                        // A possible second tap stays with the tap recognizer
                        // even if its pointer moves and cancels it.
                        allowedButtonsFilter: (_) => _route._singleTap == null,
                      ),
                      (recognizer) => recognizer
                        ..gestureSettings = MediaQuery.maybeGestureSettingsOf(
                          context,
                        )
                        ..onStart = _scaleStart
                        ..onUpdate = _scaleUpdate
                        ..onEnd = _scaleEnd,
                    ),
              },
              child: Padding(
                padding: bars,
                // The bars keep the viewer's scrim as the picture moves.
                child: ClipRect(
                  child: several
                      ? AnimatedSwitcher(
                          duration: Motion.of(context).medium,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.reverseCurve,
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          child: KeyedSubtree(key: ValueKey(at), child: drawn),
                        )
                      : drawn,
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!_route.named) return viewer;
    // Its name and its arrows come and go with the scrim.
    Widget over(Widget part) =>
        FadeTransition(opacity: _route._visible, child: part);
    const from = _TurnButton.inset;
    final whole = Stack(
      fit: StackFit.expand,
      children: [
        viewer,
        Positioned(
          left: bars.left + from,
          top: bars.top + from,
          right: bars.right + from,
          // Its label says it already.
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: over(_Name(shown.label)),
              ),
            ),
          ),
        ),
        if (several) ...[
          Positioned(
            left: bars.left + from,
            top: 0,
            bottom: 0,
            child: Center(
              child: over(
                _TurnButton(
                  glyph: Glyphs.back,
                  label: 'The option before',
                  keys: _back,
                  onPressed: at == 0 ? null : () => _turn(-1),
                ),
              ),
            ),
          ),
          Positioned(
            right: bars.right + from,
            top: 0,
            bottom: 0,
            child: Center(
              child: over(
                _TurnButton(
                  glyph: Glyphs.forward,
                  label: 'The next option',
                  keys: _next,
                  onPressed: at == pictures.length - 1 ? null : () => _turn(1),
                ),
              ),
            ),
          ),
        ],
      ],
    );
    if (!several) return whole;
    return CallbackShortcuts(
      bindings: {_back: () => _turn(-1), _next: () => _turn(1)},
      child: Focus(autofocus: true, child: whole),
    );
  }

  static const _back = SingleActivator(LogicalKeyboardKey.arrowLeft);
  static const _next = SingleActivator(LogicalKeyboardKey.arrowRight);
}

/// The ground of what stands over a picture opened whole, and its ink: the
/// same in both themes, as the picture under it is.
final _overGround = Palette.light.ink;
final _overInk = Palette.dark.ink;

/// The name of the picture opened whole, at the window's top left (design
/// page 137's `.nm`), cut where the window ends.
class _Name extends StatelessWidget {
  const _Name(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: _overGround.withValues(alpha: .8),
      shape: const StadiumBorder(),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: FontSizes.s, color: _overInk),
      ),
    ),
  );
}

/// The arrow to the picture before or after the one opened whole (design
/// page 137's `.ar`), dimmed at the first and the last.
class _TurnButton extends StatelessWidget {
  const _TurnButton({
    required this.glyph,
    required this.label,
    required this.keys,
    required this.onPressed,
  });

  final GlyphData glyph;
  final String label;
  final SingleActivator keys;

  /// Null where there's none that way.
  final VoidCallback? onPressed;

  static const size = 36.0;

  /// How far in from the window's side it stands.
  static const inset = 22.0;

  @override
  Widget build(BuildContext context) => Control(
    onTap: onPressed,
    label: label,
    tip: label,
    keys: keys,
    on: onPressed == null,
    builder: (context, look, glyph) => Opacity(
      opacity: 1 - .65 * look.on,
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _overGround.withValues(alpha: .75 + .2 * look.hover),
            shape: BoxShape.circle,
          ),
          child: Center(child: glyph),
        ),
      ),
    ),
    child: Glyph(glyph, size: 16, color: _overInk),
  );
}
