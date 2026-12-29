import 'dart:async';

import 'package:ruddr_server/src/machine/disk_writes.dart';
import 'package:test/test.dart' show addTearDown;

import '../../support/scratch_files.dart' show newScratch;

/// The server's disk as its file writers tell it ([DiskWrites.heard]), until
/// the test ends: what it gives is complete once the disk is tried, as it is
/// only for a write that failed (mechanics only).
Future<Completer<void>> diskTried() async {
  final tried = Completer<void>();
  final disk = DiskWrites.here = DiskWrites(folder: await newScratch('disk'))
    ..tries.add(() async {
      if (!tried.isCompleted) tried.complete();
    });
  addTearDown(() async {
    DiskWrites.here = null;
    await disk.close();
  });
  return tried;
}
