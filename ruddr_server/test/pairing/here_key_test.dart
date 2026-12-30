import 'dart:io';

import 'package:ruddr_client/local_server.dart' show hereKeyIn;
import 'package:ruddr_server/src/pairing/here_key.dart';
import 'package:ruddr_server/src/whole_file.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;

/// The key of the account Ruddr runs in, as the server writes it at each start
/// (S956); what it opens is here_key_server_test's.
void main() {
  test(
    'Given a data folder with the key of the start before, '
    'when the server starts again, '
    'then the folder holds another key.',
    () async {
      final folder = (await scratchFolder()).path;
      await HereKey.make(folder, log: (_) {});
      final before = hereKeyIn(folder);

      await HereKey.make(folder, log: (_) {});

      expect(
        [before, hereKeyIn(folder)],
        [isNotNull, allOf(isNotNull, isNot(before))],
      );
    },
  );

  test(
    'Given a data folder that can\'t be closed to other accounts, '
    'when the server starts, '
    'then the key is there all the same, and its log says that they can read it.',
    () async {
      final folder = (await scratchFolder()).path;
      final said = <String>[];

      await HereKey.make(
        folder,
        log: said.add,
        writes: (path, text, {yoursAlone = false}) => yoursAlone
            ? throw FileSystemException('Operation not permitted', folder)
            : writeFileWhole(path, text),
      );

      expect(
        [hereKeyIn(folder), said.join('\n')],
        [
          isNotNull,
          'other accounts of this computer can read the key its apps pair by, '
              'in $folder: Operation not permitted',
        ],
      );
    },
  );

  test(
    'Given a data folder that takes no more files, '
    'when the server starts, '
    'then it goes on, and its log says that no app here pairs now.',
    () async {
      final folder = (await scratchFolder()).path;
      await Directory('$folder/here.key.part').create();
      final said = <String>[];

      await HereKey.make(folder, log: said.add);

      expect(said.single, endsWith('none of them pairs now'));
    },
  );
}
