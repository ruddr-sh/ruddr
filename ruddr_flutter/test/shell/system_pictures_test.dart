import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';

import '../support/images.dart' show searchScreen;

// Where a box's pictures come from (shell.md, *The composer*), read from the
// system's own clipboard and file picker (A538): a picture's file you copied
// goes in as the picture, though a Mac puts its name on the clipboard too,
// and a Mac's picker opens for an app with no sandbox.

/// The system's clipboard as its plugins hand it over: the paths of the
/// files copied, the text, and the image, each null for none.
void putOnClipboard({List<String>? files, String? text, Uint8List? image}) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger
    ..setMockMethodCallHandler(
      const MethodChannel('pasteboard'),
      (call) async => switch (call.method) {
        'files' => files,
        'image' => image,
        _ => null,
      },
    )
    ..setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => switch (call.method) {
        'Clipboard.hasStrings' => {'value': text != null},
        'Clipboard.getData' when text != null => {'text': text},
        _ => null,
      },
    );
}

/// macOS's picker as its plugin has it for an app signed with no
/// entitlement to the files you pick: it gives [files] once it's told to skip
/// its check, and until then refuses.
class _UnentitledPicker extends FilePickerPlatform {
  _UnentitledPicker(this.files);

  final List<PlatformFile> files;

  var _checks = true;

  @override
  Future<void> skipEntitlementsChecks() async => _checks = false;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _checks
      ? throw PlatformException(
          code: 'ENTITLEMENT_NOT_FOUND',
          message:
              'Either the Read-Only or Read-Write entitlement is required '
              'for this action.',
        )
      : files;
}

/// A file you picked, [name], holding [bytes].
final class _PickedFile extends PlatformFile {
  _PickedFile(this.name, this.bytes);

  @override
  final String name;

  final Uint8List bytes;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The names of [images], in their order.
List<String> namesOf(List<YourImage> images) => [
  for (final image in images) image.name,
];

/// The bytes of [images], in their order.
List<List<int>> bytesOf(List<YourImage> images) => [
  for (final image in images) image.bytes,
];

void main() {
  const sources = SystemImageSources();
  final at1432 = DateTime(2026, 11, 6, 14, 32);
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('system-pictures.');
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger
      ..setMockMethodCallHandler(const MethodChannel('pasteboard'), null)
      ..setMockMethodCallHandler(SystemChannels.platform, null);
    await folder.delete(recursive: true);
  });

  /// Writes [bytes] in a file [name] of the test's own folder.
  Future<File> write(String name, List<int> bytes) =>
      File('${folder.path}/$name').writeAsBytes(bytes);

  test(
    "Given harbor.png copied in a Mac's Finder, which puts its name on the clipboard too, "
    'when the pictures are pasted, '
    'then harbor.png comes, by its name.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final screen = searchScreen();
      final harbor = await write('harbor.png', screen);
      putOnClipboard(files: [harbor.path], text: 'harbor.png');

      final pasted = await sources.pasted(at1432);

      expect(namesOf(pasted), ['harbor.png']);
      expect(bytesOf(pasted), [screen]);
    },
  );

  test("Given harbor.png and tide.png copied together in a Mac's Finder, "
      'when the pictures are pasted, '
      'then both come, each by its name, in their order.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final light = searchScreen();
    final dark = searchScreen(dark: true);
    final harbor = await write('harbor.png', light);
    final tide = await write('tide.png', dark);
    putOnClipboard(
      files: [harbor.path, tide.path],
      text: 'harbor.png\rtide.png',
    );

    final pasted = await sources.pasted(at1432);

    expect(namesOf(pasted), ['harbor.png', 'tide.png']);
    expect(bytesOf(pasted), [light, dark]);
  });

  test(
    'Given harbor.png copied in the Explorer of Windows, which puts no text on the clipboard, '
    'when the pictures are pasted, '
    'then harbor.png comes, by its name.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final screen = searchScreen();
      final harbor = await write('harbor.png', screen);
      putOnClipboard(files: [harbor.path]);

      final pasted = await sources.pasted(at1432);

      expect(namesOf(pasted), ['harbor.png']);
      expect(bytesOf(pasted), [screen]);
    },
  );

  test(
    "Given notes.txt copied in a Mac's Finder, which puts its name and its icon on the clipboard too, "
    'when the pictures are pasted, '
    'then none comes, its name left for the box to paste.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final notes = await write('notes.txt', 'Ships in the harbor'.codeUnits);
      putOnClipboard(
        files: [notes.path],
        text: 'notes.txt',
        image: searchScreen(),
      );

      final pasted = await sources.pasted(at1432);

      expect(pasted, isEmpty);
    },
  );

  test("Given harbor.png copied in a Mac's Finder, which holds words alone, "
      'when the pictures are pasted, '
      'then none comes, its name left for the box to paste.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final harbor = await write('harbor.png', 'No picture'.codeUnits);
    putOnClipboard(files: [harbor.path], text: 'harbor.png');

    final pasted = await sources.pasted(at1432);

    expect(pasted, isEmpty);
  });

  test(
    "Given a picture's link copied on a Mac, whose path the clipboard gives as a file that is nowhere here, "
    'when the pictures are pasted, '
    'then none comes, the link left for the box to paste.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      putOnClipboard(
        files: ['${folder.path}/harbor.png'],
        text: 'https://example.com/harbor.png',
      );

      final pasted = await sources.pasted(at1432);

      expect(pasted, isEmpty);
    },
  );

  test(
    "Given a site's bare link copied on a Mac, whose path the clipboard gives as the disk's root, "
    'when the pictures are pasted, '
    'then none comes, the link left for the box to paste.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      putOnClipboard(files: ['/'], text: 'https://example.com/');

      final pasted = await sources.pasted(at1432);

      expect(pasted, isEmpty);
    },
  );

  test("Given a sheet's cells copied on a Mac, their picture beside them, "
      'when the pictures are pasted, '
      'then none comes, the words left for the box to paste.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    putOnClipboard(text: 'atlas\t4', image: searchScreen());

    final pasted = await sources.pasted(at1432);

    expect(pasted, isEmpty);
  });

  test('Given a screenshot on the clipboard of a Mac, '
      'when the pictures are pasted at 14:32, '
      'then it comes as pasted-1432.png.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final screen = searchScreen();
    putOnClipboard(image: screen);

    final pasted = await sources.pasted(at1432);

    expect(namesOf(pasted), ['pasted-1432.png']);
    expect(bytesOf(pasted), [screen]);
  });

  // Android's plugin never answers what files are on an empty clipboard.
  test('Given an Android phone whose clipboard never answers for its files, '
      'when the pictures are pasted, '
      'then none comes, and the paste goes on.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    putOnClipboard();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('pasteboard'),
          (call) => call.method == 'files'
              ? Completer<Object?>().future
              : Future.value(),
        );

    final pasted = await sources.pasted(at1432);

    expect(pasted, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 5)));

  test('Given a Mac whose picker refuses an app with no entitlement to files, '
      'when harbor.png is picked in it, '
      'then harbor.png comes, by its name.', () async {
    final screen = searchScreen();
    final own = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = own);
    FilePickerPlatform.instance = _UnentitledPicker([
      _PickedFile('harbor.png', screen),
    ]);

    final picked = await sources.picked();

    expect(namesOf(picked), ['harbor.png']);
    expect(bytesOf(picked), [screen]);
  });
}
