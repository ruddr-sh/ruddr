/// Ruddr's page kit (S208; pages.md, *Ruddr pages first, in the app's
/// look*): the app's tokens in both themes, its fonts, the frame of a page
/// and the pieces a page needs, so that an agent's page reads as part of
/// the app. The one kit: the server serves it at [kitAddress] wherever a
/// page shows, the Markdown page takes its tokens and fonts, and the app's
/// fake draws it. Apart from the client's main library, as it holds no
/// protocol.
///
/// The frame and its classes are design/shell/app.css's, without its
/// drawings of the app, and the template's script is design/_template's.
/// A page links the kit live, so a change here restyles every page, old
/// versions too: its class names stay.
library;

import 'dart:convert';

import 'page_loads.dart';

/// Where a page links the kit, from the root of whatever serves it: the
/// app's page view, on the desktop and the phone, and the server's page
/// pictures answer it with [kitStyle]. A version never copies it, as it
/// keeps only what a page loads by a relative address; opened from disk,
/// it reaches nothing, and the baked [kitBase] draws the page.
const kitAddress = '/ruddr/kit.css';

/// The id of the template's baked base ([kitTemplate]), the style its
/// live link sets aside once the kit loads.
const kitBaseId = 'ruddr-kit-base';

/// Whether the file at [path] is a Markdown file, which the server draws as
/// a page in the kit's look (pages.md, *A Markdown file is a page*), and
/// whose bar in the app names its path (L259).
bool isMarkdownFile(String path) =>
    RegExp(r'\.(md|markdown)$', caseSensitive: false).hasMatch(path);

/// What a Markdown file's page lets its browser do (S959): run no script, as
/// none it holds is Ruddr's, open no frame or object, send no form, and take no
/// other place for the page's own. So what the server's drawing of it would miss
/// of a script a file brings runs nothing. The script that takes your notes and
/// your edits is the view's, which puts it on each page by itself, whatever the
/// page's policy.
const markdownPolicy =
    "script-src 'none'; object-src 'none'; frame-src 'none'; "
    "form-action 'none'; base-uri 'none'";

/// Where a page finds the app's letters (A633), beside the kit, from the
/// root of whatever serves it: Geist for its text, JetBrains Mono for code
/// (chat.md, JetBrains Mono for code). The app's page view, on the desktop
/// and the phone, and the server's page pictures answer it with [kitFaces],
/// from the app's own files, so nothing Ruddr draws asks anybody outside
/// for them. Opened from disk, it reaches nothing, and the page has the
/// system's letters.
const kitFonts = '/ruddr/fonts.css';

/// The app's files [kitFaces] draws with, under its `assets/fonts/`, each by
/// the address a page loads it at.
const kitLetters = {
  '/ruddr/fonts/Geist-Regular.ttf': 'geist/Geist-Regular.ttf',
  '/ruddr/fonts/Geist-Medium.ttf': 'geist/Geist-Medium.ttf',
  '/ruddr/fonts/Geist-SemiBold.ttf': 'geist/Geist-SemiBold.ttf',
  '/ruddr/fonts/GeistMono-Regular.ttf': 'geist_mono/GeistMono-Regular.ttf',
  '/ruddr/fonts/GeistMono-Medium.ttf': 'geist_mono/GeistMono-Medium.ttf',
  '/ruddr/fonts/GeistMono-SemiBold.ttf': 'geist_mono/GeistMono-SemiBold.ttf',
  '/ruddr/fonts/JetBrainsMono-Regular.ttf':
      'jetbrains_mono/JetBrainsMono-Regular.ttf',
  '/ruddr/fonts/JetBrainsMono-Medium.ttf':
      'jetbrains_mono/JetBrainsMono-Medium.ttf',
  '/ruddr/fonts/Literata-Italic.ttf': 'literata/Literata-Italic.ttf',
};

/// The stylesheet at [kitFonts]: the app's families, a page's own too where
/// it asks Google for one of them ([withOwnLetters]). A page loads the files
/// of those it draws in alone.
const kitFaces = '''
@font-face { font-family: "Geist"; font-weight: 400; src: url("fonts/Geist-Regular.ttf") format("truetype"); }
@font-face { font-family: "Geist"; font-weight: 500; src: url("fonts/Geist-Medium.ttf") format("truetype"); }
@font-face { font-family: "Geist"; font-weight: 600; src: url("fonts/Geist-SemiBold.ttf") format("truetype"); }
@font-face { font-family: "Geist Mono"; font-weight: 400; src: url("fonts/GeistMono-Regular.ttf") format("truetype"); }
@font-face { font-family: "Geist Mono"; font-weight: 500; src: url("fonts/GeistMono-Medium.ttf") format("truetype"); }
@font-face { font-family: "Geist Mono"; font-weight: 600; src: url("fonts/GeistMono-SemiBold.ttf") format("truetype"); }
@font-face { font-family: "JetBrains Mono"; font-weight: 400; src: url("fonts/JetBrainsMono-Regular.ttf") format("truetype"); }
@font-face { font-family: "JetBrains Mono"; font-weight: 500; src: url("fonts/JetBrainsMono-Medium.ttf") format("truetype"); }
@font-face { font-family: "Literata"; font-style: italic; font-weight: 400; src: url("fonts/Literata-Italic.ttf") format("truetype"); }
''';

/// The families of [kitFaces], each with the one slant it's in, as Google's
/// `ital` names it: 0 upright, 1 italic.
const _slants = {
  'Geist': '0',
  'Geist Mono': '0',
  'JetBrains Mono': '0',
  'Literata': '1',
};

/// [text], a page's or a stylesheet's as [isPage] says, with the app's
/// letters, at [kitFonts], wherever it loads them from Google ([loadsIn]), as
/// the kit and every page from before A633 do, and any page an agent draws may:
/// by the families an address asks for, whatever weights and sizes it names.
/// One that asks for a family Ruddr lacks goes to Google whole. With nothing of
/// its own left to ask Google for, a page doesn't greet it either, ahead of
/// what a stylesheet beside it loads: that has its letters here too, or meets
/// Google by itself. It's as it's served: its file stays as its agent has it,
/// and so do its words.
///
/// What it loads from the root, as the kit at [kitAddress], it loads under
/// [root], the start of every address of what serves it, `/` and a name, where
/// it has one (A740).
String withOwnLetters(String text, {required bool isPage, String root = ''}) {
  final underRoot = root.isNotEmpty && text.contains(_kitFolder);
  if (!underRoot && !_googles.any(text.contains)) return text;
  final loads = loadsIn(text, isPage: isPage);
  final asks = loads.any(
    (load) => _asksGoogle(load) && !_greets(load) && !_isOurs(load),
  );
  return edited(text, [
    for (final load in loads)
      if (_greets(load)) ...[
        if (load.tag case (:final start, :final end)? when !asks)
          (start: start, end: end, text: ''),
      ] else if (_isOurs(load))
        (start: load.start, end: load.end, text: '$root$kitFonts')
      else if (underRoot && _isFromRoot(load))
        (
          start: load.start,
          end: load.end,
          text: '$root${text.substring(load.start, load.end).trim()}',
        ),
  ]);
}

/// Where the kit and the letters stand, from the root of what serves them.
const _kitFolder = '/ruddr/';

/// Whether [load] is from the root of what serves the page, on no host.
bool _isFromRoot(PageLoad load) =>
    load.address.startsWith('/') && !load.address.startsWith('//');

/// Google's hosts of letters: of the stylesheets that name them, and of their
/// files.
const _googles = ['fonts.googleapis.com', 'fonts.gstatic.com'];

bool _asksGoogle(PageLoad load) =>
    _googles.contains(Uri.tryParse(load.address)?.host);

/// Whether [load] only has the page meet Google ahead of what it loads there.
bool _greets(PageLoad load) =>
    load.rel.isNotEmpty &&
    load.rel.every(const {'preconnect', 'dns-prefetch'}.contains) &&
    _asksGoogle(load);

/// Whether Ruddr has every family [load] asks Google for.
bool _isOurs(PageLoad load) {
  final asked = Uri.tryParse(load.address);
  if (asked?.host != _googles.first || asked!.path != '/css2') return false;
  final families = asked.queryParametersAll['family'] ?? const [];
  return families.isNotEmpty && families.every(_has);
}

/// Whether Ruddr has [family] as Google's address names it, as
/// `Literata:ital,opsz,wght@1,7..72,400`: in the slant it's asked for.
bool _has(String family) {
  final [name, ...rest] = family.split(':');
  final [axes, ...values] = rest.join(':').split('@');
  final at = axes.split(',').indexOf('ital');
  final slants = at == -1
      ? {'0'}
      : {
          for (final value in values.join().split(';'))
            value.split(',').elementAtOrNull(at),
        };
  return slants.length == 1 && slants.single == _slants[name];
}

/// The kit's and a Markdown page's loads of their letters, each as an app
/// from before A633 has it, at Google.
const _fontsAtGoogle =
    'https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600'
    '&family=JetBrains+Mono:wght@400;500&display=swap';

/// [text], a page's or a stylesheet's as [isPage] says, as a server gives it to
/// an app from before A633, which has no letters at [kitFonts]: it loads them
/// from Google ([loadsIn]), as that app's pages always did.
/// It goes, with the endpoints' `hasLetters`, once no app older than 1.1.0
/// is left, nor one of 1.1.0's own installs from before it.
String withGooglesLetters(String text, {required bool isPage}) =>
    !text.contains(kitFonts)
    ? text
    : edited(text, [
        for (final load in loadsIn(text, isPage: isPage))
          if (load.address == kitFonts)
            (
              start: load.start,
              end: load.end,
              text: load.tag == null
                  ? _fontsAtGoogle
                  : _fontsAtGoogle.replaceAll('&', '&amp;'),
            ),
      ]);

// palette.dart's colours, written by ruddr_flutter/tool/kit_tokens.dart: never typed.
/// The light theme's colours, from the app's palette.
const _lightColours = '''
  --page: #FFFFFF;
  --surface: #F4F4F6;
  --hover: #F4F4F6;
  --hover-raised: #E8E8EB;
  --well: #EEEFF2;
  --line: rgba(25, 26, 30, .09);
  --line-2: rgba(25, 26, 30, .18);
  --ink: #191A1E;
  --ink-2: #494B54;
  --ink-3: #646773;
  --ink-4: #818391;
  --accent: #F7A400;
  --on-accent: #191A1E;
  --accent-soft: rgba(247, 164, 0, .16);
  --negative: #B3261E;
  --negative-soft: rgba(179, 38, 30, .09);
  --positive: #3FA45F;
  --positive-soft: rgba(63, 164, 95, .14);
  --code: #1F64C8;
  --shadow-1: 0 1px 2px rgba(25, 26, 30, .08);
  --shadow-2: 0 12px 32px rgba(25, 26, 30, .12), 0 2px 6px rgba(25, 26, 30, .08);
''';

/// The dark theme's colours, from the app's palette.
const _darkColours = '''
    --page: #0C0D0F;
    --surface: #191A1E;
    --hover: #191A1E;
    --hover-raised: #222328;
    --well: #141517;
    --line: rgba(244, 244, 246, .08);
    --line-2: rgba(244, 244, 246, .16);
    --ink: #F4F4F6;
    --ink-2: #ADAEB7;
    --ink-3: #888B98;
    --ink-4: #6A6D7B;
    --accent: #F7A400;
    --on-accent: #191A1E;
    --accent-soft: rgba(247, 164, 0, .13);
    --negative: #FF8A7A;
    --negative-soft: rgba(255, 138, 122, .12);
    --positive: #5CC27E;
    --positive-soft: rgba(92, 194, 126, .14);
    --code: #82B4F2;
    --shadow-1: 0 1px 2px rgba(0, 0, 0, .4);
    --shadow-2: 0 12px 32px rgba(0, 0, 0, .5), 0 2px 6px rgba(0, 0, 0, .35);
''';
// End of palette.dart's colours.

/// The dark theme's tokens, which the system's dark and a page's
/// `data-theme="dark"` both take.
const _darkTokens =
    '''
$_darkColours    color-scheme: dark;
''';

/// The kit's own tokens, typed, as palette.dart has no field for them:
/// the pins, the type, the shapes and the curve.
const _kitOwnTokens = '''
  --pin-bg: var(--ink); --pin-ink: var(--page);
  --font-ui: "Geist", ui-sans-serif, system-ui, -apple-system, "Segoe UI", sans-serif;
  --font-code: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  --font-mono: var(--font-code);
  --fs-xs: 11px; --fs-s: 12.5px; --fs-m: 13.5px; --fs-l: 15px;
  --r-control: 6px; --r-card: 10px; --r-float: 12px;
  --ease: cubic-bezier(.2, 0, 0, 1);
''';

/// The app's tokens, light and dark, as app.css has them, their colours
/// palette.dart's: the dark as the system asks, unless a page's
/// `data-theme` says. The one source of the Markdown page's look and the
/// kit's.
const kitTokens =
    '''
:root {
$_lightColours$_kitOwnTokens  color-scheme: light;
}
@media (prefers-color-scheme: dark) {
  :root:not([data-theme="light"]) {
$_darkTokens  }
}
:root[data-theme="dark"] {
$_darkTokens}
''';

/// The kit's base, which a page from [kitTemplate] bakes in: its letters,
/// its tokens and its frame, as design pages have it: the eyebrow, title,
/// lede and sections, the stage with its state tabs, and the rules under
/// each drawing with their pins.
const kitBase =
    '''
@import url("$kitFonts");
$kitTokens
html { background: var(--page); }
body { margin: 0; background: var(--page); color: var(--ink); font: 400 15px/1.6 var(--font-ui); -webkit-font-smoothing: antialiased; }
/* A drawing's states switch with the attribute. */
[hidden] { display: none !important; }
.dp { max-width: 1400px; margin: 0 auto; padding-block: 56px 96px; padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); }
.dp-col { max-width: 760px; margin-inline: auto; }
.dp-col a, .dp-notes a { color: inherit; text-decoration: underline; text-decoration-color: var(--accent); text-underline-offset: 3px; }
.dp-col a:hover, .dp-notes a:hover { text-decoration-thickness: 2px; }
.dp-col code, .dp-notes code, .dp-foot code { padding: 2px 5px; border-radius: 4px; background: var(--surface); font: 500 13px/1 var(--font-mono); }
.dp h1 { margin: 0 0 12px; font: 600 30px/1.2 var(--font-ui); letter-spacing: -.01em; text-wrap: balance; }
.dp h2 { margin: 0 0 4px; font: 600 19px/1.3 var(--font-ui); text-wrap: balance; }
.dp h3 { margin: 0; font: 600 16px/1.4 var(--font-ui); text-wrap: balance; }
.dp p { margin: 0; }
.dp-eyebrow { display: flex; align-items: center; gap: 9px; margin-bottom: 10px !important; font: 500 12px/1.3 var(--font-ui); letter-spacing: .08em; text-transform: uppercase; color: var(--ink-3); }
.dp-eyebrow::before { content: ""; width: 8px; height: 8px; border-radius: 50%; background: var(--accent); }
.dp-lede { max-width: 62ch; color: var(--ink-2); }
.dp-meta { margin-top: 14px !important; font-size: 13.5px; color: var(--ink-3); }
.dp-legend { display: flex; flex-wrap: wrap; gap: 8px 22px; margin-top: 16px; font-size: 13.5px; color: var(--ink-3); }
.dp-legend > span { display: inline-flex; align-items: center; gap: 8px; }
.ex-tag { display: inline-block; padding: 3px 7px; border-radius: 999px; background: var(--pin-bg); color: var(--pin-ink); font: 600 9.5px/1 var(--font-mono); letter-spacing: .02em; text-transform: lowercase; vertical-align: 1px; }
/* Sections, each a drawing on its stage with its state tabs */
.dp-sec { margin-top: 64px; scroll-margin-top: 12px; }
.dp-sec-h { display: flex; flex-wrap: wrap; align-items: baseline; gap: 6px 14px; }
.dp-sub { font-size: 14px; color: var(--ink-3); }
.dp-sec-h + .dp-sub { max-width: 80ch; margin-top: 4px; }
.dp-size { font: 500 12.5px var(--font-mono); color: var(--ink-3); }
.dp-tabbar { display: flex; flex-wrap: wrap; align-items: center; gap: 10px 20px; margin-top: 16px; }
.dp-grp { display: inline-flex; flex-wrap: wrap; align-items: center; gap: 4px; }
.dp-grp > span { margin-right: 6px; font: 600 11px/1 var(--font-ui); letter-spacing: .08em; text-transform: uppercase; color: var(--ink-3); }
.dp-tab { height: 30px; padding: 0 12px; border: 0; border-radius: 999px; background: var(--surface); color: var(--ink-2); font: 500 13px/1 var(--font-ui); cursor: pointer; transition: background 160ms var(--ease); }
.dp-tab:hover { background: var(--hover-raised); color: var(--ink); }
.dp-tab[aria-selected="true"] { background: var(--ink); color: var(--page); }
.dp-tab:focus-visible { outline: 2px solid var(--ink); outline-offset: 2px; }
.dp-tab.ctx { background: transparent; box-shadow: inset 0 0 0 1px var(--line-2); }
.dp-zoom { display: inline-flex; align-items: center; gap: 8px; margin-left: auto; font: 500 12px var(--font-mono); color: var(--ink-3); }
.dp-stage { margin-top: 14px; padding: 18px; overflow: auto; border-radius: 16px; background-color: var(--surface); background-image: radial-gradient(var(--line-2) 1px, transparent 1.3px); background-size: 18px 18px; }
.dp-fit { position: relative; width: calc(var(--w) * var(--k, 1) * 1px); height: calc(var(--h) * var(--k, 1) * 1px); margin: 0 auto; }
.dp-fit > * { position: absolute; top: 0; left: 0; transform: scale(var(--k, 1)); transform-origin: 0 0; }
/* The drawing lays out at its stage's own width, padding included, then scales; a drawing's own width still wins,
   as :where weighs nothing. */
:where(.dp-fit) > * { width: calc(var(--w) * 1px); box-sizing: border-box; }
/* Pins: a rule's number on its drawing, and listed under it */
.pt { position: relative; }
.pin { position: absolute; z-index: 40; top: -10px; left: -10px; display: grid; place-items: center; width: 22px; height: 22px; border-radius: 50%; background: var(--pin-bg); color: var(--pin-ink); font: 600 11.5px/1 var(--font-mono); font-style: normal; box-shadow: 0 0 0 2px var(--pin-ink), 0 2px 8px rgba(0, 0, 0, .28); pointer-events: none; }
.pin.r { left: auto; right: -10px; }
.pin.in { top: 4px; left: 4px; }
.pin.inr { top: 4px; left: auto; right: 4px; }
.pin.st { position: static; flex: none; box-shadow: none; }
.dp-notes { display: grid; grid-template-columns: minmax(0, 1.2fr) minmax(0, 1fr); gap: 22px 48px; margin-top: 22px; }
.dp-notes h3 { margin: 0 0 12px; font: 600 11px/1.3 var(--font-ui); letter-spacing: .08em; text-transform: uppercase; color: var(--ink-3); }
.dp-rules, .dp-checked { display: grid; gap: 10px; margin: 0; padding: 0; list-style: none; }
.dp-rules li { display: grid; grid-template-columns: 22px minmax(0, 1fr); align-items: start; gap: 12px; max-width: 74ch; font-size: 14px; color: var(--ink-2); }
.dp-rules li.nn::before { content: "–"; justify-self: center; color: var(--ink-3); }
.dp-checked li { position: relative; max-width: 74ch; padding-left: 24px; font-size: 13.5px; color: var(--ink-3); }
.dp-checked li::before { content: "✓"; position: absolute; top: 0; left: 0; font: 600 13px/1.6 var(--font-mono); color: var(--positive); }
.dp-checked li.nv::before { content: "?"; color: var(--ink-3); }
.dp-phone { display: grid; grid-template-columns: minmax(0, 476px) minmax(0, 1fr); align-items: start; gap: 28px 48px; margin-top: 14px; }
.dp-phone .dp-stage { margin-top: 0; }
.dp-phone .dp-notes { grid-template-columns: minmax(0, 1fr); margin-top: 0; }
.dp-foot { margin-top: 64px; padding-top: 16px; border-top: 1px solid var(--line); font-size: 13.5px; color: var(--ink-3); }
@media (max-width: 1000px) { .dp-phone { grid-template-columns: minmax(0, 1fr); } }
@media (max-width: 860px) { .dp-notes { grid-template-columns: minmax(0, 1fr); } .dp-zoom { margin-left: 0; } }
@media (max-width: 520px) { .dp { padding-block: 32px 72px; } .dp h1 { font-size: 25px; } }
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after { animation: none !important; transition: none !important; scroll-behavior: auto !important; }
}
''';

/// The kit a page links live, at [kitAddress]: [kitBase], then the pieces
/// a page needs, as design/pages/kit.html draws them: tables, chips,
/// callouts, code and cards.
const kitStyle =
    '''
$kitBase/* The pages' own pieces */
.mono { font-family: var(--font-mono); }
.dim { color: var(--ink-3); }
.grow { flex: 1 1 auto; min-width: 0; }
.tbl { width: 100%; margin-top: 18px; border-collapse: collapse; font-size: var(--fs-s); }
.tbl th { padding: 0 8px 6px; border-bottom: 1px solid var(--line-2); font-size: var(--fs-xs); font-weight: 600; text-align: left; color: var(--ink-3); }
.tbl td { padding: 7px 8px; border-bottom: 1px solid var(--line); color: var(--ink); }
.tbl td.dim { color: var(--ink-3); }
.tbl .n { text-align: right; font-family: var(--font-mono); font-variant-numeric: tabular-nums; }
.chip { display: inline-block; padding: 2px 7px; border-radius: 5px; background: var(--hover); color: var(--ink-2); font-size: var(--fs-xs); line-height: 1.45; white-space: nowrap; }
.chip.on { background: var(--accent-soft); color: var(--ink); }
.callout { display: flex; align-items: flex-start; gap: 10px; margin-top: 16px; padding: 10px 12px; border-radius: var(--r-card); background: var(--surface); font-size: var(--fs-s); color: var(--ink-2); }
.callout b:not(.pin) { font-weight: 600; color: var(--ink); }
pre.code { box-sizing: border-box; width: fit-content; max-width: 100%; margin: 16px 0 0; padding: 7px 10px; overflow-x: auto; border-radius: 8px; background: var(--surface); box-shadow: inset 0 0 0 1px var(--line); font: 13px/1.5 var(--font-code); color: var(--ink); white-space: pre; }
pre.code code { padding: 0; background: none; font: inherit; color: inherit; }
.cards { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 14px; margin-top: 16px; }
.card { position: relative; padding: 12px 14px; border: 1px solid var(--line); border-radius: var(--r-card); background: var(--page); font-size: var(--fs-s); color: var(--ink-2); }
.card b:not(.pin) { font-size: var(--fs-m); font-weight: 600; color: var(--ink); }
''';

/// The page `ruddr page new` writes (S208): [kitBase] baked in, then the
/// kit's live link, which sets the baked base aside once it loads, so
/// wherever Ruddr shows the page the live kit alone draws it, a rule it
/// dropped gone too; where nothing answers it, as from disk, the baked
/// base stays. Then the
/// frame with a drawing's section and its states, and the pieces, for the
/// agent to fill, named [title] under its [eyebrow]; the frame's script
/// last, design/_template's: each section's state tabs, its stage's fit
/// and its address, `#<section>-<state>`, as `#drawing-one`.
String kitTemplate({required String title, required String eyebrow}) {
  const escape = HtmlEscape();
  final named = escape.convert(title);
  return '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$named</title>
<!-- Ruddr's kit (ruddr page new): its base baked in, so the page keeps the app's look opened from disk, then the kit
     itself, live from Ruddr, which sets the baked base aside once it loads wherever Ruddr shows the page. Keep both,
     and draw with the kit's classes: the frame's (dp-…, pin), and the pieces' (tbl, chip, callout, code, cards and
     card). -->
<style id="$kitBaseId">
$kitBase</style>
<link rel="stylesheet" href="$kitAddress" onload="document.getElementById('$kitBaseId').disabled = true">
<style>
  /* This page's own pieces go here, named so they don't meet the kit's. */
</style>
</head>
<body>
<main class="dp">
  <header class="dp-col">
    <p class="dp-eyebrow">${escape.convert(eyebrow)}</p>
    <h1>$named</h1>
    <p class="dp-lede">What the page shows, in a sentence or two.</p>
  </header>

  <!-- A drawing: its states as tabs, its stage fitted to the window, its rules pinned under it. data-states
       are its states, data-def the first shown, data-w its drawing's width; its address is #<its id>-<state>, as
       #drawing-two, which a link or a question's --at names. -->
  <section class="dp-sec" id="drawing" data-states="one two" data-def="one" data-w="1180">
    <div class="dp-sec-h"><h2>A drawing</h2><span class="dp-size">what it draws</span></div>
    <div class="dp-tabbar" role="tablist" aria-label="A drawing">
      <div class="dp-grp"><span>1 · Its states</span><button class="dp-tab" role="tab" data-go="one">One</button><button class="dp-tab" role="tab" data-go="two">Two</button></div>
      <div class="dp-zoom"><span>100%</span><button class="dp-tab" data-zoom>Real size</button></div>
    </div>
    <div class="dp-stage"><div class="dp-fit" style="--w:1180;--h:200"><div style="padding: 28px">
      <div class="card pt" data-on="one"><b class="pin">1</b><b>State one</b><br>What the drawing shows in it.</div>
      <div class="card pt" data-on="two"><b class="pin">2</b><b>State two</b><br>What changes in it.</div>
    </div></div></div>
    <div class="dp-notes">
      <div><h3>How it behaves</h3><ol class="dp-rules">
        <li><b class="pin st">1</b><span>A rule, short, under the drawing it pins.</span></li>
        <li><b class="pin st">2</b><span>Another.</span></li>
      </ol></div>
      <div></div>
    </div>
  </section>

  <!-- The pieces, in the reading column. -->
  <section class="dp-sec dp-col" id="pieces">
    <div class="dp-sec-h"><h2>The pieces</h2></div>
    <table class="tbl">
      <tr><th>Unit</th><th>What</th><th>Lane</th><th>Commit</th></tr>
      <tr><td class="mono">S1</td><td>What it does</td><td><span class="chip on">standard</span></td><td class="mono dim">0000000</td></tr>
      <tr><td class="mono">L1</td><td>What it does</td><td><span class="chip">light</span></td><td class="mono dim">0000000</td></tr>
    </table>
    <div class="callout"><span><b>A callout</b> says what to see first.</span></div>
    <pre class="code"><code>ruddr page open &lt;file&gt; --topic &lt;topic&gt;</code></pre>
    <div class="cards">
      <div class="card"><b>A card</b><br>What it holds.</div>
      <div class="card"><b>Another</b><br>What it holds.</div>
    </div>
  </section>
</main>

<script>
$_frameScript</script>
</body>
</html>
''';
}

/// The frame's script, design/_template's for every section: its state
/// tabs, its stage's fit, and its address, `#<section>-<state>`, as
/// `#drawing-one`.
const _frameScript = r'''
(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => Array.from(r.querySelectorAll(s));
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const has = (list, s) => list != null && list.split(' ').includes(s);
  const secs = $$('.dp-sec[data-states]').map((sec) => ({
    sec, states: sec.dataset.states.split(' '), def: sec.dataset.def, w: Number(sec.dataset.w || 0),
    stage: $('.dp-stage', sec), box: $('.dp-fit', sec), zl: $('.dp-zoom span', sec), zb: $('[data-zoom]', sec), full: false,
  }));
  function show(S, s, opt = {}) {
    if (!S.states.includes(s)) s = S.def;
    for (const el of $$('[data-on],[data-off]', S.sec)) {
      el.toggleAttribute('hidden', (el.dataset.on != null && !has(el.dataset.on, s)) || has(el.dataset.off, s));
    }
    for (const b of $$('[data-go]', S.sec)) b.setAttribute('aria-selected', String(b.dataset.go === s));
    if (opt.hash) { try { history.replaceState(null, '', '#' + S.sec.id + '-' + s); } catch (e) { /* the frame may refuse */ } }
    if (opt.scroll) S.sec.scrollIntoView({ behavior: reduce ? 'auto' : 'smooth', block: 'start' });
  }
  function fit(S) {
    if (!S.box || !S.w) return;
    const cs = getComputedStyle(S.stage);
    const avail = S.stage.clientWidth - parseFloat(cs.paddingLeft) - parseFloat(cs.paddingRight);
    const k = S.full ? 1 : Math.max(0.25, Math.min(1, avail / S.w));
    S.box.style.setProperty('--k', String(k));
    if (S.zl) S.zl.textContent = Math.round(k * 100) + '%';
    if (S.zb) { S.zb.hidden = !S.full && k >= 1; S.zb.textContent = S.full ? 'Fit' : 'Real size'; }
  }
  document.addEventListener('click', (e) => {
    const t = e.target;
    if (!(t instanceof Element)) return;
    const S = secs.find((x) => x.sec.contains(t));
    if (!S) return;
    if (t.closest('[data-zoom]')) { S.full = !S.full; fit(S); return; }
    const go = t.closest('[data-go]');
    if (go) show(S, go.dataset.go, { hash: true });
  });
  for (const S of secs) {
    show(S, S.def);
    fit(S);
    if ('ResizeObserver' in window && S.stage) new ResizeObserver(() => fit(S)).observe(S.stage);
  }
  addEventListener('resize', () => secs.forEach(fit));
  // The section whose id and a - start the address, the longest when two ids start alike; the rest is its state.
  const fromHash = () => {
    const at = location.hash.slice(1);
    const S = secs.filter((x) => at.startsWith(x.sec.id + '-')).sort((x, y) => y.sec.id.length - x.sec.id.length)[0];
    if (S) show(S, at.slice(S.sec.id.length + 1), { scroll: true });
  };
  fromHash();
  addEventListener('hashchange', fromHash);
})();
''';
