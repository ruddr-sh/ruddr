import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/box_draft.dart' show DraftWrite;
import 'window_place.dart' show keptFileHere, writeWhole;

// Which of its own writes of your boxes this device made later (S832;
// chat.md, *Your draft follows you*): a network that goes silent can hold one
// until later ones got there, after a restart too, and no clock tells them
// apart.

/// What this device's file keeps of its count: the id it made for it, and how
/// many times Ruddr started on it since.
typedef CountedStarts = ({String device, int starts});

/// The file this device keeps its count's starts in, beside what waits for the
/// server, in no backup of a phone's: a device that comes back without it is
/// another one, whose count starts over.
class WriteCountFile {
  WriteCountFile(this.file);

  final File file;

  /// `unsent/count.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static WriteCountFile? here() => switch (keptFileHere('unsent/count.json')) {
    final file? => WriteCountFile(file),
    null => null,
  };

  /// What it keeps; null for none, or what can't be read as it.
  Future<CountedStarts?> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      return null;
    }
  }

  Future<void> write(CountedStarts kept) => writeWhole(file, encode(kept));

  static CountedStarts? decode(String kept) {
    try {
      if (jsonDecode(kept) case {
        'device': final String device,
        'starts': final int starts,
      } when device.isNotEmpty && starts >= 0) {
        return (device: device, starts: starts);
      }
    } on FormatException {
      // Not a count.
    }
    return null;
  }

  static String encode(CountedStarts kept) =>
      jsonEncode({'device': kept.device, 'starts': kept.starts});
}

/// This device's own count of its writes of your boxes, one over them all,
/// which only rises: each of a later start is past every one of those before,
/// as the start's number comes first in it, so that its file is written once a
/// start.
class WriteCount {
  WriteCount._(this._device, int start) : _last = start << _ofAStart;

  /// One of this start's alone, where the device keeps none: the next start's
  /// is another device's.
  WriteCount.alone() : this._(_newDevice(), 0);

  /// This device's as Ruddr starts on it, after the starts [before], null for
  /// none yet, which it [keeps] with this one.
  factory WriteCount.after(
    CountedStarts? before,
    Future<void> Function(CountedStarts now) keeps,
  ) {
    final now = (
      device: before?.device ?? _newDevice(),
      starts: (before?.starts ?? 0) + 1,
    );
    final count = WriteCount._(now.device, now.starts);
    count._keeping = keeps(now)
        .then<void>(
          (_) {},
          // The next start would count from here again.
          onError: (Object _) => count._device = _newDevice(),
        )
        .whenComplete(() => count._keeping = null);
    return count;
  }

  /// The bits of a count its start's own writes take: a million.
  static const _ofAStart = 20;

  String _device;
  int _last;

  /// Until this start is in its file, no write of it goes: one that went and a
  /// start that wasn't kept would be counted alike. Null once it is.
  Future<void>? get keeping => _keeping;
  Future<void>? _keeping;

  /// The count of a write made now.
  int next() => ++_last;

  /// The write counted [count], as it goes ([keeping]).
  DraftWrite write(int count) => DraftWrite(_device, count);

  /// The count of [write], one of this device's own, of any start; null for
  /// another's, or none.
  int? of(DraftWrite? write) => write?.device == _device ? write?.count : null;

  static String _newDevice() {
    final random = math.Random.secure();
    return [
      for (var at = 0; at < 4; at++)
        random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
    ].join();
  }
}

/// This device's count of its writes, which `main` starts from its file; in
/// tests, this start's alone, unless one gives it.
final writeCountProvider = Provider<WriteCount>((ref) => WriteCount.alone());
