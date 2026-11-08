import 'dart:async';
import 'dart:io';

import 'package:command_server/src/transcripts/file_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

void main() {
  /// Follows [tail], collecting its lines; cancelled after the test.
  List<TailLine> collect(FileTail tail) {
    final lines = <TailLine>[];
    final subscription = tail.lines.listen(lines.addAll);
    addTearDown(() async {
      await subscription.cancel();
      await tail.close();
    });
    return lines;
  }

  List<(int, String?)> asPairs(List<TailLine> lines) => [
    for (final line in lines) (line.offset, line.text),
  ];

  group('Given a transcript that does not exist yet,', () {
    late String path;

    setUp(() async {
      path = '${(await scratchFolder()).path}/s-1.jsonl';
    });

    test(
      'when a tail follows it and the file appears with two lines, '
      'then the tail hands on both, from the file\'s start.',
      () async {
        final lines = collect(
          FileTail(path, existsPoll: const Duration(milliseconds: 20)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await writeLines(path, ['{"a":1}', '{"b":2}']);
        await until(() => lines.length == 2);

        expect(asPairs(lines), [(0, '{"a":1}'), (8, '{"b":2}')]);
      },
    );
  });

  group('Given a transcript with two whole lines and a partial third,', () {
    late String path;

    setUp(() async {
      path = '${(await scratchFolder()).path}/s-1.jsonl';
      await File(path).writeAsString('{"a":1}\n{"b":2}\n{"c":');
    });

    test(
      'when a tail starts with no offset and the third line is completed, '
      'then it hands on only the third line, whole, where it began.',
      () async {
        final tail = FileTail(path);
        final lines = collect(tail);
        await until(() => tail.offset > 0);
        await File(path).writeAsString('3}\n', mode: FileMode.append);
        await until(() => lines.isNotEmpty);

        expect(asPairs(lines), [(16, '{"c":3}')]);
      },
    );
  });

  group('Given a tail following a transcript,', () {
    late String path;
    late FileTail tail;
    late List<TailLine> lines;

    setUp(() async {
      path = '${(await scratchFolder()).path}/s-1.jsonl';
      await File(path).writeAsString('');
      tail = FileTail(path);
      lines = collect(tail);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    test(
      'when a line is appended in three writes, '
      'then it comes once, whole.',
      () async {
        for (final part in ['{"long":', '"line"', '}\n']) {
          await File(path).writeAsString(part, mode: FileMode.append);
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
        await until(() => lines.isNotEmpty);
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(asPairs(lines), [(0, '{"long":"line"}')]);
      },
    );
  });

  group('Given a tail that keeps lines of at most 64 bytes,', () {
    late String path;
    late List<TailLine> lines;

    setUp(() async {
      path = '${(await scratchFolder()).path}/s-1.jsonl';
      await File(path).writeAsString('');
      lines = collect(FileTail(path, maxLine: 64));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    test(
      'when a 200-byte line and a short one are appended, '
      'then the long line comes without its text, at its offset followed by the short one.',
      () async {
        final long = '{"x":"${'x' * 192}"}';
        await File(
          path,
        ).writeAsString(long.substring(0, 100), mode: FileMode.append);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await File(path).writeAsString(
          '${long.substring(100)}\n{"y":1}\n',
          mode: FileMode.append,
        );
        await until(() => lines.length == 2);

        expect(asPairs(lines), [(0, null), (long.length + 1, '{"y":1}')]);
      },
    );
  });
}
