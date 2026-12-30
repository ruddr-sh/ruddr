import 'dart:async';

import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/image_marks.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart'
    show chipEdge, isChipMark;
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/among_words.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'app.dart';
import 'pngs.dart';

/// The images the composer finds, in place of the system's clipboard and
/// file picker: [clipboard]'s for Ctrl+V, and [files] for the clip's, each
/// with why others beside them can't go, [refused], or [refusal], what the
/// clip's dialog throws as it's asked for.
final class GivenImages {
  GivenImages({
    this.clipboard,
    this.files = const [],
    this.refused = const [],
    this.refusal,
    this.dropped = const {},
  });

  /// The image on the clipboard, with no text, if any.
  Uint8List? clipboard;

  /// The files the clip's picker picks.
  List<YourImage> files;

  /// Why each of the others pasted or picked can't go to the server.
  List<FormatException> refused;

  /// The pictures among what's dropped, by the path or the web address each
  /// is dropped as, one still being read as its future, or why one can't be
  /// read; anything else is none.
  final Map<String, Object> dropped;

  /// Why the clip's picker doesn't open, if it doesn't.
  Exception? refusal;

  Override get override =>
      imageSourcesProvider.overrideWithValue(_GivenSources(this));
}

class _GivenSources implements ImageSources {
  const _GivenSources(this.given);

  final GivenImages given;

  @override
  Future<CameImages> pasted(DateTime at) async => (
    images: [
      if (given.clipboard case final bytes?)
        YourImage(name: pastedImageName(at, bytes), bytes: bytes),
    ],
    refused: given.refused,
  );

  @override
  Future<bool> holdsPicture() async => given.clipboard != null;

  @override
  Future<YourImage?> dropped(String what) async =>
      switch (given.dropped[what]) {
        final Exception refusal => throw refusal,
        final Future<YourImage> later => await later,
        final YourImage? picture => picture,
        _ => null,
      };

  @override
  Future<CameImages> picked() async => switch (given.refusal) {
    final refusal? => throw refusal,
    null => (images: given.files, refused: given.refused),
  };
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

/// Puts [image] in [chat]'s composer, waiting to go, its marker [at] that
/// place in what the composer holds, or after it, as a paste or a pick
/// leaves it there.
void waitInComposer(
  WidgetTester tester,
  ChatId chat,
  YourImage image, {
  int? at,
}) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  );
  final [marked] = container.read(composerImagesProvider.notifier).mark(chat, [
    image,
  ]);
  final Object? key = chat;
  final had = container.read(composerDraftsProvider)[key] ?? '';
  final place = at ?? had.length;
  container
      .read(composerDraftsProvider.notifier)
      .write(chat, had.replaceRange(place, place, marked.mark));
}

/// Every image the app's message boxes hold, each box's in turn, those
/// whose markers their words no longer hold too.
List<YourImage> imagesHeld(WidgetTester tester) => [
  for (final images in ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(composerImagesProvider).values)
    for (final each in images) each.image,
];

/// The images waiting in the box in [place], by their names, and what it
/// says of one that stayed out, if anything.
({String waiting, String? said}) imagesIn(WidgetTester tester, Finder place) {
  Finder within(Finder finder) => find.descendant(of: place, matching: finder);
  return (
    waiting: tester
        .widgetList<ImageChip>(within(find.byType(ImageChip)))
        .map((chip) => chip.image.name)
        .join(', '),
    said: tester
        .widgetList<Text>(within(find.textContaining("couldn't be attached")))
        .map((said) => said.data)
        .firstOrNull,
  );
}

/// Writes [text] where the caret is in the composer that has the keys, as
/// typing it does, after what it holds.
Future<void> typeInComposer(WidgetTester tester, String text) =>
    typeInField(tester, composerField, text);

/// Writes [text] where the caret is in the field [field] finds, as typing
/// it does, after what it holds.
Future<void> typeInField(WidgetTester tester, Finder field, String text) async {
  final value = tester.widget<EditableText>(field).controller.value;
  final at = value.selection.isValid ? value.selection.end : value.text.length;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: value.text.replaceRange(at, at, text),
      selection: TextSelection.collapsed(offset: at + text.length),
    ),
  );
  await tester.pump();
}

/// What the open composer's field draws: its words, with each image's
/// marker as its number between angle brackets, as `<1>`.
String drawnInComposer(WidgetTester tester) =>
    drawnInField(tester, composerField);

/// What the field [field] finds draws: its words, with each image's marker
/// as its number between angle brackets, as `<1>`.
String drawnInField(WidgetTester tester, Finder field) =>
    _drawn(tester.state<EditableTextState>(field).buildTextSpan());

/// What each paragraph under [within] draws: its words, with each image's
/// marker as its number between angle brackets, as `<1>`.
List<String> drawnIn(WidgetTester tester, Finder within) {
  final inMarkers = find
      .descendant(of: find.byType(ImageMarker), matching: find.byType(RichText))
      .evaluate()
      .toSet();
  return [
    for (final element
        in find
            .descendant(of: within, matching: find.byType(RichText))
            .evaluate())
      if (!inMarkers.contains(element))
        _drawn((element.widget as RichText).text),
  ];
}

/// The number each picture under [within]'s words shows, its marker's, in
/// their order: null for one that shows none.
List<int?> numbersOnShots(WidgetTester tester, Finder within) => [
  for (final shot in tester.widgetList(
    find.descendant(of: within, matching: find.byType(MessageShot)),
  ))
    tester
        .widgetList<ImageMarker>(
          find.descendant(
            of: find.byWidget(shot),
            matching: find.byType(ImageMarker),
          ),
        )
        .singleOrNull
        ?.number,
];

/// [span]'s words, with each image's marker as its number between angle
/// brackets, and none of its chips' edges, which take no room (A698).
String _drawn(InlineSpan span) {
  final drawn = StringBuffer();
  void visit(InlineSpan span) {
    switch (span) {
      case TextSpan(:final text, :final children):
        drawn.write(text ?? '');
        children?.forEach(visit);
      case AmongWords(among: ImageMarker(:final number)):
        drawn.write('<$number>');
      default:
        break;
    }
  }

  visit(span);
  return drawn.toString().replaceAll(String.fromCharCode(chipEdge), '');
}

/// The system's clipboard as its plugins hand it over, until the test ends:
/// the paths of the files copied, the text, and the image, each null for
/// none. Returns what is read of it from here on, each read by its call.
List<String> putOnClipboard({
  List<String>? files,
  String? text,
  Uint8List? image,
}) {
  final reads = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  void answer(MethodChannel channel, Object? Function(String method) answers) {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => answers(call.method),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  answer(const MethodChannel('pasteboard'), (method) {
    reads.add(method);
    return switch (method) {
      'files' => files,
      'image' => image,
      _ => null,
    };
  });
  answer(SystemChannels.platform, (method) {
    if (method == 'Clipboard.getData') reads.add(method);
    return switch (method) {
      'Clipboard.hasStrings' => {'value': text != null},
      'Clipboard.getData' when text != null => {'text': text},
      _ => null,
    };
  });
  // Its kinds alone: a copied file's too, on the systems whose runner
  // counts it.
  final countsFiles =
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
  answer(
    SystemImageSources.clipboard,
    (method) => method == 'holdsPicture'
        ? image != null || countsFiles && (files?.isNotEmpty ?? false)
        : null,
  );
  return reads;
}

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

/// Puts [text] on the system's clipboard, as [setClipboardText] does, until
/// the test ends, but a clipboard slow to answer: a read of it gets its
/// text only once the completer this returns completes.
Completer<void> setSlowClipboardText(WidgetTester tester, String text) {
  final answers = Completer<void>();
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.getData') await answers.future;
    return switch (call.method) {
      'Clipboard.getData' => {'text': text},
      'Clipboard.hasStrings' => {'value': true},
      _ => null,
    };
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return answers;
}

/// The system's clipboard, as [fakeClipboard] keeps it in a test.
final class FakeClipboard {
  /// The text on it, what Copy and Cut put there.
  String text = '';

  /// Why it takes nothing put on it, if it doesn't.
  PlatformException? refusal;
}

/// Keeps the system's clipboard in [tester] until the test ends, as a field
/// reads and writes its text: what Copy and Cut put on it, Ctrl+V pastes.
FakeClipboard fakeClipboard(WidgetTester tester) {
  final clipboard = FakeClipboard();
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    switch (call.method) {
      case 'Clipboard.setData':
        if (clipboard.refusal case final refusal?) throw refusal;
        clipboard.text = (call.arguments as Map)['text'] as String;
        return null;
      case 'Clipboard.getData':
        return {'text': clipboard.text};
      case 'Clipboard.hasStrings':
        return {'value': clipboard.text.isNotEmpty};
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return clipboard;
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
Finder chipOf(String name) => find.descendant(
  of: find.byType(Composer),
  matching: find.byWidgetPredicate(
    (widget) => widget is ImageChip && widget.image.name == name,
  ),
);

/// The number the open composer's chip of the image named [name] shows.
int numberOf(WidgetTester tester, String name) =>
    tester.widget<ImageChip>(chipOf(name)).number;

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
/// the shell page's `.shot` draws one, in the light theme or the [dark],
/// painted once in the test file ([paintedOnce]).
Uint8List searchScreen({
  bool dark = false,
  int width = 320,
  int height = 160,
}) => paintedOnce((
  'searchScreen',
  dark,
  width,
  height,
), () => _paintSearchScreen(dark: dark, width: width, height: height));

Uint8List _paintSearchScreen({
  required bool dark,
  required int width,
  required int height,
}) {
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

/// The words and the caret of the field [field] finds, as a phone's keyboard
/// is given them.
TextEditingValue fieldValueOf(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.value;

/// The word a phone's keyboard reads around the caret in [value] (A343):
/// what stands between the whitespace on each side of it, a line's end
/// being whitespace too.
String wordAtCaret(TextEditingValue value) {
  final text = value.text;
  final caret = value.selection.baseOffset;
  bool spaced(int at) => text[at].trim().isEmpty;
  var start = caret, end = caret;
  while (start > 0 && !spaced(start - 1)) {
    start--;
  }
  while (end < text.length && !spaced(end)) {
    end++;
  }
  return text.substring(start, end);
}

/// Whether [text] holds a chip's mark: an image's, a mention's or a pick's.
bool holdsChipMark(String text) => text.codeUnits.any(isChipMark);

/// [value]'s words with each image's mark as its number between angle
/// brackets, in their order, as `<1>`, each other chip's as `<@>`, neither
/// with its edges ([chipEdge]), and the caret as `|`.
String withCaret(TextEditingValue value) {
  final drawn = StringBuffer();
  var images = 0;
  final caret = value.selection.baseOffset;
  for (final (index, unit) in value.text.codeUnits.indexed) {
    if (index == caret) drawn.write('|');
    drawn.write(switch (unit) {
      _ when isImageMark(unit) => '<${++images}>',
      _ when isChipMark(unit) => '<@>',
      chipEdge => '',
      _ => String.fromCharCode(unit),
    });
  }
  if (caret == value.text.length) drawn.write('|');
  return drawn.toString();
}

/// Where [text], a field's, stands after the first [drawn] characters it
/// draws, each chip one of them and its edges none (A698): never inside a
/// chip.
int offsetAfter(String text, int drawn) {
  final units = text.codeUnits;
  var at = 0;
  for (var seen = 0; seen < drawn; at++) {
    if (units[at] != chipEdge) seen++;
  }
  return at > 0 && isChipMark(units[at - 1]) ? at + 1 : at;
}

/// Writes [words] in the field [field] finds, as typing them in it does,
/// and attaches an image after them with [clip], the field's clip, which
/// picks one.
Future<void> writeThenAttach(
  WidgetTester tester,
  Finder field,
  Finder clip,
  String words,
) async {
  await tester.enterText(field, words);
  await tester.pump();
  await tester.tap(clip);
  await tester.pump();
  await tester.pump();
}

/// Has the phone's keyboard write [text] in place of the space after the
/// first chip in the field [field] finds, the caret after it, as a keyboard
/// drops the space before a full stop you type (A343).
Future<void> keyboardWritesAfterChip(
  WidgetTester tester,
  Finder field,
  String text,
) async {
  final value = fieldValueOf(tester, field);
  final mark = value.text.codeUnits.indexWhere(isChipMark);
  if (mark < 0) throw StateError('No chip in the field to write after');
  // Past the chip's own edge.
  final space = mark + 2;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: value.text.replaceRange(space, space + 1, text),
      selection: TextSelection.collapsed(offset: space + text.length),
    ),
  );
  await tester.pump();
}

/// Has the phone's keyboard take the character before the caret in the field
/// [field] finds, as its backspace does.
Future<void> keyboardDeletes(WidgetTester tester, Finder field) async {
  final value = fieldValueOf(tester, field);
  final caret = value.selection.baseOffset;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: value.text.replaceRange(caret - 1, caret, ''),
      selection: TextSelection.collapsed(offset: caret - 1),
    ),
  );
  await tester.pump();
}

/// Has the phone's keyboard put the caret in the field [field] finds at the
/// end of its words' line [line], counted from 0.
Future<void> keyboardPutsCaretAtEndOfLine(
  WidgetTester tester,
  Finder field,
  int line,
) async {
  final value = fieldValueOf(tester, field);
  final lines = value.text.split('\n');
  final end =
      [
        for (final each in lines.take(line + 1)) each.length + 1,
      ].fold(0, (sum, length) => sum + length) -
      1;
  tester.testTextInput.updateEditingValue(
    value.copyWith(selection: TextSelection.collapsed(offset: end)),
  );
  await tester.pump();
}

/// Has the phone's keyboard take the line's end where the caret stands in
/// the field [field] finds, joining the next line up to it, the caret where
/// it was, as a delete does.
Future<void> keyboardJoinsNextLine(WidgetTester tester, Finder field) async {
  final value = fieldValueOf(tester, field);
  final caret = value.selection.baseOffset;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: value.text.replaceRange(caret, caret + 1, ''),
      selection: TextSelection.collapsed(offset: caret),
    ),
  );
  await tester.pump();
}

/// Has the phone's keyboard put the caret in the field [field] finds after
/// the first [words] it holds.
Future<void> keyboardPutsCaretAfter(
  WidgetTester tester,
  Finder field,
  String words,
) async {
  final value = fieldValueOf(tester, field);
  tester.testTextInput.updateEditingValue(
    value.copyWith(
      selection: TextSelection.collapsed(
        offset: value.text.indexOf(words) + words.length,
      ),
    ),
  );
  await tester.pump();
}

/// Whether the field [field] finds has the keys.
bool hasKeys(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).focusNode.hasFocus;
