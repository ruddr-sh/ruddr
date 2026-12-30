import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/page_kit.dart' show kitTokens, markdownPolicy;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageNoteClick;

import 'chromium.dart';

// Words selected on a page and the note on them (docs.md, *A note on
// words*), as the app's script shows them in headless Chromium.

/// Design page 73's "Depends on": a heading over a list of two rules, each
/// its name in bold, then what it says.
const dependsOn = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Decisions</title>
<style>
body { margin: 0; padding: 56px 40px; font: 15px/1.6 sans-serif; }
ul { width: 640px; }
</style></head>
<body><h2>Depends on</h2>
<ul>
<li id="card"><strong>The card opens the decision</strong>: a decision opens from its chat's card.</li>
<li id="needs"><strong>Needs you is what blocks</strong>: waiting decisions sit there, Not blocking ones apart.</li>
</ul></body></html>
''';

/// A Markdown file's page as the server draws it (`markdown_page.dart`):
/// [body], its blocks, in a `main.md` at the reading width, under the page's
/// own policy, in the kit's tokens and the look of `markdownPageStyle` that
/// matters here, its strong words letting a click through to their line or
/// block.
String markdownPage(String body) =>
    '''
<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="$markdownPolicy">
<title>Decisions</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
${kitTokens}html, body { margin: 0; background: var(--page); }
.md { box-sizing: border-box; max-width: 760px; margin: 0 auto; padding: 26px 28px 48px;
      font: 14.5px/1.6 var(--font-ui); color: var(--ink-2); }
.md h2 { margin: 26px 0 10px; font-size: 18px; line-height: 1.3; font-weight: 600; color: var(--ink); }
.md ul { margin: 0 0 12px; padding-left: 20px; list-style: disc; }
.md li::marker { color: var(--ink-3); }
.md li { margin: 0 0 8px; }
.md li ul { margin: 6px 0 0; }
.md strong { font-weight: 600; color: var(--ink); }
.md code { font: 13px/1.4 var(--font-code); color: var(--code); }
.md :is(strong, b, em, i, code, span) { pointer-events: none; }
</style></head>
<body>
<main class="md">
$body
</main>
</body></html>
''';

/// The same rules as a Markdown file's, as the server draws it: a
/// heading, then a list whose item holds the two rules in a list of its
/// own, with no ids.
final markdownDependsOn = markdownPage('''
<h2>Depends on</h2>
<ul>
<li><strong>The shell</strong>, <code>docs/features/shell.md</code>:
<ul>
<li><strong>The card opens the decision</strong>: a decision opens from its chat's card.</li>
<li><strong>Needs you is what blocks</strong>: waiting decisions sit there, Not blocking ones apart.</li>
</ul>
</li>
</ul>''');

/// [markdownDependsOn]'s next version: a rule before "The card opens the
/// decision", which says more before its words.
final markdownMoved = markdownPage('''
<h2>Depends on</h2>
<ul>
<li><strong>The shell</strong>, <code>docs/features/shell.md</code>:
<ul>
<li><strong>Needs you comes first</strong>: what waits on you leads the list.</li>
<li><strong>The card opens the decision</strong>: as before, a decision opens from its chat's card.</li>
<li><strong>Needs you is what blocks</strong>: waiting decisions sit there, Not blocking ones apart.</li>
</ul>
</li>
</ul>''');

/// [markdownDependsOn]'s rule "The card opens the decision", and the next,
/// by their selectors, and by their paths as the app's script writes them.
const cardRule = 'main > ul > li > ul > li:nth-child(1)';
const needsRule = 'main > ul > li > ul > li:nth-child(2)';
const cardRulePath =
    'html > body:nth-child(2) > main:nth-child(1) > ul:nth-child(2) > '
    'li:nth-child(1) > ul:nth-child(3) > li:nth-child(1)';
const needsRulePath =
    'html > body:nth-child(2) > main:nth-child(1) > ul:nth-child(2) > '
    'li:nth-child(1) > ul:nth-child(3) > li:nth-child(2)';

/// [markdownMoved]'s rule "The card opens the decision", where it went.
const movedCardRule = 'main > ul > li > ul > li:nth-child(2)';

/// The layer as the app puts it while note n1, on "opens from its chat's
/// card" in [markdownDependsOn]'s rule "The card opens the decision", is
/// open beside the page: the note, whose place it follows, and the ring on its
/// words.
const noteOnWords = <String, Object?>{
  'follows': true,
  'notes': [
    {
      'id': 'n1',
      'path': cardRulePath,
      'text':
          "The card opens the decision: a decision opens from its chat's card.",
      'words': {'text': "opens from its chat's card", 'start': 40},
    },
  ],
  'ring': {
    'path': cardRulePath,
    'text':
        "The card opens the decision: a decision opens from its chat's card.",
    'words': {'text': "opens from its chat's card", 'start': 40},
  },
};

/// Selects the words at [words], in CSS pixels, by a drag of the mouse
/// from just inside their start to just inside their end, and waits for
/// the frame that follows.
Future<void> selectByDrag(ChromiumPage page, Rect words) async {
  await page.drag(
    words.centerLeft + const Offset(1, 0),
    words.centerRight - const Offset(1, 0),
  );
  await page.nextFrame();
}

/// The words the page's selection holds, as its text; empty for none.
Future<String> selectedText(ChromiumPage page) async =>
    await page.evaluate('getSelection().toString()') as String;

/// The ground the page's selection takes in the element at [selector], as
/// the page computes it.
Future<String> selectionGround(ChromiumPage page, String selector) async =>
    await page.evaluate(
          'getComputedStyle(document.querySelector(${jsonEncode(selector)}), '
          "'::selection').backgroundColor",
        )
        as String;

/// Where the Note chip stands, in CSS pixels; null while it doesn't show.
Future<Rect?> chipRect(ChromiumPage page) async {
  final rect = await page.evaluate('''(() => {
    const layer = document.querySelector('ruddr-layer');
    const chip = layer && layer.shadowRoot.querySelector('.chip');
    if (!chip || getComputedStyle(chip).display === 'none') return null;
    const r = chip.getBoundingClientRect();
    return [r.left, r.top, r.right, r.bottom];
  })()''');
  if (rect is! List<Object?>) return null;
  final [left, top, right, bottom] = [
    for (final edge in rect) (edge! as num).toDouble(),
  ];
  return Rect.fromLTRB(left, top, right, bottom);
}

/// The words of the page the app's mark holds, each run of whitespace one
/// space, and the text of the element they stand in, likewise; null while
/// none are marked.
Future<({String words, String inside})?> markedWords(ChromiumPage page) async {
  final marked = await page.evaluate('''(() => {
    const mark = CSS.highlights.get('ruddr-words');
    const range = mark && [...mark][0];
    if (!range) return null;
    let el = range.commonAncestorContainer;
    if (el.nodeType !== 1) el = el.parentElement;
    const norm = (s) => s.replace(/\\s+/g, ' ').trim();
    return [norm(range.toString()), norm(el.textContent)];
  })()''');
  if (marked is! List<Object?>) return null;
  return (words: marked[0]! as String, inside: marked[1]! as String);
}

/// The text of the nearest element [selector] finds around the app's mark,
/// each run of whitespace one space, as the rule a mark in bold words
/// stands in; null while none are marked.
Future<String?> markedWithin(ChromiumPage page, String selector) async =>
    await page.evaluate('''(() => {
      const mark = CSS.highlights.get('ruddr-words');
      const range = mark && [...mark][0];
      if (!range) return null;
      let el = range.commonAncestorContainer;
      if (el.nodeType !== 1) el = el.parentElement;
      const around = el.closest(${jsonEncode(selector)});
      return around && around.textContent.replace(/\\s+/g, ' ').trim();
    })()''')
        as String?;

/// Where the mark starts in its element's text, each run of whitespace
/// one space; null while none are marked.
Future<int?> markedStart(ChromiumPage page) async =>
    await page.evaluate('''(() => {
      const mark = CSS.highlights.get('ruddr-words');
      const range = mark && [...mark][0];
      if (!range) return null;
      let el = range.commonAncestorContainer;
      if (el.nodeType !== 1) el = el.parentElement;
      const before = document.createRange();
      before.setStart(el, 0);
      before.setEnd(range.startContainer, range.startOffset);
      return before.toString().replace(/\\s+/g, ' ').replace(/^ /, '').length;
    })()''')
        as int?;

/// Whether the ring stands around an element of the page.
Future<bool> ringShows(ChromiumPage page) async =>
    await page.evaluate('''(() => {
      const layer = document.querySelector('ruddr-layer');
      const ring = layer && layer.shadowRoot.querySelector('.ring');
      return !!ring && getComputedStyle(ring).display !== 'none';
    })()''')
        as bool;

/// Where the page last told the app note [id] stands, in CSS pixels; null
/// for nowhere.
Future<Rect?> notePlace(ChromiumPage page, String id) async {
  final places = await page.sent('ruddrPlaces');
  final rect = switch (places.lastOrNull) {
    {'notes': final Map<String, Object?> notes} => notes[id],
    _ => null,
  };
  if (rect is! List<Object?>) return null;
  final [left, top, width, height] = [
    for (final value in rect) (value! as num).toDouble(),
  ];
  return Rect.fromLTWH(left, top, width, height);
}

/// The ends of the chip's moves under way, in milliseconds from their
/// start: one as it fades in, none as it shows at once.
Future<List<double>> chipMoves(ChromiumPage page) async => [
  for (final end
      in await page.evaluate('''(() => {
        const chip = document.querySelector('ruddr-layer').shadowRoot.querySelector('.chip');
        return chip.getAnimations().filter((a) => a.playState === 'running')
          .map((a) => a.effect.getComputedTiming().endTime);
      })()''')
          as List<Object?>)
    (end! as num).toDouble(),
];

/// Stands above [words], clear of them by less than its own height, and
/// in from their start.
Matcher standsAbove(Rect words) => predicate<Rect?>(
  (chip) =>
      chip != null &&
      chip.bottom <= words.top &&
      words.top - chip.bottom < chip.height &&
      chip.left > words.left &&
      chip.left < words.right,
  'above $words, in from their start',
);

/// Puts the app's layer on the page as [spec] has it, as the app does.
Future<Object?> putLayer(ChromiumPage page, Map<String, Object?> spec) =>
    page.evaluate('__ruddr.layer(${jsonEncode(spec)})');

/// The last note the app heard of, from what the script [sent] it as
/// `ruddrNote`, read as the app's page reads it ([PageNoteClick.fromJson]):
/// its element's path and text, and the words it is on and where they
/// start, null for a note on the whole element; null for none.
({String path, String text, String? words, int? start})? noteOf(
  List<Object?> sent,
) => switch (sent.lastOrNull) {
  final Map<String, dynamic> json => switch (PageNoteClick.fromJson(json)) {
    final note => (
      path: note.path,
      text: note.text,
      words: note.words?.text,
      start: note.words?.start,
    ),
  },
  _ => null,
};

/// The layer's notes that the last note [sent] says it takes in; null for no
/// note.
List<String>? takenInBy(List<Object?> sent) => switch (sent.lastOrNull) {
  final Map<String, dynamic> json => PageNoteClick.fromJson(json).takesIn,
  _ => null,
};

/// [rect], each edge to the tenth of a pixel the script tells places in.
Matcher toTheTenth(Rect rect) => predicate<Rect?>(
  (told) =>
      told != null &&
      [
        (told.left, rect.left),
        (told.top, rect.top),
        (told.right, rect.right),
        (told.bottom, rect.bottom),
      ].every((edge) => (edge.$1 - edge.$2).abs() <= 0.1),
  '$rect to the tenth of a pixel',
);
