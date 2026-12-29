import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/keys_sheet.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageKey, SiteKey;
import 'package:ruddr_flutter/src/shell/window_keys.dart'
    show KeyLine, Keys, KeysPlace;

import '../support/app.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/sign_in.dart';
import '../support/system.dart';
import '../support/threads.dart' show iconNamed;
import 'mac_keys_test.dart' show mac;
import 'window_keys_test.dart'
    show clickComposer, narrowTo500, openDesignPages, withAllDoors;

// Keys (A394; navigation.md, *Ctrl+/ opens Keys*; small-r2/p2 A, p4 B;
// design page 97 v4, *Keys*): Ctrl+/ shows every key the app has, by where
// it works, in Changes' frame over the window, wherever the focus is: the
// box, a terminal, a page's view, which hands it on. Keys in the R's menu
// opens it too. Esc, its × or a click outside close it, as Changes.

/// Keys' sheet, while it shows.
final keysSheet = find.byType(KeysSheet);

/// [place]'s group on Keys' sheet.
Finder groupOf(KeysPlace place) => find.byWidgetPredicate(
  (widget) => widget is KeysGroup && widget.place == place,
);

/// How many rows under its place's head show [line]'s words, and the keys
/// the row ends in while one does.
({int rows, String? keys}) shownLine(WidgetTester tester, KeyLine line) {
  final words = find.descendant(
    of: groupOf(line.place),
    matching: find.text(line.words),
  );
  final rows = words.evaluate().length;
  if (rows != 1) return (rows: rows, keys: null);
  final row = find.ancestor(of: words, matching: find.byType(Row)).first;
  final texts = tester.widgetList<Text>(
    find.descendant(of: row, matching: find.byType(Text)),
  );
  return (rows: rows, keys: texts.last.data);
}

/// The keys the row of [words] ends in, on Keys' sheet.
String? keysOf(WidgetTester tester, String words) => shownLine(
  tester,
  Keys.lines.singleWhere((line) => line.words == words),
).keys;

/// Presses Ctrl+/, or ⌘/ with [command], and lets the sheet come to rest.
Future<void> pressShowKeys(WidgetTester tester, {bool command = false}) async {
  await pressKey(
    tester,
    LogicalKeyboardKey.slash,
    ctrl: !command,
    command: command,
  );
  await settle(tester);
}

void main() {
  testWidgets(
    'Given Design pages open on the desktop, its composer holding the cursor, '
    'when Ctrl+/ is pressed, '
    "then Keys' sheet shows.",
    (tester) async {
      await openDesignPages(tester, withAllDoors());
      await clickComposer(tester);

      await pressShowKeys(tester);

      expect(keysSheet, findsOneWidget);
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, a terminal of yours that Ctrl+Shift+` started holding the keys, '
    'when Ctrl+/ is pressed, '
    "then Keys' sheet shows, and nothing goes to the terminal.",
    (tester) async {
      final backend = withAllDoors()..startedName = 'zsh';
      await openDesignPages(tester, backend);
      await pressKey(
        tester,
        LogicalKeyboardKey.backquote,
        ctrl: true,
        shift: true,
      );
      await deliver(tester);
      await letPageSettle(tester);

      await pressShowKeys(tester);

      expect(
        (
          sheet: keysSheet.evaluate().length,
          typed: backend.typedInYours(backend.chatTerminals.last.address),
        ),
        (sheet: 1, typed: ''),
      );
    },
  );

  testWidgets(
    'Given Design pages open in a desktop window narrowed to 500 points, its composer holding the cursor, '
    'when Ctrl+/ is pressed, '
    "then Keys' sheet shows.",
    (tester) async {
      await openDesignPages(tester, withAllDoors());
      await narrowTo500(tester);
      await clickComposer(tester);

      await pressShowKeys(tester);

      expect(keysSheet, findsOneWidget);
    },
  );

  testWidgets(
    'Given Design pages open in a desktop window narrowed to 500 points, its page open, '
    'when its view hands Ctrl+/ on, '
    "then Keys' sheet shows.",
    (tester) async {
      final web = await openDesignPages(tester, withAllDoors());
      await openPageIn(tester);
      await narrowTo500(tester);

      web.shown.tell(const PageKey(SiteKey.keys));
      await settle(tester);

      expect(keysSheet, findsOneWidget);
    },
  );

  group('Given Design pages open on the desktop, '
      'and a terminal of yours that Ctrl+Shift+` started, with the keys,', () {
    late FakeBackend backend;

    setUp(() => backend = withAllDoors()..startedName = 'zsh');

    Future<void> openTheTerminal(WidgetTester tester) async {
      await openDesignPages(tester, backend);
      await pressKey(
        tester,
        LogicalKeyboardKey.backquote,
        ctrl: true,
        shift: true,
      );
      await deliver(tester);
      await letPageSettle(tester);
    }

    /// Presses Escape, and lets what it moves come to rest.
    Future<void> pressEscape(WidgetTester tester) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
    }

    /// How many of Keys' sheets show.
    int sheets() => keysSheet.evaluate().length;

    testWidgets(
      'when Ctrl+/ opens Keys and Escape closes it, twice, '
      "then Keys' sheet shows on each Ctrl+/ and is gone after each Escape (the owner on A394, round 4).",
      (tester) async {
        await openTheTerminal(tester);

        final shown = <int>[];
        for (var time = 0; time < 2; time++) {
          await pressShowKeys(tester);
          shown.add(sheets());
          await pressEscape(tester);
          shown.add(sheets());
        }

        expect(shown, [1, 0, 1, 0]);
      },
    );

    testWidgets(
      'when Ctrl+/ opens Keys and Escape closes it, twice, and x is typed after, '
      'then the terminal gets x alone, no Escape, its keys back (the owner on A394, round 4).',
      (tester) async {
        await openTheTerminal(tester);

        for (var time = 0; time < 2; time++) {
          await pressShowKeys(tester);
          await pressEscape(tester);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.keyX, character: 'x');
        await deliver(tester);

        expect(backend.typedInYours(backend.chatTerminals.last.address), 'x');
      },
    );

    /// Opens Keys with Ctrl+/, starts its close with Escape, and opens it
    /// again with Ctrl+/ a frame into the close, while it still shows,
    /// which it says.
    Future<int> reopenDuringTheClose(WidgetTester tester) async {
      await pressShowKeys(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final closing = sheets();
      await pressShowKeys(tester);
      return closing;
    }

    testWidgets(
      'when Ctrl+/ opens Keys, Escape starts its close, Ctrl+/ opens it again during the close, Escape closes it, and Ctrl+/ and Escape open and close it once more, '
      "then Keys' sheet shows through the close and on each Ctrl+/, and is gone after each Escape that closes it (the owner on A394, round 4).",
      (tester) async {
        await openTheTerminal(tester);

        final shown = [await reopenDuringTheClose(tester), sheets()];
        await pressEscape(tester);
        shown.add(sheets());
        await pressShowKeys(tester);
        shown.add(sheets());
        await pressEscape(tester);
        shown.add(sheets());

        expect(shown, [1, 1, 0, 1, 0]);
      },
    );

    testWidgets(
      'when Ctrl+/ opens Keys, Escape starts its close, Ctrl+/ opens it again during the close, Escape closes it, Ctrl+/ and Escape open and close it once more, and x is typed after, '
      'then the terminal gets x alone, no Escape, its keys back (the owner on A394, round 4).',
      (tester) async {
        await openTheTerminal(tester);

        await reopenDuringTheClose(tester);
        await pressEscape(tester);
        await pressShowKeys(tester);
        await pressEscape(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyX, character: 'x');
        await deliver(tester);

        expect(backend.typedInYours(backend.chatTerminals.last.address), 'x');
      },
    );
  });

  test(
    "Given the keys Keys declares in window_keys.dart, "
    'when the keys its lines name are read, '
    "then each key it declares is named once, and Ctrl+F twice, for a list's Find and a chat's (small-r7/p2 A), so that a key with no line, or a line naming another key in its place, fails here (the coordinator on A394, 5).",
    () {
      final source = File('lib/src/shell/window_keys.dart').readAsStringSync();
      final from = source.indexOf('abstract final class Keys {');
      final body = source.substring(from, source.indexOf('\n}\n', from));
      final declared = [
        for (final key in RegExp(
          r'^  static (?:const (\w+) =|(?:SingleActivator|CharacterActivator|'
          r'ShortcutActivator) get (\w+))',
          multiLine: true,
        ).allMatches(body))
          key.group(1) ?? key.group(2)!,
      ];
      final linesFrom = body.indexOf('static List<KeyLine> get lines');

      final named = [
        for (final keys in RegExp(
          r'\[([^\[\]]*)\]\)',
        ).allMatches(body.substring(linesFrom)))
          for (final key in keys.group(1)!.split(','))
            if (key.trim().isNotEmpty) key.trim(),
      ]..sort();

      expect(named, [...declared, 'find']..sort());
    },
  );

  test(
    "Given the app's code in lib, "
    'when it is read for the keys it binds with Ctrl or ⌘, '
    'then none is bound outside Keys in window_keys.dart, but copy, paste, select all, Escape, Enter and the arrows, which every app has alike (L529).',
    () {
      // What every app does alike, with Ctrl or ⌘ or none.
      const alike = {
        'keyC',
        'keyV',
        'keyA',
        'escape',
        'enter',
        'numpadEnter',
        'arrowUp',
        'arrowDown',
        'arrowLeft',
        'arrowRight',
      };
      // A key bound with the primary key, or with Ctrl or ⌘ written out.
      final bound = RegExp(
        r'primaryKey\(\s*LogicalKeyboardKey\.(\w+)'
        r'|SingleActivator\(\s*LogicalKeyboardKey\.(\w+)[^)]*'
        r'\b(?:control|meta):\s*true',
      );

      final outside = [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              file.path != 'lib/src/shell/window_keys.dart')
            for (final key in bound.allMatches(file.readAsStringSync()))
              if (!alike.contains(key.group(1) ?? key.group(2)))
                '${file.path}: ${key.group(1) ?? key.group(2)}',
      ];

      expect(outside, isEmpty);
    },
  );

  testWidgets('Given Design pages open on the desktop, its page in the panel, '
      'when its view hands Ctrl+/ on, '
      "then Keys' sheet shows.", (tester) async {
    final web = await openDesignPages(tester, withAllDoors());
    await openPageIn(tester);

    web.shown.tell(const PageKey(SiteKey.keys));
    await settle(tester);

    expect(keysSheet, findsOneWidget);
  });

  group('Given Design pages open on the desktop,', () {
    testWidgets(
      'when Ctrl+/ is pressed, '
      "then each of Keys' lines shows once, under its place's head, its words ending in its keys.",
      (tester) async {
        await openDesignPages(tester, withAllDoors());

        await pressShowKeys(tester);

        expect(
          {for (final line in Keys.lines) line.words: shownLine(tester, line)},
          {
            for (final line in Keys.lines)
              line.words: (rows: 1, keys: line.named),
          },
        );
      },
    );

    testWidgets(
      'when Ctrl+/ is pressed, '
      "then Show the keys reads Ctrl+/, New note Ctrl+Shift+N, the chat's four doors Ctrl+1 to 4 on one line, and Show every key ?.",
      (tester) async {
        await openDesignPages(tester, withAllDoors());

        await pressShowKeys(tester);

        expect(
          (
            keys: keysOf(tester, 'Show the keys'),
            note: keysOf(tester, 'New note'),
            doors: keysOf(tester, 'Pages, Decisions, Threads, Code'),
            every: keysOf(tester, 'Show every key'),
          ),
          (
            keys: 'Ctrl+/',
            note: 'Ctrl+Shift+N',
            doors: 'Ctrl+1 to 4',
            every: '?',
          ),
        );
      },
    );

    testWidgets(
      'when Ctrl+/ is pressed, '
      'then from its first frame the sheet stands at its full size, above where it rests.',
      (tester) async {
        await openDesignPages(tester, withAllDoors());

        await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
        await tester.pump();
        final first = tester.getRect(keysSheet);
        await settle(tester);
        final rest = tester.getRect(keysSheet);

        expect(
          (size: first.size, above: first.top < rest.top),
          (size: rest.size, above: true),
        );
      },
    );

    testWidgets(
      'when Ctrl+/ is pressed, '
      "then the sheet comes down a step at each frame, and rests within motion.md's limit.",
      (tester) async {
        await openDesignPages(tester, withAllDoors());

        await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
        await tester.pump();
        final tops = [
          tester.getRect(keysSheet).top,
          ...await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(keysSheet).top,
          ),
        ];
        final still = !moving(tester);
        final rest = tester.getRect(keysSheet).top;

        expect(tops, stepsEachFrameTo(rest));
        expect(still, isTrue);
      },
    );
  });

  testWidgets(
    'Given Design pages open on the desktop, the system turning animations off, '
    'when Ctrl+/ is pressed, '
    'then in one frame the sheet stands where it rests.',
    (tester) async {
      setReducedMotion(tester);
      await openDesignPages(tester, withAllDoors());

      await pressKey(tester, LogicalKeyboardKey.slash, ctrl: true);
      await tester.pump();
      final first = tester.getRect(keysSheet);
      await tester.pump(motionLimit);

      expect(first, tester.getRect(keysSheet));
    },
  );

  group("Given Keys' sheet open over Design pages on the desktop,", () {
    testWidgets('when Escape is pressed, '
        'then it closes.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await pressShowKeys(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(keysSheet, findsNothing);
    });

    testWidgets('when its × is clicked, '
        'then it closes.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await pressShowKeys(tester);

      await tester.tap(
        find.descendant(of: keysSheet, matching: iconNamed('Close')),
      );
      await settle(tester);

      expect(keysSheet, findsNothing);
    });

    testWidgets('when the window outside it is clicked, '
        'then it closes.', (tester) async {
      await openDesignPages(tester, withAllDoors());
      await pressShowKeys(tester);

      await tester.tapAt(const Offset(40, 760));
      await settle(tester);

      expect(keysSheet, findsNothing);
    });
  });

  testWidgets("Given Design pages open on the desktop and the R's menu risen, "
      'when its Keys is clicked, '
      "then Keys' sheet shows, and the R's menu is gone (small-r2/p4 B).", (
    tester,
  ) async {
    await openDesignPages(tester, withAllDoors());
    await clickAndSettle(tester, theR);

    await clickAndSettle(tester, inAccountMenu(find.text('Keys')));

    expect(
      (sheet: keysSheet.evaluate().length, menu: accountMenu.evaluate().length),
      (sheet: 1, menu: 0),
    );
  });

  testWidgets(
    "Given Design pages open on a Mac's desktop, "
    'when ⌘/ is pressed, '
    "then Show the keys reads ⌘/, New note ⇧⌘N, and the chat's four doors ⌘1 to ⌘4.",
    (tester) async {
      await openDesignPages(tester, withAllDoors());

      await pressShowKeys(tester, command: true);

      expect(
        (
          keys: keysOf(tester, 'Show the keys'),
          note: keysOf(tester, 'New note'),
          doors: keysOf(tester, 'Pages, Decisions, Threads, Code'),
        ),
        (keys: '⌘/', note: '⇧⌘N', doors: '⌘1 to ⌘4'),
      );
    },
    variant: mac,
  );
}
