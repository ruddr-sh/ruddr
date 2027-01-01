import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/escape_order.dart';

// Escape, one step at a time (navigation.md, *‹ goes up one level*; A79):
// what takes Escape joins one order, and a press goes to the last to join
// that takes it, and to that one alone, wherever the focus is, unless what
// has the focus answers it itself.

/// Pumps [home] in an app that hears Escape for the order over its screens,
/// as the app's root does.
Future<void> pumpUnderEscapeKeys(WidgetTester tester, Widget home) =>
    tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => EscapeKeys(child: child!),
        home: Material(child: home),
      ),
    );

/// The names of the takers that took Escape, as each did, in order.
final took = <String>[];

/// Joins a taker called [name] that takes Escape when [takes] says so, and
/// leaves the order as the test ends.
void joinTaker(String name, {bool takes = true}) {
  final leave = EscapeOrder.join(() {
    if (!takes) return false;
    took.add(name);
    return true;
  });
  addTearDown(leave);
}

void main() {
  setUp(took.clear);

  group('Given the order with the menu and then the panel joined,', () {
    testWidgets('when Escape is pressed, '
        'then the panel takes it, and the menu does not.', (tester) async {
      await pumpUnderEscapeKeys(tester, const SizedBox());
      joinTaker('menu');
      joinTaker('panel');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(took, ['panel']);
    });

    testWidgets('when Escape is pressed twice, '
        'then the panel takes both.', (tester) async {
      await pumpUnderEscapeKeys(tester, const SizedBox());
      joinTaker('menu');
      joinTaker('panel');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(took, ['panel', 'panel']);
    });
  });

  testWidgets(
    'Given the order with the menu and then the panel joined, the panel taking nothing, '
    'when Escape is pressed, '
    'then the menu takes it.',
    (tester) async {
      await pumpUnderEscapeKeys(tester, const SizedBox());
      joinTaker('menu');
      joinTaker('panel', takes: false);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(took, ['menu']);
    },
  );

  testWidgets('Given the order with the menu joined, and then left, '
      'when Escape is pressed, '
      'then nothing takes it.', (tester) async {
    await pumpUnderEscapeKeys(tester, const SizedBox());
    final leave = EscapeOrder.join(() {
      took.add('menu');
      return true;
    });
    leave();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);

    expect(took, isEmpty);
  });

  testWidgets(
    'Given the order with the panel joined, and a text field with the focus, '
    'when Escape is pressed, '
    'then the panel takes it.',
    (tester) async {
      await pumpUnderEscapeKeys(tester, const TextField(autofocus: true));
      await tester.pump();
      joinTaker('panel');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(took, ['panel']);
    },
  );

  testWidgets(
    'Given the order with the panel joined, and the focus in a field that puts back what you typed on Escape, '
    'when Escape is pressed, '
    'then the field puts it back, and the panel does not take it.',
    (tester) async {
      await pumpUnderEscapeKeys(
        tester,
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                took.add('field'),
          },
          child: const TextField(autofocus: true),
        ),
      );
      await tester.pump();
      joinTaker('panel');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(took, ['field']);
    },
  );
}
