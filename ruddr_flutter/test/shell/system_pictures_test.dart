import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';

import '../support/file_dialog.dart';
import '../support/images.dart' show putOnClipboard, searchScreen;

// Where a box's pictures come from (shell.md, *The composer*), read from the
// system's own clipboard and file picker (A538): a picture's file you copied
// goes in as the picture, though a Mac puts its name on the clipboard too,
// and a Mac's picker opens for an app with no sandbox.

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

      final pasted = (await sources.pasted(at1432)).images;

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

    final pasted = (await sources.pasted(at1432)).images;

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

      final pasted = (await sources.pasted(at1432)).images;

      expect(namesOf(pasted), ['harbor.png']);
      expect(bytesOf(pasted), [screen]);
    },
  );

  test(
    "Given harbor.png and tide.png copied in the Explorer of Windows, harbor.png one that doesn't open, "
    'when the pictures are pasted, '
    "then tide.png comes, and harbor.png is refused by its name, as one that can't be read.",
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final harbor = await write('harbor.png', searchScreen());
      final tide = await write('tide.png', searchScreen(dark: true));
      await Process.run('chmod', ['000', harbor.path]);
      putOnClipboard(files: [harbor.path, tide.path]);

      final came = await sources.pasted(at1432);

      expect(
        [...namesOf(came.images), for (final why in came.refused) why.message],
        ['tide.png', "harbor.png can't be read"],
      );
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

      final pasted = (await sources.pasted(at1432)).images;

      expect(pasted, isEmpty);
    },
  );

  test("Given harbor.png copied in a Mac's Finder, which holds words alone, "
      'when the pictures are pasted, '
      'then none comes, its name left for the box to paste.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final harbor = await write('harbor.png', 'No picture'.codeUnits);
    putOnClipboard(files: [harbor.path], text: 'harbor.png');

    final pasted = (await sources.pasted(at1432)).images;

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

      final pasted = (await sources.pasted(at1432)).images;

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

      final pasted = (await sources.pasted(at1432)).images;

      expect(pasted, isEmpty);
    },
  );

  test("Given a sheet's cells copied on a Mac, their picture beside them, "
      'when the pictures are pasted, '
      'then none comes, the words left for the box to paste.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    putOnClipboard(text: 'atlas\t4', image: searchScreen());

    final pasted = (await sources.pasted(at1432)).images;

    expect(pasted, isEmpty);
  });

  test('Given a screenshot on the clipboard of a Mac, '
      'when the pictures are pasted at 14:32, '
      'then it comes as pasted-1432.png.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final screen = searchScreen();
    putOnClipboard(image: screen);

    final pasted = (await sources.pasted(at1432)).images;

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

    final pasted = (await sources.pasted(at1432)).images;

    expect(pasted, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 5)));

  test("Given a screenshot its own Copy put on an Android phone's clipboard, "
      'when a box asks whether it holds a picture, '
      'then it does, and nothing of it is read.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final reads = putOnClipboard(image: searchScreen());

    final holds = await sources.holdsPicture();

    expect(holds, isTrue);
    expect(reads, isEmpty);
  });

  test("Given words alone on an iPhone's clipboard, "
      'when a box asks whether it holds a picture, '
      "then it doesn't, and nothing of it is read.", () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final reads = putOnClipboard(text: 'Ships in the harbor');

    final holds = await sources.holdsPicture();

    expect(holds, isFalse);
    expect(reads, isEmpty);
  });

  test('Given harbor.png copied in the Explorer of Windows, '
      'when a box asks whether the clipboard holds a picture, '
      'then it may, and nothing of it is read.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final harbor = await write('harbor.png', searchScreen());
    final reads = putOnClipboard(files: [harbor.path]);

    final holds = await sources.holdsPicture();

    expect(holds, isTrue);
    expect(reads, isEmpty);
  });

  test(
    'Given notes.txt copied in the Explorer of Windows, '
    'when a box asks whether the clipboard holds a picture, '
    'then it may, as its kind names no file, and nothing of it is read.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final notes = await write('notes.txt', 'Ships in the harbor'.codeUnits);
      final reads = putOnClipboard(files: [notes.path]);

      final holds = await sources.holdsPicture();

      expect(holds, isTrue);
      expect(reads, isEmpty);
    },
  );

  test('Given harbor.png copied on Linux as its path alone, '
      'when a box asks whether the clipboard holds a picture, '
      'then it may, and nothing of it is read.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final harbor = await write('harbor.png', searchScreen());
    final reads = putOnClipboard(files: [harbor.path]);

    final holds = await sources.holdsPicture();

    expect(holds, isTrue);
    expect(reads, isEmpty);
  });

  test('Given a Mac whose picker refuses an app with no entitlement to files, '
      'when harbor.png is picked in it, '
      'then harbor.png comes, by its name.', () async {
    final screen = searchScreen();
    FakeFileDialog.inPlace([PickedFile('${folder.path}/harbor.png', screen)]);

    final picked = (await sources.picked()).images;

    expect(namesOf(picked), ['harbor.png']);
    expect(bytesOf(picked), [screen]);
  });
}
