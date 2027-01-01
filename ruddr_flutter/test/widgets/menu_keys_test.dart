import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/menu_keys.dart' show MenuEntry;
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/menu_keys.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

// Every menu answers to the keyboard (A680): one rule, in the piece they all
// are, tested here on one menu; every menu there is, in
// ../shell/menus_by_keyboard_test.dart.

void main() {
  readsSemantics();

  group('Given a box with the keys and a menu with nothing chosen,', () {
    testWidgets('when a key opens the menu, '
        'then its first item is under the keyboard.', (tester) async {
      await pumpBoxAndMenu(
        tester,
        items: (_) => [
          MenuItem(label: 'Rename', onTap: () {}),
          MenuItem(label: 'Archive', onTap: () {}),
        ],
      );

      await pressInMenu(tester, LogicalKeyboardKey.f2);

      expect(keyboardOn(), 'Rename');
      expect(litItems(tester), ['Rename']);
    });

    testWidgets('when a click opens the menu, '
        'then no item is under the keyboard.', (tester) async {
      await pumpBoxAndMenu(
        tester,
        items: (_) => [
          MenuItem(label: 'Rename', onTap: () {}),
          MenuItem(label: 'Archive', onTap: () {}),
        ],
      );

      await clickMenu(tester);

      expect(keyboardOn(), isNull);
      expect(litItems(tester), isEmpty);
    });

    testWidgets('when you type on after a click opened the menu, '
        'then the box hears your keys and the menu does nothing.', (
      tester,
    ) async {
      final picked = <String>[];
      final heard = await pumpBoxAndMenu(
        tester,
        items: (_) => [
          MenuItem(label: 'Rename', onTap: () => picked.add('Rename')),
          MenuItem(label: 'Archive', onTap: () => picked.add('Archive')),
        ],
      );
      await clickMenu(tester);

      await pressInMenu(tester, LogicalKeyboardKey.keyA);
      await pressInMenu(tester, LogicalKeyboardKey.space);
      await pressInMenu(tester, LogicalKeyboardKey.enter);

      expect(heard, [
        LogicalKeyboardKey.keyA,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.enter,
      ]);
      expect(picked, isEmpty);
      expect(keyboardOn(), isNull);
    });
  });

  testWidgets(
    'Given a menu whose first item is the choice made, '
    'when a key opens it, '
    'then that item is lit, its ground another than once the keyboard leaves it.',
    (tester) async {
      await pumpBoxAndMenu(
        tester,
        items: (_) => [
          MenuItem(label: 'By date', chosen: true, onTap: () {}),
          MenuItem(label: 'By name', onTap: () {}),
        ],
      );

      await pressInMenu(tester, LogicalKeyboardKey.f2);
      final first = groundsOnMenu(tester, find.byType(MenuItem)).first;
      final on = keyboardOn();
      await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

      expect(on, 'By date');
      expect(first, isNot(groundsOnMenu(tester, find.byType(MenuItem)).first));
    },
  );

  group(
    'Given a menu a click opened, with a line, a word that is no item and an item with nothing to do among its items,',
    () {
      List<Widget> items(VoidCallback _) => [
        MenuItem(label: 'Rename', onTap: () {}),
        const MenuDivider(),
        const MenuItem.line(label: 'Looking'),
        const MenuItem(label: 'Forward', glyph: Glyphs.right),
        MenuItem(label: 'Archive', onTap: () {}),
        MenuItem(label: 'Delete', onTap: () {}),
      ];

      testWidgets(
        'when you press ↓ once more than it has items to pick, '
        'then the keyboard goes past what is none and comes round to the first.',
        (tester) async {
          await pumpBoxAndMenu(tester, items: items);
          await clickMenu(tester);

          final reached = await downBy(tester, 4);

          expect(reached, ['Rename', 'Archive', 'Delete', 'Rename']);
        },
      );

      testWidgets(
        'when you press ↑ twice, '
        'then the keyboard comes on the last item and then on the one over it.',
        (tester) async {
          await pumpBoxAndMenu(tester, items: items);
          await clickMenu(tester);

          await pressInMenu(tester, LogicalKeyboardKey.arrowUp);
          final first = keyboardOn();
          await pressInMenu(tester, LogicalKeyboardKey.arrowUp);

          expect((first, keyboardOn()), ('Delete', 'Archive'));
        },
      );

      testWidgets('when you press End and then Home from its second item, '
          'then the keyboard goes to its last and then to its first.', (
        tester,
      ) async {
        await pumpBoxAndMenu(tester, items: items);
        await clickMenu(tester);
        await downBy(tester, 2);

        await pressInMenu(tester, LogicalKeyboardKey.end);
        final end = keyboardOn();
        await pressInMenu(tester, LogicalKeyboardKey.home);

        expect((end, keyboardOn()), ('Delete', 'Rename'));
      });
    },
  );

  group(
    'Given a menu with two items that begin with an R, open on its first item,',
    () {
      late List<LogicalKeyboardKey> heard;

      Future<void> open(WidgetTester tester) async {
        heard = await pumpBoxAndMenu(
          tester,
          items: (_) => [
            MenuItem(label: 'Archive', onTap: () {}),
            MenuItem(label: 'Rename', onTap: () {}),
            MenuItem(label: 'Delete', onTap: () {}),
            MenuItem(label: 'Resume', onTap: () {}),
          ],
        );
        await pressInMenu(tester, LogicalKeyboardKey.f2);
        heard.clear();
      }

      testWidgets(
        'when you press R three times, '
        'then the keyboard goes to one, to the other and back to the first.',
        (tester) async {
          await open(tester);

          final reached = <String?>[];
          for (var press = 0; press < 3; press++) {
            await pressInMenu(tester, LogicalKeyboardKey.keyR);
            reached.add(keyboardOn());
          }

          expect(reached, ['Rename', 'Resume', 'Rename']);
        },
      );

      testWidgets('when you press a letter none begins with, '
          'then the keyboard stays and the box hears nothing.', (tester) async {
        await open(tester);

        await pressInMenu(tester, LogicalKeyboardKey.keyZ);

        expect(keyboardOn(), 'Archive');
        expect(heard, isEmpty);
      });
    },
  );

  group(
    'Given a menu that closes as an item is picked, open on its first item, over a box,',
    () {
      late List<LogicalKeyboardKey> heard;
      late List<String> picked;

      Future<void> open(WidgetTester tester) async {
        picked = [];
        heard = await pumpBoxAndMenu(
          tester,
          items: (close) => [
            for (final label in ['Rename', 'Archive'])
              MenuItem(
                label: label,
                onTap: () {
                  close();
                  picked.add(label);
                },
              ),
          ],
        );
        await pressInMenu(tester, LogicalKeyboardKey.f2);
        heard.clear();
      }

      testWidgets('when you press Enter, '
          'then the item is picked once and the box has the keys.', (
        tester,
      ) async {
        await open(tester);

        await pressInMenu(tester, LogicalKeyboardKey.enter);

        expect(picked, ['Rename']);
        expect(find.byType(MenuPanel), findsNothing);
        expect(fieldHasKeys(tester, 'box'), isTrue);
      });

      testWidgets('when you press Space on its second item, '
          'then that item is picked.', (tester) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

        await pressInMenu(tester, LogicalKeyboardKey.space);

        expect(picked, ['Archive']);
      });

      testWidgets('when you hold Enter past the menu closing, '
          'then the item is picked once and the box hears no Enter.', (
        tester,
      ) async {
        await open(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await settle(tester);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);

        expect(picked, ['Rename']);
        expect(heard, isEmpty);
      });

      testWidgets(
        'when you press Escape, '
        'then the menu closes with nothing picked and the box has the keys.',
        (tester) async {
          await open(tester);

          await pressInMenu(tester, LogicalKeyboardKey.escape);

          expect(find.byType(MenuPanel), findsNothing);
          expect(picked, isEmpty);
          expect(fieldHasKeys(tester, 'box'), isTrue);
        },
      );

      testWidgets(
        'when you press Tab, '
        'then the menu closes with nothing picked and the field after the box has the keys.',
        (tester) async {
          await open(tester);

          await pressInMenu(tester, LogicalKeyboardKey.tab);

          expect(find.byType(MenuPanel), findsNothing);
          expect(picked, isEmpty);
          expect(fieldHasKeys(tester, 'after'), isTrue);
        },
      );
    },
  );

  group('Given a menu with the pointer on its last item,', () {
    late TestGesture mouse;

    Future<void> open(WidgetTester tester) async {
      await pumpBoxAndMenu(
        tester,
        items: (_) => [
          MenuItem(label: 'Rename', onTap: () {}),
          MenuItem(label: 'Archive', onTap: () {}),
          MenuItem(label: 'Delete', onTap: () {}),
        ],
      );
      await clickMenu(tester);
      mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Delete')));
      await settle(tester);
    }

    testWidgets('when you press ↓, '
        'then the first item alone is lit, the pointer still.', (tester) async {
      await open(tester);

      await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

      expect(litItems(tester), ['Rename']);
    });

    testWidgets('when the pointer moves to the second item after ↓, '
        'then that one alone is lit, and ↓ goes on from it.', (tester) async {
      await open(tester);
      await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

      await mouse.moveTo(tester.getCenter(find.text('Archive')));
      await settle(tester);
      final lit = litItems(tester);
      await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

      expect(lit, ['Archive']);
      expect(litItems(tester), ['Delete']);
    });
  });

  group(
    'Given a menu whose first item has a button of its own at its end, open on that item,',
    () {
      late List<String> pressed;
      late ValueNotifier<bool> discards;

      setUp(() {
        pressed = [];
        discards = ValueNotifier(true);
      });

      tearDown(() => discards.dispose());

      Future<void> open(WidgetTester tester) async {
        await pumpBoxAndMenu(
          tester,
          items: (_) => [
            _ItemWithButton(onPress: pressed.add, discards: discards),
            MenuItem(label: 'Rename', onTap: () {}),
          ],
        );
        await clickMenu(tester);
        await downBy(tester, 1);
      }

      testWidgets('when you press →, then Enter, '
          'then its button alone is pressed.', (tester) async {
        await open(tester);

        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);
        final on = keyboardOn();
        await pressInMenu(tester, LogicalKeyboardKey.enter);

        expect((on, pressed.join(', ')), ('Discard', 'Discard'));
      });

      testWidgets('when you press →, then ←, '
          'then the keyboard is on the item again, the menu open.', (
        tester,
      ) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        await pressInMenu(tester, LogicalKeyboardKey.arrowLeft);

        expect(find.byType(MenuPanel), findsOneWidget);
        expect(keyboardOn(), 'Draft');
      });

      testWidgets('when you press →, its button goes and you press Enter, '
          'then the keyboard was on the item again, which is pressed.', (
        tester,
      ) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        discards.value = false;
        await settle(tester);
        final on = keyboardOn();
        await pressInMenu(tester, LogicalKeyboardKey.enter);

        expect((on, pressed.join(', ')), ('Draft', 'Draft'));
      });

      testWidgets('when you press →, then ↓, '
          'then the keyboard is on the next item.', (tester) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

        expect(keyboardOn(), 'Rename');
      });
    },
  );

  group(
    'Given a menu whose second item has a menu of its own, open on that item,',
    () {
      Future<void> open(WidgetTester tester) async {
        await pumpBoxAndMenu(
          tester,
          items: (_) => [
            MenuItem(label: 'New page', onTap: () {}),
            RightClickMenu(
              menu: (context, _, asked) => Popover(
                openOn: asked,
                anchor: (_, _) => const SizedBox.shrink(),
                panel: (context, close) => MenuPanel(
                  children: [
                    MenuItem(label: 'Reload', onTap: () {}),
                    MenuItem(label: 'Pin', onTap: () {}),
                  ],
                ),
              ),
              child: MenuItem(label: 'Harbor docs', onTap: () {}),
            ),
          ],
        );
        await clickMenu(tester);
        await downBy(tester, 2);
      }

      testWidgets('when you press →, '
          'then its own menu opens on its first item.', (tester) async {
        await open(tester);

        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        expect(find.byType(MenuPanel), findsNWidgets(2));
        expect(keyboardOn(), 'Reload');
      });

      testWidgets('when you press ← in its own menu, '
          'then that one alone closes and the keyboard is on the item again.', (
        tester,
      ) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        await pressInMenu(tester, LogicalKeyboardKey.arrowLeft);

        expect(find.text('Reload'), findsNothing);
        expect(keyboardOn(), 'Harbor docs');
      });

      testWidgets('when you hold Escape in its own menu, '
          'then that one alone closes and the keyboard is on the item again.', (
        tester,
      ) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);

        expect(find.byType(MenuPanel), findsOneWidget);
        expect(keyboardOn(), 'Harbor docs');
      });

      testWidgets('when you press Tab in its own menu, '
          'then both close and the field after the box has the keys.', (
        tester,
      ) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);

        await pressInMenu(tester, LogicalKeyboardKey.tab);

        expect(find.byType(MenuPanel), findsNothing);
        expect(fieldHasKeys(tester, 'after'), isTrue);
      });
    },
  );

  testWidgets('Given a menu longer than its window, open on its first item, '
      'when you press ↑, '
      'then its last item comes whole into sight.', (tester) async {
    await pumpBoxAndMenu(
      tester,
      items: (_) => [
        for (var each = 1; each <= 60; each++)
          MenuItem(label: 'Branch $each', onTap: () {}),
      ],
    );
    await pressInMenu(tester, LogicalKeyboardKey.f2);

    await pressInMenu(tester, LogicalKeyboardKey.arrowUp);

    final last = tester.getRect(find.widgetWithText(MenuItem, 'Branch 60'));
    final menu = tester.getRect(find.byType(MenuPanel));
    expect(keyboardOn(), 'Branch 60');
    expect(menu.top <= last.top && last.bottom <= menu.bottom, isTrue);
  });

  testWidgets('Given a menu whose first item turns it into others, open on it, '
      'when you press Enter, '
      'then the first of those that came is under the keyboard.', (
    tester,
  ) async {
    await pumpBoxAndMenu(tester, items: (_) => [const _TurningMenu()]);
    await pressInMenu(tester, LogicalKeyboardKey.f2);

    await pressInMenu(tester, LogicalKeyboardKey.enter);

    expect(keyboardOn(), 'Every 5 minutes');
  });

  testWidgets('Given a list the pointer opens as it rests, and that shows, '
      'when you press ↓, '
      'then nothing in it is lit and the box hears the key.', (tester) async {
    final heard = await pumpBoxAndMenu(
      tester,
      hover: true,
      items: (_) => [MenuItem(label: 'Rename', onTap: () {})],
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Menu')));
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    final shows = find.text('Rename').evaluate().length;

    await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

    expect(shows, 1);
    expect(litItems(tester), isEmpty);
    expect(heard, [LogicalKeyboardKey.arrowDown]);
  });
}

/// An item, Draft, with a button of its own, Discard, at its end, as a staged
/// message's: it tells which is pressed.
class _ItemWithButton extends StatelessWidget {
  const _ItemWithButton({required this.onPress, required this.discards});

  final ValueChanged<String> onPress;

  /// Whether Discard is there.
  final ValueNotifier<bool> discards;

  @override
  Widget build(BuildContext context) => MenuEntry(
    label: 'Draft',
    onPress: () => onPress('Draft'),
    child: ValueListenableBuilder(
      valueListenable: discards,
      builder: (context, discards, _) => Row(
        children: [
          Expanded(
            child: Semantics(
              focused: MenuEntry.focusedOf(context),
              child: const Text('Draft'),
            ),
          ),
          if (discards)
            MenuEntry.apart(
              context,
              Button(
                label: 'Discard',
                small: true,
                onPressed: () => onPress('Discard'),
              ),
            ),
        ],
      ),
    ),
  );
}

/// One item, Run on a loop, which gives way to the intervals it offers, as a
/// goal's does.
class _TurningMenu extends StatefulWidget {
  const _TurningMenu();

  @override
  State<_TurningMenu> createState() => _TurningMenuState();
}

class _TurningMenuState extends State<_TurningMenu> {
  var _intervals = false;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (_intervals) ...[
        MenuItem(
          key: const ValueKey(5),
          label: 'Every 5 minutes',
          onTap: () {},
        ),
        MenuItem(key: const ValueKey(10), label: 'Every hour', onTap: () {}),
      ] else
        MenuItem(
          label: 'Run on a loop',
          onTap: () => setState(() => _intervals = true),
        ),
    ],
  );
}
