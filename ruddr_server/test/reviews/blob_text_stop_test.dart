import 'dart:io';

import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver, endReads;
import 'package:ruddr_server/src/reviews/blob_text.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/cut_reads.dart';
import '../support/scratch_files.dart';

/// A review's long file, as the server stops (S983): its lines are found in an
/// isolate of its own, which ends where it stands. In a file of its own, as the
/// stop is for good.
void main() {
  test(
    'Given a file of 64 GB, whose lines are being found, '
    'when the server stops, '
    'then that read ends where it stands.',
    () async {
      final file = File('${await newScratch('long-file')}/tides.txt');
      // Its bytes take no room on the disk.
      final made = await file.open(mode: FileMode.write);
      await made.truncate(64 << 30);
      await made.close();
      final read = BlobText.on(file).then<Object>(
        (text) => text,
        onError: (Object error) => error,
      );
      await until(() => _isOpen(file.path), what: 'the file to be read');

      endsReadsHere(endReads);
      final ended = await untilDone(read, 'the read\'s end');

      expect(ended, isA<ReadsOver>());
    },
  );
}

/// Whether this process holds the file at [path] open more than once: the one
/// that reads its text later, and the one that goes through it now.
bool _isOpen(String path) =>
    Directory(
      '/proc/self/fd',
    ).listSync(followLinks: false).whereType<Link>().where((link) {
      try {
        return link.targetSync() == path;
      } on FileSystemException {
        return false;
      }
    }).length >
    1;
