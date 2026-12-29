import 'package:flutter/material.dart';

import '../model/box_draft.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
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

/// [text] with no image's mark in it: a box's words alone.
String withoutImageMarks(String text) =>
    String.fromCharCodes(text.codeUnits.where((unit) => !isImageMark(unit)));

/// The mark that comes after [mark] when another image comes, round the
/// range again after its last.
int nextImageMark(int? mark) =>
    mark == null || mark >= _lastMark ? _firstMark : mark + 1;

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

  MarkedImage copyWith({YourImage? image, bool? loose}) =>
      MarkedImage(mark, image ?? this.image, loose: loose ?? this.loose);
}

/// A picture of a box's draft, and its place in the draft's words, how many
/// of their code units stand before it; null for one after them all.
typedef KeptPicture = ({YourImage image, int? at});

/// [pictures] as their box's draft names them: each the server keeps, and each
/// of a note's by which of its pictures it is, on its way there too (A608).
List<DraftImage> keptOf(List<KeptPicture> pictures) => [
  for (final (:image, :at) in pictures)
    if (image.placement ?? image.id case final id?)
      DraftImage(id: id, name: image.name, at: at),
];

/// The pictures of [box], each as the server keeps it, in its place.
List<KeptPicture> picturesOf(BoxDraft box) => [
  for (final DraftImage(:id, :name, :at) in box.images)
    (image: YourImage.kept(id: id, name: name), at: at),
];

/// [text], a box's words with its images' marks, as its draft keeps them
/// (S748): the words with no mark, and each of [images] that waits in them
/// ([waitingIn]) by how many of the words' code units stand before it, null
/// for a loose one.
({String text, List<KeptPicture> images}) draftForm(
  String text,
  List<MarkedImage> images,
) {
  final placed = {for (final image in placedIn(text, images)) image.mark};
  final at = <String, int>{};
  var before = 0;
  for (final unit in text.codeUnits) {
    if (!isImageMark(unit)) {
      before++;
      continue;
    }
    final mark = String.fromCharCode(unit);
    if (placed.contains(mark)) at.putIfAbsent(mark, () => before);
  }
  return (
    text: withoutImageMarks(text),
    images: [
      for (final image in waitingIn(text, images))
        (image: image.image, at: at[image.mark]),
    ],
  );
}

/// [text], a draft's words, with the mark of each of [images] in its place
/// there: a box's words again ([draftForm]).
String markedAt(String text, List<({String mark, int at})> images) {
  final field = StringBuffer();
  var from = 0;
  for (final (:mark, :at) in images) {
    final to = at.clamp(from, text.length);
    field
      ..write(text.substring(from, to))
      ..write(mark);
    from = to;
  }
  return (field..write(text.substring(from))).toString();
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
    final tall = TextSize.box(
      context,
      height,
      fontSize: FontSizes.xs,
      height: 1,
    );
    return Semantics(
      label: 'Image $number',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: room),
        child: Container(
          height: tall,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: palette.page,
            borderRadius: BorderRadius.circular(Radii.control(tall)),
          ),
          // Its ring inside its edge, as a chip's, so it takes no room.
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.control(tall)),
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
