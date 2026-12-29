import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/pictures.dart' show largestPicture;
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/system_drops.dart';

import '../support/app.dart';
import '../support/images.dart' show searchScreen;
import '../support/system_drops.dart';

// What a drop writes on your computer, as a picture dragged from a browser,
// goes once Ruddr read it, and what's left a week later (L681). A file of your
// own that you drag stays.

/// A system whose temporary folder is [folder].
final class _Temporary extends IOOverrides {
  _Temporary(this.folder);

  final Directory folder;

  @override
  Directory getSystemTempDirectory() => folder;
}

/// What's under [folder], files and folders, by its path from there.
List<String> leftIn(Directory folder) => [
  for (final each in folder.listSync(recursive: true))
    each.path.substring(folder.path.length + 1),
]..sort();

void main() {
  late Directory temporary;

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('drops-left.');
    IOOverrides.global = _Temporary(temporary);
  });

  tearDown(() async {
    IOOverrides.global = null;
    await temporary.delete(recursive: true);
  });

  /// Writes [bytes] at [path] under the temporary folder.
  Future<String> written(String path, List<int> bytes) async {
    final file = File('${temporary.path}/$path');
    await file.parent.create(recursive: true);
    return (await file.writeAsBytes(bytes)).path;
  }

  /// What [path] is read as, as it's dropped.
  Future<YourImage?> dropped(String path) =>
      const SystemImageSources().dropped(path);

  group('Given Windows,', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.windows);

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('when harbor.png, which its drop wrote in ruddr-drops, is read, '
        'then it comes, and neither it nor its folder is left.', () async {
      final path = await written('ruddr-drops/71/harbor.png', searchScreen());

      final read = await dropped(path);

      expect(
        (name: read?.name, left: leftIn(temporary).join(', ')),
        (name: 'harbor.png', left: 'ruddr-drops'),
      );
    });

    test('when harbor.png of a folder of yours is read, '
        'then it stays.', () async {
      final path = await written('pictures/harbor.png', searchScreen());

      final read = await dropped(path);

      expect(
        (name: read?.name, there: File(path).existsSync()),
        (name: 'harbor.png', there: true),
      );
    });

    test(
      "when harbor.png of a folder of yours, named ruddr-drops elsewhere, is read, "
      'then it stays.',
      () async {
        final path = await written(
          'pictures/ruddr-drops/71/harbor.png',
          searchScreen(),
        );

        await dropped(path);

        expect(File(path).existsSync(), isTrue);
      },
    );

    test('when harbor.gif, which its drop wrote, is read, over 20 MB, '
        "then it says so, and isn't left.", () async {
      final path = await written(
        'ruddr-drops/71/harbor.gif',
        Uint8List(largestPicture + 1)..setAll(0, 'GIF89a'.codeUnits),
      );

      final said = await dropped(path).then<Object?>(
        (_) => null,
        onError: (Object why) => why is FormatException ? why.message : why,
      );

      expect(
        (said: said, left: leftIn(temporary).join(', ')),
        (said: 'harbor.gif is over 20 MB', left: 'ruddr-drops'),
      );
    });

    test(
      'when plan.pdf, which its drop wrote, is read, '
      'then it is no picture, and stays for the words that hold its path.',
      () async {
        final path = await written('ruddr-drops/71/plan.pdf', [37, 80, 68, 70]);

        final read = await dropped(path);

        expect(
          (read: read, there: File(path).existsSync()),
          (read: null, there: true),
        );
      },
    );

    test('when two pictures of one drop are read, '
        'then both come, and nothing is left of it.', () async {
      final first = await written('ruddr-drops/71/harbor.png', searchScreen());
      final second = await written(
        'ruddr-drops/71/tide.png',
        searchScreen(dark: true),
      );

      final read = [await dropped(first), await dropped(second)];

      expect(
        (
          names: [for (final each in read) each?.name].join(', '),
          left: leftIn(temporary).join(', '),
        ),
        (names: 'harbor.png, tide.png', left: 'ruddr-drops'),
      );
    });

    test('when two drops are read at once, '
        'then both pictures come, and nothing is left of either.', () async {
      final first = await written('ruddr-drops/71/harbor.png', searchScreen());
      final second = await written('ruddr-drops/72/harbor.png', searchScreen());

      final read = await Future.wait([dropped(first), dropped(second)]);

      expect(
        (
          names: [for (final each in read) each?.name].join(', '),
          left: leftIn(temporary).join(', '),
        ),
        (names: 'harbor.png, harbor.png', left: 'ruddr-drops'),
      );
    });

    test(
      'when the app starts 8 days after a drop left plan.pdf, '
      'then nothing is left of it, and a file of yours beside it stays.',
      () async {
        await written('ruddr-drops/71/plan.pdf', [37, 80, 68, 70]);
        await written('pictures/plan.pdf', [37, 80, 68, 70]);

        await clearOldDrops(DateTime.now().add(const Duration(days: 8)));

        expect(leftIn(temporary), [
          'pictures',
          'pictures/plan.pdf',
          'ruddr-drops',
        ]);
      },
    );

    test('when the app starts a day after a drop left plan.pdf, '
        'then it stays, as a draft may still hold its path.', () async {
      final path = await written('ruddr-drops/71/plan.pdf', [37, 80, 68, 70]);

      await clearOldDrops(DateTime.now().add(const Duration(days: 1)));

      expect(File(path).existsSync(), isTrue);
    });

    test('when the app starts and no drop has written anything, '
        'then nothing fails and nothing is made.', () async {
      await clearOldDrops(DateTime.now());

      expect(leftIn(temporary), isEmpty);
    });
  });

  group('Given Linux,', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.linux);

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('when harbor.png, which its drop wrote in ruddr-drop-Ab12Cd, is read, '
        'then it comes, and nothing is left.', () async {
      final path = await written(
        'ruddr-drop-Ab12Cd/harbor.png',
        searchScreen(),
      );

      final read = await dropped(path);

      expect(
        (name: read?.name, left: leftIn(temporary).join(', ')),
        (name: 'harbor.png', left: ''),
      );
    });

    test('when harbor.png of another folder in /tmp is read, '
        'then it stays.', () async {
      final path = await written('ruddr-pages/harbor.png', searchScreen());

      await dropped(path);

      expect(File(path).existsSync(), isTrue);
    });

    test(
      'when the app starts 8 days after a drop left plan.pdf, '
      "then nothing is left of it, and another program's folder stays.",
      () async {
        await written('ruddr-drop-Ab12Cd/plan.pdf', [37, 80, 68, 70]);
        await written('harbor-build/plan.pdf', [37, 80, 68, 70]);

        await clearOldDrops(DateTime.now().add(const Duration(days: 8)));

        expect(leftIn(temporary), ['harbor-build', 'harbor-build/plan.pdf']);
      },
    );
  });

  testWidgets(
    'Given Windows, and harbor.png, which its drop wrote in ruddr-drops, '
    'when it is dropped on the list of chats, which takes nothing, '
    'then nothing is left of it.',
    (tester) async {
      final drops = GivenDrops();
      final path = (await tester.runAsync(
        () => written('ruddr-drops/71/harbor.png', searchScreen()),
      ))!;
      await pumpApp(tester, overrides: [drops.given]);

      await drops.dropAt(tester, const Offset(100, 400), [path]);
      // The disk answers in the machine's time, not the test's: each look at
      // the drop's folder lets what it answered meanwhile come, and a pump
      // lets the app go on from there.
      while ((await tester.runAsync(File(path).parent.exists))!) {
        await tester.pump();
      }

      expect(leftIn(temporary), ['ruddr-drops']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
