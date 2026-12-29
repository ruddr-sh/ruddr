import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dbus/dbus.dart' show DBusMethodResponseException;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:ruddr_client/pictures.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/phone_platform.dart';
import '../model/picture.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/coming_picture.dart';
import '../widgets/first_click.dart';
import '../widgets/glyph.dart';
import '../widgets/pending_dim.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_name.dart' show RefusalUnder;
import 'dialog_folders.dart';
import 'draft_sync.dart' show draftSyncProvider;
import 'image_marks.dart';
import 'message_images.dart';
import 'photo.dart';
import 'system_drops.dart' show fetched, forgetDropped, isAddress;
import 'wsl.dart' show firstLineOf;

/// The images waiting in each chat's composer to go with its next message
/// (shell.md, *The composer*), by the key its chat is drawn with, each with
/// the mark that stands for it in the words ([MarkedImage]): those whose
/// marks the words hold wait, in their marks' order ([placedIn]), then
/// those a draft from another device left loose, after the words
/// ([waitingIn]); one whose mark you deleted comes back when its mark does,
/// as an undo brings it. Each chat keeps its own while it is closed too.
/// Each is put up as it comes in, and stands in its box's draft by its id
/// from then on (S748; [DraftSync]).
final composerImagesProvider =
    NotifierProvider<ComposerImages, Map<Object?, List<MarkedImage>>>(
      ComposerImages.new,
    );

class ComposerImages extends Notifier<Map<Object?, List<MarkedImage>>> {
  @override
  Map<Object?, List<MarkedImage>> build() => const {};

  /// The mark given last, which the next follows.
  int? _mark;

  /// Gives each of [images] a mark of its own in [chat]'s composer, and
  /// answers them with their marks, in order: they wait once their marks
  /// are in its words.
  List<MarkedImage> mark(Object? chat, List<YourImage> images) {
    if (images.isEmpty) return const [];
    final marked = [
      for (final image in images)
        MarkedImage(String.fromCharCode(_mark = nextImageMark(_mark)), image),
    ];
    state = {
      ...state,
      chat: List.unmodifiable([...?state[chat], ...marked]),
    };
    return marked;
  }

  /// Gives [images], those of the words [text], each at its place in them,
  /// their marks there, and answers with [text] as [chat]'s composer holds
  /// it, as its draft or what this device kept of it brings them (S748): one
  /// its box held already, by its id, keeps its mark. Those of its own the
  /// server doesn't keep yet, which waited in [before], its words until now,
  /// wait on, loose, as only you drop one of this device's; any other goes
  /// from it, back as its mark is, as by an Undo.
  String lay(
    Object? chat, {
    required String before,
    required String text,
    required List<KeptPicture> images,
  }) {
    final had = state[chat] ?? const <MarkedImage>[];
    final waited = {for (final image in waitingIn(before, had)) image.mark};
    final laid = <String, MarkedImage>{};
    final placed = <({String mark, int at})>[];
    for (final (:image, :at) in images) {
      final held = had
          .where(
            (each) =>
                !laid.containsKey(each.mark) &&
                switch (image.placement) {
                  final placement? => each.image.placement == placement,
                  null => image.id != null && each.image.id == image.id,
                },
          )
          .firstOrNull;
      final marked =
          held?.copyWith(loose: at == null) ??
          MarkedImage(
            String.fromCharCode(_mark = nextImageMark(_mark)),
            image,
            loose: at == null,
          );
      laid[marked.mark] = marked;
      if (at != null) placed.add((mark: marked.mark, at: at));
    }
    final now = <MarkedImage>[
      for (final each in had)
        if (laid.remove(each.mark) case final again?)
          again
        else if (each.image.id == null && waited.contains(each.mark))
          each.copyWith(loose: true)
        else
          each.copyWith(loose: false),
      ...laid.values,
    ];
    if (now.isNotEmpty || had.isNotEmpty) {
      state = {...state, chat: List.unmodifiable(now)};
    }
    return markedAt(text, placed);
  }

  /// [text], words that come back to [chat]'s composer beside what it holds,
  /// with the mark of each of [images], theirs, at its place in them: each a
  /// new one.
  String putBack(Object? chat, String text, List<KeptPicture> images) {
    final placed = <({String mark, int at})>[];
    final marked = [
      for (final (:image, :at) in images)
        MarkedImage(
          String.fromCharCode(_mark = nextImageMark(_mark)),
          image,
          loose: at == null,
        ),
    ];
    for (final (index, (image: _, :at)) in images.indexed) {
      if (at != null) placed.add((mark: marked[index].mark, at: at));
    }
    if (marked.isNotEmpty) {
      state = {
        ...state,
        chat: List.unmodifiable([...?state[chat], ...marked]),
      };
    }
    return markedAt(text, placed);
  }

  /// The server keeps [mark]'s image in [chat]'s composer by [id] (S748);
  /// whether the composer still holds it.
  bool keptAs(Object? chat, String mark, String id) =>
      _turns(chat, mark, (image) => image.withId(id));

  /// The server never takes [mark]'s image in [chat]'s composer, for [why]
  /// ([YourImage.refused]); whether the composer still holds it.
  bool refusedFor(Object? chat, String mark, String why) =>
      _turns(chat, mark, (image) => image.refusedFor(why));

  /// [mark]'s image in [chat]'s composer, a note's words' box, is its picture
  /// [placement] (A608).
  void placedAs(Object? chat, String mark, String placement) =>
      _turns(chat, mark, (image) => image.placedAs(placement));

  /// The picture [placement] in [chat], a note's words' box, turns [into]
  /// another, as once the server has it, if the box holds it (A608).
  void becomes(
    Object? chat,
    String placement,
    YourImage Function(YourImage image) into,
  ) {
    for (final MarkedImage(:mark, :image) in [...?state[chat]]) {
      if (image.placement == placement && !identical(into(image), image)) {
        _turns(chat, mark, into);
      }
    }
  }

  /// Turns [mark]'s image in [chat]'s composer [into] another; whether the
  /// composer still holds it.
  bool _turns(
    Object? chat,
    String mark,
    YourImage Function(YourImage image) into,
  ) {
    final images = state[chat];
    if (images == null || !images.any((image) => image.mark == mark)) {
      return false;
    }
    state = {
      ...state,
      chat: List.unmodifiable([
        for (final each in images)
          each.mark == mark ? each.copyWith(image: into(each.image)) : each,
      ]),
    };
    return true;
  }

  /// The images waiting in [chat]'s composer, whose words are [text]: those
  /// whose marks [text] holds, in their marks' order, then the loose ones
  /// ([waitingIn]). The chips, numbered from 1.
  List<MarkedImage> waiting(Object? chat, String text) =>
      waitingIn(text, state[chat] ?? const []);

  /// A draft from another device takes [chat]'s composer's words, [before],
  /// for [after]: each image whose mark [before] held and [after] doesn't
  /// waits on, loose, after the words, since only you drop one of this
  /// device's images. A note's goes, as its words' box says each it holds
  /// (A608).
  void loosen(Object? chat, String before, String after) {
    final images = state[chat];
    if (images == null) return;
    final placed = {for (final image in placedIn(before, images)) image.mark};
    final kept = {for (final image in placedIn(after, images)) image.mark};
    bool goes(MarkedImage image) =>
        image.image.placement == null &&
        placed.contains(image.mark) &&
        !kept.contains(image.mark);
    if (!images.any(goes)) return;
    state = {
      ...state,
      chat: List.unmodifiable([
        for (final image in images)
          goes(image)
              ? MarkedImage(image.mark, image.image, loose: true)
              : image,
      ]),
    };
  }

  /// What you write in [chat]'s composer, [text], binds each loose image
  /// whose mark it holds again, as an Undo brings the mark back: from then
  /// on it waits where its mark stands, and leaves with it (A66's review).
  void bind(Object? chat, String text) {
    final images = state[chat];
    if (images == null || !images.any((image) => image.loose)) return;
    final placed = {for (final image in placedIn(text, images)) image.mark};
    if (!images.any((image) => image.loose && placed.contains(image.mark))) {
      return;
    }
    state = {
      ...state,
      chat: List.unmodifiable([
        for (final image in images)
          image.loose && placed.contains(image.mark)
              ? MarkedImage(image.mark, image.image)
              : image,
      ]),
    };
  }

  /// What Copy or Cut last put on the clipboard from a composer: the chat
  /// it is, the text, and the mark each token's number stood for.
  ({Object? chat, String text, Map<int, String> marks})? _clipped;

  /// [selected], of [text], [chat]'s composer's words, as Copy and Cut put
  /// it on the clipboard (A66's review): each image's mark its token,
  /// numbered as its chip is, readable anywhere, and kept, so that pasted
  /// back here each token binds its image again ([unclip]).
  String clip(Object? chat, String text, String selected) {
    final numbers = {
      for (final (index, image) in waiting(chat, text).indexed)
        image.mark: index + 1,
    };
    final marks = <int, String>{};
    final clipped = StringBuffer();
    for (final unit in selected.codeUnits) {
      if (!isImageMark(unit)) {
        clipped.writeCharCode(unit);
        continue;
      }
      final mark = String.fromCharCode(unit);
      if (numbers[mark] case final number?) {
        marks[number] = mark;
        clipped.write(imageToken(number));
      }
    }
    final words = clipped.toString();
    _clipped = (chat: chat, text: words, marks: marks);
    return words;
  }

  /// [pasted], the clipboard's text, as it goes into [chat]'s composer,
  /// whose words around it are [kept], what it replaces aside: each token
  /// Copy or Cut put there from it, of an image of its whose mark [kept]
  /// doesn't hold, that image's mark again, once; any other token as
  /// written, as anywhere else.
  String unclip(Object? chat, String kept, String pasted) {
    final clipped = _clipped;
    if (clipped == null || clipped.chat != chat || clipped.text != pasted) {
      return pasted;
    }
    final known = {for (final image in state[chat] ?? const []) image.mark};
    final placed = {
      for (final unit in kept.codeUnits)
        if (isImageMark(unit)) String.fromCharCode(unit),
    };
    return pasted.replaceAllMapped(imageTokens, (token) {
      final mark = clipped.marks[int.tryParse(token[1]!)];
      if (mark == null || !known.contains(mark) || !placed.add(mark)) {
        return token[0]!;
      }
      return mark;
    });
  }

  /// Your × on [image] in [chat]'s composer: a loose one stops waiting, as
  /// one whose mark leaves the words does, and its draft holds it no more.
  void drop(Object? chat, MarkedImage image) {
    final images = state[chat];
    if (images == null || !image.loose) return;
    state = {
      ...state,
      chat: List.unmodifiable([
        for (final each in images)
          each.mark == image.mark ? MarkedImage(each.mark, each.image) : each,
      ]),
    };
    ref.read(draftSyncProvider).typed(chat);
  }

  /// Whether [mark] is one of [chat]'s composer's images'.
  bool marks(Object? chat, String mark) =>
      state[chat]?.any((image) => image.mark == mark) ?? false;

  /// [text], [chat]'s composer's words, as they go to the agent, with the
  /// images that go with them ([sentForm]); its images leave it.
  ({String text, List<YourImage> images}) take(Object? chat, String text) {
    final sent = sentForm(text, state[chat] ?? const []);
    if (state[chat]?.isNotEmpty ?? false) state = {...state, chat: const []};
    return sent;
  }

  /// [text], a message of yours as it went, with its images' tokens, with
  /// [images], those it carried, as [chat]'s composer holds them again: the
  /// images marked anew, each mark where its token was ([fieldForm]).
  String placeBack(Object? chat, String text, List<YourImage> images) =>
      fieldForm(text, [for (final image in mark(chat, images)) image.mark]);
}

/// A picture in a box, of its draft (S748), as another device put it up or
/// a message brought it back, or of its note (A585), read again by itself
/// should the read fail.
final boxPictureProvider = FutureProvider.autoDispose
    .family<Picture, PictureOf>((ref, of) {
      final read = ref
          .watch(backendProvider)
          .readPicture(of.id, of.at, room: of.room);
      if (read is Picture) return read;
      return read.then((picture) {
        if (ref.mounted) ref.keepAlive();
        return picture;
      });
    });

/// [image], in a box, as the server has it; null for one this device has
/// whole.
PictureOf? thereOf(YourImage image) => switch (image.id) {
  final id? when !image.read => (id: id, at: image.at, room: null),
  _ => null,
};

/// [image], in a box, as large as [room] at least: its own bytes, or, once
/// read, those of one this device doesn't have (A533); null until they come.
Picture? boxPictureOf(WidgetRef ref, YourImage image, PictureRoom room) =>
    switch (thereOf(image)) {
      final kept? =>
        ref
            .watch(boxPictureProvider((id: kept.id, at: kept.at, room: room)))
            .value,
      null when image.read => (bytes: image.bytes, whole: null),
      null => null,
    };

/// Chat [chat]'s images [ids], which words of yours carried and the server
/// keeps, as they wait in a box again, each named as it was sent, in order.
/// One known by what it holds waits by its id, and goes again by it, none of
/// it read (A585); one from before is read back through [backend], whole. At
/// once where nothing is to be read.
FutureOr<List<YourImage>> keptImagesOf(
  Backend backend,
  ChatId chat,
  List<String> ids,
) {
  final images = <FutureOr<YourImage>>[
    for (final id in ids)
      if (pictureKeyOf(id) != null)
        YourImage.kept(id: id, name: imageNameOf(id))
      else
        switch (backend.readPicture(id, InChat(chat))) {
          final Picture read => _asSent(id, read),
          final Future<Picture> read => read.then((it) => _asSent(id, it)),
        },
  ];
  final read = images.whereType<Future<YourImage>>();
  return read.isEmpty
      ? images.cast<YourImage>()
      : Future.wait([for (final image in images) Future.value(image)]);
}

YourImage _asSent(String id, Picture read) =>
    YourImage(name: imageNameOf(id), bytes: read.bytes);

/// Where the composer's images come from on this device: the clipboard, for
/// Ctrl+V, and the files the clip picks (shell.md, *The composer*). The
/// app reads the system's ([SystemImageSources]); a test gives its own.
final imageSourcesProvider = Provider<ImageSources>(
  (ref) => SystemImageSources(
    folders: DialogFolders(
      file: ref.watch(dialogFoldersFileProvider),
      home: homeHere(),
    ),
  ),
);

abstract interface class ImageSources {
  /// The clipboard's pictures, as ones the server takes, pasted at [at]:
  /// those among the files you copied, each by its name; with none, its
  /// image, when it holds no text, named by [at] ([pastedImageName]); else
  /// none, and the field pastes its text.
  Future<CameImages> pasted(DateTime at);

  /// Whether the clipboard holds a picture for [pasted] to take, for a box's
  /// menu to offer Paste (A644), or a file, which may be one: asked by its
  /// kind, with nothing of it read, as a phone tells or asks you of an app
  /// that reads what you copied.
  Future<bool> holdsPicture();

  /// The image files you pick, each by its name, as ones the server takes:
  /// none when you pick none.
  Future<CameImages> picked();

  /// What you dropped, [what], a file's path or an address ([isAddress]), as
  /// a picture the server takes; null when it isn't one (A541). What the
  /// drop itself wrote goes once read, or as reading it fails, and stays
  /// where it isn't one, to be read by its path ([forgetDropped]).
  ///
  /// Throws why for a picture the server wouldn't take ([yourImageOf]).
  Future<YourImage?> dropped(String what);
}

/// What came of several pictures at once, in their order: those the server
/// takes, and why each of the others can't go to it ([yourImageOf]).
typedef CameImages = ({List<YourImage> images, List<FormatException> refused});

/// What [read] makes of each of [all], a picture, none, or why it can't go:
/// one after another, as a photo's pixels take a phone's memory.
Future<CameImages> _cameOf<T>(
  Iterable<T> all,
  Future<YourImage?> Function(T each) read,
) async {
  final images = <YourImage>[];
  final refused = <FormatException>[];
  for (final each in all) {
    try {
      if (await read(each) case final image?) images.add(image);
    } on FormatException catch (why) {
      refused.add(why);
    }
  }
  return (images: images, refused: refused);
}

/// The system's clipboard and file picker: Windows' clipboard through
/// pasteboard, since Flutter's own reads text alone (SPEC §17, probe 17),
/// and Windows' file dialog, or the phone's picker, through file_picker.
class SystemImageSources implements ImageSources {
  const SystemImageSources({
    this.folders = const DialogFolders(home: null),
    this.pictures = picturesHere,
  });

  /// The folder the file dialog opens on, kept between picks.
  final DialogFolders folders;

  /// Your Pictures folder, where the first of them opens; null where the
  /// system names none.
  final String? Function() pictures;

  /// The dialog's kind among [folders].
  static const _kind = 'picture';

  /// A file you copied wins over text, since macOS and Linux put its name on
  /// the clipboard beside it. Then text wins: what you copied with its words,
  /// from a sheet or a document that puts a picture of itself on the
  /// clipboard too, pastes its words.
  @override
  Future<CameImages> pasted(DateTime at) async {
    final copied = await _copied();
    if (copied.images.isNotEmpty || copied.refused.isNotEmpty) return copied;
    if (await Clipboard.hasStrings()) {
      return _cameOf(const <File>[], _pictureAt);
    }
    return _cameOf(
      [?await Pasteboard.image],
      (bytes) => yourImageOf(
        bytes,
        name: pastedImageName(at, bytes),
        named: false,
        ofClipboard: true,
      ),
    );
  }

  /// The app's runner on each system, which knows what kind the clipboard's
  /// is without reading it. Flutter's own asks for text alone.
  static const clipboard = MethodChannel('ruddr/clipboard');

  /// By the clipboard's kinds alone, on Windows and Linux a file copied counts,
  /// whatever it is: its name would have to be read. A Mac puts that name on
  /// the clipboard as text, which offers Paste by itself.
  @override
  Future<bool> holdsPicture() async =>
      await clipboard.invokeMethod<bool>('holdsPicture') ?? false;

  /// The pictures among the files you copied; a phone copies none.
  Future<CameImages> _copied() async => _cameOf([
    if (!isPhone(defaultTargetPlatform))
      for (final path in await Pasteboard.files()) File(path),
  ], (file) => _opened(_nameOf(file), () => _pictureAt(file)));

  /// What [file] is called; nothing for a disk's root.
  static String _nameOf(File file) => file.uri.pathSegments.lastOrNull ?? '';

  @override
  Future<YourImage?> dropped(String what) async {
    if (!isAddress(what)) {
      var byPath = false;
      try {
        final picture = await _pictureAt(File(what));
        byPath = picture == null;
        return picture;
      } finally {
        if (!byPath) await forgetDropped(what);
      }
    }
    final address = Uri.tryParse(what);
    final inline = address?.data;
    final came =
        inline?.contentAsBytes() ??
        switch (address?.scheme) {
          'http' || 'https' => await fetched(address!),
          _ => null,
        };
    final own = inline == null ? address!.pathSegments.lastOrNull ?? '' : '';
    final picture = came == null
        ? null
        : await yourImageOf(
            came,
            name: own.isEmpty ? 'dropped' : own,
            named: own.isNotEmpty,
          );
    // An inline one's address is all of its bytes, and no words to send.
    if (picture == null && inline != null) {
      throw const FormatException("It isn't an image");
    }
    return picture;
  }

  /// [file] as a picture, null for any that isn't one, read only where its
  /// name says it may be; and for none there, as the path of a link you
  /// copied, which macOS gives among the files, `/` for a site's own.
  Future<YourImage?> _pictureAt(File file) async {
    final name = _nameOf(file);
    if (!_namesPicture(name)) return null;
    if (!await file.exists()) return null;
    return yourImageOf(await file.readAsBytes(), name: name);
  }

  /// Whether a file called [name] may be a picture.
  static bool _namesPicture(String name) =>
      _pictureExtensions.contains(name.split('.').last.toLowerCase());

  /// The pictures Flutter reads, on the systems that read them.
  static const _pictureExtensions = {
    'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', //
    'heic', 'heif', 'tif', 'tiff', 'avif',
  };

  /// Its plugin refuses a Mac's app that has no entitlement to the files you
  /// pick, which only a sandboxed one needs, and Ruddr's release isn't one
  /// (Release.entitlements); elsewhere there's nothing to skip.
  ///
  /// A desktop's opens on the folder you last took a picture from, first on
  /// your Pictures ([DialogFolders]); a phone's picker has its own places.
  @override
  Future<CameImages> picked() async {
    final desktop = !isPhone(defaultTargetPlatform);
    await FilePicker.skipEntitlementsChecks();
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Attach an image',
      initialDirectory: desktop
          ? await folders.openOn(_kind, first: pictures())
          : null,
      type: FileType.image,
    );
    if (files.firstOrNull?.path case final path? when desktop) {
      await folders.took(_kind, path);
    }
    return _cameOf(files, (file) async {
      final bytes = await _opened(file.name, file.readAsBytes);
      return await yourImageOf(bytes, name: file.name) ??
          (throw _unread(file.name));
    });
  }
}

/// Reports [error], for a picture that couldn't be read while [doing]:
/// nothing waits for it.
void reportImageError(Object error, StackTrace stack, String doing) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );

/// What [open] gives of the file called [name].
///
/// Throws why it can't go ([_unread]) for one that doesn't open, as a file
/// that stands in the cloud alone, or was deleted since, so those beside it
/// still come ([_cameOf]).
Future<T> _opened<T>(String name, Future<T> Function() open) async {
  try {
    return await open();
  } on IOException catch (error, stack) {
    reportImageError(error, stack, 'while opening a picture');
    throw _unread(name);
  }
}

/// Why the picture called [name], which nothing here reads, can't go.
FormatException _unread(String name) => FormatException("$name can't be read");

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

/// [bytes] as a picture of yours the server takes ([sendableImage]), called
/// [name]: its own, or, for one not [named], what the app calls it; null
/// when nothing here reads it.
///
/// Throws a [FormatException] for one over [largestPicture] even so.
Future<YourImage?> yourImageOf(
  Uint8List bytes, {
  required String name,
  bool named = true,
  bool ofClipboard = false,
}) async {
  final sendable = await sendableImage(bytes, ofClipboard: ofClipboard);
  if (sendable == null) return null;
  if (sendable.length > largestPicture) {
    throw FormatException(named ? '$name is over 20 MB' : "It's over 20 MB");
  }
  return YourImage(name: imageNameAs(name, sendable), bytes: sendable);
}

/// [bytes] as an image the server takes, over [largestPicture] or not; null
/// when they aren't an image Flutter reads.
///
/// One it takes goes as it is, a JPEG with nothing it says of itself
/// ([uprightJpeg]). Any other is drawn again, by Flutter's own codec, as the
/// HEIC of a phone's camera, or the bitmap Windows' clipboard holds, which
/// pasteboard hands over as a BMP; and so are a JPEG that isn't the right
/// way up, one over [largestPicture], and a large PNG [ofClipboard], since
/// pasteboard makes one of a photo too: a photo as a JPEG ([photoJpeg]),
/// what a PNG holds better as a PNG.
Future<Uint8List?> sendableImage(
  Uint8List bytes, {
  bool ofClipboard = false,
}) async {
  final kind = imageExtensionOf(bytes);
  final asItIs = kind == 'jpg' ? uprightJpeg(bytes) : bytes;
  final most = kind == 'png' && ofClipboard ? _smallPng : largestPicture;
  final goes = switch (kind) {
    null => false,
    // Drawn again, one that moves would stand still.
    'gif' || 'webp' => true,
    _ => asItIs != null && asItIs.length <= most,
  };
  if (goes) return asItIs;
  final ui.Codec codec;
  try {
    codec = await ui.instantiateImageCodec(bytes);
  } on Exception {
    return null;
  }
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      return await _drawnAgain(image, kind: kind, was: bytes);
    } finally {
      image.dispose();
    }
  } on Exception {
    return null;
  } finally {
    codec.dispose();
  }
}

/// The most a PNG of the clipboard's holds that goes as it is, photo or not.
const _smallPng = 1024 * 1024;

/// [image], drawn from [was], a [kind] the server takes or none of them, as
/// a JPEG or a PNG: a PNG's own bytes where it stays one. What a PNG can't
/// hold in [largestPicture] goes as a JPEG where it can.
Future<Uint8List?> _drawnAgain(
  ui.Image image, {
  required String? kind,
  required Uint8List was,
}) async {
  final pixels = await image.toByteData();
  if (pixels == null) return null;
  final (width, height) = (image.width, image.height);
  Future<Uint8List?> jpeg({required bool evenFlat}) => compute(_photoJpeg, (
    Uint8List.sublistView(pixels),
    width,
    height,
    evenFlat,
  ));
  if (await jpeg(evenFlat: kind == 'jpg') case final photo?) return photo;
  final png = kind == 'png'
      ? was
      : switch (await image.toByteData(format: ui.ImageByteFormat.png)) {
          final drawn? => Uint8List.sublistView(drawn),
          null => null,
        };
  if (png == null || png.length <= largestPicture) return png;
  return await jpeg(evenFlat: true) ?? png;
}

/// [photoJpeg] of [of], as an isolate of its own is given it.
Uint8List? _photoJpeg((Uint8List, int, int, bool) of) {
  final (rgba, width, height, evenFlat) = of;
  return photoJpeg(rgba, width, height, evenFlat: evenFlat);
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

/// What the clip says of [error], for which it attached nothing, with why
/// where that's the app's own to say, and none of an exception's words, which
/// are for the log; with [count], of so many that didn't go,
/// [error] the first one's.
///
/// Linux's file dialog is another program's, asked for over D-Bus: what
/// comes back from there when it doesn't open, as "Unable to open
/// /proc/1421/root", is for the log alone, and the clip says what helps, as
/// a paste needs no dialog.
///
/// A phone's picker says in its own words that it could fetch none of the
/// photos you picked, as those that stand in the cloud alone: the clip says
/// so in ours, with how many where the picker tells, as an iPhone's does.
String notAttached(Object error, {int count = 1}) {
  if (error is DBusMethodResponseException) {
    return "The file dialog didn't open. Paste the image instead.";
  }
  if (error case PlatformException(
    code: 'load_failed' || 'unknown_path',
    :final details,
  )) {
    final photos = details is List ? details.length : 1;
    return photos > 1
        ? 'None of the $photos images could be loaded'
        : "The image couldn't be loaded";
  }
  final why = switch (error) {
    PathNotFoundException() => "It's no longer there",
    PathAccessException() => "Ruddr isn't allowed to open it",
    FormatException(:final message) => firstLineOf(message),
    _ => null,
  };
  final which = count == 1 ? 'The image' : '$count images';
  return why == null
      ? "$which couldn't be attached"
      : "$which couldn't be attached · $why";
}

/// The clip, which picks image files into a box: its own, or the one its
/// place puts at a foot. Why its last press attached nothing, [refused]
/// ([notAttached]), floats by it until you press it again or write; and why
/// a picture in its box never goes ([refusedPicturesProvider]), until you
/// take it out.
class AttachButton extends StatelessWidget {
  const AttachButton({
    super.key,
    required this.onPressed,
    required this.refused,
    this.label = 'Attach an image',
  });

  final VoidCallback onPressed;
  final String? refused;
  final String label;

  @override
  Widget build(BuildContext context) => RefusalUnder(
    words: refused,
    pressesPass: true,
    child: IconButtonGhost(
      glyph: Glyphs.clip,
      label: label,
      onPressed: onPressed,
    ),
  );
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
/// its picture, its number, which its marker in the words shows too, and ×
/// to drop it, in their marks' order in the words, as many to a row as fit
/// (A66). They stand with the box's field: a click on them is no click
/// outside it, which keeps its focus (A343).
class ImageChips extends StatelessWidget {
  const ImageChips({super.key, required this.images, required this.onDrop});

  final List<MarkedImage> images;

  /// Drops the image whose × was pressed.
  final void Function(MarkedImage image) onDrop;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (index, image) in images.indexed)
          ImageChip(
            key: ValueKey(image.mark),
            image: image.image,
            number: index + 1,
            onDrop: () => onDrop(image),
          ),
      ],
    ),
  );
}

/// An image waiting in the composer (app.css's `.chip` and `.thumb`): its
/// picture, its [number], and × to drop it. A click or a tap on it, but for
/// its ×, opens its picture whole from its place, as a picture in your
/// bubble opens ([openImageWhole]; A343). One the server never takes stands
/// dimmed ([YourImage.refused]; A585). One another device put up stands
/// in its place at once, its picture fading in once it's read (A533). A
/// screen reader calls it by its number and name.
class ImageChip extends ConsumerWidget {
  const ImageChip({
    super.key,
    required this.image,
    required this.number,
    required this.onDrop,
  });

  final YourImage image;
  final int number;
  final VoidCallback onDrop;

  /// The room between its picture, its number and its ×.
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final picture = boxPictureOf(ref, image, MessageShot.roomIn(context));
    final tall = TextSize.box(context, 28);
    // Its picture's place, which it opens from.
    late BuildContext thumb;
    final chip = Container(
      height: tall,
      padding: const EdgeInsets.fromLTRB(3, 0, 6, 0),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.control(tall)),
      ),
      // Its ring inside its edge, as the page's inset shadow, so it takes
      // no room.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control(tall)),
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _gap,
        children: [
          Semantics(
            image: true,
            button: true,
            label: 'Image $number, ${image.name}',
            excludeSemantics: true,
            child: Builder(
              builder: (context) {
                thumb = context;
                return ImageThumb(
                  image: image,
                  radius: Radii.inside(Radii.control(tall), 3),
                );
              },
            ),
          ),
          ExcludeSemantics(
            child: Text(
              '$number',
              style: TextStyle(
                fontSize: FontSizes.s,
                fontWeight: FontWeight.w600,
                color: palette.ink2,
              ),
            ),
          ),
          _Drop(label: 'Remove image $number', gap: _gap, onTap: onDrop),
        ],
      ),
    );
    // A control of its own on the phone, as its × is inside it, whose own
    // tap wins over the chip's.
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: picture == null
              ? null
              : () => openImageWhole(
                  thumb,
                  picture: picture,
                  whole: thereOf(image),
                  label: image.name,
                  fromBox: true,
                ),
          child: chip,
        ),
      ),
    );
  }
}

/// [image]'s own picture, small, in its frame (app.css's `.thumb`), its
/// corners [radius]: in its chip in a box, and in a staged message's row
/// (L664). The frame stands empty until the picture is read.
class ImageThumb extends ConsumerWidget {
  const ImageThumb({super.key, required this.image, required this.radius});

  final YourImage image;
  final double radius;

  /// How large it is.
  static const size = Size(30, 22);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final corners = BorderRadius.circular(radius);
    return Container(
      width: size.width,
      height: size.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: palette.surface, borderRadius: corners),
      foregroundDecoration: BoxDecoration(
        borderRadius: corners,
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: PendingDim(
        on: image.refused != null,
        child: ComingPicture(
          of: image.name,
          bytes: boxPictureOf(ref, image, MessageShot.roomIn(context))?.bytes,
          decodeWidth: (size.width * MediaQuery.devicePixelRatioOf(context))
              .ceil(),
        ),
      ),
    );
  }
}

/// A chip's ×, which drops its image. On the phone its touch reaches back
/// only to the number beside it, [gap] away, never over it, and takes the
/// rest of its least past the chip's end, so that a tap on the number
/// opens the picture as a tap on the rest of the chip does (A343).
class _Drop extends StatelessWidget {
  const _Drop({required this.label, required this.gap, required this.onTap});

  final String label;
  final double gap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TouchTarget(
    reach: EdgeInsets.only(left: gap),
    child: Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: FirstClickOnly(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            child: Glyph(Glyphs.x, size: 14, color: Palette.of(context).ink3),
          ),
        ),
      ),
    ),
  );
}

/// Copy and Cut in the composer's field, Ctrl+C and Ctrl+X too (A66's
/// review): what you selected goes on the clipboard with each image's token
/// in place of its marker, and Cut takes it out of the words.
class ClipAction extends ContextAction<CopySelectionTextIntent> {
  ClipAction(this.clip);

  final void Function({required bool cut}) clip;

  @override
  void invoke(CopySelectionTextIntent intent, [BuildContext? context]) =>
      clip(cut: intent.collapseSelection);
}

/// Every paste in the composer's field, Ctrl+V's and its menu's (shell.md,
/// *The composer*): the clipboard's image waits as a chip, with no legend to
/// say so; with none, the field pastes its text, as it does.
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
