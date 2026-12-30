import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'svg_picture.dart';

/// A picture read from the server, in the frame its parent gives it, as a
/// message's image, a capture or a page's picture (loading.md, *While it's
/// on its way*): the frame stands empty, or holds [empty], until its
/// [bytes] come, and the picture fades in as they do, as a view does
/// (motion.md); another picture, of another [of], fades in over the last,
/// and so does another [empty], by its key. It fills its frame, [fit] as it
/// says, decoded [decodeWidth] pixels wide when given, else at its own
/// size. A screen reader finds it by its [label], or, with none, by its
/// frame alone.
class ComingPicture extends StatelessWidget {
  const ComingPicture({
    super.key,
    required this.of,
    required this.bytes,
    this.empty,
    this.decodeWidth,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.label,
    this.onFailed,
    this.isSvg = false,
  });

  /// What the picture is of: another, its bytes fade in over the last's.
  final Object? of;

  /// Its bytes, null until they come.
  final Uint8List? bytes;

  /// What its frame holds until they come, if anything.
  final Widget? empty;

  final int? decodeWidth;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final String? label;

  /// Told, once the frame it's found in is drawn, that its bytes draw nothing,
  /// as a file cut short, for its parent to say so; its frame stands empty.
  final VoidCallback? onFailed;

  /// Whether its bytes are an SVG's, drawn from its shapes at any size.
  final bool isSvg;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    return AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch (bytes) {
        null => KeyedSubtree(
          key: ValueKey((#empty, empty?.key)),
          child: empty ?? const SizedBox.expand(),
        ),
        final bytes when isSvg => SvgDrawn(
          key: ValueKey((#picture, of)),
          bytes,
          fit: fit,
          label: label,
        ),
        final bytes => Image(
          key: ValueKey((#picture, of)),
          image: ResizeImage.resizeIfNeeded(
            decodeWidth,
            null,
            _PictureImage(bytes),
          ),
          fit: fit,
          alignment: alignment,
          gaplessPlayback: true,
          errorBuilder: switch (onFailed) {
            final onFailed? => (context, error, stack) {
              WidgetsBinding.instance.addPostFrameCallback((_) => onFailed());
              return const SizedBox.expand();
            },
            null => null,
          },
          semanticLabel: label,
          excludeFromSemantics: label == null,
        ),
      },
    );
  }
}

/// A picture's bytes, which Flutter's cache of decoded pictures doesn't hold:
/// it knows them by a key of their own, so that they go once whoever read them
/// lets go of them, while what they decoded to stays within that cache's bound
/// (A729).
class _PictureImage extends MemoryImage {
  const _PictureImage(super.bytes);

  static final _keys = Expando<MemoryImage>();

  @override
  Future<MemoryImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(_keys[bytes] ??= MemoryImage(Uint8List(0)));

  @override
  ImageStreamCompleter loadImage(
    MemoryImage key,
    ImageDecoderCallback decode,
  ) => super.loadImage(this, decode);
}
