import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/painting.dart' show Offset, Rect, Size;
import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';
import '../support/page_words.dart';
import 'page_hover_test.dart'
    show clicksCounted, countClicks, menusTaken, takeMenus;

// A finger held on a page, on the phone (L56, A582): a long press notes what
// it's on, on Android, whose web view tells it by a context menu, and on an
// iPhone, whose WebKit tells none; and words selected with the system's
// handles take the Note chip. In headless Chromium, which opens no menu for a
// finger held down either, with the script built as the app builds it for
// each phone, and its timers passed by the test.

/// A phone's page: a paragraph, a link, a drawing, a box to write in and a
/// drawing with no ids, taller than its window.
const _harbor = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>The harbor</title>
<style>
body { margin: 0; padding: 200px 20px 1200px; font: 17px/1.5 sans-serif; }
svg { display: block; }
</style></head>
<body>
<p id="crates">The crew counts each crate before the tide turns, and a lamp marks the quay for boats that come late.</p>
<p>See <a id="timetable" href="#boats">the timetable</a> for the boats.</p>
<svg width="300" height="90"><circle id="lamp" cx="60" cy="45" r="30"/></svg>
<p><input id="crew" value="Ana and Rui"></p>
<svg width="300" height="60"><rect x="10" y="10" width="120" height="40"/></svg>
</body></html>
''';

/// A phone's page of five lines, set to its [edge], left or right.
String _quays(String edge) =>
    '''
<!doctype html>
<style>p { margin: 12px 0; line-height: 40px; text-align: $edge; }</style>
<p id="crates">The morning tide<br>is turning as<br>the first ships<br>come into view<br>near the harbor.</p>
''';

/// The paragraph's words.
const _crates =
    'The crew counts each crate before the tide turns, and a lamp marks the quay for boats that come late.';

const _window = Size(400, 700);

/// A long press's time.
const _held = kLongPressTimeout;

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<ChromiumPage> show(TargetPlatform phone, {Size size = _window}) {
    debugDefaultTargetPlatformOverride = phone;
    return chromium.show(_harbor, bridged: true, holdTimers: true, size: size);
  }

  /// The iPhone's page of five lines, set to its [edge], in a window of
  /// [size], until the test ends.
  Future<ChromiumPage> showLines(String edge, Size size) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final page = await chromium.show(
      _quays(edge),
      bridged: true,
      holdTimers: true,
      size: size,
    );
    addTearDown(page.close);
    return page;
  }

  group("Given an agent's page on an iPhone,", () {
    late ChromiumPage page;

    setUp(() async => page = await show(TargetPlatform.iOS));

    tearDown(() => page.close());

    test('when a finger is held on a paragraph for a long press, '
        'then the app hears a note on the paragraph, on no words.', () async {
      await page.fingerDown((await page.rectOf('#crates')).center);
      await page.elapse(_held);

      expect(noteOf(await page.sent('ruddrNote')), (
        path: '#crates',
        text: _crates,
        words: null,
        start: null,
      ));
    });

    test('when a finger is held on a shape of a drawing for a long press, '
        'then the app hears a note on the shape.', () async {
      await page.fingerDown((await page.rectOf('#lamp')).center);
      await page.elapse(_held);

      expect(await _noted(page), ['#lamp']);
    });

    test(
      'when a finger is held for a long press on a shape with no id and no words, '
      'then the app hears a note that leads to that shape on a PC too.',
      () async {
        await page.fingerDown((await page.rectOf('rect')).center);
        await page.elapse(_held);
        final [path] = await _noted(page);
        debugDefaultTargetPlatformOverride = null;
        final onPc = await chromium.show(_harbor);
        addTearDown(onPc.close);

        expect(
          await onPc.evaluate("document.querySelector('$path')?.localName"),
          'rect',
        );
      },
    );

    test('when a finger lifts from a paragraph a moment short of a long press, '
        'then the app hears no note.', () async {
      await page.fingerDown((await page.rectOf('#crates')).center);
      await page.elapse(_held - const Duration(milliseconds: 1));
      await page.fingerUp();
      await page.elapse(_held);

      expect(await _noted(page), isEmpty);
    });

    group('when a finger is held on a link for a long press and lifts,', () {
      setUp(() async {
        await countClicks(page, '#timetable');
        await page.fingerDown((await page.rectOf('#timetable')).center);
        await page.elapse(_held);
        await page.fingerUp();
        await page.nextFrame();
      });

      test('then the app hears a note on the link.', () async {
        expect(await _noted(page), ['#timetable']);
      });

      test(
        'then the link hears no click, which would have the page follow it.',
        () async {
          expect(await clicksCounted(page), 0);
        },
      );
    });

    test('when a link is tapped after a long press on it, '
        "then the link hears the tap's click.", () async {
      await countClicks(page, '#timetable');
      final link = (await page.rectOf('#timetable')).center;
      await page.fingerDown(link);
      await page.elapse(_held);
      await page.fingerUp();
      await page.tap(link);
      await page.until('window.pageClicks', what: 'the click');

      expect(await clicksCounted(page), 1);
    });

    test('when a finger on a paragraph moves 40 px down within a long press, '
        'then the app hears no note.', () async {
      final from = (await page.rectOf('#crates')).center;
      await page.fingerDown(from);
      await page.fingerMoves(from + const Offset(0, 40));
      await page.elapse(_held);

      expect(await _noted(page), isEmpty);
    });

    test('when the page scrolls under a finger within a long press, '
        'then the app hears no note.', () async {
      await page.fingerDown((await page.rectOf('#crates')).center);
      await page.evaluate('scrollTo(0, 60)');
      await page.nextFrame();
      await page.elapse(_held);

      expect(await _noted(page), isEmpty);
    });

    test('when a second finger comes down for a pinch within a long press, '
        'then the app hears no note.', () async {
      final first = (await page.rectOf('#crates')).center;
      await page.fingerDown(first);
      await page.fingerDown(first + const Offset(0, 90), beside: first);
      await page.elapse(_held);

      expect(await _noted(page), isEmpty);
    });

    test(
      'when a finger is held in a box of the page for a long press, '
      "then the app hears no note, as the press is the system's, which pastes there.",
      () async {
        await page.fingerDown((await page.rectOf('#crew')).center);
        await page.elapse(_held);

        expect(await _noted(page), isEmpty);
      },
    );

    group('when the page takes a paragraph\'s context menu for itself, '
        'and a finger is held on the paragraph for a long press,', () {
      setUp(() async {
        await takeMenus(page, '#crates');
        await page.fingerDown((await page.rectOf('#crates')).center);
        await page.elapse(_held);
      });

      test('then the page is told of the menu once.', () async {
        expect(await menusTaken(page), 1);
      });

      test('then the app hears no note.', () async {
        expect(await _noted(page), isEmpty);
      });
    });

    test(
      "when the browser's own selecting is drawn over words of the paragraph, none being selected yet, "
      'then it selects none.',
      () async {
        await page.drag(
          (await page.rectOfWords('#crates', 'counts')).centerLeft,
          (await page.rectOfWords('#crates', 'crate')).centerRight,
        );

        expect(await selectedText(page), '');
      },
    );

    group('when "crate" in a paragraph is tapped twice,', () {
      setUp(() => _tapTwice(page, 'crate'));

      test('then the word is selected.', () async {
        expect(await selectedText(page), 'crate');
      });

      test(
        "then the Note chip stands by the word, clear of the handles and of the system's menu, over it or under it.",
        () async {
          expect(
            await chipRect(page),
            _clearOf(await page.rectOfWords('#crates', 'crate')),
          );
        },
      );

      test('then the app hears no note.', () async {
        expect(await _noted(page), isEmpty);
      });
    });

    test(
      'when "crate" in a paragraph is tapped twice, and the browser\'s own selecting is drawn on to "before", '
      'then the words up to there are selected.',
      () async {
        await _tapTwice(page, 'crate');
        final before = await page.rectOfWords('#crates', 'before');
        await page.click(before.centerRight - const Offset(1, 0), shift: true);

        expect(await selectedText(page), 'crate before');
      },
    );

    group(
      "when the page takes every context menu on its window, and a finger is held on a paragraph for a long press,",
      () {
        setUp(() async {
          await _takeEveryMenu(page);
          await page.fingerDown((await page.rectOf('#crates')).center);
          await page.elapse(_held);
        });

        test('then the page is told of the menu once.', () async {
          expect(await menusTaken(page), 1);
        });

        test('then the app hears no note.', () async {
          expect(await _noted(page), isEmpty);
        });
      },
    );

    test(
      'when the page takes every touch on a paragraph for itself, and a finger is held on it for a long press, '
      'then the app hears no note.',
      () async {
        await page.evaluate("""(() => {
          document.querySelector('#crates')
            .addEventListener('touchstart', (e) => e.preventDefault());
          return true;
        })()""");
        await page.fingerDown((await page.rectOf('#crates')).center);
        await page.elapse(_held);

        expect(await _noted(page), isEmpty);
      },
    );

    test(
      "when the page takes a held link's context menu and selects the link's words for its own menu, "
      'then the words stay selected.',
      () async {
        await page.evaluate("""(() => {
          addEventListener('contextmenu', (e) => {
            e.preventDefault();
            getSelection().selectAllChildren(document.querySelector('#timetable'));
          });
          return true;
        })()""");
        await page.fingerDown((await page.rectOf('#timetable')).center);
        await page.elapse(_held);
        await page.fingerUp();
        await page.nextFrame();

        expect(await selectedText(page), 'the timetable');
      },
    );

    test('when a link is tapped twice, '
        'then the page hears both clicks, and no word is selected.', () async {
      await countClicks(page, '#timetable');
      final link = (await page.rectOf('#timetable')).center;
      await page.tap(link);
      await page.tap(link);
      await page.until('window.pageClicks === 2', what: 'both clicks');

      expect((await clicksCounted(page), await selectedText(page)), (2, ''));
    });

    test('when a drawing is tapped twice, '
        'then no word is selected.', () async {
      final drawing = (await page.rectOf('#lamp')).center;
      await page.tap(drawing);
      await page.tap(drawing);
      await page.nextFrame();

      expect(await selectedText(page), '');
    });
  });

  group(
    'Given an agent\'s page on an iPhone, "crate" in its paragraph selected by two taps,',
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await show(TargetPlatform.iOS);
        await _tapTwice(page, 'crate');
      });

      tearDown(() => page.close());

      group(
        "when the system's handles widen it to \"each crate before\" and the Note chip is tapped,",
        () {
          setUp(() async {
            await _widen(page, 'each crate before');
            await page.tap((await chipRect(page))!.center);
            await page.nextFrame();
          });

          test(
            'then the app hears one note, on the words as widened, which start after "The crew counts ".',
            () async {
              final sent = await page.sent('ruddrNote');

              expect(
                (sent.length, noteOf(sent)),
                (
                  1,
                  (
                    path: '#crates',
                    text: _crates,
                    words: 'each crate before',
                    start: 'The crew counts '.length,
                  ),
                ),
              );
            },
          );

          test('then the selection goes, and the chip with it.', () async {
            expect(
              (await selectedText(page), await chipRect(page)),
              ('', null),
            );
          });
        },
      );

      test(
        'when a finger is held at its end, on its handle, for a long press, '
        "then the app hears no note, as the touch is the system's.",
        () async {
          final word = await page.rectOfWords('#crates', 'crate');
          await page.fingerDown(word.bottomRight - const Offset(1, 1));
          await page.elapse(_held);

          expect(await _noted(page), isEmpty);
        },
      );

      group('when a finger is held on the drawing for a long press,', () {
        setUp(() async {
          await page.fingerDown((await page.rectOf('#lamp')).center);
          await page.elapse(_held);
          await page.fingerUp();
          await page.nextFrame();
        });

        test('then the app hears one note, on the drawing.', () async {
          expect(await _noted(page), ['#lamp']);
        });

        test('then the word is let go, and the chip goes with it.', () async {
          expect((await selectedText(page), await chipRect(page)), ('', null));
        });
      });

      test(
        'when a finger is held on a link for a long press, and the system then selects its words, '
        'then they are let go, under the note on the link.',
        () async {
          await page.fingerDown((await page.rectOf('#timetable')).center);
          await page.elapse(_held);
          await _select(page, '#timetable', 'the timetable');

          final [noted] = await _noted(page);
          expect((noted, await selectedText(page)), ('#timetable', ''));
        },
      );

      test('when the drawing is tapped, '
          'then the word is let go, and the chip goes with it.', () async {
        await _keepSelectionThroughTaps(page);
        await page.tap((await page.rectOf('#lamp')).center);
        await page.nextFrame();

        expect((await selectedText(page), await chipRect(page)), ('', null));
      });

      test(
        'when the drawing is tapped, and a finger is then held on it for a long press, '
        'then the app hears a note on the drawing.',
        () async {
          final drawing = (await page.rectOf('#lamp')).center;
          await _keepSelectionThroughTaps(page);
          await page.tap(drawing);
          await page.nextFrame();
          await page.fingerDown(drawing);
          await page.elapse(_held);

          expect(await _noted(page), ['#lamp']);
        },
      );
    },
  );

  group(
    "Given an agent's page on an iPhone, in a window that ends 30 px under its paragraph's first line,",
    () {
      late ChromiumPage page;

      setUp(
        () async =>
            page = await show(TargetPlatform.iOS, size: const Size(400, 272)),
      );

      tearDown(() => page.close());

      test(
        'when "crate" in that line is tapped twice, '
        "then the Note chip stands inside the window, clear of the handles and of the system's menu.",
        () async {
          await _tapTwice(page, 'crate');

          final chip = await chipRect(page);
          expect(chip, _clearOf(await page.rectOfWords('#crates', 'crate')));
          expect(
            (Offset.zero & const Size(400, 272)).contains(chip!.topLeft),
            isTrue,
          );
          expect(
            (Offset.zero & const Size(400, 272)).contains(chip.bottomRight),
            isTrue,
          );
        },
      );
    },
  );

  test(
    "Given an agent's page on an iPhone, five lines from its left edge that all but fill its window, "
    "when a word of the first is selected by two taps, and the system's handles widen it to all five, "
    'then the Note chip stands inside the window, clear of the handle at their end.',
    () async {
      const size = Size(400, 240);
      final page = await showLines('left', size);

      await _tapTwice(page, 'morning');
      await _selectAll(page, '#crates');

      expect(await chipRect(page), _clearOfHandle(await _lastLine(page), size));
    },
  );

  test(
    "Given an agent's page on an iPhone, five lines that end at its right edge and all but fill its window, "
    "when a word of the first is selected by two taps, and the system's handles widen it to all five, "
    'then the Note chip stands inside the window, clear of the handle at their end.',
    () async {
      const size = Size(400, 240);
      final page = await showLines('right', size);

      await _tapTwice(page, 'morning');
      await _selectAll(page, '#crates');

      expect(await chipRect(page), _clearOfHandle(await _lastLine(page), size));
    },
  );

  test(
    "Given an agent's page on an iPhone, five lines that all but fill its window, which has no room for the Note chip on either side of their end, "
    "when a word of the first is selected by two taps, and the system's handles widen it to all five, "
    'then the Note chip stands inside the window, clear of the handle at their end.',
    () async {
      const size = Size(320, 240);
      final page = await showLines('left', size);

      await _tapTwice(page, 'morning');
      await _selectAll(page, '#crates');

      expect(await chipRect(page), _clearOfHandle(await _lastLine(page), size));
    },
  );

  group("Given an agent's page on Android,", () {
    late ChromiumPage page;

    setUp(() async => page = await show(TargetPlatform.android));

    tearDown(() => page.close());

    test('when a finger is held on a paragraph past a long press, '
        'and the web view tells its context menu, '
        'then the app hears one note, on the paragraph.', () async {
      final paragraph = (await page.rectOf('#crates')).center;
      await page.fingerDown(paragraph);
      await page.elapse(_held);
      await page.longPress(paragraph);
      await page.nextFrame();

      expect(await _noted(page), ['#crates']);
    });

    group(
      'when a finger is held on "crate" in a paragraph, which the web view selects, and it tells its context menu,',
      () {
        setUp(() async {
          final word = (await page.rectOfWords('#crates', 'crate')).center;
          await page.fingerDown(word);
          await _widen(page, 'crate');
          await page.longPress(word);
          await page.nextFrame();
        });

        test(
          'then the app hears a note on the paragraph, on no words.',
          () async {
            expect(noteOf(await page.sent('ruddrNote')), (
              path: '#crates',
              text: _crates,
              words: null,
              start: null,
            ));
          },
        );

        test('then the word is let go, with no Note chip by it.', () async {
          expect((await selectedText(page), await chipRect(page)), ('', null));
        });
      },
    );

    test(
      'when the page takes every context menu on its window, and the web view tells one for a finger held on a paragraph, '
      'then the app hears no note.',
      () async {
        await _takeEveryMenu(page);
        await page.longPress((await page.rectOf('#crates')).center);
        await page.nextFrame();

        expect(await _noted(page), isEmpty);
      },
    );

    group('when the system\'s handles select "each crate" in a paragraph,', () {
      setUp(() async {
        await page.tap((await page.rectOf('#lamp')).center);
        await _widen(page, 'each crate');
      });

      test(
        "then the Note chip stands under the words, clear of the handles, the system's menu being over them.",
        () async {
          expect(
            await chipRect(page),
            _under(await page.rectOfWords('#crates', 'each crate')),
          );
        },
      );
    });

    test(
      'when the system\'s handles select "each crate" in a paragraph, and the Note chip is tapped, '
      'then the app hears one note, on those words, which start after "The crew counts ".',
      () async {
        await page.tap((await page.rectOf('#lamp')).center);
        await _widen(page, 'each crate');
        await page.tap((await chipRect(page))!.center);
        await page.nextFrame();

        final sent = await page.sent('ruddrNote');
        expect(
          (sent.length, noteOf(sent)),
          (
            1,
            (
              path: '#crates',
              text: _crates,
              words: 'each crate',
              start: 'The crew counts '.length,
            ),
          ),
        );
      },
    );
  });
}

/// The paths of the elements the app heard notes on, in turn.
Future<List<String>> _noted(ChromiumPage page) async => [
  for (final note in await page.sent('ruddrNote'))
    (note! as Map<String, Object?>)['path']! as String,
];

/// Has the page's own script take every context menu, on its window, and
/// count each, for [menusTaken].
Future<void> _takeEveryMenu(ChromiumPage page) => page.evaluate("""(() => {
      window.pageMenus = 0;
      addEventListener('contextmenu', (e) => { e.preventDefault(); window.pageMenus++; });
      return true;
    })()""");

/// Taps [word] of the paragraph twice, one tap right after the other, until
/// the word is selected and that is drawn.
Future<void> _tapTwice(ChromiumPage page, String word) async {
  final at = (await page.rectOfWords('#crates', word)).center;
  await page.tap(at);
  await page.tap(at);
  await page.until(
    "getSelection().toString() === '$word'",
    what: '"$word" to be selected',
  );
  await page.nextFrame();
}

/// Has the page's selection hold [words] of the paragraph, as the system's
/// handles do, whose touches the page is told nothing of.
Future<void> _widen(ChromiumPage page, String words) =>
    _select(page, '#crates', words);

/// Has the page's selection hold [words] of [selector]'s, as the system
/// makes one.
Future<void> _select(ChromiumPage page, String selector, String words) async {
  await page.evaluate("""(() => {
    const node = document.querySelector('$selector').firstChild;
    const at = node.nodeValue.indexOf('$words');
    getSelection().setBaseAndExtent(node, at, node, at + ${words.length});
    return true;
  })()""");
  await page.nextFrame();
}

/// Has the page's selection hold all of [selector]'s words, as the system's
/// handles do.
Future<void> _selectAll(ChromiumPage page, String selector) async {
  await page.evaluate(
    "getSelection().selectAllChildren(document.querySelector('$selector'))",
  );
  await page.nextFrame();
}

/// Where the last of the five lines stands.
Future<Rect> _lastLine(ChromiumPage page) =>
    page.rectOfWords('#crates', 'near the harbor.');

/// Has a tap leave the page's selection as it is, as WebKit's does for one a
/// script made, where Chromium's lets it go.
Future<void> _keepSelectionThroughTaps(ChromiumPage page) =>
    page.evaluate("""(() => {
      addEventListener('mousedown', (e) => e.preventDefault(), true);
      return true;
    })()""");

/// How far past the words the handles of either system reach, and an
/// iPhone's menu, over the words or under them, as each draws them.
const _handles = 16.0;
const _menu = 60.0;

/// Clear of the handles of [words] and of an iPhone's menu, on whichever
/// side of the words that stands.
Matcher _clearOf(Rect words) => predicate<Rect?>(
  (chip) =>
      chip != null &&
      (chip.top >= words.bottom + _menu || chip.bottom <= words.top - _menu),
  'clear of the handles and the menu of $words',
);

/// Inside a window of [size], clear of the handle at the end of [last], the
/// last line of the words selected.
Matcher _clearOfHandle(Rect last, Size size) => predicate<Rect?>(
  (chip) =>
      chip != null &&
      chip.left >= 0 &&
      chip.top >= 0 &&
      chip.right <= size.width &&
      chip.bottom <= size.height &&
      !chip.overlaps(
        Rect.fromLTRB(
          last.right - _handles,
          last.top,
          last.right + _handles,
          last.bottom + _handles,
        ),
      ),
  'inside $size, clear of the handle at the end of $last',
);

/// Under [words], clear of their handles, and nearer than a menu's room.
Matcher _under(Rect words) => predicate<Rect?>(
  (chip) =>
      chip != null &&
      chip.top >= words.bottom + _handles &&
      chip.top < words.bottom + _menu,
  'under $words, clear of its handles',
);
