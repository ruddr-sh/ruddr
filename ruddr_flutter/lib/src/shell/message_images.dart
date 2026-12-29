import 'dart:typed_data';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart' show PageId;
import '../model/phone_platform.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/coming_picture.dart';
import '../widgets/lent_keys.dart';
import '../widgets/system_bars.dart';
import '../widgets/whole_pixels.dart';
import 'composer_images.dart' show pictureBytesOf;
import 'image_marks.dart';
import 'message_text.dart';

/// The bytes of a chat's image, one a message of yours carried: of chat
/// [key].$1, by its id, [key].$2 (S72).
final chatImageBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, (ChatId, String)>(
      (ref, key) => ref.watch(backendProvider).image(key.$1, key.$2),
      retry: (_, _) => null,
    );

/// The bytes of an image of a note on page [key].$1, by its id, [key].$2,
/// wherever the server keeps it: its chat's, or the review's own while no
/// chat holds it, so that a picture on screen stays as its review is given
/// (S567; A392).
final pageImageBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, (PageId, String)>(
      (ref, key) => ref.watch(backendProvider).pageImage(key.$1, key.$2),
      retry: (_, _) => null,
    );

/// Where the images of the messages under it are a page's notes': page
/// [page]'s, which the server reads wherever it keeps them
/// ([pageImageBytesProvider]), never by its chat, which can change, or be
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
  Widget build(BuildContext context, WidgetRef ref) => MessageShot(
    bytes: pictureBytesOf(ref, image),
    label: image.name,
    number: number,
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
  Widget build(BuildContext context, WidgetRef ref) => MessageShot(
    bytes: switch ((PageImages.of(context), chat)) {
      (final page?, _) => ref.watch(pageImageBytesProvider((page, id))).value,
      (null, final chat?) =>
        ref.watch(chatImageBytesProvider((chat, id))).value,
      (null, null) => null,
    },
    label: imageNameOf(id),
    number: number,
  );
}

/// An image in your bubble (app.css's `.shot`): 160 by 80, rounded and
/// ringed as the page draws it, on the page's ground, which its image
/// covers once its [bytes] are there, fading in ([ComingPicture]), with its marker's [number] in its
/// corner when the words draw its marker. A click opens it whole.
class MessageShot extends StatelessWidget {
  const MessageShot({
    super.key,
    required this.bytes,
    required this.label,
    this.number,
  });

  /// Its image's bytes: null until they come.
  final Uint8List? bytes;

  /// What a screen reader calls it: its name.
  final String label;

  /// The number of its marker in the words, which it shows: null when they
  /// draw none.
  final int? number;

  /// The drawing's box.
  static const size = Size(160, 80);

  /// Its corners: a picture's inside your bubble or a note, 12 in from
  /// their side, their corner less that (look.md, *Corners*), so square.
  static final _radius = Radii.inside(Radii.card, 12);

  /// How far its marker stands in from its top left corner.
  static const _inset = 5.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final bytes = this.bytes;
    final ratio = MediaQuery.devicePixelRatioOf(context);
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
        bytes: bytes,
        decodeWidth: (size.width * ratio).ceil(),
      ),
    );
    final number = this.number;
    return Semantics(
      image: true,
      button: bytes != null,
      label: number == null ? label : 'Image $number, $label',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: bytes == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: bytes == null
              ? null
              : () => openImageWhole(context, bytes: bytes, label: label),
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
    );
  }
}

/// Opens [bytes], an image in your bubble that [context] draws, whole: it
/// grows from its place over the scrim, as large as the window leaves it
/// with [_margin] around it and never past its own size; on the phone, as
/// wide as the screen. A click, Escape or Back folds it back into its
/// place, as motion.md's sheets and popovers row moves (A59's answers).
///
/// [fromBox], from its chip over a box's words as you write, the box keeps
/// the keys while it shows, its caret where it was, and the phone's
/// keyboard stays up: it takes no focus, yet every key is its own while it
/// shows, as a dialog's are, Escape closing it, and a tap on it is no tap
/// outside the box (A343).
Future<void> openImageWhole(
  BuildContext context, {
  required Uint8List bytes,
  required String label,
  bool fromBox = false,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final shot = context.findRenderObject()! as RenderBox;
  final from = MatrixUtils.transformRect(
    shot.getTransformTo(overlay),
    Offset.zero & shot.size,
  );
  final phone = FormFactor.of(context) == FormFactor.phone;
  return navigator.push(
    _WholeImageRoute(
      bytes: bytes,
      label: label,
      from: from,
      size: imageSizeOf(bytes) ?? MessageShot.size,
      scrim: Palette.of(context).scrim,
      motion: Motion.of(context),
      phone: phone,
      fromBox: fromBox,
    ),
  );
}

/// The room the desktop leaves around an image opened whole.
const _margin = 24.0;

/// Where an image of [size], in pixels, stands opened whole in [area]: in
/// its middle, as large as [area] leaves it with [_margin] around it and
/// never past its own size at [ratio] pixels a point; on the [phone], as
/// wide as [area], or as tall when that is less.
Rect wholeImageRect(
  Rect area,
  Size size, {
  required double ratio,
  required bool phone,
}) {
  final room = phone ? area : area.deflate(_margin);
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
    required this.bytes,
    required this.label,
    required this.from,
    required this.size,
    required this.scrim,
    required this.motion,
    required this.phone,
    this.fromBox = false,
  }) : super(requestFocus: fromBox ? false : null);

  final Uint8List bytes;
  final String label;

  /// Where it grows from and folds back into: its place in the bubble.
  final Rect from;

  /// Its size, in pixels.
  final Size size;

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
    _letKeysGo();
    _lent.giveBack();
    return super.didPop(result);
  }

  @override
  void dispose() {
    _letKeysGo();
    _lent.leave();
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
    final barrier = _ofBox(super.buildModalBarrier());
    if (!isPhone(defaultTargetPlatform)) return barrier;
    final fade = animation!.drive(CurveTween(curve: barrierCurve));
    return ListenableBuilder(
      listenable: fade,
      builder: (context, barrier) => StatusBarGround(
        color: scrim.withValues(alpha: scrim.a * fade.value),
        child: barrier!,
      ),
      child: barrier,
    );
  }

  @override
  Color? get barrierColor => scrim;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close';

  @override
  Curve get barrierCurve => Motion.curve;

  @override
  Duration get transitionDuration => motion.medium;

  @override
  Duration get reverseTransitionDuration => motion.medium;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _ofBox(
    WholeImage(
      bytes: bytes,
      label: label,
      from: from,
      size: size,
      phone: phone,
      animation: animation,
    ),
  );
}

/// An image opened whole ([openImageWhole]): from [from], its place in the
/// bubble, to its place whole as [animation] goes; a click on it closes it.
class WholeImage extends StatefulWidget {
  const WholeImage({
    super.key,
    required this.bytes,
    required this.label,
    required this.from,
    required this.size,
    required this.phone,
    required this.animation,
  });

  final Uint8List bytes;
  final String label;
  final Rect from;

  /// Its size, in pixels.
  final Size size;

  /// Whether it opens on the phone, as wide as the screen.
  final bool phone;

  final Animation<double> animation;

  @override
  State<WholeImage> createState() => _WholeImageState();
}

class _WholeImageState extends State<WholeImage> {
  late final _moving = Motion.curved(widget.animation);

  @override
  void dispose() {
    _moving.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Its corners as the bubble's image has them, which it covers as it
    // does, so that it grows out of it.
    final image = Semantics(
      image: true,
      label: widget.label,
      child: GestureDetector(
        onTap: () => Navigator.of(context).maybePop(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(MessageShot._radius),
          child: Image.memory(
            widget.bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
    final bars = MediaQuery.viewPaddingOf(context);
    final from = widget.from.shift(-Offset(bars.left, bars.top));
    return Padding(
      padding: bars,
      // The same scrim remains visible in the bars as the picture grows.
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final to = wholeImageRect(
              Offset.zero & constraints.biggest,
              widget.size,
              ratio: MediaQuery.devicePixelRatioOf(context),
              phone: widget.phone,
            );
            return AnimatedBuilder(
              animation: _moving,
              builder: (context, image) => Stack(
                children: [
                  Positioned.fromRect(
                    rect: Rect.lerp(from, to, _moving.value)!,
                    child: image!,
                  ),
                ],
              ),
              child: image,
            );
          },
        ),
      ),
    );
  }
}

/// The size [bytes], an image the server takes, says it is, in pixels, from
/// its header: a PNG's, a JPEG's, a GIF's or a WebP's; null for others.
Size? imageSizeOf(Uint8List bytes) {
  Size? sized(int width, int height) => width > 0 && height > 0
      ? Size(width.toDouble(), height.toDouble())
      : null;
  int at(int index) => index < bytes.length ? bytes[index] : 0;
  bool says(String text, int index) {
    for (var i = 0; i < text.length; i++) {
      if (at(index + i) != text.codeUnitAt(i)) return false;
    }
    return true;
  }

  int big(int index) =>
      at(index) << 24 |
      at(index + 1) << 16 |
      at(index + 2) << 8 |
      at(index + 3);

  if (at(0) == 0x89 && says('PNG\r\n\x1A\n', 1) && says('IHDR', 12)) {
    return sized(big(16), big(20));
  }
  if (says('GIF8', 0) && bytes.length >= 10) {
    return sized(at(6) | at(7) << 8, at(8) | at(9) << 8);
  }
  if (says('RIFF', 0) && says('WEBP', 8) && bytes.length >= 30) {
    if (says('VP8 ', 12)) {
      return sized(
        (at(26) | at(27) << 8) & 0x3fff,
        (at(28) | at(29) << 8) & 0x3fff,
      );
    }
    if (says('VP8L', 12)) {
      final bits = at(21) | at(22) << 8 | at(23) << 16 | at(24) << 24;
      return sized((bits & 0x3fff) + 1, (bits >> 14 & 0x3fff) + 1);
    }
    if (says('VP8X', 12)) {
      return sized(
        (at(24) | at(25) << 8 | at(26) << 16) + 1,
        (at(27) | at(28) << 8 | at(29) << 16) + 1,
      );
    }
    return null;
  }
  if (at(0) == 0xFF && at(1) == 0xD8) {
    // A JPEG's frame header names its size, after the segments before it.
    var index = 2;
    while (index + 9 < bytes.length) {
      if (at(index) != 0xFF) return null;
      final marker = at(index + 1);
      if (marker == 0xFF) {
        index++;
        continue;
      }
      final frame =
          marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (frame) {
        return sized(
          at(index + 7) << 8 | at(index + 8),
          at(index + 5) << 8 | at(index + 6),
        );
      }
      index += 2 + (at(index + 2) << 8 | at(index + 3));
    }
  }
  return null;
}
