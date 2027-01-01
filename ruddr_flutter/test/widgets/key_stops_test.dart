import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListRowGround;
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/control.dart';
import 'package:ruddr_flutter/src/widgets/end_actions.dart';
import 'package:ruddr_flutter/src/widgets/escape_order.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';
import 'package:ruddr_flutter/src/widgets/key_stops.dart';
import 'package:ruddr_flutter/src/widgets/menu_keys.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/rested_row.dart';
import 'package:ruddr_flutter/src/widgets/shown_fade.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import '../support/key_stops.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

// Tab goes through every button (navigation.md, *Tab reaches every button*;
// A681). The app's own views are in ../shell/tab_reaches_test.dart.

/// A button built by hand, as many of the app's are, named [label].
Widget _byHand(String label, {VoidCallback? onTap}) => Semantics(
  button: true,
  label: label,
  excludeSemantics: true,
  onTap: onTap ?? () {},
  child: GestureDetector(
    onTap: onTap ?? () {},
    child: const ColoredBox(
      color: Colors.black,
      child: SizedBox(width: 60, height: 24),
    ),
  ),
);

Widget _button(String label, {VoidCallback? onPressed}) =>
    Button(label: label, onPressed: onPressed ?? () {});

/// A row of a list, named [label].
Widget _row(String label, {bool chosen = false, VoidCallback? onTap}) =>
    Control(
      key: ValueKey(label),
      onTap: onTap ?? () {},
      says: ControlSays.label,
      label: label,
      selected: chosen,
      opaque: true,
      child: const SizedBox(width: 200, height: 40),
    );

/// The row of a list named [label] itself, rather than what its list keeps it
/// in, which has its key too.
Finder _rowNamed(String? label) => find.byWidgetPredicate(
  (widget) =>
      (widget is Control || widget is _RowWithButtons) &&
      widget.key == ValueKey('$label'),
);

/// A list of [rows] in a window's part 200 px tall.
Widget _list(List<Widget> rows) => SizedBox(
  height: 200,
  child: CustomScrollView(slivers: [GlideList(children: rows)]),
);

/// A list's row, named [label], with Pin and Delete at its end while the pointer
/// or the keyboard is in it, as a PR's. It tells what is pressed: its own name,
/// or a button's and its own.
class _RowWithButtons extends StatefulWidget {
  _RowWithButtons(this.label, {required this.onPress})
    : super(key: ValueKey(label));

  final String label;
  final ValueChanged<String> onPress;

  @override
  State<_RowWithButtons> createState() => _RowWithButtonsState();
}

class _RowWithButtonsState extends State<_RowWithButtons> {
  var _over = false;

  @override
  Widget build(BuildContext context) => ListRowGround(
    padding: EdgeInsets.zero,
    minHeight: 40,
    onTap: () => widget.onPress(widget.label),
    onHover: (over) => setState(() => _over = over),
    child: EndActions(
      shown: _over,
      actions: [
        for (final act in ['Pin', 'Delete'])
          _button(act, onPressed: () => widget.onPress('$act ${widget.label}')),
      ],
      child: SizedBox(
        width: double.infinity,
        height: 40,
        child: Text(widget.label),
      ),
    ),
  );
}

/// A note named [label] that can't be pressed itself, with Delete under it
/// while the pointer or the keyboard is on it. While it's [written] it's a box
/// you write in, with Keep. It tells what is pressed.
class _Note extends StatefulWidget {
  _Note(this.label, {required this.onPress, this.written = false})
    : super(key: ValueKey(label));

  final String label;
  final ValueChanged<String> onPress;
  final bool written;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  var _rests = false;

  @override
  Widget build(BuildContext context) => RestedRow(
    isRow: !widget.written,
    onRest: (rests) => setState(() => _rests = rests),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.written) ...[
          const TextField(),
          _button('Keep', onPressed: () => widget.onPress('Keep')),
        ] else ...[
          Text(widget.label),
          ShownFade(
            shown: _rests,
            child: _button(
              'Delete',
              onPressed: () => widget.onPress('Delete ${widget.label}'),
            ),
          ),
        ],
      ],
    ),
  );
}

void main() {
  readsSemantics();

  group(
    'Given a rail of two buttons beside a head, words that scroll and a box you write in, which has the keys,',
    () {
      Future<void> show(WidgetTester tester) => pumpStops(
        tester,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeyArea(
              child: SizedBox(
                width: 100,
                child: Column(
                  children: [
                    _button('Find'),
                    const SizedBox(height: 300),
                    _byHand('Settings'),
                  ],
                ),
              ),
            ),
            Expanded(
              child: KeyArea(
                child: Column(
                  children: [
                    Row(children: [_byHand('Name'), _button('Pages')]),
                    SizedBox(
                      height: 200,
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _button('Allow'),
                            const SizedBox(height: 600),
                            _button('Copy'),
                          ],
                        ),
                      ),
                    ),
                    const TextField(
                      autofocus: true,
                      decoration: InputDecoration(hintText: 'Message'),
                    ),
                    _button('Send'),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

      const asRead = [
        'Find',
        'Settings',
        'Name',
        'Pages',
        'Allow',
        'Copy',
        'Message',
        'Send',
      ];

      testWidgets('when Tab is pressed until it comes round, '
          'then it goes through them as they are read, the rail first.', (
        tester,
      ) async {
        await show(tester);

        final reached = await tab(tester, times: asRead.length);

        expect(reached, ['Send', ...asRead.take(asRead.length - 1)]);
      });

      testWidgets('when Shift+Tab is pressed until it comes round, '
          'then it goes back through them.', (tester) async {
        await show(tester);

        final reached = await tab(tester, times: asRead.length, back: true);

        expect(reached, [...asRead.reversed.skip(2), 'Send', 'Message']);
      });

      testWidgets('when Tab comes on what is scrolled out of sight, '
          'then it is scrolled into sight.', (tester) async {
        await show(tester);
        final scrolls = tester.getRect(find.byType(SingleChildScrollView));

        await tab(tester, times: 7);

        expect(keysOn(tester), 'Copy');
        expect(scrolls.contains(tester.getCenter(find.text('Copy'))), isTrue);
      });
    },
  );

  group(
    'Given a button, one that is off, one a sheet covers and one out of sight, before a last one,',
    () {
      testWidgets('when Tab is pressed twice, '
          'then it goes from the first to the last.', (tester) async {
        await pumpStops(
          tester,
          Column(
            children: [
              _button('First'),
              const Button(label: 'Off', onPressed: null),
              Stack(
                children: [
                  _button('Covered'),
                  const Positioned.fill(child: ColoredBox(color: Colors.white)),
                ],
              ),
              Offstage(child: _button('Kept')),
              Control(
                shown: false,
                label: 'Copy',
                onTap: () {},
                child: const SizedBox.square(dimension: 24),
              ),
              _button('Last'),
            ],
          ),
        );

        final reached = await tab(tester, times: 2);

        expect(reached, ['First', 'Last']);
      });

      testWidgets('when Tab comes on the first and it hides where it stands, '
          'then nothing is ringed and Enter does nothing.', (tester) async {
        final shown = ValueNotifier(true);
        addTearDown(shown.dispose);
        var presses = 0;
        await pumpStops(
          tester,
          ValueListenableBuilder(
            valueListenable: shown,
            builder: (context, shows, _) => Control(
              shown: shows,
              rest: const SizedBox.square(dimension: 24),
              label: 'Copy',
              onTap: () => presses++,
              child: const SizedBox.square(dimension: 24),
            ),
          ),
        );
        final [on] = await tab(tester);

        shown.value = false;
        await settle(tester);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect((on, keysOn(tester), presses), ('Copy', null, 0));
        expect(ringed, isNot(paints..rrect()));
      });

      testWidgets('when Tab comes on the first and it goes, '
          'then nothing is ringed and Tab goes to the last.', (tester) async {
        final there = ValueNotifier(true);
        addTearDown(there.dispose);
        await pumpStops(
          tester,
          ValueListenableBuilder(
            valueListenable: there,
            builder: (context, stands, _) => Column(
              children: [
                if (stands)
                  KeyedSubtree(
                    key: const ValueKey('First'),
                    child: _button('First'),
                  ),
                KeyedSubtree(
                  key: const ValueKey('Last'),
                  child: _button('Last'),
                ),
              ],
            ),
          ),
        );
        await tab(tester);

        there.value = false;
        await settle(tester);
        final left = keysOn(tester);
        final next = await tab(tester);

        expect(left, isNull);
        expect(next, ['Last']);
      });
    },
  );

  group('Given a button Tab came on,', () {
    late int presses;

    Future<void> show(WidgetTester tester) async {
      presses = 0;
      await pumpStops(
        tester,
        Column(
          children: [
            _button('Stop', onPressed: () => presses++),
            const SizedBox(height: 40),
            _button('Close'),
          ],
        ),
      );
      await tab(tester);
    }

    testWidgets('when Enter is pressed, then Space, '
        'then each presses it once.', (tester) async {
      await show(tester);

      await pressOn(tester, LogicalKeyboardKey.enter);
      final byEnter = presses;
      await pressOn(tester, LogicalKeyboardKey.space);

      expect((byEnter, presses), (1, 2));
    });

    testWidgets('when Enter is held, '
        'then it is pressed once.', (tester) async {
      await show(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);

      expect(presses, 1);
    });

    testWidgets('when nothing else is pressed, '
        'then it is ringed, and a screen reader hears it has the keys.', (
      tester,
    ) async {
      await show(tester);

      expectRing(tester, find.widgetWithText(Control, 'Stop'));
      expect(heardFocused(tester), isTrue);
    });

    testWidgets('when Tab is pressed again, '
        'then midway its ring fades out as the next one fades in.', (
      tester,
    ) async {
      await show(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump(midMotion);

      final alphas = <double>[];
      expect(
        ringed,
        paints..everything((method, arguments) {
          if (method == #drawRRect) {
            alphas.add((arguments[1] as Paint).color.a);
          }
          return true;
        }),
      );
      expect(alphas, hasLength(2));
      expect(alphas, everyElement(inExclusiveRange(0, 1)));
      await settle(tester);
      expectRing(tester, find.widgetWithText(Control, 'Close'));
    });

    testWidgets('when you click the other, '
        'then neither is ringed.', (tester) async {
      await show(tester);

      await tester.tap(find.text('Close'));
      await settle(tester);

      expect(ringed, isNot(paints..rrect()));
      expect(keysOn(tester), isNull);
    });
  });

  testWidgets('Given twenty buttons in a window, '
      'when it shows, '
      'then none has a focus of its own.', (tester) async {
    int nodes() => FocusManager.instance.rootScope.descendants.length;
    await pumpStops(tester, const SizedBox());
    final bare = nodes();

    await pumpStops(
      tester,
      Wrap(children: [for (var at = 0; at < 20; at++) _button('Button $at')]),
    );

    expect(nodes(), bare);
  });

  group('Given a list of 60 rows between two buttons, its row 3 chosen,', () {
    final pressed = <String>[];

    Future<void> show(WidgetTester tester) async {
      pressed.clear();
      await pumpStops(
        tester,
        Column(
          children: [
            _button('Before'),
            _list([
              for (var at = 1; at <= 60; at++)
                _row(
                  'Row $at',
                  chosen: at == 3,
                  onTap: () => pressed.add('Row $at'),
                ),
            ]),
            _button('After'),
          ],
        ),
      );
    }

    testWidgets('when Tab is pressed three times, '
        'then the list is one stop, on the row chosen.', (tester) async {
      await show(tester);

      expect(await tab(tester, times: 3), ['Before', 'Row 3', 'After']);
    });

    testWidgets('when ↓ is pressed twice in it, then ↑ and Enter, '
        'then the row it came to is pressed.', (tester) async {
      await show(tester);
      await tab(tester, times: 2);

      await pressOn(tester, LogicalKeyboardKey.arrowDown);
      await pressOn(tester, LogicalKeyboardKey.arrowDown);
      await pressOn(tester, LogicalKeyboardKey.arrowUp);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(pressed, ['Row 4']);
    });

    testWidgets('when ↓ is pressed past the rows in sight, '
        'then each row it comes on is scrolled into sight.', (tester) async {
      await show(tester);
      final scrolls = tester.getRect(find.byType(CustomScrollView));
      await tab(tester, times: 2);

      final seen = <(String?, bool)>[];
      for (var press = 0; press < 12; press++) {
        await pressOn(tester, LogicalKeyboardKey.arrowDown);
        final on = keysOn(tester);
        seen.add((on, scrolls.contains(tester.getCenter(_rowNamed(on)))));
      }

      expect(seen, [for (var at = 4; at <= 15; at++) ('Row $at', true)]);
    });

    testWidgets('when End is pressed in it, then Home, '
        'then it goes to the last row, then to the first.', (tester) async {
      await show(tester);
      await tab(tester, times: 2);

      await pressOn(tester, LogicalKeyboardKey.end);
      final last = keysOn(tester);
      await pressOn(tester, LogicalKeyboardKey.home);

      expect((last, keysOn(tester)), ('Row 60', 'Row 1'));
    });
  });

  group(
    'Given a list of three rows, each with Pin and Delete that show only while something is on it, the keyboard on the second,',
    () {
      late ValueNotifier<List<String>> rows;
      late List<String> pressed;

      setUp(() {
        rows = ValueNotifier(['One', 'Two', 'Three']);
        pressed = [];
      });

      tearDown(() => rows.dispose());

      Future<void> show(WidgetTester tester) async {
        await pumpStops(
          tester,
          ValueListenableBuilder(
            valueListenable: rows,
            builder: (context, names, _) => _list([
              for (final name in names)
                _RowWithButtons(
                  name,
                  onPress: (what) {
                    pressed.add(what);
                    if (what.startsWith('Delete ')) {
                      rows.value = [
                        for (final each in rows.value)
                          if (!what.endsWith(each)) each,
                      ];
                    }
                  },
                ),
            ]),
          ),
        );
        await goToRow(tester, _rowNamed('Two'));
      }

      Finder pinIn(String row) =>
          find.descendant(of: _rowNamed(row), matching: find.text('Pin'));

      testWidgets('when nothing else is pressed, '
          "then its own show, and no other row's is built.", (tester) async {
        await show(tester);

        expect(pinIn('Two'), findsOneWidget);
        expect(find.text('Pin'), findsOneWidget);
      });

      testWidgets('when → is pressed twice, then ← twice, '
          'then the keyboard goes through its buttons and back to it.', (
        tester,
      ) async {
        await show(tester);

        final [first, second] = await rightBy(tester, 2);
        await pressOn(tester, LogicalKeyboardKey.arrowLeft);
        final back = keysOn(tester);
        await pressOn(tester, LogicalKeyboardKey.arrowLeft);

        expect((first, second, back), ('Pin', 'Delete', 'Pin'));
        expect(isOnWhole(tester, _rowNamed('Two')), isTrue);
      });

      testWidgets('when → is pressed, then Enter, '
          'then its Pin alone is pressed, and is ringed.', (tester) async {
        await show(tester);

        await pressOn(tester, LogicalKeyboardKey.arrowRight);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(pressed, ['Pin Two']);
        expectRing(tester, find.widgetWithText(Control, 'Pin').first);
      });

      testWidgets(
        'when → is pressed, then ↓, '
        'then the keyboard is on the third, whose buttons show in place of its own.',
        (tester) async {
          await show(tester);

          await pressOn(tester, LogicalKeyboardKey.arrowRight);
          await pressOn(tester, LogicalKeyboardKey.arrowDown);

          expect(isOnWhole(tester, _rowNamed('Three')), isTrue);
          expect(pinIn('Two'), findsNothing);
          expect(pinIn('Three'), findsOneWidget);
        },
      );

      testWidgets('when its Delete is pressed and it leaves the list, '
          'then the keyboard is on the one that comes in its place.', (
        tester,
      ) async {
        await show(tester);

        await rightBy(tester, 2);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(pressed, ['Delete Two']);
        expect(_rowNamed('Two'), findsNothing);
        expect(isOnWhole(tester, _rowNamed('Three')), isTrue);
      });

      testWidgets(
        'when → is pressed, a row comes over the first and it leaves the list, '
        'then the keyboard is on the third, which comes in its place.',
        (tester) async {
          await show(tester);
          await pressOn(tester, LogicalKeyboardKey.arrowRight);

          rows.value = ['New', 'One', 'Two', 'Three'];
          await settle(tester);
          final on = keysOn(tester);
          rows.value = ['New', 'One', 'Three'];
          await settle(tester);

          expect(on, 'Pin');
          expect(isOnWhole(tester, _rowNamed('Three')), isTrue);
        },
      );

      testWidgets('when the mouse goes over it and away, '
          'then its buttons show on.', (tester) async {
        await show(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        final row = tester.getCenter(_rowNamed('Two'));

        await mouse.moveTo(row);
        await mouse.moveTo(row + const Offset(1, 0));
        await settle(tester);
        await mouse.moveTo(Offset.zero);
        await settle(tester);

        expect(pinIn('Two'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given a list of 60 rows whose row 50 is chosen, none of it built that far, '
    'when Tab comes on it, '
    'then the keyboard is on row 50, scrolled into sight.',
    (tester) async {
      await pumpStops(
        tester,
        SizedBox(
          height: 200,
          child: CustomScrollView(
            slivers: [
              GlideList(
                selected: const ValueKey('Row 50'),
                children: [for (var at = 1; at <= 60; at++) _row('Row $at')],
              ),
            ],
          ),
        ),
      );
      final built = _rowNamed('Row 50').evaluate().length;

      final [on] = await tab(tester);

      expect((built, on), (0, 'Row 50'));
      expect(
        tester
            .getRect(find.byType(CustomScrollView))
            .contains(tester.getCenter(_rowNamed('Row 50'))),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given a list of two rows, none that can be pressed, between two buttons, '
    'when Tab is pressed twice, '
    'then it goes past the list.',
    (tester) async {
      await pumpStops(
        tester,
        Column(
          children: [
            _button('Before'),
            _list(const [
              Text('One', key: ValueKey(1)),
              Text('Two', key: ValueKey(2)),
            ]),
            _button('After'),
          ],
        ),
      );

      expect(await tab(tester, times: 2), ['Before', 'After']);
    },
  );

  testWidgets('Given a column of three rows that is one list, '
      'when Tab comes on it, then End and Home are pressed, '
      'then the keyboard goes to its last row and back to its first.', (
    tester,
  ) async {
    await pumpStops(
      tester,
      KeyList.whole(
        child: Column(children: [_row('One'), _row('Two'), _row('Three')]),
      ),
    );

    final [on] = await tab(tester);
    await pressOn(tester, LogicalKeyboardKey.end);
    final last = keysOn(tester);
    await pressOn(tester, LogicalKeyboardKey.home);

    expect((on, last, keysOn(tester)), ('One', 'Three', 'One'));
  });

  group(
    "Given a thread of two notes that can't be pressed, each with a Delete as it's rested on, between two buttons,",
    () {
      late List<String> pressed;

      setUp(() => pressed = []);

      Future<void> show(WidgetTester tester) => pumpStops(
        tester,
        Column(
          children: [
            _button('Before'),
            KeyList.whole(
              newest: true,
              child: Column(
                children: [
                  _Note('First', onPress: pressed.add),
                  _Note('Second', onPress: pressed.add),
                ],
              ),
            ),
            _button('After'),
          ],
        ),
      );

      testWidgets('when Tab is pressed twice, '
          'then the keyboard is on the second, the newest, whole.', (
        tester,
      ) async {
        await show(tester);

        await tab(tester, times: 2);

        expect(isOnWhole(tester, find.byKey(const ValueKey('Second'))), isTrue);
      });

      testWidgets(
        'when Tab is pressed twice, '
        'then a screen reader hears the keyboard on the second alone, by its words.',
        (tester) async {
          await show(tester);

          await tab(tester, times: 2);

          expect(heardKeyed(), ['Second']);
        },
      );

      testWidgets('when Tab is pressed three times, '
          'then the keyboard is past the thread, on After.', (tester) async {
        await show(tester);

        final reached = await tab(tester, times: 3);

        expect(reached.last, 'After');
      });

      testWidgets('when Enter is pressed on the second, '
          'then nothing is pressed.', (tester) async {
        await show(tester);
        await tab(tester, times: 2);

        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(pressed, isEmpty);
      });

      testWidgets('when ↑ is pressed on the second, then → and Enter, '
          "then the first's Delete is pressed.", (tester) async {
        await show(tester);
        await tab(tester, times: 2);

        await pressOn(tester, LogicalKeyboardKey.arrowUp);
        await pressOn(tester, LogicalKeyboardKey.arrowRight);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(pressed, ['Delete First']);
      });
    },
  );

  testWidgets(
    'Given a thread of two notes, the second being written in its box, '
    'when Tab is pressed three times from the button over it, '
    'then it goes to that box, its Keep, and the button after the thread.',
    (tester) async {
      await pumpStops(
        tester,
        Column(
          children: [
            _button('Before'),
            KeyList.whole(
              newest: true,
              child: Column(
                children: [
                  _Note('First', onPress: (_) {}),
                  _Note('Second', onPress: (_) {}, written: true),
                ],
              ),
            ),
            _button('After'),
          ],
        ),
      );
      await tab(tester);

      await tab(tester);
      final inBox = FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<TextField>();
      final reached = await tab(tester, times: 2);

      expect(inBox, isNotNull);
      expect(reached, ['Keep', 'After']);
    },
  );

  testWidgets('Given words with two links, one with a word in bold, '
      'when Tab is pressed twice, Enter after each, '
      'then each link is opened once, in their order.', (tester) async {
    final opened = <String>[];
    final terms = TapGestureRecognizer()..onTap = () => opened.add('terms');
    final source = TapGestureRecognizer()..onTap = () => opened.add('source');
    addTearDown(terms.dispose);
    addTearDown(source.dispose);
    await pumpStops(
      tester,
      Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Read '),
            TextSpan(text: 'the ', recognizer: terms),
            TextSpan(
              text: 'terms',
              style: const TextStyle(fontWeight: FontWeight.w700),
              recognizer: terms,
            ),
            const TextSpan(text: ' or '),
            TextSpan(text: 'the source', recognizer: source),
          ],
        ),
      ),
    );

    for (var link = 0; link < 2; link++) {
      await pressOn(tester, LogicalKeyboardKey.tab);
      await pressOn(tester, LogicalKeyboardKey.enter);
    }

    expect(opened, ['terms', 'source']);
    expect(ringed, paints..rrect());
  });

  group('Given words with a link to the terms and one to the source,', () {
    late List<String> opened;

    Widget words(List<String> links) => Text.rich(
      TextSpan(
        children: [
          for (final link in links) ...[
            const TextSpan(text: 'See '),
            TextSpan(
              text: link,
              recognizer: TapGestureRecognizer()
                ..onTap = () => opened.add(link),
            ),
          ],
        ],
      ),
    );

    setUp(() => opened = []);

    testWidgets(
      'when Tab comes on the first, it is taken out of them and Enter is pressed, '
      'then neither is opened, and nothing is ringed.',
      (tester) async {
        final links = ValueNotifier(['the terms', 'the source']);
        addTearDown(links.dispose);
        await pumpStops(
          tester,
          ValueListenableBuilder(
            valueListenable: links,
            builder: (context, links, _) => words(links),
          ),
        );
        final [on] = await tab(tester);

        links.value = ['the source'];
        await settle(tester);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(on, 'the terms');
        expect(opened, isEmpty);
        expect(ringed, isNot(paints..rrect()));
      },
    );

    testWidgets(
      'when Tab comes on the first, another comes after them and Enter is pressed, '
      'then the first is opened.',
      (tester) async {
        final links = ValueNotifier(['the terms', 'the source']);
        addTearDown(links.dispose);
        await pumpStops(
          tester,
          ValueListenableBuilder(
            valueListenable: links,
            builder: (context, links, _) => words(links),
          ),
        );
        await tab(tester);

        links.value = ['the terms', 'the source', 'the notices'];
        await settle(tester);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(opened, ['the terms']);
      },
    );
  });

  testWidgets(
    'Given a box, and a list whose chosen row is far past those built, '
    'when Tab sets off for that row and the box is clicked before the list is there, '
    'then the box has the keys.',
    (tester) async {
      await pumpStops(
        tester,
        Column(
          children: [
            const TextField(autofocus: true),
            SizedBox(
              height: 200,
              child: CustomScrollView(
                slivers: [
                  GlideList(
                    selected: const ValueKey('Row 50'),
                    children: [
                      for (var at = 1; at <= 60; at++) _row('Row $at'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
      final box = tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode;

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.tap(find.byType(TextField));
      await settle(tester);

      expect(box.hasPrimaryFocus, isTrue);
    },
  );

  group('Given a button that opens a sheet of two over the window,', () {
    Future<void> show(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) =>
              HearsMenuKeys(child: KeyStops(child: child!)),
          home: Material(
            child: Column(
              children: [
                Popover(
                  anchor: (context, toggle) =>
                      _button('New team', onPressed: toggle),
                  panel: (context, close) => SheetPanel(
                    width: 300,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        _button('Start', onPressed: close),
                        _button('Cancel', onPressed: close),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 200),
                _button('Behind'),
              ],
            ),
          ),
        ),
      );
      await tab(tester);
      await pressOn(tester, LogicalKeyboardKey.enter);
    }

    testWidgets('when it is opened by Enter and Tab pressed three times, '
        'then Tab goes round in the sheet.', (tester) async {
      await show(tester);

      expect(await tab(tester, times: 3), ['Start', 'Cancel', 'Start']);
    });

    testWidgets('when it is opened by Enter and closed from its second, '
        'then the keyboard is on the button that opened it.', (tester) async {
      await show(tester);
      await tab(tester, times: 2);

      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(find.text('Start'), findsNothing);
      expect(keysOn(tester), 'New team');
    });
  });

  testWidgets('Given a button built by hand beside words, '
      'when Tab comes on it, '
      'then a screen reader hears the keyboard on it, by its own name alone.', (
    tester,
  ) async {
    await pumpStops(
      tester,
      Row(
        children: [
          const Text('Saved'),
          TouchTarget.heard(child: _byHand('Undo')),
        ],
      ),
    );

    await tab(tester);

    expect(heardKeyed(), ['Undo']);
  });

  testWidgets(
    "Given a row that's pressed, with a Mark in it that takes only what it draws, "
    'when Tab comes on the Mark, '
    'then a screen reader hears the keyboard on what it found there before, by its name and its press.',
    (tester) async {
      const mark = ValueKey('mark');
      await pumpStops(
        tester,
        Control(
          onTap: () {},
          child: Row(
            children: [
              const Text('picker.dart'),
              Control(
                key: mark,
                label: 'Mark',
                touches: false,
                onTap: () {},
                child: const SizedBox.square(dimension: 24),
              ),
            ],
          ),
        ),
      );
      final (:node, name: _, pressed: _, keyed: _) = heardAt(
        tester,
        find.byKey(mark),
      );

      await tabToNamed(tester, 'Mark');

      expect(heardAt(tester, find.byKey(mark)), (
        node: node,
        name: 'Mark',
        pressed: true,
        keyed: true,
      ));
    },
  );

  testWidgets('Given a Copy that shows and goes beside words, '
      'when Tab comes on it, '
      'then a screen reader hears the keyboard on it, by its own name alone.', (
    tester,
  ) async {
    await pumpStops(
      tester,
      Row(
        children: [
          const Text('Saved'),
          Control(
            shown: true,
            label: 'Copy',
            onTap: () {},
            child: const SizedBox.square(dimension: 24),
          ),
        ],
      ),
    );

    await tab(tester);

    expect(heardKeyed(), ['Copy']);
  });

  group('Given a More that opens a menu of Rename and Delete,', () {
    Future<void> show(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => HearsMenuKeys(
            child: KeyStops(child: EscapeKeys(child: child!)),
          ),
          home: Material(
            child: Align(
              alignment: Alignment.topLeft,
              child: Popover(
                anchor: (context, toggle) => _button('More', onPressed: toggle),
                panel: (context, close) => MenuPanel(
                  children: [
                    MenuItem(label: 'Rename', onTap: close),
                    MenuItem(label: 'Delete', onTap: close),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('when Tab comes on it, '
        'then a screen reader hears the keyboard on it alone.', (tester) async {
      await show(tester);

      await tab(tester);

      expect(heardKeyed(), ['More']);
    });

    testWidgets('when Tab comes on it and Enter is pressed, '
        "then a screen reader hears the keyboard on the menu's Rename alone.", (
      tester,
    ) async {
      await show(tester);

      await tab(tester);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(heardKeyed(), ['Rename']);
    });

    testWidgets('when Tab comes on it, Enter is pressed and then Escape, '
        'then a screen reader hears the keyboard on it alone again.', (
      tester,
    ) async {
      await show(tester);

      await tab(tester);
      await pressOn(tester, LogicalKeyboardKey.enter);
      await pressOn(tester, LogicalKeyboardKey.escape);

      expect(heardKeyed(), ['More']);
    });

    testWidgets(
      'when Tab comes on it, Enter is pressed and Rename picked by Enter, '
      'then a screen reader hears the keyboard on it alone again.',
      (tester) async {
        await show(tester);

        await tab(tester);
        await pressOn(tester, LogicalKeyboardKey.enter);
        await pressOn(tester, LogicalKeyboardKey.enter);

        expect(find.byType(MenuPanel), findsNothing);
        expect(heardKeyed(), ['More']);
      },
    );
  });

  group(
    'Given a menu opened by a key on a box you write in, Find, with Rename under it, and a typed in Find,',
    () {
      late ValueNotifier<double> width;

      setUp(() => width = ValueNotifier(200));

      tearDown(() => width.dispose());

      Future<void> show(WidgetTester tester) async {
        final find = FocusNode(debugLabel: 'Find');
        addTearDown(find.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => HearsMenuKeys(
              child: KeyStops(child: EscapeKeys(child: child!)),
            ),
            home: Material(
              child: Align(
                alignment: Alignment.topLeft,
                child: Popover(
                  anchor: (context, toggle) =>
                      _button('More', onPressed: toggle),
                  panel: (context, close) => MenuPanel(
                    children: [
                      ValueListenableBuilder(
                        valueListenable: width,
                        builder: (context, width, _) => SizedBox(
                          width: width,
                          child: Material(
                            type: MaterialType.transparency,
                            child: TextField(
                              focusNode: find,
                              decoration: const InputDecoration(
                                labelText: 'Find',
                              ),
                            ),
                          ),
                        ),
                      ),
                      MenuItem(label: 'Rename', onTap: close),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tab(tester);
        await pressOn(tester, LogicalKeyboardKey.enter);
        find.requestFocus();
        await waitOut(tester);
        await pressOn(tester, LogicalKeyboardKey.keyA);
      }

      testWidgets('when ↓ is pressed, '
          'then a screen reader hears the keyboard on Rename alone.', (
        tester,
      ) async {
        await show(tester);
        final before = heardKeyed();

        await pressOn(tester, LogicalKeyboardKey.arrowDown);

        expect((before.single, heardKeyed().single), ('Find', 'Rename'));
      });

      testWidgets(
        'when ↓ is pressed and Find is then drawn wider, '
        'then in that very frame a screen reader hears the keyboard on Rename alone.',
        (tester) async {
          await show(tester);
          await pressOn(tester, LogicalKeyboardKey.arrowDown);
          final was = tester.getSize(find.byType(TextField)).width;

          width.value = 2 * was;
          await tester.pump();

          expect(
            tester.getSize(find.byType(TextField)).width,
            greaterThan(was),
          );
          expect(heardKeyed(), ['Rename']);
        },
      );

      testWidgets('when ↓ is pressed and then b is typed, '
          'then a screen reader hears the keyboard in Find alone again.', (
        tester,
      ) async {
        await show(tester);

        await pressOn(tester, LogicalKeyboardKey.arrowDown);
        await pressOn(tester, LogicalKeyboardKey.keyB);

        expect(heardKeyed(), ['Find']);
      });
    },
  );

  testWidgets(
    'Given a note that is no button on Android, '
    'when Tab comes on it, '
    "then the platform is told of the note's own node, which says it has the keyboard.",
    (tester) async {
      final told = <int>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
        SystemChannels.accessibility,
        (event) async {
          if (event case {'type': 'focus', 'nodeId': final int node}) {
            told.add(node);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler(SystemChannels.accessibility, null),
      );
      await pumpStops(
        tester,
        KeyList.whole(child: _Note('First', onPress: (_) {})),
      );

      await tab(tester);

      final keyed = screenReaderNodes().singleWhere(
        (node) =>
            node.getSemanticsData().flagsCollection.isFocused ==
            Tristate.isTrue,
      );
      expect(told, [keyed.id]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('Given a terminal between two buttons, '
      'when Tab comes on it and Enter is pressed, '
      'then it is ringed first, and has the keys then.', (tester) async {
    final keys = FocusNode(debugLabel: 'Terminal');
    addTearDown(keys.dispose);
    await pumpStops(
      tester,
      Column(
        children: [
          _button('Before'),
          TakesKeys.byEnter(
            onEnter: keys.requestFocus,
            child: Focus(
              focusNode: keys,
              child: Semantics(
                label: 'Terminal',
                child: const ColoredBox(
                  color: Colors.black,
                  child: SizedBox(width: 300, height: 100),
                ),
              ),
            ),
          ),
          _button('After'),
        ],
      ),
    );
    await tab(tester, times: 2);
    final inside = keys.hasFocus;
    expectRing(tester, find.byType(TakesKeys));

    await pressOn(tester, LogicalKeyboardKey.enter);

    expect((inside, keys.hasFocus), (false, true));
  });
}
