import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/ask_once.dart';
import 'package:ruddr_flutter/src/widgets/escape_order.dart';
import 'package:ruddr_flutter/src/widgets/pointer_gate.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/ask_once.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;

// A phone's sheet and its question outlive the control that opened them (A570;
// loading.md, *Out of reach*): they stand until you close them, by any of the
// ways that close them, and go with the sheet or the view they were opened
// from.

/// The sheet's words, and those of one opened from it.
const _outer = 'In the sheet';
const _inner = 'In the second';

/// A screen with a box over [control], which is there while [there] is, in a
/// [view] of the screen's, if given, by the gate that closes as it leaves; and
/// which [holds] its rows' menus, as each of the phone's does.
Widget _screen(
  ValueNotifier<bool> there,
  Widget control, {
  PointerGate? view,
  bool holds = false,
}) {
  final place = ValueListenableBuilder(
    valueListenable: there,
    builder: (context, there, _) => there ? control : const SizedBox.shrink(),
  );
  final screen = Material(
    child: Column(
      children: [
        const TextField(key: ValueKey('box')),
        view == null ? place : PointerGateScope(gate: view, child: place),
      ],
    ),
  );
  return MaterialApp(
    theme: AppTheme.light,
    builder: (context, child) => EscapeKeys(child: child!),
    home: holds ? RowMenus(child: screen) : screen,
  );
}

/// A control reading [label] that opens a sheet holding [children].
Widget _opens(String label, List<Widget> children) => Popover(
  anchor: (context, toggle) =>
      TextButton(onPressed: toggle, child: Text(label)),
  panel: (context, close) => SheetPanel(
    width: 300,
    padding: EdgeInsets.zero,
    child: Material(
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    ),
  ),
);

/// What a row's menu did.
final _done = Provider<List<String>>((ref) => []);

/// A row whose menu's one item, by the ref the menu is given, says it was
/// done.
Widget _row() => RightClickMenu(
  menu: (context, ref, asked) => Popover(
    openOn: asked,
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => MenuPanel(
      children: [
        MenuItem(
          label: 'Do it',
          onTap: () {
            close();
            ref.read(_done).add('done');
          },
        ),
      ],
    ),
  ),
  child: const SizedBox(width: 300, height: 48, child: Text('Row')),
);

/// Whether the box holds the keys.
bool _boxHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('box')),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode
    .hasFocus;

void main() {
  group('Given a sheet open on the phone, its control gone since,', () {
    late ValueNotifier<bool> there;

    setUp(() {
      there = ValueNotifier(true);
      addTearDown(there.dispose);
    });

    /// Opens it over a box with the keys, which its own field takes, and has
    /// its control go. Returns where it stood.
    Future<Rect> openThenGone(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await tester.pumpWidget(
        _screen(
          there,
          _opens('Open', const [Text(_outer), TextField(autofocus: true)]),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('box')));
      await tester.tap(find.text('Open'));
      await settle(tester);
      final stood = tester.getRect(find.byType(SheetPanel));
      there.value = false;
      await settle(tester);
      return stood;
    }

    testWidgets('when nothing else happens, '
        'then it stands where it stood.', (tester) async {
      final stood = await openThenGone(tester);

      expect(tester.getRect(find.byType(SheetPanel)), stood);
    });

    testWidgets('when its control comes back, '
        'then the same sheet stands, and no second one.', (tester) async {
      await openThenGone(tester);
      final sheets = find.byType(SheetPanel);
      final stood = tester.element(sheets);

      there.value = true;
      await settle(tester);

      expect(sheets, findsOneWidget);
      expect(tester.element(sheets), same(stood));
    });

    testWidgets('when you press Escape, '
        'then it goes, and the box has the keys back.', (tester) async {
      await openThenGone(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(
        (sheet: find.text(_outer).evaluate().length, box: _boxHasKeys(tester)),
        (sheet: 0, box: true),
      );
    });

    testWidgets('when you tap over it, '
        'then it goes, and the box has the keys back.', (tester) async {
      final stood = await openThenGone(tester);

      await tester.tapAt(stood.topCenter - const Offset(0, 40));
      await settle(tester);

      expect(
        (sheet: find.text(_outer).evaluate().length, box: _boxHasKeys(tester)),
        (sheet: 0, box: true),
      );
    });

    testWidgets('when you swipe it down, '
        'then it goes.', (tester) async {
      await openThenGone(tester);

      await tester.fling(find.text(_outer), const Offset(0, 300), 2000);
      await settle(tester);

      expect(find.text(_outer), findsNothing);
    });
  });

  group(
    'Given a sheet open on the phone from a view of a screen, its control gone since,',
    () {
      late ValueNotifier<bool> there;
      late PointerGate view;

      setUp(() {
        there = ValueNotifier(true);
        view = PointerGate();
        addTearDown(there.dispose);
        addTearDown(view.dispose);
      });

      Future<void> openThenGone(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await tester.pumpWidget(
          _screen(there, _opens('Open', const [Text(_outer)]), view: view),
        );
        await tester.tap(find.text('Open'));
        await settle(tester);
        there.value = false;
        await settle(tester);
      }

      testWidgets('when nothing else happens, '
          'then it stands.', (tester) async {
        await openThenGone(tester);

        expect(find.text(_outer).hitTestable(), findsOneWidget);
      });

      testWidgets('when another view takes the place of its own, '
          'then it goes.', (tester) async {
        await openThenGone(tester);

        view.open = false;
        await settle(tester);

        expect(find.text(_outer), findsNothing);
      });

      testWidgets('when another screen comes over its own, and goes, '
          'then it stands there again.', (tester) async {
        await openThenGone(tester);
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));

        view.open = false;
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Text('Another')),
        );
        await settle(tester);
        navigator.pop();
        view.open = true;
        await settle(tester);

        expect(find.text(_outer).hitTestable(), findsOneWidget);
      });
    },
  );

  testWidgets('Given a sheet open on the phone from a view of a screen, '
      'when the whole view goes, its control in it, '
      'then the sheet goes with it.', (tester) async {
    final there = ValueNotifier(true);
    final view = PointerGate();
    addTearDown(there.dispose);
    addTearDown(view.dispose);
    setPhoneDrawingSize(tester);
    await tester.pumpWidget(
      _screen(
        there,
        PointerGateScope(
          gate: view,
          child: _opens('Open', const [Text(_outer)]),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await settle(tester);

    there.value = false;
    await settle(tester);

    expect(find.text(_outer), findsNothing);
  });

  testWidgets("Given a row's menu open on a phone's screen, "
      'when the row goes, with what listed it, and its item is tapped, '
      'then the menu does what it says, and goes.', (tester) async {
    setPhoneDrawingSize(tester);
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _screen(there, _row(), holds: true),
      ),
    );
    await tester.longPress(find.text('Row'));
    await settle(tester);

    there.value = false;
    await settle(tester);
    await tester.tap(find.text('Do it'));
    await settle(tester);

    expect(
      {
        'done': container.read(_done),
        'menus': find.byType(MenuPanel).evaluate().length,
      },
      {
        'done': ['done'],
        'menus': 0,
      },
    );
  });

  testWidgets("Given a row's menu open in a phone's sheet, "
      'when the row goes, and its item is tapped, '
      'then the menu does what it says, and the sheet stays.', (tester) async {
    setPhoneDrawingSize(tester);
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    final rows = ValueNotifier(true);
    addTearDown(rows.dispose);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _screen(
          there,
          _opens('Open', [
            const Text(_outer),
            ValueListenableBuilder(
              valueListenable: rows,
              builder: (context, rows, _) =>
                  rows ? _row() : const SizedBox.shrink(),
            ),
          ]),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await settle(tester);
    await tester.longPress(find.text('Row'));
    await settle(tester);

    rows.value = false;
    await settle(tester);
    await tester.tap(find.text('Do it'));
    await settle(tester);

    expect(
      {
        'done': container.read(_done),
        'menus': find.byType(MenuPanel).evaluate().length,
        'sheet': find.text(_outer).evaluate().length,
      },
      {
        'done': ['done'],
        'menus': 0,
        'sheet': 1,
      },
    );
  });

  group(
    'Given a sheet opened from a control in another on the phone, that control gone since,',
    () {
      late ValueNotifier<bool> there;
      late ValueNotifier<int> closes;

      setUp(() {
        there = ValueNotifier(true);
        closes = ValueNotifier(0);
        addTearDown(there.dispose);
        addTearDown(closes.dispose);
      });

      Future<void> openThenGone(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await tester.pumpWidget(
          _screen(
            ValueNotifier(true),
            ValueListenableBuilder(
              valueListenable: closes,
              builder: (context, closes, _) => Popover(
                closeOn: closes,
                anchor: (context, toggle) =>
                    TextButton(onPressed: toggle, child: const Text('Open')),
                panel: (context, close) => SheetPanel(
                  width: 300,
                  padding: EdgeInsets.zero,
                  child: Material(
                    child: ValueListenableBuilder(
                      valueListenable: there,
                      builder: (context, there, _) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(_outer),
                          if (there) _opens('Second', const [Text(_inner)]),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await settle(tester);
        await tester.tap(find.text('Second'));
        await settle(tester);
        there.value = false;
        await settle(tester);
      }

      testWidgets('when nothing else happens, '
          'then both stand.', (tester) async {
        await openThenGone(tester);

        expect(
          [
            find.text(_outer).evaluate().length,
            find.text(_inner).evaluate().length,
          ],
          [1, 1],
        );
      });

      testWidgets('when the first is closed from under it, '
          'then both go.', (tester) async {
        await openThenGone(tester);

        closes.value++;
        await settle(tester);

        expect(
          [
            find.text(_outer).evaluate().length,
            find.text(_inner).evaluate().length,
          ],
          [0, 0],
        );
      });
    },
  );

  group(
    "Given a question open at the phone's centre, what asked it gone since,",
    () {
      late ValueNotifier<bool> there;
      late List<String> done;

      late PointerGate view;

      setUp(() {
        there = ValueNotifier(true);
        view = PointerGate();
        done = [];
        addTearDown(there.dispose);
        addTearDown(view.dispose);
      });

      Future<void> askThenGone(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await tester.pumpWidget(
          _screen(
            there,
            AskOnce(
              title: 'Remove Second?',
              words: 'Its chats start on Main.',
              yes: 'Remove',
              onYes: () {
                done.add('removed');
                return null;
              },
              anchor: (context, ask) =>
                  TextButton(onPressed: ask, child: const Text('Ask')),
            ),
            view: view,
          ),
        );
        await tester.tap(find.text('Ask'));
        await settle(tester);
        there.value = false;
        await settle(tester);
      }

      testWidgets('when another view takes the place of the one it asks from, '
          'then it goes, nothing done.', (tester) async {
        await askThenGone(tester);

        view.open = false;
        await settle(tester);

        expect(
          (done: done.length, asks: question.evaluate().length),
          (done: 0, asks: 0),
        );
      });

      testWidgets('when nothing else happens, '
          'then it still asks, in its words.', (tester) async {
        await askThenGone(tester);

        expect(questionWords(tester), [
          'Remove Second?',
          'Its chats start on Main.',
          'Cancel',
          'Remove',
        ]);
      });

      testWidgets('when Remove is tapped, '
          'then it is done once, and the question goes.', (tester) async {
        await askThenGone(tester);

        await tester.tap(inQuestion(find.text('Remove')));
        await settle(tester);

        expect(
          (done: done.length, asks: question.evaluate().length),
          (done: 1, asks: 0),
        );
      });

      testWidgets('when you press Escape, '
          'then it goes, nothing done.', (tester) async {
        await askThenGone(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          (done: done.length, asks: question.evaluate().length),
          (done: 0, asks: 0),
        );
      });
    },
  );
}
