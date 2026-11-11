import 'dart:async';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pasteboard/pasteboard.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';

/// The images waiting in each chat's composer to go with its next message
/// (shell.md, *The composer*), by the key its chat is drawn with, in the
/// order they came: each chat keeps its own while it is closed too. Only
/// this device holds them, in memory.
final composerImagesProvider =
    NotifierProvider<ComposerImages, Map<Object?, List<YourImage>>>(
      ComposerImages.new,
    );

class ComposerImages extends Notifier<Map<Object?, List<YourImage>>> {
  @override
  Map<Object?, List<YourImage>> build() => const {};

  /// Adds [images] to what waits in [chat]'s composer, after it.
  void add(Object? chat, List<YourImage> images) {
    if (images.isEmpty) return;
    state = {
      ...state,
      chat: List.unmodifiable([...?state[chat], ...images]),
    };
  }

  /// Drops [image], the one its chip shows, from [chat]'s composer: that
  /// one, though another waits with its name and bytes.
  void drop(Object? chat, YourImage image) {
    final waiting = state[chat];
    if (waiting == null) return;
    state = {
      ...state,
      chat: List.unmodifiable([
        for (final each in waiting)
          if (!identical(each, image)) each,
      ]),
    };
  }

  /// Takes what waits in [chat]'s composer, which goes with its message,
  /// and leaves none.
  List<YourImage> take(Object? chat) {
    final waiting = state[chat] ?? const [];
    if (waiting.isNotEmpty) state = {...state, chat: const []};
    return waiting;
  }

  /// Puts [back], the images of a message of yours that didn't go, or of
  /// those Up pulled back, into [chat]'s composer, ahead of those added
  /// since, as their words come back ahead of what you wrote since.
  void restore(Object? chat, List<YourImage> back) {
    if (back.isEmpty) return;
    state = {
      ...state,
      chat: List.unmodifiable([...back, ...?state[chat]]),
    };
  }
}

/// What Up brings back into a chat's composer (shell.md, *Up takes the
/// queue back*): the words of the messages you queued, and their images,
/// which wait as chips again (S72).
typedef PulledBack = ({String text, List<YourImage> images});

/// Pulls [chat]'s queue back through [backend], as Up does in Claude's own
/// box, with the images its messages carried, each read by its id and
/// named as it was sent; null when nothing came back.
Future<PulledBack?> pullBackFrom(Backend backend, ChatId chat) async {
  final pulled = await backend.pullQueue(chat);
  if (pulled == null) return null;
  return (
    text: pulled.text,
    images: await Future.wait([
      for (final id in pulled.images)
        backend
            .image(chat, id)
            .then((bytes) => YourImage(name: imageNameOf(id), bytes: bytes)),
    ]),
  );
}

/// Where the composer's images come from on this device: the clipboard, for
/// Ctrl+V, and the files the clip picks (shell.md, *The composer*). The
/// app reads the system's ([SystemImageSources]); a test gives its own.
final imageSourcesProvider = Provider<ImageSources>(
  (ref) => const SystemImageSources(),
);

abstract interface class ImageSources {
  /// The clipboard's image, as one the server takes, when the clipboard
  /// holds one and no text; else null, and the field pastes its text.
  Future<Uint8List?> pasted();

  /// The image files you pick, each by its name, as ones the server takes:
  /// none when you pick none.
  Future<List<YourImage>> picked();
}

/// The system's clipboard and file picker: Windows' clipboard through
/// pasteboard, since Flutter's own reads text alone (SPEC §17, probe 17),
/// and Windows' file dialog, or the phone's picker, through file_picker.
class SystemImageSources implements ImageSources {
  const SystemImageSources();

  /// Text wins: what you copied with its words, from a sheet or a document
  /// that puts a picture of itself on the clipboard too, pastes its words.
  @override
  Future<Uint8List?> pasted() async {
    if (await Clipboard.hasStrings()) return null;
    return switch (await Pasteboard.image) {
      final bytes? => sendableImage(bytes),
      null => null,
    };
  }

  @override
  Future<List<YourImage>> picked() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Attach an image',
      type: FileType.image,
    );
    return [
      for (final file in files)
        if (await sendableImage(await file.readAsBytes()) case final bytes?)
          YourImage(name: imageNameAs(file.name, bytes), bytes: bytes),
    ];
  }
}

/// The formats the server takes by their bytes, as both agents read them
/// (S72): PNG, JPEG, GIF and WebP, each by the extension its name gets.
String? imageExtensionOf(Uint8List bytes) {
  bool holds(List<int> magic, [int at = 0]) {
    if (bytes.length < at + magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (bytes[at + i] != magic[i]) return false;
    }
    return true;
  }

  return switch (null) {
    _ when holds(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) =>
      'png',
    _ when holds(const [0xFF, 0xD8, 0xFF]) => 'jpg',
    _ when holds('GIF87a'.codeUnits) || holds('GIF89a'.codeUnits) => 'gif',
    _ when holds('RIFF'.codeUnits) && holds('WEBP'.codeUnits, 8) => 'webp',
    _ => null,
  };
}

/// [bytes] as an image the server takes: as they are when they are one,
/// else drawn again as a PNG by Flutter's own codec, as the bitmap Windows'
/// clipboard holds, which pasteboard hands over as a BMP; null when they
/// aren't an image Flutter reads.
Future<Uint8List?> sendableImage(Uint8List bytes) async {
  if (imageExtensionOf(bytes) != null) return bytes;
  final ui.Codec codec;
  try {
    codec = await ui.instantiateImageCodec(bytes);
  } on Exception {
    return null;
  }
  try {
    final frame = await codec.getNextFrame();
    final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    return png?.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  } on Exception {
    return null;
  } finally {
    codec.dispose();
  }
}

/// [name], a file's, for its [bytes], an image the server takes: its own
/// extension when it is one of the format's, else the format's in its
/// place, as for a BMP drawn again as a PNG.
String imageNameAs(String name, Uint8List bytes) {
  final extension = imageExtensionOf(bytes) ?? 'png';
  final dot = name.lastIndexOf('.');
  final stem = dot <= 0 ? name : name.substring(0, dot);
  final own = dot <= 0 ? '' : name.substring(dot + 1).toLowerCase();
  final same = own == extension || (extension == 'jpg' && own == 'jpeg');
  return same ? name : '$stem.$extension';
}

/// The name a pasted image goes by, as the shell page's chip names one:
/// `pasted-` and the time it came, its hour and minute, such as
/// `pasted-1432.png`, with its format's extension.
String pastedImageName(DateTime at, Uint8List bytes) {
  String two(int value) => value.toString().padLeft(2, '0');
  return 'pasted-${two(at.hour)}${two(at.minute)}'
      '.${imageExtensionOf(bytes) ?? 'png'}';
}

/// The images the phone's keyboard inserts (`contentInsertionConfiguration`):
/// those the server takes, by their types.
const keyboardImageTypes = [
  'image/png',
  'image/jpeg',
  'image/gif',
  'image/webp',
];

/// The images waiting in a composer, each as a chip (app.css's `.chip`):
/// its thumbnail, its name, and × to drop it, in the order they came, as
/// many to a row as fit.
class ImageChips extends StatelessWidget {
  const ImageChips({super.key, required this.images, required this.onDrop});

  final List<YourImage> images;

  /// Drops the image whose × was pressed.
  final void Function(YourImage image) onDrop;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final image in images)
        ImageChip(
          key: ObjectKey(image),
          image: image,
          onDrop: () => onDrop(image),
        ),
    ],
  );
}

/// An image waiting in the composer (app.css's `.chip` and `.thumb`): its
/// thumbnail, its name, and × to drop it.
class ImageChip extends StatelessWidget {
  const ImageChip({super.key, required this.image, required this.onDrop});

  final YourImage image;
  final VoidCallback onDrop;

  /// How large the thumbnail is.
  static const _thumb = Size(30, 22);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return Container(
      height: 28,
      padding: const EdgeInsets.fromLTRB(3, 0, 6, 0),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      // Its ring inside its edge, as the page's inset shadow, so it takes
      // no room.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control),
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Semantics(
            image: true,
            label: image.name,
            excludeSemantics: true,
            child: Container(
              width: _thumb.width,
              height: _thumb.height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(3),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                border: PixelBorder.allOf(context, color: palette.line),
              ),
              child: Image(
                image: ResizeImage.resizeIfNeeded(
                  (_thumb.width * ratio).ceil(),
                  null,
                  MemoryImage(image.bytes),
                ),
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
          ),
          Text(
            image.name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
          _Drop(name: image.name, onTap: onDrop),
        ],
      ),
    );
  }
}

/// A chip's ×, which drops its image.
class _Drop extends StatelessWidget {
  const _Drop({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TouchTarget(
    child: Semantics(
      button: true,
      label: 'Remove $name',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Glyph(Glyphs.x, size: 14, color: Palette.of(context).ink3),
        ),
      ),
    ),
  );
}

/// Ctrl+V in the composer's field (shell.md, *The composer*): the
/// clipboard's image waits as a chip, with no legend to say so; with none,
/// the field pastes its text, as it does.
class PasteImageAction extends ContextAction<PasteTextIntent> {
  PasteImageAction(this.paste);

  /// Takes the clipboard's image into the composer, and answers whether one
  /// came.
  final Future<bool> Function() paste;

  @override
  Future<void> invoke(PasteTextIntent intent, [BuildContext? context]) async {
    // The field's own paste, which is only at hand while this runs.
    final text = callingAction;
    if (await paste()) return;
    text?.invoke(intent);
  }
}
