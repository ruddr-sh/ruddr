import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' show Theme;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/pictures.dart' show isSvg;
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart';
import '../model/picture.dart';
import '../model/picture_size.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/coming_picture.dart';
import '../widgets/glyph.dart';
import '../widgets/in_view.dart';
import '../widgets/still_list.dart' show StillGrows;
import '../widgets/svg_picture.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'github_door.dart';
import 'message_images.dart';
import 'message_text.dart' show openLinked, openOutside;
import 'on_show.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'page_pictures.dart' show PictureSizes;
import 'review_conversation.dart' show conversationWidth;

// The pictures in words said on GitHub (A813; github.md, *GitHub's words*; design
// page 162), each in its place: read as it comes into sight, by the PC, from GitHub
// alone.

/// A picture as words on GitHub have it: its [address], and the one for the [dark]
/// theme, where they give one, and for the [light]; its words, [alt]; how large they
/// say it is, in points, or as a [share] of the words' width; and the [link] it's in.
@immutable
class PictureWritten {
  const PictureWritten({
    required this.address,
    this.dark,
    this.light,
    this.alt = '',
    this.width,
    this.share,
    this.height,
    this.link,
  });

  /// As an `img`'s attributes say it, [said], in [link].
  factory PictureWritten.of(
    Map<String, String> said, {
    String? dark,
    String? light,
    String? link,
  }) {
    final width = _length(said['width']);
    final height = _length(said['height']);
    return PictureWritten(
      address: said['src']?.trim() ?? '',
      dark: dark,
      light: light,
      alt: said['alt']?.replaceAll(_room, ' ').trim() ?? '',
      width: width == null || width.isShare ? null : width.by,
      share: width != null && width.isShare
          ? math.min(1, width.by / 100)
          : null,
      height: height == null || height.isShare ? null : height.by,
      link: link,
    );
  }

  final String address;
  final String? dark;
  final String? light;
  final String alt;
  final double? width;
  final double? share;
  final double? height;
  final String? link;

  /// What it goes by.
  String get words => alt.isEmpty ? 'Picture' : alt;

  /// Its address in the theme of [brightness].
  String addressIn(Brightness brightness) =>
      (brightness == Brightness.dark ? dark : light) ?? address;

  /// How large it's drawn, the size of its [file] known or not: as large as its
  /// words say, else as its file, its shape kept, and [tallest] at the most. Null
  /// while that's its file's alone to say. One drawn by its [share] is as wide as
  /// that of its room, whatever this says.
  Size? sizeWith(Size? file) {
    final size = switch ((width, height, file)) {
      (final width?, final height?, _) => Size(width, height),
      (final width?, null, final file?) => Size(
        width,
        width * file.height / file.width,
      ),
      (null, final height?, final file?) => Size(
        height * file.width / file.height,
        height,
      ),
      (null, null, final file?) => file,
      (_, _, null) => null,
    };
    if (size == null || size.isEmpty) return null;
    return size * math.min(1, tallest / size.height);
  }

  /// How tall any is drawn at the most.
  static const tallest = 420.0;

  static final _room = RegExp(r'\s+');
  static final _number = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*(%|px)?\s*$');

  static ({double by, bool isShare})? _length(String? said) =>
      switch (_number.firstMatch(said ?? '')) {
        final match? when double.parse(match[1]!) > 0 => (
          by: double.parse(match[1]!),
          isShare: match[2] == '%',
        ),
        _ => null,
      };

  @override
  bool operator ==(Object other) =>
      other is PictureWritten &&
      other.address == address &&
      other.dark == dark &&
      other.light == light &&
      other.alt == alt &&
      other.width == width &&
      other.share == share &&
      other.height == height &&
      other.link == link;

  @override
  int get hashCode =>
      Object.hash(address, dark, light, alt, width, share, height, link);
}

/// A picture of GitHub's as it's drawn: as any is read ([pictureProvider]), and how
/// large its file is, an SVG's too, which its shapes say.
final _sizedProvider = FutureProvider.autoDispose.family<Picture, PictureOf>((
  ref,
  of,
) {
  FutureOr<Picture> sized(Picture picture) {
    final Picture(:bytes, :whole) = picture;
    if (whole ?? imageSizeOf(bytes) case final size?) {
      return (bytes: bytes, whole: size);
    }
    if (!isSvg(bytes)) return picture;
    return svgSizeOf(bytes).then((size) => (bytes: bytes, whole: size));
  }

  final read = ref.watch(pictureProvider(of));
  // At once where this device has it.
  if (read case AsyncData(:final value) when !read.isLoading) {
    return sized(value);
  }
  return ref.watch(pictureProvider(of).future).then(sized);
}, retry: (_, _) => null);

/// The picture [written] in words said on GitHub [at] a page there, among those
/// words: asked for as it comes into sight, and kept in its place on its way, where
/// its size is known; else on a line, with its words. A press opens it whole
/// ([openImageWhole]), or the link it's in. One that can't come says so on its line,
/// with Try again, where that may help, and its page on GitHub. In words that have
/// no page there yet, as a preview's, it's its line alone.
class GitHubPicture extends ConsumerStatefulWidget {
  const GitHubPicture({super.key, required this.written, required this.at});

  final PictureWritten written;
  final InGitHubWords? at;

  /// What one that GitHub gave nothing for says.
  static const notSent = "GitHub didn't send it";

  /// What one that came and draws nothing says, as a file cut short.
  static const notDrawn = "This isn't a picture Ruddr can show.";

  @override
  ConsumerState<GitHubPicture> createState() => _GitHubPictureState();
}

class _GitHubPictureState extends ConsumerState<GitHubPicture> {
  /// The one that came into sight, by its address; and the one whose place its line
  /// held last, which it then fades in in.
  String? _sought;
  String? _lined;

  /// The one whose bytes draw nothing, as a file cut short.
  String? _broken;

  @override
  Widget build(BuildContext context) {
    final GitHubPicture(:written, :at) = widget;
    final address = written.addressIn(Theme.of(context).brightness);
    if (at == null || address.isEmpty || address.startsWith('data:')) {
      return _Line(written: written);
    }
    final sizes = PictureSizes.of(
      ref.watch(backendProvider),
      of: at.words.repository,
    );
    final last = sizes.at(_here, address);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    // One room in a window, whatever its words' own width, so that a drag of a
    // pane's edge asks for none again.
    final room = (
      width:
          (math.min(conversationWidth, MediaQuery.sizeOf(context).width) *
                  ratio)
              .ceil(),
      height: (PictureWritten.tallest * ratio).ceil(),
    );
    final of = (id: address, at: at, room: room);
    // One that came in this run has nothing to wait for.
    final asks = _sought == address || last != null;
    final read = asks ? ref.watch(_sizedProvider(of)) : null;
    final error = read == null || read.isLoading ? null : read.error;
    if (error is! Refused && error is! ServerLacks && error != null) {
      ref.listen(serverReachProvider.select((reach) => reach.lost), (_, lost) {
        if (!lost) ref.invalidate(pictureProvider(of));
      });
    }
    final picture = _broken == address ? null : read?.value;
    final failed =
        _broken == address ||
        error is Refused ||
        picture != null && picture.whole == null;
    // A PC older than the app reads none: its page on GitHub has it.
    final lacks = error is ServerLacks;
    if (picture?.whole case final whole?) sizes.came(_here, address, whole);
    final drawn = failed || lacks
        ? null
        : written.sizeWith(picture?.whole ?? last);
    final Widget shows;
    if (drawn == null) {
      _lined = address;
      shows = _Line(
        written: written,
        why: !failed
            ? null
            : error is! Refused
            ? GitHubPicture.notDrawn
            : error.passes
            ? GitHubPicture.notSent
            : error.reason,
        again: error is Refused && error.passes
            ? () => ref.invalidate(pictureProvider(of))
            : null,
        door: failed || lacks ? at.url : null,
      );
    } else {
      final fadesIn = _lined == address;
      if (picture == null) _lined = null;
      shows = _Fits(
        size: drawn,
        share: written.share,
        child: _Framed(
          written: written,
          of: of,
          picture: picture,
          fadesIn: fadesIn,
          decodeWidth: math.min(
            room.width,
            (room.height * drawn.aspectRatio).ceil(),
          ),
          onBroken: () {
            if (mounted) setState(() => _broken = address);
          },
        ),
      );
    }
    return InView(
      reads: !asks && OnShow.of(context),
      everyView: true,
      onRead: (share) {
        if (share.some) setState(() => _sought = address);
      },
      child: shows,
    );
  }

  /// A picture on GitHub is where its address says, whichever words have it.
  static const _here = (from: '', at: '');
}

/// The place of a picture whose size is known, with its words till it comes.
class _Framed extends ConsumerWidget {
  const _Framed({
    required this.written,
    required this.of,
    required this.picture,
    required this.fadesIn,
    required this.decodeWidth,
    required this.onBroken,
  });

  final PictureWritten written;
  final PictureOf of;
  final Picture? picture;
  final bool fadesIn;
  final int decodeWidth;
  final VoidCallback onBroken;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final picture = this.picture;
    final svg = picture != null && isSvg(picture.bytes);
    final link = written.link;
    final opens = link != null
        ? () => openLinked(context, ref, Uri.parse(link))
        : picture == null
        ? null
        : () => openImageWhole(
            context,
            picture: picture,
            // An SVG is whole at any size.
            whole: svg ? null : (id: of.id, at: of.at, room: null),
            label: written.words,
          );
    final corners = BorderRadius.circular(Radii.card);
    final frame = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: corners,
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: ComingPicture(
          of: of.id,
          bytes: picture?.bytes,
          isSvg: svg,
          fit: BoxFit.contain,
          decodeWidth: decodeWidth,
          onFailed: onBroken,
          empty: _Well(words: written.words),
        ),
      ),
    );
    return TouchTarget.heard(
      apart: opens != null,
      child: Semantics(
        image: true,
        button: opens != null && link == null,
        link: link != null,
        label: written.words,
        onTap: opens,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: opens == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: opens,
            child: fadesIn && picture != null
                ? TweenAnimationBuilder(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: Motion.of(context).medium,
                    curve: Motion.curve,
                    builder: (context, shown, child) =>
                        Opacity(opacity: shown, child: child),
                    child: frame,
                  )
                : frame,
          ),
        ),
      ),
    );
  }
}

/// A picture's place while it's on its way, with its [words] in the middle where
/// they have room (design page 162's `.gwz`).
class _Well extends StatelessWidget {
  const _Well({required this.words});

  final String words;

  /// The least a place is tall and wide to hold them.
  static const _least = Size(120, 30);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return ColoredBox(
      color: palette.well,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth < _least.width ||
                constraints.maxHeight < _least.height
            ? const SizedBox.expand()
            : Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: _Named(words: words, color: palette.ink3),
                ),
              ),
      ),
    );
  }
}

/// A picture on a line of its words (design page 162's `.gwl`): on its way with no
/// size known; or one that can't come, [why], with what reads it [again] and its
/// [door], its words' page on GitHub. Where they don't fit on one row, as on the
/// phone, each of the three has its own: its words, why, and its buttons.
class _Line extends ConsumerWidget {
  const _Line({required this.written, this.why, this.again, this.door});

  final PictureWritten written;
  final String? why;
  final VoidCallback? again;
  final String? door;

  static const _height = 30.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final door = this.door;
    final line = DecoratedBox(
      decoration: ControlDecoration(color: palette.well),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _height),
        child: Padding(
          padding: EdgeInsets.fromLTRB(10, 3, door == null ? 10 : 6, 3),
          child: OverflowBar(
            spacing: 8,
            overflowSpacing: 4,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: Button.smallHeight,
                ),
                child: _Named(words: written.words, color: palette.ink2),
              ),
              if (why case final why?)
                Text(
                  why,
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    height: _Named.height,
                    color: palette.ink3,
                  ),
                ),
              if (door != null)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (again case final again?)
                      Button(label: 'Try again', small: true, onPressed: again),
                    Button(
                      label: GitHubDoor.label,
                      glyph: Glyphs.external,
                      small: true,
                      onPressed: () => openOutside(ref, Uri.parse(door)),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    // What it says is none of the words around it, for a selection or a note.
    return SelectionContainer.disabled(
      child: _InColumn(child: why == null ? StillGrows(child: line) : line),
    );
  }
}

/// A picture's [words] after the mark of one.
class _Named extends StatelessWidget {
  const _Named({required this.words, required this.color});

  final String words;
  final Color color;

  static const height = 18 / FontSizes.s;

  @override
  Widget build(BuildContext context) => SelectionContainer.disabled(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        Glyph(Glyphs.image, size: 15, color: Palette.of(context).ink3),
        Flexible(
          child: Text(
            words,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.s,
              height: height,
              fontWeight: FontWeight.w400,
              fontStyle: FontStyle.normal,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

/// A picture's line in a table's column that others share, where it's as wide as its
/// rows need at the least, one under another.
class _InColumn extends SingleChildRenderObjectWidget {
  const _InColumn({required super.child});

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderInColumn();
}

class _RenderInColumn extends RenderProxyBox {
  /// As wide as its longest button.
  static const _least = 150.0;

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.min(_least, computeMaxIntrinsicWidth(height));
}

/// Room for a picture among words: [size], or as wide as [share] of the room there
/// is, and as wide as that at the most, its shape kept. In a table it's as wide as
/// it is, and gives way to the columns beside it.
class _Fits extends SingleChildRenderObjectWidget {
  const _Fits({required this.size, required this.share, required super.child});

  final Size size;
  final double? share;

  @override
  RenderBox createRenderObject(BuildContext context) =>
      _RenderFits(size, share);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) =>
      (renderObject as _RenderFits)
        ..own = size
        ..share = share;
}

class _RenderFits extends RenderProxyBox {
  _RenderFits(this._own, this._share);

  Size _own;
  set own(Size value) {
    if (value == _own) return;
    _own = value;
    markNeedsLayout();
  }

  double? _share;
  set share(double? value) {
    if (value == _share) return;
    _share = value;
    markNeedsLayout();
  }

  /// The least it's as wide as in a column that others share.
  static const _least = 80.0;

  Size _within(double room) {
    final most = PictureWritten.tallest * _own.aspectRatio;
    final wide = switch (_share) {
      final share? when room.isFinite => math.min(share * room, most),
      _ => math.min(_own.width, room),
    };
    return Size(wide, wide / _own.aspectRatio);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.min(_least, _own.width);

  @override
  double computeMaxIntrinsicWidth(double height) => _own.width;

  @override
  double computeMinIntrinsicHeight(double width) => _within(width).height;

  @override
  double computeMaxIntrinsicHeight(double width) => _within(width).height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_within(constraints.maxWidth));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => null;

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    child!.layout(BoxConstraints.tight(size));
  }
}
