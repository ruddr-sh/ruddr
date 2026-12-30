import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/cut_reads.dart';
import '../support/file_watchers.dart';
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

  test(
    'Given a transcript of one line that a tail follows, '
    'when a second line is written once the server is asked to end, and the tail is asked to catch up, '
    'then it hands on the first alone (S983).',
    () async {
      final path = '${(await scratchFolder()).path}/s-1.jsonl';
      await writeLines(path, ['{"a":1}']);
      final tail = FileTail(path, from: 0);
      final lines = collect(tail);
      await tail.caughtUp();

      await withReadsCut(() async {
        await appendLines(path, ['{"b":2}']);
        await tail.caughtUp();
      });

      expect(asPairs(lines), [(0, '{"a":1}')]);
    },
  );

  group('Given a transcript that does not exist yet,', () {
    late String path;

    setUp(() async {
      path = '${(await scratchFolder()).path}/s-1.jsonl';
    });

    test(
      'when a tail follows it and the file appears with two lines once the tail found it missing, '
      'then the tail hands on both, from the file\'s start.',
      () async {
        final file = _LookedFor(path, firstLook: Future.value());
        final lines = collect(
          file.tail(existsPoll: const Duration(milliseconds: 20)),
        );
        await file.firstFound;
        await writeLines(path, ['{"a":1}', '{"b":2}']);
        await until(() => lines.length == 2);

        expect(asPairs(lines), [(0, '{"a":1}'), (8, '{"b":2}')]);
      },
    );

    test(
      'when a tail follows it and the file appears with two lines before the tail first looks for it, '
      'then the tail hands on both, from the file\'s start.',
      () async {
        final look = Completer<void>();
        final file = _LookedFor(path, firstLook: look.future);
        final lines = collect(
          file.tail(existsPoll: const Duration(milliseconds: 20)),
        );
        await writeLines(path, ['{"a":1}', '{"b":2}']);
        look.complete();
        await until(() => lines.length == 2);

        expect(asPairs(lines), [(0, '{"a":1}'), (8, '{"b":2}')]);
      },
    );

    test(
      'when the file appears with two lines after the tail\'s first look, and the tail is asked to catch up, '
      'then it has handed on both once it has.',
      () async {
        final file = _LookedFor(path, firstLook: Future.value());
        final tail = file.tail(existsPoll: const Duration(milliseconds: 20));
        final lines = collect(tail);
        await file.firstFound;

        await writeLines(path, ['{"a":1}', '{"b":2}']);
        await tail.caughtUp();

        expect(asPairs(lines), [(0, '{"a":1}'), (8, '{"b":2}')]);
      },
    );

    test(
      'when a tail follows it and is asked to catch up, '
      'then it has, with no line, the file not there still.',
      () async {
        final tail = FileTail(path);
        final lines = collect(tail);

        await tail.caughtUp();

        expect((lines.length, File(path).existsSync()), (0, false));
      },
    );
  });

  group('Given a transcript of two lines, written already,', () {
    late String path;

    setUp(() async {
      path = '${(await scratchFolder()).path}/s-1.jsonl';
      await writeLines(path, ['{"a":1}', '{"b":2}']);
    });

    test(
      'when a tail follows it from its start and is asked to catch up at once, '
      'then it has handed on both once it has.',
      () async {
        final tail = FileTail(path, from: 0);
        final lines = collect(tail);

        await tail.caughtUp();

        expect(asPairs(lines), [(0, '{"a":1}'), (8, '{"b":2}')]);
      },
    );

    test(
      'when a tail is asked to catch up before its first look, and closes, '
      'then what waited for it goes on.',
      () async {
        final look = Completer<void>();
        addTearDown(look.complete);
        final tail = _LookedFor(
          path,
          firstLook: look.future,
        ).tail(existsPoll: const Duration(milliseconds: 20));
        collect(tail);
        final caughtUp = tail.caughtUp();

        await tail.close();

        await expectLater(caughtUp, completes);
      },
    );

    test(
      'when a tail is asked to catch up before its first look, and the file goes, '
      'then what waited for it goes on.',
      () async {
        final look = Completer<void>();
        final tail = _LookedFor(
          path,
          firstLook: look.future,
        ).tail(existsPoll: const Duration(milliseconds: 20));
        collect(tail);
        final caughtUp = tail.caughtUp();

        await File(path).delete();
        look.complete();

        await expectLater(caughtUp, completes);
      },
    );
  });

  group(
    'Given no file watcher left on the machine, and a transcript of one line, a tail that reads it every 20 ms following it from its start,',
    () {
      late String path;
      late List<String> log;
      late List<TailLine> lines;

      setUpAll(() async {
        FileWatchers.allTaken();
        path = '${(await scratchFolder()).path}/s-1.jsonl';
        await writeLines(path, ['{"a":1}']);
        log = [];
        lines = collect(
          FileTail(
            path,
            from: 0,
            safetyPoll: const Duration(milliseconds: 20),
            log: log.add,
          ),
        );
        await until(() => lines.length == 1, what: 'its first line');
      });

      group('when a second line is written,', () {
        setUpAll(() async {
          await appendLines(path, ['{"b":2}']);
          await until(() => lines.length == 2, what: 'its second line');
        });

        test('then the tail hands it on.', () {
          expect(asPairs(lines), [(0, '{"a":1}'), (8, '{"b":2}')]);
        });

        test('then the tail said once that it can\'t watch it.', () {
          expect(log, [contains(FileWatchers.noneLeft)]);
        });
      });
    },
  );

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
    });

    test(
      'when a line is appended in three writes, '
      'then it comes once, whole.',
      () async {
        var written = 0;
        for (final part in ['{"long":', '"line"', '}\n']) {
          await File(path).writeAsString(part, mode: FileMode.append);
          written += part.length;
          // Read before the next write.
          await until(() => tail.offset == written);
        }
        await until(() => lines.isNotEmpty);
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(asPairs(lines), [(0, '{"long":"line"}')]);
      },
    );
  });

  group('Given a tail that keeps lines of at most 64 bytes,', () {
    late String path;
    late FileTail tail;
    late List<TailLine> lines;

    setUp(() async {
      path = '${(await scratchFolder()).path}/s-1.jsonl';
      await File(path).writeAsString('');
      tail = FileTail(path, maxLine: 64);
      lines = collect(tail);
    });

    test(
      'when a 200-byte line and a short one are appended, '
      'then the long line comes without its text, at its offset followed by the short one.',
      () async {
        final long = '{"x":"${'x' * 192}"}';
        await File(
          path,
        ).writeAsString(long.substring(0, 100), mode: FileMode.append);
        // Read before the rest is written.
        await until(() => tail.offset == 100);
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

/// The transcript at [path] as a tail looks for it, to set which comes
/// first, the tail's look or the file (mechanics only): its first look
/// waits for [firstLook], and [firstFound] tells what it found. The rest
/// goes to the file.
final class _LookedFor implements File {
  _LookedFor(this.path, {required this.firstLook});

  @override
  final String path;

  final Future<void> firstLook;
  final _found = Completer<bool>();
  final _outside = Zone.current;
  late final File _file = _outside.run(() => File(path));
  var _looked = false;

  /// Whether the file was there at the tail's first look, once it looked.
  Future<bool> get firstFound => _found.future;

  /// A tail of [path] whose every [File] of it is this one.
  FileTail tail({required Duration existsPoll}) => IOOverrides.runZoned(
    () => FileTail(path, existsPoll: existsPoll),
    createFile: (other) =>
        other == path ? this : _outside.run(() => File(other)),
  );

  @override
  Future<bool> exists() async {
    if (!_looked) {
      _looked = true;
      await firstLook;
    }
    final there = await _file.exists();
    if (!_found.isCompleted) _found.complete(there);
    return there;
  }

  @override
  bool existsSync() => _file.existsSync();

  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) => _file.watch(events: events, recursive: recursive);

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      _file.open(mode: mode);

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'A tail asked its file for ${invocation.memberName}',
  );
}
