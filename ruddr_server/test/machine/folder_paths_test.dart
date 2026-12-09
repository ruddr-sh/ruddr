import 'dart:io';

import 'package:ruddr_server/src/machine/folder_paths.dart';
import 'package:test/test.dart';

/// How the server tells that a folder another program names is one of its
/// own (S271; platform.md, macOS: paths normalised the same way on both
/// sides): macOS's `/private` and its disk that tells no case apart, and
/// Linux's folders as written.
void main() {
  group('Given a Mac\'s rule, its disk telling no case apart,', () {
    const paths = FolderPaths(macOS: true, caseBlind: true);

    test(
      'when /private/tmp/Sled is compared with /tmp/sled, '
      'then they are the same folder.',
      () {
        expect(paths.same('/private/tmp/Sled', '/tmp/sled'), isTrue);
      },
    );

    test(
      'when /private/var/folders/ab/T/sled is compared with /var/folders, '
      'then it is inside it.',
      () {
        expect(
          paths.within('/private/var/folders/ab/T/sled', '/var/folders'),
          isTrue,
        );
      },
    );

    test(
      'when /PRIVATE/TMP/Sled, /private/tmp in capitals, is compared with /tmp/sled, '
      'then they are the same folder.',
      () {
        expect(paths.same('/PRIVATE/TMP/Sled', '/tmp/sled'), isTrue);
      },
    );

    test(
      'when /PRIVATE/VAR/folders/ab/T/sled is compared with /var/folders, '
      'then it is inside it.',
      () {
        expect(
          paths.within('/PRIVATE/VAR/folders/ab/T/sled', '/var/folders'),
          isTrue,
        );
      },
    );

    test(
      'when /private/tmpsled, a folder macOS links nowhere, is compared with /tmpsled, '
      'then they are two folders.',
      () {
        expect(paths.same('/private/tmpsled', '/tmpsled'), isFalse);
      },
    );

    test(
      'when /Users/me/Sled/ is compared with /users/me/sled, '
      'then they are the same folder.',
      () {
        expect(paths.same('/Users/me/Sled/', '/users/me/sled'), isTrue);
      },
    );
  });

  test(
    'Given a Mac\'s rule, its disk telling case apart, '
    'when /private/tmp/Sled is compared with /tmp/sled, '
    'then they are two folders.',
    () {
      const paths = FolderPaths(macOS: true);

      expect(paths.same('/private/tmp/Sled', '/tmp/sled'), isFalse);
    },
  );

  group('Given Linux\'s rule,', () {
    const paths = FolderPaths.exact;

    test(
      'when /private/tmp/sled is compared with /tmp/sled, '
      'then they are two folders.',
      () {
        expect(paths.same('/private/tmp/sled', '/tmp/sled'), isFalse);
      },
    );

    test(
      'when /home/me/Sled is compared with /home/me/sled, '
      'then they are two folders.',
      () {
        expect(paths.same('/home/me/Sled', '/home/me/sled'), isFalse);
      },
    );

    test(
      'when /home/me/sled/ is compared with /home/me/sled, '
      'then they are the same folder.',
      () {
        expect(paths.same('/home/me/sled/', '/home/me/sled'), isTrue);
      },
    );

    test(
      'when /home/me/sled-2 is compared with /home/me/sled, '
      'then it is not inside it.',
      () {
        expect(paths.within('/home/me/sled-2', '/home/me/sled'), isFalse);
      },
    );
  });

  test(
    'Given a scratch folder on this Linux machine\'s own disk, '
    'when its disk is asked whether it tells case apart, '
    'then it does.',
    () async {
      final folder = await Directory.systemTemp.createTemp('Paths.');
      addTearDown(() => folder.delete(recursive: true));

      final blind = FolderPaths.caseBlindAt(folder.path);

      expect(blind, isFalse);
    },
    testOn: 'linux',
  );

  test(
    'Given a scratch folder on a Mac\'s own disk, '
    'when its disk is asked whether it tells case apart, '
    'then it doesn\'t.',
    () async {
      final folder = await Directory.systemTemp.createTemp('Paths.');
      addTearDown(() => folder.delete(recursive: true));

      final blind = FolderPaths.caseBlindAt(folder.path);

      expect(blind, isTrue);
    },
    testOn: 'mac-os',
  );

  test(
    'Given Windows\' drive C: as WSL mounts it, '
    'when its disk is asked whether it tells case apart, at its Windows folder, '
    'then it doesn\'t.',
    () {
      expect(FolderPaths.caseBlindAt('/mnt/c/Windows'), isTrue);
    },
    tags: 'here',
    skip: Directory('/mnt/c/Windows').existsSync()
        ? false
        : 'no Windows drive here',
  );

  test(
    'Given a folder that isn\'t there, '
    'when its disk is asked whether it tells case apart, '
    'then it can\'t tell, and reads as telling it apart.',
    () {
      expect(FolderPaths.caseBlindAt('/no/such/Folder'), isFalse);
    },
  );
}
