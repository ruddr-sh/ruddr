import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/dialog_folders.dart';

import '../support/file_dialog.dart';
import '../support/images.dart' show searchScreen;
import '../support/windows_programs.dart';
import '../support/wsl.dart' show said, timeUp;

// The folder Attach an image opens on (L643): your Pictures the first time,
// then the folder you last took a picture from, on this device, and never
// where the system would have it, Windows' System32.

void main() {
  /// Your home folder in the test, and what Ruddr keeps beside it.
  late Directory you;
  late File kept;

  /// The file as each start of Ruddr has it, which the test's end waits for.
  late List<DialogFoldersFile> starts;

  setUp(() async {
    starts = [];
    you = await Directory.systemTemp.createTemp('dialog-folders.');
    kept = File('${you.path}/state/dialogs.json');
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    for (final file in starts) {
      await file.written;
    }
    await you.delete(recursive: true);
  });

  Future<Directory> folder(String name) =>
      Directory('${you.path}/$name').create(recursive: true);

  /// The folders as a start of Ruddr has them, from what the one before it
  /// kept.
  DialogFolders started() {
    final file = DialogFoldersFile(kept);
    starts.add(file);
    return DialogFolders(file: file, home: you.path);
  }

  /// The clip's pictures on a computer whose Pictures are at [pictures].
  SystemImageSources clip(String pictures, {DialogFolders? folders}) =>
      SystemImageSources(
        folders: folders ?? started(),
        pictures: () => pictures,
      );

  group(
    'Given a Windows PC, its Pictures in OneDrive and none attached yet,',
    () {
      late Directory pictures;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        pictures = await folder('OneDrive/Pictures');
      });

      test('when Attach an image is pressed, '
          'then its dialog opens on those Pictures.', () async {
        final dialog = FakeFileDialog.inPlace(const []);

        await clip(pictures.path).picked();

        expect(dialog.openedOn, [pictures.path]);
      });

      test('when it is closed with nothing picked and pressed again, '
          'then its dialog opens on those Pictures again.', () async {
        final dialog = FakeFileDialog.inPlace(const []);
        final sources = clip(pictures.path);

        await sources.picked();
        await sources.picked();

        expect(dialog.openedOn, [pictures.path, pictures.path]);
      });
    },
  );

  test('Given a Mac whose Pictures folder is nowhere, '
      'when Attach an image is pressed, '
      'then its dialog opens on your home folder.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final dialog = FakeFileDialog.inPlace(const []);

    await clip('${you.path}/Pictures').picked();

    expect(dialog.openedOn, [you.path]);
  });

  test('Given an Android phone, '
      'when Attach an image is pressed, '
      'then its own picker opens where it does.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final pictures = await folder('Pictures');
    final dialog = FakeFileDialog.inPlace(const []);

    await clip(pictures.path).picked();

    expect(dialog.openedOn, [null]);
  });

  group('Given a Linux desktop, a picture attached from harbor/shots,', () {
    late Directory pictures;
    late Directory shots;
    late FakeFileDialog dialog;
    late DialogFolders folders;

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      pictures = await folder('Pictures');
      shots = await folder('harbor/shots');
      dialog = FakeFileDialog.inPlace([
        PickedFile('${shots.path}/berth.png', searchScreen()),
      ]);
      folders = started();
      await clip(pictures.path, folders: folders).picked();
      dialog.openedOn.clear();
    });

    test('when Attach an image is pressed again, '
        'then its dialog opens on harbor/shots.', () async {
      await clip(pictures.path, folders: folders).picked();

      expect(dialog.openedOn, [shots.path]);
    });

    test('when Ruddr starts again and Attach an image is pressed, '
        'then its dialog opens on harbor/shots.', () async {
      await folders.file!.written;

      await clip(pictures.path, folders: started()).picked();

      expect(dialog.openedOn, [shots.path]);
    });

    test('when harbor/shots is deleted and Attach an image pressed, '
        'then its dialog opens on your Pictures.', () async {
      await shots.delete();

      await clip(pictures.path, folders: folders).picked();

      expect(dialog.openedOn, [pictures.path]);
    });

    test(
      'when a dialog of another kind takes a file from tide and each opens again, '
      'then each opens on its own last folder.',
      () async {
        final tide = await folder('tide');
        await folders.took('export', '${tide.path}/log.txt');

        await clip(pictures.path, folders: folders).picked();
        final export = await folders.openOn('export', first: () => null);

        expect(
          (picture: dialog.openedOn.join(), export: export),
          (picture: shots.path, export: tide.path),
        );
      },
    );

    test('when a dialog of another kind first opens, '
        'then it opens on the folder its kind starts on.', () async {
      final downloads = await folder('Downloads');

      final export = await folders.openOn(
        'export',
        first: () => downloads.path,
      );

      expect(export, downloads.path);
    });
  });

  test("Given a file of last folders that can't be read as them, "
      'when Attach an image is pressed, '
      'then its dialog opens on your Pictures.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final pictures = await folder('Pictures');
    await kept.parent.create();
    await kept.writeAsString('{"last": ');
    final dialog = FakeFileDialog.inPlace(const []);

    await clip(pictures.path).picked();

    expect(dialog.openedOn, [pictures.path]);
  });

  group(
    "Given a Linux desktop, and its own program that names your folders,",
    () {
      late WindowsPrograms programs;

      setUp(() async => programs = await WindowsPrograms.scratch());

      test('when it names Imagens as your Pictures, '
          'then Attach an image starts on Imagens.', () async {
        await programs.put('xdg-user-dir', 'echo /home/ana/Imagens');

        final pictures = await picturesHere(
          xdgUserDir: programs.pathOf('xdg-user-dir'),
        );

        expect(pictures, '/home/ana/Imagens');
      });

      test("when it isn't there, "
          'then your Pictures are nowhere.', () async {
        final pictures = await picturesHere(
          xdgUserDir: programs.pathOf('xdg-user-dir'),
        );

        expect(pictures, isNull);
      });

      test('when it never answers, and its 5 s are up, '
          'then your Pictures are nowhere (A683).', () async {
        final pid = File(programs.pathOf('pid'));
        await programs.put(
          'xdg-user-dir',
          'echo \$\$ > "${pid.path}"; exec sleep 600',
        );

        final pictures = await timeUp(
          const Duration(seconds: 5),
          once: () => said(pid),
          run: () => picturesHere(xdgUserDir: programs.pathOf('xdg-user-dir')),
        );

        expect(pictures, isNull);
      });
    },
  );

  test(
    "Given a Linux desktop that doesn't name your Pictures, and a picture attached from harbor/shots, "
    'when Attach an image is pressed again, '
    'then its dialog opens on harbor/shots, with no wait for them (A683).',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final shots = await folder('harbor/shots');
      final folders = started();
      await folders.took('picture', '${shots.path}/berth.png');
      final dialog = FakeFileDialog.inPlace(const []);
      final never = Completer<String?>();

      await SystemImageSources(
        folders: folders,
        pictures: () => never.future,
      ).picked();

      expect(dialog.openedOn, [shots.path]);
    },
  );
}
