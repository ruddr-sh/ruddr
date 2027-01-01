import 'package:flutter_test/flutter_test.dart';

import '../support/pages.dart';
import '../support/review_tests_stood.dart';
import '../support/review_tests_view.dart';

// A group's own code in a review's Tests says how many tests stood in it, in
// place of the empty lines that stood around them (L769; review.md,
// *Reviewing them*). Each Given writes its review's one test file as a diff,
// `|` for the lines read around its change.

/// A Given of its own setup, two variables and a setUp, that holds three
/// tests, the last two new.
const _threeTests = '''
|void main() {
|  group('Given a pier,', () {
|    late Pier pier;
|
|    late Tide tide;
|
|    setUp(() => pier = Pier());
|
|    test('when it opens, then it says so.', () {
|      expect(pier.open, isTrue);
|    });
+
+    test('when it floods, then it closes.', () {
+      expect(pier.open, isFalse);
+    });
+
+    test('when it dries, then it opens.', () {
+      expect(pier.open, isTrue);
+    });
   });
 }
''';

/// A new Given that holds two tests.
const _allNew = '''
 void main() {
+  group('Given a pier,', () {
+    late Pier pier;
+
+    setUp(() => pier = Pier());
+
+    test('when it opens, then it says so.', () {
+      expect(pier.open, isTrue);
+    });
+
+    test('when it floods, then it closes.', () {
+      expect(pier.open, isFalse);
+    });
+  });
 }
''';

/// A Given that lost one of its two tests, and the empty line over it.
const _oneRemoved = '''
 void main() {
   group('Given a pier,', () {
     late Pier pier;

     test('when it opens, then it says so.', () {
       expect(pier.open, isTrue);
     });
-
-    test('when it floods, then it closes.', () {
-      expect(pier.open, isFalse);
-    });
   });
 }
''';

void main() {
  testWidgets(
    'Given a review whose Given holds two variables an empty line apart, a setUp and three tests, two of them new, given the window, '
    'when Tests and then the Given are clicked, '
    'then its own code says 3 tests where they stood, with no empty line beside it, and keeps the one between its variables.',
    (tester) async {
      await openTestsExpanded(tester, backendOfDiff(_threeTests));

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '     late Pier pier;',
        ' ',
        '     late Tide tide;',
        ' ',
        '     setUp(() => pier = Pier());',
        '3 tests',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given holds two variables an empty line apart, a setUp and three tests, two of them new, on the phone, '
    'when Tests and then the Given are tapped, '
    'then its own code says 3 tests where they stood, with no empty line beside it, and keeps the one between its variables.',
    (tester) async {
      await openTestsOnPhone(tester, backendOfDiff(_threeTests));

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '     late Pier pier;',
        ' ',
        '     late Tide tide;',
        ' ',
        '     setUp(() => pier = Pier());',
        '3 tests',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given is new, with its setUp and its two tests, given the window, '
    'when Tests and then the Given are clicked, '
    'then its new lines say 2 tests where they stood, with no empty line beside it.',
    (tester) async {
      await openTestsExpanded(tester, backendOfDiff(_allNew));

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "+  group('Given a pier,', () {",
        '+    late Pier pier;',
        '+',
        '+    setUp(() => pier = Pier());',
        '2 tests',
        '+  });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given is new, with its setUp and its two tests, on the phone, '
    'when Tests and then the Given are tapped, '
    'then its new lines say 2 tests where they stood, with no empty line beside it.',
    (tester) async {
      await openTestsOnPhone(tester, backendOfDiff(_allNew));

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "+  group('Given a pier,', () {",
        '+    late Pier pier;',
        '+',
        '+    setUp(() => pier = Pier());',
        '2 tests',
        '+  });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given lost one of its two tests and the empty line over it, given the window, '
    'when Tests and then the Given are clicked, '
    'then its own code says 1 test, the one it still has, and shows no empty line removed.',
    (tester) async {
      await openTestsExpanded(tester, backendOfDiff(_oneRemoved));

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '     late Pier pier;',
        '1 test',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given lost one of its two tests and the empty line over it, on the phone, '
    'when Tests and then the Given are tapped, '
    'then its own code says 1 test, the one it still has, and shows no empty line removed.',
    (tester) async {
      await openTestsOnPhone(tester, backendOfDiff(_oneRemoved));

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '     late Pier pier;',
        '1 test',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given holds a helper after its first test and before its last two, given the window, '
    'when Tests and then the Given are clicked, '
    'then its own code says 1 test over its helper and 2 tests under it.',
    (tester) async {
      await openTestsExpanded(
        tester,
        backendOfDiff('''
 void main() {
   group('Given a pier,', () {
     test('when it opens, then it says so.', () {
       expect(pier.open, isTrue);
     });

     Tide high() => Tide(4);

     test('when it floods, then it closes.', () {
       expect(pier.at(high()), isFalse);
     });
+
+    test('when it dries, then it opens.', () {
+      expect(pier.open, isTrue);
+    });
   });
 }
'''),
      );

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '1 test',
        '     Tide high() => Tide(4);',
        '2 tests',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given holds a new test and a group of two, given the window, '
    'when Tests and then the Given are clicked, '
    "then its own code says 3 tests, the group's two among them.",
    (tester) async {
      await openTestsExpanded(
        tester,
        backendOfDiff('''
 void main() {
   group('Given a pier,', () {
     setUp(() => pier = Pier());

+    test('when it opens, then it says so.', () {
+      expect(pier.open, isTrue);
+    });
+
     group('with a flood on its way,', () {
       setUp(() => pier.flood());

       test('when it comes, then it closes.', () {
         expect(pier.open, isFalse);
       });

       test('when it passes, then it opens.', () {
         expect(pier.open, isTrue);
       });
     });
   });
 }
'''),
      );

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '     setUp(() => pier = Pier());',
        '3 tests',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given holds one new test, and of its own its title and its end alone, given the window, '
    'when Tests and then the Given are clicked, '
    'then its own code says 1 test between them.',
    (tester) async {
      await openTestsExpanded(
        tester,
        backendOfDiff('''
 void main() {
   group('Given a pier,', () {
+
+    test('when it opens, then it says so.', () {
+      expect(pier.open, isTrue);
+    });
+
   });
 }
'''),
      );

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '1 test',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given lost its one test and the empty line over it, and its variable changed, given the window, '
    'when Tests and then the Given are clicked, '
    'then its own code says no test, and shows no empty line removed.',
    (tester) async {
      await openTestsExpanded(
        tester,
        backendOfDiff('''
 void main() {
   group('Given a pier,', () {
-    late Pier pier;
+    late Pier? pier;
-
-    test('when it opens, then it says so.', () {
-      expect(pier.open, isTrue);
-    });
   });
 }
'''),
      );

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "   group('Given a pier,', () {",
        '-    late Pier pier;',
        '+    late Pier? pier;',
        '   });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given is removed with its variable and its two tests, given the window, '
    'when Tests and then the Given are clicked, '
    'then its removed lines say 2 tests where they stood, with no empty line beside it.',
    (tester) async {
      await openTestsExpanded(
        tester,
        backendOfDiff('''
 void main() {
-  group('Given a pier,', () {
-    late Pier pier;
-
-    test('when it opens, then it says so.', () {
-      expect(pier.open, isTrue);
-    });
-
-    test('when it floods, then it closes.', () {
-      expect(pier.open, isFalse);
-    });
-  });
 }
'''),
      );

      await tester.tap(testRow('Given a pier,'));
      await letPageSettle(tester);

      expect(testsCodeShown(tester), [
        "-  group('Given a pier,', () {",
        '-    late Pier pier;',
        '2 tests',
        '-  });',
      ]);
    },
  );

  testWidgets(
    'Given a review whose Given gains two tests, each under an empty line of its own, given the window, '
    "when Tests and then the two tests' marks are clicked, "
    'then the Given and its tests fold into one line, 2 tests reviewed.',
    (tester) async {
      await openTestsExpanded(tester, backendOfDiff(_threeTests));

      await tester.tap(markOf('when it floods, then it closes.'));
      await letPageSettle(tester);
      await tester.tap(markOf('when it dries, then it opens.'));
      await letPageSettle(tester);

      expect(testsShown(tester), [
        'ruddr_flutter/test/shell/picker_test.dart',
        '2 tests reviewed',
      ]);
    },
  );
}
