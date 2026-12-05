import 'package:flutter/material.dart';

import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart';

/// Where each image waiting in a composer stands in its words (A66, the
/// owner, 2026-11-12: "Maybe with a number so it's number can be retained
/// as an icon on the place of the message where the image is pasted?"): a
/// character of its own from Unicode's private use area, which the field
/// draws as the image's numbered marker ([ImageMarker]), and which Send
/// turns into its token, [imageToken]. The images are numbered by their
/// marks' order in the words.
const _firstMark = 0xE100, _lastMark = 0xF8FF;

/// Whether [unit], a UTF-16 code unit of a composer's words, is an image's
/// mark.
bool isImageMark(int unit) => unit >= _firstMark && unit <= _lastMark;

/// [text] with no image's mark in it, as a draft goes to the server: the
/// images stay on this device.
String withoutImageMarks(String text) =>
    String.fromCharCodes(text.codeUnits.where((unit) => !isImageMark(unit)));

/// The mark that comes after [mark] when another image comes, round the
/// range again after its last.
int nextImageMark(int? mark) =>
    mark == null || mark >= _lastMark ? _firstMark : mark + 1;

/// The token that stands where the image [number] stood in your words, as
/// the agent gets them: `[image 1]`, which the server can't take for
/// Claude's own `[Image #1]`, its paths after the words in the same order.
String imageToken(int number) => '[image $number]';

/// A token of [imageToken]'s in a message's words, its number the group.
final imageTokens = RegExp(r'\[image ([1-9][0-9]*)\]');

/// An image waiting in a composer, with the [mark] that stands for it in
/// the words.
@immutable
final class MarkedImage {
  const MarkedImage(this.mark, this.image, {this.loose = false});

  final String mark;
  final YourImage image;

  /// Whether it waits with no mark in the words, after them, since a draft
  /// from another device took the words its mark stood in.
  final bool loose;
}

/// Those of [images] that wait in a composer whose words are [text]: those
/// whose marks [text] holds, in their marks' order ([placedIn]), then the
/// [MarkedImage.loose] ones whose marks it doesn't, in their order. The
/// chips, numbered from 1.
List<MarkedImage> waitingIn(String text, List<MarkedImage> images) {
  final placed = placedIn(text, images);
  final marks = {for (final image in placed) image.mark};
  return [
    ...placed,
    for (final image in images)
      if (image.loose && !marks.contains(image.mark)) image,
  ];
}

/// Those of [images] whose marks [text] holds, in their marks' order there,
/// each once: the chips the composer shows, numbered from 1.
List<MarkedImage> placedIn(String text, List<MarkedImage> images) {
  final byMark = {for (final image in images) image.mark: image};
  final placed = <MarkedImage>[];
  final seen = <String>{};
  for (final unit in text.codeUnits) {
    if (!isImageMark(unit)) continue;
    final mark = String.fromCharCode(unit);
    if (byMark[mark] case final image? when seen.add(mark)) placed.add(image);
  }
  return placed;
}

/// [text], a composer's words with its images' marks, as the agent gets
/// them, with the images that go with them in their numbers' order
/// ([waitingIn]): each mark of [images] that [text] holds its token, a
/// space apart from the words around it, and no mark else; a loose image
/// goes after the words with no token. Words of spaces alone go as none,
/// and so does an image's token without words.
({String text, List<YourImage> images}) sentForm(
  String text,
  List<MarkedImage> images,
) {
  final waiting = [for (final image in waitingIn(text, images)) image.image];
  final numbers = {
    for (final (index, image) in placedIn(text, images).indexed)
      image.mark: index + 1,
  };
  final words = withoutImageMarks(text);
  if (words.trim().isEmpty) return (text: '', images: waiting);
  final sent = StringBuffer();
  final told = <String>{};
  bool spaced(String char) => char.trim().isEmpty;
  for (var index = 0; index < text.length; index++) {
    final unit = text.codeUnitAt(index);
    if (!isImageMark(unit)) {
      sent.writeCharCode(unit);
      continue;
    }
    final mark = String.fromCharCode(unit);
    final number = numbers[mark];
    if (number == null || !told.add(mark)) continue;
    final before = sent.toString();
    if (before.isNotEmpty && !spaced(before[before.length - 1])) {
      sent.write(' ');
    }
    sent.write(imageToken(number));
    // A space after it, before the words that follow it on its line.
    final after = index + 1 < text.length ? text[index + 1] : null;
    if (after != null &&
        !spaced(after) &&
        !isImageMark(after.codeUnitAt(0)) &&
        !_closing.contains(after)) {
      sent.write(' ');
    }
  }
  return (text: sent.toString(), images: waiting);
}

/// [text], a box's words with its images' marks, as a note keeps them
/// (L114): each mark of [images] it holds its token, numbered in their
/// order there ([placedIn]), with nothing added round it, so that
/// [fieldForm] gives the words back as they were, and no mark else; with
/// those images, in their numbers' order.
({String text, List<MarkedImage> images}) keptForm(
  String text,
  List<MarkedImage> images,
) {
  final placed = placedIn(text, images);
  final numbers = {
    for (final (index, image) in placed.indexed) image.mark: index + 1,
  };
  final kept = StringBuffer();
  final told = <String>{};
  for (final unit in text.codeUnits) {
    if (!isImageMark(unit)) {
      kept.writeCharCode(unit);
      continue;
    }
    final mark = String.fromCharCode(unit);
    if (numbers[mark] case final number? when told.add(mark)) {
      kept.write(imageToken(number));
    }
  }
  return (text: kept.toString(), images: placed);
}

/// What follows a word with no space before it.
const _closing = {'.', ',', ';', ':', '!', '?', ')', ']', '}'};

/// [text], a message of yours as it went, with its images' tokens, as a
/// composer holds it again, with [marks], one for each of its [images]: each
/// token, in order, the mark of the image it names by its place, and the
/// mark of each image no token names after the words.
String fieldForm(String text, List<String> marks) {
  var next = 0;
  final field = text.replaceAllMapped(imageTokens, (token) {
    if (next >= marks.length) return token[0]!;
    return marks[next++];
  });
  final rest = marks.skip(next).join();
  if (rest.isEmpty) return field;
  if (field.isEmpty || field.endsWith(' ') || field.endsWith('\n')) {
    return '$field$rest';
  }
  return '$field $rest';
}

/// Where an image stands in your words (A66): a small tag with an image's
/// glyph and its [number], as the composer draws the image's mark and your
/// bubble its token.
class ImageMarker extends StatelessWidget {
  const ImageMarker({super.key, required this.number});

  final int number;

  /// How tall it is, inside a line of the field's or the bubble's type.
  static const height = 17.0;

  /// The room on each side of it, apart from the words beside it.
  static const room = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      label: 'Image $number',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: room),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: palette.page,
            borderRadius: BorderRadius.circular(Radii.control(height)),
          ),
          // Its ring inside its edge, as a chip's, so it takes no room.
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.control(height)),
            border: PixelBorder.allOf(context, color: palette.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              Glyph(Glyphs.image, size: 11, color: palette.ink3),
              Text(
                '$number',
                style: TextStyle(
                  inherit: false,
                  fontFamily: Fonts.ui,
                  fontSize: FontSizes.xs,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: palette.ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
