import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_server/src/reads_aside.dart';
import 'package:test/test.dart';

import 'projects/support/folders.dart';

/// What you wait for is read aside, off the server's one loop (S808): each
/// read has its own answer, whatever becomes of the others.
void main() {
  late ReadsAside aside;
  late List<String> logged;

  setUp(() {
    logged = [];
    aside = ReadsAside(log: logged.add);
    addTearDown(aside.close);
  });

  group('Given plan.txt, which holds "High water at dawn.",', () {
    late String plan;

    setUp(() async {
      plan = '${await scratchFolder('aside')}/plan.txt';
      await File(plan).writeAsString('High water at dawn.');
    });

    test(
      'when it\'s read aside, '
      'then what it holds comes back, read by another isolate than the server\'s.',
      () async {
        final (words, reader) = await aside.run(_wordsAndReaderOf(plan));

        expect((words, reader), ('High water at dawn.', 'reads aside'));
      },
    );

    test(
      'when it\'s asked for beside a file that isn\'t there, '
      'then it comes back, and the other says it isn\'t there.',
      () async {
        final [read, missing] = await Future.wait([
          aside.run<Object>(_wordsOf(plan)),
          aside
              .run<Object>(_wordsOf('$plan.gone'))
              .then<Object>((read) => read, onError: (Object error) => error),
        ]);

        expect(
          [read, missing],
          ['High water at dawn.', isA<PathNotFoundException>()],
        );
      },
    );

    test(
      'when a read that holds an open port, which can\'t go to another isolate, is asked for beside it, '
      'then that one is refused, and plan.txt comes back.',
      () async {
        final port = ReceivePort();
        addTearDown(port.close);
        final [refused, read] = await Future.wait([
          aside
              .run<Object>(() => port.hashCode)
              .then<Object>((read) => read, onError: (Object error) => error),
          aside.run<Object>(_wordsOf(plan)),
        ]);

        expect([refused, read], [isArgumentError, 'High water at dawn.']);
      },
    );

    test(
      'when a read ends what reads it, and plan.txt is asked for after it, '
      'then plan.txt comes back.',
      () async {
        await aside.run<void>(Isolate.exit).then((_) {}, onError: (_) {});

        final words = await aside.run(_wordsOf(plan));

        expect(words, 'High water at dawn.');
      },
    );

    test(
      'when it\'s asked for while a read that holds its isolate is under way, '
      'then it comes back before that one ends (S828).',
      () async {
        // Its read holds the isolate until something is written into it.
        final pipe = '$plan.pipe';
        final made = await Process.run('mkfifo', [pipe]);
        if (made.exitCode != 0) throw StateError('mkfifo: ${made.stderr}');
        var ended = false;
        final long = aside.run(_wordsOf(pipe)).whenComplete(() => ended = true);

        final words = await aside
            .run(_wordsOf(plan))
            .timeout(const Duration(seconds: 30))
            .whenComplete(() => File(pipe).writeAsString('Low water.'));
        final before = !ended;
        await long;

        expect((words, before), ('High water at dawn.', true));
      },
    );

    test(
      'when it\'s asked for once the server stops, '
      'then it\'s refused, never left waiting.',
      () async {
        await aside.close();

        await expectLater(aside.run(_wordsOf(plan)), throwsStateError);
      },
    );
  });
}

/// What reads the file at [path]: made here, where it holds the path alone,
/// as what goes to another isolate must.
String Function() _wordsOf(String path) =>
    () => File(path).readAsStringSync();

/// [_wordsOf] the file at [path], with the name of the isolate that read it.
(String, String?) Function() _wordsAndReaderOf(String path) =>
    () => (File(path).readAsStringSync(), Isolate.current.debugName);
