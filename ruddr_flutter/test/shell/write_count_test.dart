import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/shell/kept_at_start.dart';
import 'package:ruddr_flutter/src/shell/write_count.dart';

// This device's own count of what it writes in your boxes (S832): each write
// is past every one before it, over each start of Ruddr's, and a device whose
// count can't be kept is another one at its next start.

/// The next write of [count], as it goes to the server.
Future<DraftWrite> _writes(WriteCount count) async {
  final next = count.next();
  await count.keeping;
  return count.write(next);
}

void main() {
  late File file;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('write-count.');
    addTearDown(() => folder.deleteSync(recursive: true));
    file = File('${folder.path}/unsent/count.json');
  });

  /// Ruddr starts on the device, its count in [file].
  Future<WriteCount> starts() async =>
      WriteCount.after(await WriteCountFile(file).read(), (now) {
        return WriteCountFile(file).write(now);
      });

  test('Given a device that wrote twice, '
      'when Ruddr starts again on it, '
      'then its next write is that device\'s, past both.', () async {
    final before = await starts();
    final first = await _writes(before);
    final second = await _writes(before);

    final next = await _writes(await starts());

    expect(
      (
        devices: {first.device, second.device, next.device}.length,
        rises: first.count < second.count && second.count < next.count,
      ),
      (devices: 1, rises: true),
    );
  });

  test('Given a device whose count\'s file went, '
      'when Ruddr starts again on it, '
      'then its writes are another device\'s.', () async {
    final before = await _writes(await starts());
    file.deleteSync();

    final next = await _writes(await starts());

    expect(next.device, isNot(before.device));
  });

  test(
    'Given a device that kept its count, and a disk that takes no more, '
    'when Ruddr starts again on it, '
    'then its writes are another device\'s, as the next start would count alike.',
    () async {
      final before = await _writes(await starts());

      final next = await _writes(
        WriteCount.after(
          await WriteCountFile(file).read(),
          (_) async => throw const FileSystemException('No space left'),
        ),
      );

      expect(next.device, isNot(before.device));
    },
  );

  test(
    'Given a phone whose Ruddr starts its app twice in one launch, as a pairing does, '
    'when the first writes, and then the second, '
    'then the second\'s write is that device\'s, past the first\'s.',
    () async {
      final kept = KeptAtStart(counts: WriteCountFile(file));
      final first = ProviderContainer(overrides: await kept.read());
      addTearDown(first.dispose);
      final second = ProviderContainer(overrides: await kept.read());
      addTearDown(second.dispose);

      final before = await _writes(first.read(writeCountProvider));
      final next = await _writes(second.read(writeCountProvider));

      expect(
        (next.device == before.device, next.count > before.count),
        (true, true),
      );
    },
  );
}
