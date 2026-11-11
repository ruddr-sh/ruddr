import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'pngs.dart';

/// The images the composer finds, in place of the system's clipboard and
/// file picker: [clipboard]'s for Ctrl+V, and [files] for the clip's.
final class GivenImages {
  GivenImages({this.clipboard, this.files = const []});

  /// The image on the clipboard, with no text, if any.
  Uint8List? clipboard;

  /// The files the clip's picker picks.
  List<YourImage> files;

  Override get override =>
      imageSourcesProvider.overrideWithValue(_GivenSources(this));
}

class _GivenSources implements ImageSources {
  const _GivenSources(this.given);

  final GivenImages given;

  @override
  Future<Uint8List?> pasted() async => given.clipboard;

  @override
  Future<List<YourImage>> picked() async => given.files;
}

/// Presses Ctrl+V in the composer that has the keys, and lets what it
/// pastes come in.
Future<void> pasteWithCtrlV(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump();
}

/// Puts [image] in [chat]'s composer, waiting to go, as a paste or a pick
/// leaves it there.
void waitInComposer(WidgetTester tester, ChatId chat, YourImage image) =>
    ProviderScope.containerOf(
      tester.element(find.byType(RuddrApp)),
    ).read(composerImagesProvider.notifier).add(chat, [image]);

/// Puts [text] on the system's clipboard, as a field reads it, until the
/// test ends.
void setClipboardText(WidgetTester tester, String text) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => switch (call.method) {
      'Clipboard.getData' => {'text': text},
      'Clipboard.hasStrings' => {'value': true},
      _ => null,
    },
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

/// Has the phone's keyboard insert [bytes], an image of [mimeType], into the
/// field that has the keys, as Android's keyboards send one, its [uri] the
/// keyboard's own.
Future<void> insertFromKeyboard(
  WidgetTester tester, {
  required String mimeType,
  required Uint8List bytes,
  required String uri,
}) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.textInput.name,
    SystemChannels.textInput.codec.encodeMethodCall(
      MethodCall('TextInputClient.performAction', [
        // Whichever field has the keyboard.
        -1,
        'TextInputAction.commitContent',
        {'mimeType': mimeType, 'data': bytes.toList(), 'uri': uri},
      ]),
    ),
    (_) {},
  );
  await tester.pump();
}

/// The open composer's chip of the image named [name].
Finder chipOf(String name) => find.ancestor(
  of: find.descendant(of: find.byType(Composer), matching: find.text(name)),
  matching: find.byType(ImageChip),
);

/// Where an image shows [bytes], at its own size or any other: under
/// [within] when given.
Finder imageOf(Uint8List bytes, {Finder? within}) {
  bool shows(ImageProvider provider) => switch (provider) {
    MemoryImage(bytes: final shown) => listEquals(shown, bytes),
    ResizeImage(:final imageProvider) => shows(imageProvider),
    _ => false,
  };
  final images = find.byWidgetPredicate(
    (widget) => widget is Image && shows(widget.image),
  );
  return within == null
      ? images
      : find.descendant(of: within, matching: images);
}

/// The open thread's bubble that holds the image of [bytes].
Finder bubbleWithImage(Uint8List bytes) => find.ancestor(
  of: imageOf(bytes, within: find.byType(ThreadView)),
  matching: find.byType(BubbleView),
);

/// A GIF of one dot, as a phone's keyboard inserts a sticker.
final gifDot = Uint8List.fromList(const [
  0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x01, 0x00, 0x01, 0x00, 0x80, 0x00, //
  0x00, 0xff, 0xff, 0xff, 0x00, 0x00, 0x00, 0x21, 0xf9, 0x04, 0x01, 0x00, //
  0x00, 0x00, 0x00, 0x2c, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, //
  0x00, 0x02, 0x02, 0x44, 0x01, 0x00, 0x3b,
]);

/// A made-up screenshot of Search's empty state on a phone, [width] by
/// [height] pixels: its bar, its field, and three lines of suggestions, as
/// the shell page's `.shot` draws one, in the light theme or the [dark].
Uint8List searchScreen({bool dark = false, int width = 320, int height = 160}) {
  final ground = dark ? const Color(0xFF1B1C20) : const Color(0xFFFFFFFF);
  final well = dark ? const Color(0xFF2A2B31) : const Color(0xFFF1F1F4);
  final ink = dark ? const Color(0xFF4A4C55) : const Color(0xFFD5D7DE);
  final x = width / 160;
  final y = height / 80;
  Rect at(double left, double top, double w, double h) =>
      Rect.fromLTWH(left * x, top * y, w * x, h * y);
  return (Pixels(width, height)
        ..fill(at(0, 0, 160, 80), ground)
        ..fill(at(10, 10, 50, 6), ink, radius: 2)
        ..fill(at(10, 23, 140, 13), well, radius: 4)
        ..fill(at(10, 45, 104, 5), ink, radius: 2)
        ..fill(at(10, 56, 122, 5), ink, radius: 2)
        ..fill(at(10, 67, 84, 5), ink, radius: 2))
      .png;
}
