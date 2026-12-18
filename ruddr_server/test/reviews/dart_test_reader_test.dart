import 'package:ruddr_server/src/reviews/dart_test_reader.dart';
import 'package:ruddr_server/src/reviews/test_outline.dart';
import 'package:test/test.dart';

/// Dart's reader of a review's test files (S518; review.md, *Tests as
/// sentences*, The contract; review-tests/p1 A): `test`, `testWidgets` and
/// `group`, and a call titled first that holds calls, as a group, or as a
/// label when its title isn't a clause, as Serverpod's `withServerpod`
/// is; adjacent strings joined with a space where they meet; a test's
/// `expect` and `expectLater` called by name; and whether a group sets
/// anything up in its own body.
void main() {
  const reader = DartTestReader();

  /// Each call's depth, kind, title, first line, last title line and last
  /// line, in outline order.
  List<(int, TestCallKind, String, int, int, int)> shapeOf(
    List<TestCall> calls, [
    int depth = 0,
  ]) => [
    for (final call in calls) ...[
      (depth, call.kind, call.title, call.line, call.titleEnd, call.end),
      ...shapeOf(call.calls, depth + 1),
    ],
  ];

  /// The tests of [calls], and of those they hold, by their titles.
  Map<String, TestCall> testsOf(List<TestCall> calls) => {
    for (final call in calls) ...{
      if (call.kind == TestCallKind.test) call.title: call,
      ...testsOf(call.calls),
    },
  };

  /// The groups and labels of [calls], and of those they hold, by their
  /// titles.
  Map<String, TestCall> groupsOf(List<TestCall> calls) => {
    for (final call in calls) ...{
      if (call.kind != TestCallKind.test) call.title: call,
      ...groupsOf(call.calls),
    },
  };

  test(
    'Given a test file whose Given holds a when holding two thens, '
    'when it is read, '
    'then its outline is the Given holding the when holding the two tests, each with its lines.',
    () {
      final outline = reader.outlineOf('''
import 'package:test/test.dart';

void main() {
  group('Given a picker with two models,', () {
    group('when it opens,', () {
      test('then it lists both.', () {});

      testWidgets('then the first is lit.', (tester) async {});
    });
  });
}
''');

      expect(shapeOf(outline), [
        (0, TestCallKind.group, 'Given a picker with two models,', 4, 4, 10),
        (1, TestCallKind.group, 'when it opens,', 5, 5, 9),
        (2, TestCallKind.test, 'then it lists both.', 6, 6, 6),
        (2, TestCallKind.test, 'then the first is lit.', 8, 8, 8),
      ]);
    },
  );

  test(
    'Given a test file whose wrappers are titled first, one "Given the server," and one "The clocks", each holding a test, and one "Note" holding none, '
    'when it is read, '
    'then "Given the server," is a group and "The clocks" a label, each holding its test, and "Note" is no call.',
    () {
      final outline = reader.outlineOf('''
void main() {
  withServerpod('Given the server,', (builder, endpoints) {
    test('when it starts, then it listens.', () {});
  });

  withServerpod('The clocks', (builder, endpoints) {
    test('Given a clock, when it ticks, then it moves.', () {});
  });

  debugNote('Note', () => 1);
}
''');

      expect(shapeOf(outline), [
        (0, TestCallKind.group, 'Given the server,', 2, 2, 4),
        (1, TestCallKind.test, 'when it starts, then it listens.', 3, 3, 3),
        (0, TestCallKind.label, 'The clocks', 6, 6, 8),
        (
          1,
          TestCallKind.test,
          'Given a clock, when it ticks, then it moves.',
          7,
          7,
          7,
        ),
      ]);
    },
  );

  test(
    'Given a test file whose titles are adjacent strings, one meeting with no space, one with a space already, over three lines, '
    'when it is read, '
    'then each title is its strings joined, with one space where they meet, and ends on its last string\'s line.',
    () {
      final outline = reader.outlineOf('''
void main() {
  test(
    'when the owner taps the chip 4 times,'
    'then it opens.',
    () {},
  );

  test(
    'when the owner holds the chip, '
    'then it '
    "moves.",
    () {},
  );
}
''');

      expect(shapeOf(outline), [
        (
          0,
          TestCallKind.test,
          'when the owner taps the chip 4 times, then it opens.',
          2,
          4,
          6,
        ),
        (
          0,
          TestCallKind.test,
          'when the owner holds the chip, then it moves.',
          8,
          11,
          13,
        ),
      ]);
    },
  );

  test(
    'Given a test file whose test calls expect twice, once in a closure, and expectLater once, and calls a fake\'s expect method and names expect in a comment, '
    'when it is read, '
    'then the test counts three expects.',
    () {
      final outline = reader.outlineOf('''
void main() {
  test('when it ticks, then it moves.', () async {
    expect(1, 1);
    // expect(2, 2);
    fake.expect(3);
    await Future(() => expect(4, 4));
    await expectLater(Future.value(5), completion(5));
  });
}
''');

      expect(testsOf(outline)['when it ticks, then it moves.']!.expects, 3);
    },
  );

  test(
    'Given a test file whose Givens set up with setUp, with setUpAll, with a variable given a value in its own body, with a late variable alone, and with a value in its test alone, '
    'when it is read, '
    'then the first three set up, and the last two set nothing up.',
    () {
      final groups = groupsOf(
        reader.outlineOf('''
void main() {
  group('Given a setUp,', () {
    setUp(() {});
    test('then a.', () {});
  });

  group('Given a setUpAll,', () {
    setUpAll(() {});
    test('then b.', () {});
  });

  group('Given its own value,', () {
    final models = ['opus'];
    test('then c.', () => models);
  });

  group('Given a late variable,', () {
    late List<String> models;
    test('then d.', () => models = []);
  });

  group('Given a value in its test,', () {
    test('then e.', () {
      final models = ['opus'];
    });
  });
}
'''),
      );

      expect(
        {
          for (final MapEntry(:key, :value) in groups.entries)
            key: value.setsUp,
        },
        {
          'Given a setUp,': true,
          'Given a setUpAll,': true,
          'Given its own value,': true,
          'Given a late variable,': false,
          'Given a value in its test,': false,
        },
      );
    },
  );

  test(
    'Given a test file whose Given\'s only setUp is in a local helper it never calls, '
    'when it is read, '
    'then the Given sets nothing up.',
    () {
      final groups = groupsOf(
        reader.outlineOf('''
void main() {
  group('Given a run,', () {
    void helper() {
      setUp(() {});
    }

    test('when it stops, then it is kept.', () {});
  });
}
'''),
      );

      expect(groups['Given a run,']!.setsUp, isFalse);
    },
  );

  test(
    'Given a group whose setUp runs from line 3 to 5, holding a test from line 7 to 9, '
    'when it is read, '
    'then its own lines are its setUp\'s, the blank one and its closing one, never its title\'s nor its test\'s.',
    () {
      final given = reader.outlineOf('''
void main() {
  group('Given a picker,', () {
    setUp(() {
      models = [];
    });

    test('then it lists none.', () {
      expect(models, isEmpty);
    });
  });
}
''').single;

      expect(
        [
          for (var line = given.line; line <= given.end; line++)
            if (given.owns(line)) line,
        ],
        [3, 4, 5, 6, 10],
      );
    },
  );

  test(
    'Given the paths of a Dart test file, of a Dart file that isn\'t one, and of a TypeScript test, '
    'when Dart\'s reader is asked which it reads, '
    'then it reads the Dart test file alone.',
    () {
      expect(
        [
          reader.reads('test/picker_test.dart'),
          reader.reads('lib/picker.dart'),
          reader.reads('web/picker.test.ts'),
        ],
        [true, false, false],
      );
    },
  );

  test('Given a Dart file with no test call, '
      'when it is read, '
      'then its outline holds no call.', () {
    expect(reader.outlineOf('void main() {\n  print(\'hi\');\n}\n'), isEmpty);
  });
}
