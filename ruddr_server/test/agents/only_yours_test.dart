import 'dart:io';

import 'package:ruddr_server/src/agents/credential_files.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// A path's mode as `chmod` writes it, in octal.
String modeOf(String path) =>
    (FileStat.statSync(path).mode & 0x1ff).toRadixString(8);

/// errno's ENOENT, no such file or folder: 2 on Linux and macOS alike.
const enoent = 2;

void main() {
  group('Given a file at 644 in a folder at 755, both readable by all,', () {
    late String folder;
    late String file;

    setUpAll(() async {
      folder = await newScratch('only-yours');
      await writeFiles(folder, {'token': 'not a real token'});
      file = '$folder/token';
      await Process.run('chmod', ['644', file]);
      await Process.run('chmod', ['755', folder]);
    });

    group(
      'when the file is made yours alone at 600, and the folder at 700,',
      () {
        late String fileMode;
        late String folderMode;

        setUpAll(() async {
          await onlyYours('600', file);
          await onlyYours('700', folder);
          fileMode = modeOf(file);
          folderMode = modeOf(folder);
        });

        test('then the file reads back 600.', () {
          expect(fileMode, '600');
        });

        test('then the folder reads back 700.', () {
          expect(folderMode, '700');
        });
      },
    );
  });

  group('Given a path where nothing is,', () {
    late String missing;

    setUpAll(() async {
      missing = '${await newScratch('only-yours')}/gone';
    });

    group('when it is made yours alone at 600,', () {
      late Object? failure;

      setUpAll(() async {
        try {
          await onlyYours('600', missing);
          failure = null;
        } on Object catch (error) {
          failure = error;
        }
      });

      test('then it fails with a FileSystemException naming that path.', () {
        expect(
          failure,
          isA<FileSystemException>().having(
            (error) => error.path,
            'path',
            missing,
          ),
        );
      });

      test('then the failure carries errno\'s ENOENT.', () {
        expect(
          (failure as FileSystemException?)?.osError?.errorCode,
          enoent,
        );
      });
    });
  });
}
