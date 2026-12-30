import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout, kTouchSlop;

import '../model/phone_platform.dart' show isPhone;
import '../theme/motion.dart';
import 'page_web.dart' show handedKeys;
import 'window_keys.dart' show Keys;
import '../widgets/primary_key.dart';

/// The app's script on an agent's page (decisions.md, *A page in the app*;
/// pages.md, *K4's results*): a user script in the page's own world, added
/// at the document's start, since an isolated world has no bridge on
/// Windows. It talks to the app through JavaScript handlers, and the app to
/// it by calling `window.__ruddr`:
///
/// - **Notes:** with note mode on, or Ctrl held alone (⌘ where it's the
///   primary key, on macOS, as for each Ctrl here), a click pins a
///   note: the page never sees it, and the app hears `ruddrNote` with the
///   element's id-anchored path, its tag, its text, its rect, the page's
///   address with its state's name, the question whose element holds it, if
///   one does, and the layer's notes it takes in whole (A704). With either,
///   what's under the pointer takes an outline once the pointer rests on it,
///   which glides from one element to the next (A49, A51), what a scroll
///   brings under a still pointer too. Ctrl with another key is a shortcut: the
///   outline goes at once, and clicks are the page's until Ctrl is let go
///   (decisions.md, *Ctrl to note*). On the phone, a long press notes what
///   it's on, unless the page took its context menu for itself (L56). A web
///   view tells a finger held down by that menu's event, and an iPhone's
///   WebKit sends none for a touch: there the script sends it, once the
///   finger rested as long as the app's own long presses take ([_presses],
///   A582).
/// - **Notes on a file's lines** (A301; docs.md, *A Markdown file in
///   Files*): with `lines(on)`, as Files reads a Markdown file, a note is
///   on the lines of the block it's on, the innermost element naming its
///   lines (S408): what's under the pointer is that block, and a click to
///   note tells `ruddrNote` its lines with it, none where no block holds
///   it. The Note chip notes the lines of each block the selected words
///   touch, keeping no words, and a click to note inside them notes its
///   own block, as anywhere else. The layer finds a note or the ring by
///   its lines, the innermost block that holds the first of them, and
///   `go` brings it to the window's middle the same way; the ring and a
///   go on lines no block holds any more, as the file changed, land on the
///   nearest block before them (A340). While the phone's sheet stands over
///   the page's foot, the layer's `under` keeps room as tall under the
///   page's end, so that a go brings its last blocks above the sheet too.
/// - **Words you select** (docs.md, *A note on words*): a Note chip comes
///   beside them, in the layer, once the pointer lets go, and a click on
///   it notes them, as a Ctrl-click inside them does: `ruddrNote` as for
///   their element, with the words and where they start in its text, their
///   place for its rect. A Ctrl-click elsewhere notes its element, as
///   before. A note's words stay marked while it's open, in the ring's
///   place, and its place is theirs, found again by the words first. Words
///   a touch selects, with the system's handles, take the chip too, clear
///   of the handles and of the system's own menu (A582): on an iPhone, two
///   taps select a word, as a long press notes.
/// - **The layer:** the app's own, in a shadow root outside the page's
///   body, which the page's styles never reach: the ring on what you have
///   open, which glides to the next as that changes, and the outlines of
///   what changed since you last looked. No dots or markers (L47): while
///   something in the app follows them (`follows`), it tells `ruddrPlaces`,
///   where each note's and question's element is in the page's window, or that
///   it doesn't show, for the cards the app sets level with them: all of them
///   at once as the app puts the layer, then as they move (A742). While
///   nothing does, it tells `ruddrDepth` alone, how far down the page is, once
///   as it comes to rest. It follows scroll, resize, the page's own changes
///   and its states, and finds each element again as the page changes, by its
///   text first, then its path, telling the app `ruddrFound` when what it
///   finds changes, with each question's element's words.
/// - **What your scrolls draw:** `ruddrDrew`, once a scroll of yours has come to
///   rest (A746): how many of its frames stood how long, and how long it took.
/// - **Where the page is:** `ruddrAddress` as the page loads and at each
///   address it goes to, or writes itself as its tabs are picked, with the
///   state's name: the text of the page's tab for it (`[role=tab]`), as
///   design pages mark them.
/// - **Its title:** `ruddrTitle` with the document's own title, empty for
///   none, once the document's head is in and again as it changes (L286).
/// - **A box with the cursor** (L355): `ruddrBox`, whether one of the
///   page's fields has the cursor, an input you write in, a textarea or
///   what's editable, once the page is ready and again as the focus moves,
///   so that Ctrl+Enter stays the page's in it, as a box's in the app does
///   (navigation.md, *Keys for what's used most*). It can only keep the key
///   from the app, never send your notes.
/// - **The window's keys:** Ctrl+T, Ctrl+N, Ctrl+1 to 3, Ctrl+Shift+N and
///   F2 go to the app, which does what they do anywhere in the chat, and
///   Escape too once the page leaves it (navigation.md, *Doors, menus and
///   keys*, rule 5; A109), as a site's page hands them on ([handedKeys]):
///   `ruddrKey` with each one's code. The page never sees them.
/// - **Its links** (live.md, *A link on a page*; A727): the page never leaves
///   its view. A click on a link goes to the app, a middle click and a
///   Shift+click too, as a site's do ([handedKeys]), once the page and a note
///   leave it; a link to a part of the page stays the page's (`part`). A click
///   a script makes is none of yours, and goes on as any other move, a
///   script's, a form's or one a handler of the page's kept: the browser asks
///   the app of it, naming the press that began it, if any. On a Markdown
///   file's page in Files (`onLines`; docs.md, *A Markdown file in Files*;
///   A731), a link's address goes as the file has it too (`written`), and one
///   to a heading of the file itself, which the page has no id for, goes to the
///   app. A form that sends
///   elsewhere asks for a window, which carries what it sends, where the app
///   gives windows ([_windows]); on the phone, it's a move like the others, but
///   for one that posts, which goes nowhere, as Android asks the app of none.
/// - **As rendered:** `rendered()`, each element in document order, for
///   comparing two versions.
/// - **A touchpad's pans:** `pan(x, y, dx, dy)` scrolls what is under the
///   fingers by their move at once, as Edge does (L45): WebView2 eases in
///   each wheel event the app could send it instead.
/// - **Beside the margin** (L95): `scrollDown(by, glides)` scrolls the page
///   itself, as a wheel or a touchpad over the app's margin moves it;
///   `flyOn(by, speed)` flies it on after a flick there, until `land()` or
///   the page's own next touch, wheel or key (A694); and `bar(shows)` hides the page's own scrollbar while the app draws one
///   at the margin's end; `ruddrPlaces` tells how tall the page is too.
/// - **Its images** load as the page does, never lazily as you scroll near
///   them (L177), so that one with no size given moves nothing mid-scroll.
/// - **At rest** (A735): [pageRest] after your last touch of the page, what
///   moves on it with no end stands still where it is, so that a page left
///   open has the app draw nothing; your next touch has it go on from there.
/// - **Edit** (docs.md, *Read, Edit, Markdown*; A268): with `edit(on)`, a
///   click in a Markdown page's block, an element naming its lines in its
///   file (S408), tells the app `ruddrEdit` with them, and the app opens
///   it where it stands as its Markdown (`open`), styled as its composer
///   styles it, again as you type (`ruddrTyped`, `style`). Esc, or a
///   click elsewhere, closes it, telling `ruddrEdited` its words, and the
///   app draws it again from the page's Markdown (`draw`). Ctrl+S tells
///   `ruddrSave` while there's something to save.
///
/// The page's own script sees all of it, and can call the handlers itself:
/// what a note says comes from the page, not from a proven click.
String get pageScript =>
    '$_script(${jsonEncode(_times)}, ${jsonEncode(_primary)}, '
    '${jsonEncode(_presses)}, $_windows);\n'
    '${handedKeys(head: false, links: true, stays: true)}';

/// How the script tells a finger held down where the web view doesn't, as
/// WebKit's on an iPhone sends no context menu for a touch (A582): how long
/// it's held, and how far it may move, as the app's own long presses take
/// them. Null where the web view tells it, as Android's does, after the time
/// the system's settings give it.
Map<String, num>? get _presses => defaultTargetPlatform == TargetPlatform.iOS
    ? {'hold': kLongPressTimeout.inMilliseconds, 'slop': kTouchSlop}
    : null;

/// Whether a page's view gives the windows its page asks for, each a tab in
/// front: on the desktop, never on the phone (live.md, *Round 2*).
bool get _windows => !isPhone(defaultTargetPlatform);

/// The primary key, Ctrl or ⌘ on macOS (A123), as the script reads it: as
/// a pointer's or a key's event names it held, and as its key's own event
/// names it; and the key it saves with, [Keys.save]'s, as its event names
/// it (L529).
Map<String, String> get _primary => {
  ...primaryIsCommand
      ? {'held': 'metaKey', 'key': 'Meta'}
      : {'held': 'ctrlKey', 'key': 'Control'},
  'save': Keys.save.trigger.keyLabel.toLowerCase(),
};

/// How long the pointer rests on an element before the outline goes there
/// (decisions.md, *Hovering to note*), so that what it only crosses on its
/// way moves nothing.
const hoverRest = Duration(milliseconds: 80);

/// How long after your last touch of a page what moves on it with no end stands
/// still (A735): a page open beside your chat, one face bobbing on it, had the
/// app draw its whole window 53 times a second.
const pageRest = Duration(seconds: 10);

/// How often a page at rest looks for what began to move with no end since,
/// played by its own script.
const pageLook = Duration(seconds: 1);

/// The script's times, the app's own: the outline's rest, its glide over
/// motion.md's medium time, a moment's ring's fade in and out over its short
/// time (asks/p1 n3), and the page's own rest and its looks.
final _times = {
  'rest': hoverRest.inMilliseconds,
  'still': pageRest.inMilliseconds,
  'look': pageLook.inMilliseconds,
  'glide': Motion.full.medium.inMilliseconds,
  'fade': Motion.full.short.inMilliseconds,
};

/// [pageScript] as a function of [_times], [_primary] and [_presses].
const _script = r'''
((times, primary, presses, windows) => {
  if (window.__ruddr) return;
  const send = (name, data) => {
    try { window.flutter_inappwebview.callHandler(name, data); } catch (_) {}
  };
  const norm = (s) => (s || '').replace(/\s+/g, ' ').trim();
  // Ctrl, held alone, notes as note mode does; [spent] once it goes with
  // another key, as a shortcut, until it is let go.
  const state = { noting: false, ctrl: false, spent: false, under: null, ready: false };
  const theme = {
    accent: '#F7A400', ink2: '#A1A1AA', ink3: '#71717A', surface: '#1C1D21',
    line2: '#3F3F46', ink: '#F4F4F5', shadow: '0 1px 2px rgba(0,0,0,.3)',
    ink4: '#52525B', accentSoft: 'rgba(247, 164, 0, .13)',
    shadow2: '0 12px 32px rgba(0, 0, 0, .5), 0 2px 6px rgba(0, 0, 0, .35)',
  };

  // ---- Where an element is, and its words.

  function cssPath(el) {
    const parts = [];
    for (let e = el; e && e.nodeType === 1; e = e.parentElement) {
      if (e.id && document.querySelectorAll('#' + CSS.escape(e.id)).length === 1) {
        parts.unshift('#' + CSS.escape(e.id));
        break;
      }
      const p = e.parentElement;
      if (!p) { parts.unshift(e.localName); break; }
      parts.unshift(e.localName + ':nth-child(' + (Array.prototype.indexOf.call(p.children, e) + 1) + ')');
    }
    return parts.join(' > ');
  }
  const textOf = (el) => norm(el.textContent).slice(0, 300);
  const rectOf = (el) => {
    const r = el.getBoundingClientRect();
    return [r.left, r.top, r.width, r.height].map((v) => Math.round(v * 10) / 10);
  };
  const shows = (el) => {
    if (!el || !el.isConnected) return false;
    const r = el.getBoundingClientRect();
    return r.width > 0 || r.height > 0;
  };
  function byIndexPath(path) {
    let el = document.documentElement;
    for (const step of path.split('>').slice(1)) {
      const i = parseInt(step.slice(step.lastIndexOf(':') + 1), 10);
      el = el && el.children[i - 1];
    }
    return el || null;
  }
  // A note's element again: by its text first, among elements of its tag,
  // then by its path.
  function find(path, text) {
    const last = (path.split('>').pop() || '').trim();
    const tag = last.startsWith('#') ? '' : last.split(':')[0];
    if (text) {
      const all = tag ? document.getElementsByTagName(tag) : document.querySelectorAll('*');
      const alike = Array.from(all).filter((e) => !inLayer(e) && textOf(e) === text);
      if (alike.length) return alike.find((e) => cssPath(e) === path) || alike[0];
    }
    try { return document.querySelector(path); } catch (_) { return null; }
  }

  // ---- Words in an element (docs.md, A note on words).

  // Where [words] stand in [whole] nearest [at]: the start of the one of
  // them closest to it, the earlier of two as close; -1 for none.
  function nearest(whole, words, at) {
    let best = -1;
    for (let i = whole.indexOf(words); i >= 0; i = whole.indexOf(words, i + 1)) {
      if (best < 0 || Math.abs(i - at) < Math.abs(best - at)) best = i;
      if (i >= at) break;
    }
    return best;
  }
  // Whether a reader sees [node], a text node: no element around it is
  // displayed as none, and its own is visible, which its visibility
  // inherits; its opacity, a clip and a scroll leave it seen (A289's round
  // 3). The one test of the words a note quotes and of those it finds
  // again; [known] keeps what one reading learnt of each element.
  function seen(node, known) {
    const parent = node.parentElement;
    if (!parent || getComputedStyle(parent).visibility !== 'visible') return false;
    const displayed = (el) => {
      if (!el) return true;
      if (!known.has(el)) {
        known.set(el, getComputedStyle(el).display !== 'none' && displayed(el.parentElement));
      }
      return known.get(el);
    };
    return displayed(parent);
  }
  // [el]'s text a reader sees ([seen]), as [norm] reads it, with where each
  // of its characters stands: a text node of [el]'s, and an offset in it.
  function textMap(el) {
    let text = '';
    const at = [];
    let space = true;
    const known = new Map();
    const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT);
    for (let node = walker.nextNode(); node; node = walker.nextNode()) {
      if (!seen(node, known)) continue;
      const value = node.nodeValue;
      for (let i = 0; i < value.length; i++) {
        const blank = /\s/.test(value[i]);
        if (blank && space) continue;
        space = blank;
        text += blank ? ' ' : value[i];
        at.push([node, i]);
      }
    }
    if (text.endsWith(' ')) { text = text.slice(0, -1); at.pop(); }
    return { text, at };
  }
  // The range of [words] in [el], the one nearest where they started;
  // null where [el] doesn't hold them.
  function rangeIn(el, words) {
    const map = textMap(el);
    const i = nearest(map.text, words.text, words.start);
    if (i < 0) return null;
    const [first, from] = map.at[i];
    const [last, to] = map.at[i + words.text.length - 1];
    const range = document.createRange();
    range.setStart(first, from);
    range.setEnd(last, to + 1);
    return range;
  }
  // The innermost element around [node], a text node's own or [node].
  const elementOf = (node) => (node.nodeType === 1 ? node : node.parentElement);
  // The page's text as [textMap] reads it, only what a reader sees, kept
  // until the page changes.
  let pageText = null;
  // The elements that hold [words] now, wherever they are in the page,
  // their own tag or not: for each time they stand in the page's text, the
  // innermost element around them, then each around that up to the page's
  // body, which holds words that run across its own children; in the
  // page's order.
  function holdersOf(words) {
    const map = pageText ??= textMap(document.body);
    const out = [];
    for (let i = map.text.indexOf(words); i >= 0; i = map.text.indexOf(words, i + 1)) {
      let el = elementOf(map.at[i][0]);
      const last = map.at[i + words.length - 1][0];
      while (el && !el.contains(last)) el = el.parentElement;
      if (!el || inLayer(el)) continue;
      for (let e = el; e && e !== document.documentElement; e = e.parentElement) {
        if (!out.includes(e)) out.push(e);
      }
    }
    return out;
  }
  // A note's words again, by its words first (docs.md, A note on words):
  // of the elements that hold them now, of any tag, around them however
  // closely, the one with its element's text, the one at its path first,
  // as its element is found; else the one at its path; else the innermost
  // around them where they first stand; then its element as [find] finds
  // it, with no words in it.
  function findWords(path, text, words) {
    const holding = holdersOf(words.text);
    const alike = holding.filter((e) => textOf(e) === text);
    const el = alike.find((e) => cssPath(e) === path) || alike[0] ||
      holding.find((e) => cssPath(e) === path) || holding[0];
    const range = el ? rangeIn(el, words) : null;
    if (range) return { el, range };
    return { el: find(path, text), range: null };
  }
  // Finds what a layer's [item] is on again: its element, and its words'
  // range in it when it is on words. The ring and a go on lines no block
  // holds any more land before them ([landingOn]).
  function refound(item) {
    if (item.lines) {
      item.el = item.lands ? landingOn(item.lines) : byLines(item.lines);
      item.range = null;
      return;
    }
    const at = item.words ? findWords(item.path, item.text, item.words)
      : { el: find(item.path, item.text), range: null };
    item.el = at.el;
    item.range = at.range;
  }
  // Where [range] is in the window, as [rectOf] gives an element's: the
  // box around its lines; null while it shows none.
  function rangeRect(range) {
    const rects = Array.from(range.getClientRects()).filter((r) => r.width > 0 || r.height > 0);
    if (!rects.length) return null;
    const left = Math.min(...rects.map((r) => r.left));
    const top = Math.min(...rects.map((r) => r.top));
    const right = Math.max(...rects.map((r) => r.right));
    const bottom = Math.max(...rects.map((r) => r.bottom));
    return [left, top, right - left, bottom - top].map((v) => Math.round(v * 10) / 10);
  }
  // Brings [range] to the middle of each region of the page that scrolls
  // around it, down and across, at once, the innermost first, the page's
  // body too where it scrolls in the window's place, so that the window's
  // own scroll then brings it in sight.
  function reveal(range) {
    const scrolls = (overflow) => /(auto|scroll|overlay)/.test(overflow);
    const viewport = document.scrollingElement || document.documentElement;
    for (let e = elementOf(range.commonAncestorContainer); e && e !== viewport; e = e.parentElement) {
      const style = getComputedStyle(e);
      const down = scrolls(style.overflowY) && e.scrollHeight > e.clientHeight;
      const across = scrolls(style.overflowX) && e.scrollWidth > e.clientWidth;
      if (!down && !across) continue;
      const box = e.getBoundingClientRect();
      const r = range.getBoundingClientRect();
      e.scrollBy({
        top: down ? r.top - box.top - Math.max(0, (e.clientHeight - r.height) / 2) : 0,
        left: across ? r.left - box.left - Math.max(0, (e.clientWidth - r.width) / 2) : 0,
        behavior: 'instant',
      });
    }
  }
  // Where an item of the layer is in the window: its words', else its
  // element's; null while it doesn't show.
  const placeOf = (item) => (item.range ? rangeRect(item.range) : shows(item.el) ? rectOf(item.el) : null);

  // ---- A state's name: the page's tab for its address.

  function keyOf(tab) {
    return tab.dataset.go || tab.getAttribute('aria-controls') ||
      (tab.getAttribute('href') || '').replace(/^#/, '') || tab.id || '';
  }
  // A page made from the design kit holds drawings, each a section with its own
  // tabs, whose picked one is its state, at `#<section>-<state>` (A734); the
  // kit's first pages named the section by its data-key.
  const drawings = '.dp-sec[data-states]';
  const sectionOf = (drawing) => drawing.dataset.key || drawing.id;
  // Whether the page holds any, looked for again once it changes.
  let drawn = null;
  const holdsDrawings = () => (drawn ??= !!document.querySelector(drawings));
  // The address of the state [el] stands in: its drawing's own, whatever tab
  // was picked last on the page; none for what's in no drawing of such a page;
  // on any other, the page's.
  function stateOf(el) {
    if (!holdsDrawings()) return location.hash;
    const drawing = el.closest(drawings);
    const tab = drawing && drawing.querySelector('[data-go][aria-selected="true"]');
    return tab ? '#' + sectionOf(drawing) + '-' + tab.dataset.go : '';
  }
  function standing(el) {
    const address = stateOf(el);
    return { address, name: nameOf(address) || (holdsDrawings() ? null : nearestName(el)) };
  }
  function nameOf(address) {
    const bare = (address || '').replace(/^#/, '');
    if (!bare) return null;
    const starts = (drawing) => sectionOf(drawing) && bare.startsWith(sectionOf(drawing) + '-');
    // The longest, when two sections start alike, as the kit has it.
    const [drawing] = Array.from(document.querySelectorAll(drawings)).filter(starts)
      .sort((a, b) => sectionOf(b).length - sectionOf(a).length);
    if (drawing) {
      const state = bare.slice(sectionOf(drawing).length + 1);
      const tab = Array.from(drawing.querySelectorAll('[data-go]')).find((each) => each.dataset.go === state);
      return tab ? norm(tab.textContent) || null : null;
    }
    let best = null;
    for (const tab of document.querySelectorAll('[role=tab]')) {
      const key = keyOf(tab);
      if (!key || !bare.endsWith(key)) continue;
      const selected = tab.getAttribute('aria-selected') === 'true';
      const score = (selected ? 1000 : 0) + key.length;
      if (!best || score > best.score) best = { score, tab };
    }
    return best ? norm(best.tab.textContent) || null : null;
  }
  // The selected tab nearest an element, for a page whose addresses its
  // tabs don't name.
  function nearestName(el) {
    for (let e = el; e; e = e.parentElement) {
      const tab = e.querySelector && e.querySelector('[role=tab][aria-selected="true"]');
      if (tab) return norm(tab.textContent) || null;
    }
    return null;
  }

  // ---- The app's layer.

  let root = null;
  function layerRoot() {
    if (root) return root;
    const host = document.createElement('ruddr-layer');
    host.style.cssText = 'position:fixed;inset:0;pointer-events:none;z-index:2147483647;';
    document.documentElement.appendChild(host);
    root = host.attachShadow({ mode: 'open' });
    const style = document.createElement('style');
    style.textContent = `
      .box { position: fixed; box-sizing: border-box; pointer-events: none; border-radius: 5px; }
      /* the ring's grey at half strength, lighter than a focused thread's ring */
      .hover { left: 0; top: 0; border: 1.5px solid color-mix(in srgb, var(--ink3) 50%, transparent); border-radius: 7px; }
      /* motion.md's medium time on the app's one curve, as app.css writes it */
      .hover.glide { transition: transform ${times.glide}ms cubic-bezier(.2, 0, 0, 1),
        width ${times.glide}ms cubic-bezier(.2, 0, 0, 1), height ${times.glide}ms cubic-bezier(.2, 0, 0, 1); }
      @media (prefers-reduced-motion: reduce) { .hover.glide { transition: none; } }
      .ring { left: 0; top: 0; border: 1.5px solid var(--ink3); border-radius: 6px; }
      /* motion.md's medium time on the app's one curve, as focus moves on */
      .ring.glide { transition: transform ${times.glide}ms cubic-bezier(.2, 0, 0, 1),
        width ${times.glide}ms cubic-bezier(.2, 0, 0, 1), height ${times.glide}ms cubic-bezier(.2, 0, 0, 1); }
      /* a moment's ring fades in and out over motion.md's short time */
      .ring.fades { transition: opacity ${times.fade}ms cubic-bezier(.2, 0, 0, 1); }
      .ring.glide.fades { transition: transform ${times.glide}ms cubic-bezier(.2, 0, 0, 1),
        width ${times.glide}ms cubic-bezier(.2, 0, 0, 1), height ${times.glide}ms cubic-bezier(.2, 0, 0, 1),
        opacity ${times.fade}ms cubic-bezier(.2, 0, 0, 1); }
      .ring.out { opacity: 0; }
      @media (prefers-reduced-motion: reduce) {
        .ring.glide, .ring.fades, .ring.glide.fades { transition: none; }
      }
      /* a moment's ring, as the settled page draws an option's change: 2 px
         in the accent, 5 px clear of what it rings (asks/p1 n3; design
         page 29's .hl) */
      .ring.moment { border: 2px solid var(--accent); border-radius: 11px; }
      .chg { border: 2px solid var(--accent); }
      /* the Note chip beside the words you select (design page 73's .ntc):
         it takes the pointer, as nothing else in the layer does, and comes
         in over motion.md's short time */
      .chip { position: fixed; left: 0; top: 0; display: inline-flex; align-items: center; gap: 7px;
        box-sizing: border-box; height: 30px; padding: 0 12px 0 10px; border-radius: 8px;
        background: var(--surface); border: 1px solid var(--line2); box-shadow: var(--shadow2);
        font: 600 12.5px/1 var(--font-ui, Geist, system-ui, sans-serif); color: var(--ink); white-space: nowrap;
        pointer-events: auto; cursor: pointer; user-select: none; -webkit-user-select: none; }
      .chip svg { flex: none; width: 14px; height: 14px; color: var(--ink2); }
      .chip .k { margin-left: 4px; font-size: 11px; font-weight: 400; color: var(--ink4); }
      .chip.fades { transition: opacity ${times.fade}ms cubic-bezier(.2, 0, 0, 1); }
      .chip.out { opacity: 0; }
      @media (prefers-reduced-motion: reduce) { .chip.fades { transition: none; } }
      .off { display: none; }`;
    root.appendChild(style);
    paint();
    return root;
  }
  function paint() {
    if (!root) return;
    const host = root.host;
    for (const [k, v] of Object.entries(theme)) host.style.setProperty('--' + k, v);
  }
  const inLayer = (el) =>
    !!(el && el.closest && el.closest('ruddr-layer, ruddr-foot'));

  // Room under the page's end, as tall as the share of the window the
  // app's sheet stands over at its foot, so that the page's end can come
  // above the sheet, as a go takes a block there; none while no sheet
  // stands (A340). It follows the page's own, outside it.
  let foot = null;
  function underSheet(share) {
    if (!(share > 0)) {
      if (foot) foot.remove();
      foot = null;
      return;
    }
    if (!foot) {
      foot = document.createElement('ruddr-foot');
      foot.setAttribute('aria-hidden', 'true');
      foot.style.cssText = 'display:block;pointer-events:none;';
      document.documentElement.appendChild(foot);
    }
    foot.style.height = (share * 100) + 'vh';
  }

  // What the layer follows: each note's and question's element, whose
  // place it tells, and each box over an element of the page, as the app
  // gave them. Each finds its element again whenever the page changes or
  // goes to another state, never keeping the one it found: a page's script
  // may build a state anew, with the same path and text. A note, the ring
  // and the anchor on words find their words in it too, and stand where
  // the words stand.
  // [follows] says whether something in the app follows those places.
  const layer = { notes: [], marks: [], changes: [], ring: null, anchor: null, anchorRect: '', follows: false };
  // Whether the page changed since the layer's elements were found, and
  // what the app was last told it found, and where.
  let stale = false;
  let foundSaid = '';
  let placesSaid = '';
  // How far down the page the app was last told it is.
  let depthSaid = null;
  // Whether the page scrolled since its last frame, and whether it had by
  // that one: at rest, neither.
  let scrolled = false;
  let moving = false;
  function orderOf() {
    const order = new Map();
    let i = 0;
    for (const el of document.getElementsByTagName('*')) order.set(el, i++);
    return order;
  }
  // Finds each of the layer's elements again, and says what it found: each
  // note's place in the page and its path, each question's place, its tag
  // and its words, and how many changes it has.
  function refind() {
    stale = false;
    const order = orderOf();
    const out = { notes: {}, questions: {}, changes: 0 };
    for (const n of layer.notes) {
      refound(n);
      out.notes[n.id] = n.el ? { order: order.get(n.el), path: cssPath(n.el) } : null;
    }
    for (const m of layer.marks) {
      m.el = null;
      try { m.el = m.on ? document.querySelector(m.on) : null; } catch (_) {}
      out.questions[m.id] = m.el ? { order: order.get(m.el), tag: m.el.localName, text: textOf(m.el) } : null;
    }
    for (const c of layer.changes) {
      const el = byIndexPath(c.path);
      c.el = el && el !== document.documentElement && el !== document.body ? el : null;
      if (c.el) out.changes++;
    }
    if (layer.ring) refound(layer.ring);
    if (layer.anchor) refound(layer.anchor);
    for (const item of layer.changes) boxed(item);
    return out;
  }
  // An item's box shows while its element is found, and goes once it isn't.
  function boxed(item) {
    if (item.el && !item.box) item.box = item.make();
    if (!item.el && item.box) { item.box.remove(); item.box = null; }
  }
  // The layer's elements as the page is now: found again if it changed,
  // and the app told when what it finds changed.
  function fresh() {
    if (!stale) return;
    const said = JSON.stringify(refind());
    if (said === foundSaid) return;
    foundSaid = said;
    send('ruddrFound', JSON.parse(said));
  }
  function made(cls, html) {
    const el = document.createElement('div');
    el.className = cls;
    if (html) el.innerHTML = html;
    layerRoot().appendChild(el);
    return el;
  }
  function boxOver(item, pad) {
    if (!item.box) return;
    if (!shows(item.el)) { item.box.classList.add('off'); return; }
    const r = item.el.getBoundingClientRect();
    item.box.classList.remove('off');
    item.box.style.left = (r.left - pad) + 'px';
    item.box.style.top = (r.top - pad) + 'px';
    item.box.style.width = (r.width + 2 * pad) + 'px';
    item.box.style.height = (r.height + 2 * pad) + 'px';
  }
  // Where each note's and question's element is in the window, a note's
  // words where it is on words, or null while it doesn't show, as the
  // app's cards stand level with them, and how far down the page is, which
  // the app keeps as it leaves the page; and the state each one's element
  // stands in.
  function tellPlaces() {
    const at = placeOf;
    const places = {
      notes: {}, states: {}, questions: {}, viewport: [innerWidth, innerHeight], y: scrollY,
      height: document.scrollingElement ? document.scrollingElement.scrollHeight : innerHeight,
    };
    for (const n of layer.notes) {
      places.notes[n.id] = at(n);
      if (n.el) places.states[n.id] = stateOf(n.el);
    }
    for (const m of layer.marks) {
      places.questions[m.id] = at(m);
      if (m.el) places.states[m.id] = stateOf(m.el);
    }
    const said = JSON.stringify(places);
    if (said === placesSaid) return;
    placesSaid = said;
    depthSaid = places.y;
    send('ruddrPlaces', places);
  }
  // With nothing that follows its places, how far down the page is, alone.
  function tellDepth() {
    if (scrollY === depthSaid) return;
    depthSaid = scrollY;
    send('ruddrDepth', { y: scrollY });
  }
  let placing = 0;
  // Each frame that draws the layer. After a scroll there's one more, with
  // none since the last, at which the page is at rest.
  function place(now) {
    placing = 0;
    counts(now);
    moving = scrolled;
    scrolled = false;
    stand();
    if (moving) soon();
  }
  // Has the layer stand where its elements are now, and tells the app; as
  // it's just [put], whatever it told before.
  function stand(put) {
    fresh();
    for (const c of layer.changes) boxOver(c, 3);
    ringed();
    outlined();
    chipped();
    if (layer.follows) {
      if (put) placesSaid = '';
      tellPlaces();
    } else if (!scrolled && !moving) {
      tellDepth();
    }
    if (layer.anchor) {
      const rect = placeOf(layer.anchor);
      const said = JSON.stringify(rect);
      if (said !== layer.anchorRect) {
        layer.anchorRect = said;
        send('ruddrRect', { rect, viewport: [innerWidth, innerHeight] });
      }
    }
  }
  const soon = () => { if (!placing) placing = requestAnimationFrame(place); };
  addEventListener('scroll', () => { scrolled = true; soon(); }, { capture: true, passive: true });
  addEventListener('resize', soon);
  // Every image loads as the page does (L177): one the page loads lazily,
  // as you scroll near it, with no size given, moved all under it by its
  // height as it came, the margin's cards with it, mid-scroll.
  const eager = (node) => {
    if (node.nodeType !== 1) return;
    const lazy = node.localName === 'img' ? [node] : node.querySelectorAll('img[loading=lazy]');
    for (const img of lazy) if (img.loading === 'lazy') img.loading = 'eager';
  };
  new MutationObserver((records) => {
    for (const r of records) for (const node of r.addedNodes) eager(node);
  }).observe(document, { subtree: true, childList: true });
  // The page's own changes move what the layer shows; those to what it holds
  // or says, or to an id, may change which element is whose. The room
  // under its end coming or going is none of them.
  const footOnly = (r) => r.type === 'childList' &&
    [...r.addedNodes, ...r.removedNodes].every((n) => n.localName === 'ruddr-foot');
  new MutationObserver((records) => {
    const page = records.filter((r) => !inLayer(r.target) && !footOnly(r));
    if (!page.length) return;
    tellTitle();
    // An attribute too, as one can hide words or show them.
    pageText = null;
    drawn = null;
    if (page.some((r) => r.type !== 'attributes' || r.attributeName === 'id')) stale = true;
    soon();
  }).observe(document, { subtree: true, childList: true, attributes: true, characterData: true });

  function clear(list) { for (const item of list) if (item.box) item.box.remove(); list.length = 0; }

  // The ring on what you have open, 4 px off its element and 6 px past its
  // sides (design page 9's `.ring`): one box for the page's life, on its
  // element as the page scrolls and changes, which glides to the next
  // element over motion.md's medium time as what you have open moves on
  // from one to another, and comes and goes at once; a moment's ring, as
  // the app gives it to an option's state (asks/p1 n3), fades in and out
  // over motion.md's short time instead, each new moment coming in anew
  // from nothing, whatever ring stood there before. Its edges stand on
  // whole device pixels.
  const ring = { box: null, el: null, at: '', moment: null, going: 0 };
  // The ring goes: at once, or, a moment's, once it faded out.
  function ringGoes() {
    const box = ring.box;
    if (box.classList.contains('off') || ring.going) return;
    if (ring.moment === null) { box.classList.add('off'); return; }
    box.classList.add('out');
    ring.going = setTimeout(() => {
      ring.going = 0;
      box.classList.add('off');
    }, times.fade);
  }
  function ringed() {
    // On words it found, the words are marked in its place.
    const words = layer.ring ? layer.ring.range : null;
    marked(words);
    const el = layer.ring && !words ? layer.ring.el : null;
    if (!el || !shows(el)) {
      ring.el = null;
      ring.at = '';
      if (ring.box) ringGoes();
      return;
    }
    if (!ring.box) ring.box = made('box ring off');
    const moment = layer.ring.moment;
    const r = el.getBoundingClientRect();
    const px = (v) => Math.round(v * devicePixelRatio) / devicePixelRatio;
    // A moment's ring stands 5 px clear of its element, its 2 px line
    // outside that; what you have open's, 6 px aside and 4 px over it.
    const [dx, dy] = moment === null ? [6, 4] : [7, 7];
    const left = px(r.left - dx);
    const top = px(r.top - dy);
    const at = [left, top, px(r.right + dx) - left, px(r.bottom + dy) - top];
    const glides = ring.el !== null && ring.el !== el;
    ring.el = el;
    if (!glides && at.join() === ring.at && moment === ring.moment) return;
    ring.at = at.join();
    const box = ring.box;
    // A moment's ring fades in from nothing: a new moment, or one that
    // went or was going.
    const anew = moment !== null &&
      (moment !== ring.moment || ring.going !== 0 || box.classList.contains('off'));
    ring.moment = moment;
    if (ring.going) {
      clearTimeout(ring.going);
      ring.going = 0;
    }
    box.classList.toggle('glide', glides);
    box.classList.remove('off');
    if (anew) {
      // To nothing at once, with no fade to it.
      box.classList.remove('fades');
      box.classList.add('out');
      box.getBoundingClientRect();
    }
    box.classList.toggle('fades', moment !== null);
    box.classList.toggle('moment', moment !== null);
    box.classList.remove('out');
    box.style.transform = 'translate(' + at[0] + 'px, ' + at[1] + 'px)';
    box.style.width = at[2] + 'px';
    box.style.height = at[3] + 'px';
  }

  // The words of what you have open, when it is on words, marked where
  // they stand in the ring's place, as long as it's open (design page 73's
  // `.mkw`): the accent's soft ground under them and its line beneath, as
  // a highlight of the page's own text, painted under its letters as its
  // selection is, by a sheet the document adopts, which is no element of
  // the page's. They come and go at once, as that ring does. The same
  // sheet grounds the page's selection in the accent's soft colour, as the
  // app's own selection is (ReadSelection), in a layer of its own, so that
  // a page that draws its own selection keeps it.
  const mark = { sheet: null, range: null };
  function markSheet() {
    if (!mark.sheet) {
      mark.sheet = new CSSStyleSheet();
      document.adoptedStyleSheets = [...document.adoptedStyleSheets, mark.sheet];
    }
    mark.sheet.replaceSync('@layer ruddr { ::selection { background-color: ' + theme.accentSoft +
      '; } } ::highlight(ruddr-words) { background-color: ' + theme.accentSoft +
      '; text-decoration: underline 1.5px ' + theme.accent + '; }');
  }
  function marked(range) {
    if (range === mark.range || !window.Highlight || !CSS.highlights) return;
    mark.range = range;
    if (!range) { CSS.highlights.delete('ruddr-words'); return; }
    markSheet();
    CSS.highlights.set('ruddr-words', new Highlight(range));
  }

  // The outline on what's under the pointer, with note mode on or Ctrl
  // held alone: one box for the page's life. It goes to an element only once the
  // pointer has rested there, so what the pointer crosses on its way moves
  // nothing (A51), and is taken there at the next frame: it shows at once
  // around the first, glides from one element to the next, and follows its
  // element at once through scrolls and the page's changes. It goes at once.
  // Its edges stand on whole device pixels: a line between two smears.
  const outline = { box: null, el: null, next: null, under: null, rest: 0, at: '' };
  function hoverOn(el) {
    if (el === outline.under) return;
    outline.under = el;
    clearTimeout(outline.rest);
    if (!el) {
      outline.next = null;
      unoutline();
    } else if (el !== outline.next) {
      outline.rest = setTimeout(() => {
        outline.next = el;
        soon();
      }, times.rest);
    }
  }
  function unoutline() {
    outline.el = null;
    outline.at = '';
    if (outline.box) outline.box.classList.add('off');
  }
  function outlined() {
    const el = outline.next;
    if (!el) return;
    if (!shows(el)) { unoutline(); return; }
    if (!outline.box) outline.box = made('box hover off');
    const r = el.getBoundingClientRect();
    const px = (v) => Math.round(v * devicePixelRatio) / devicePixelRatio;
    const left = px(r.left - 2);
    const top = px(r.top - 2);
    const at = [left, top, px(r.right + 2) - left, px(r.bottom + 2) - top];
    const glides = outline.el !== null && outline.el !== el;
    outline.el = el;
    if (!glides && at.join() === outline.at) return;
    outline.at = at.join();
    const box = outline.box;
    box.classList.toggle('glide', glides);
    box.classList.remove('off');
    box.style.transform = 'translate(' + at[0] + 'px, ' + at[1] + 'px)';
    box.style.width = at[2] + 'px';
    box.style.height = at[3] + 'px';
  }

  // ---- Notes on a file's lines (A301; docs.md, A Markdown file in
  // Files): as Files reads a Markdown file, whose notes are on its lines,
  // a note is on the block it's on, and tells its lines.

  const lined = { on: false };
  // The block that holds [el]: the innermost element naming its lines in
  // its file (S408's `data-lines`), [el] or one around it; null for none.
  function blockOf(el) {
    for (let e = el; e && e !== document.body && e !== document.documentElement; e = e.parentElement) {
      if (!inLayer(e) && blockLines(e)) return e;
    }
    return null;
  }
  // What a note on [el] is on: its block, with notes on lines; else [el].
  const noteTarget = (el) => (lined.on ? blockOf(el) : el);
  // The node a range's boundary in [container] at [offset] stands at: the
  // child there of an element, the last before it for an [end]; a text
  // node itself.
  function boundaryNode(container, offset, end) {
    if (container.nodeType !== 1 || !container.childNodes.length) return container;
    const i = Math.max(0, Math.min(end ? offset - 1 : offset, container.childNodes.length - 1));
    return container.childNodes[i];
  }
  // Tells the app of a note on the lines of each block [words] touch,
  // keeping no words: from the first line of the block where they start
  // to the last of the block where they end, their place for its rect;
  // nothing where no block holds them. The selection goes, as a note on
  // words lets it go.
  function noteWordsLines(words) {
    const range = words.range;
    const at = (node) => blockOf(elementOf(node));
    const first = at(boundaryNode(range.startContainer, range.startOffset, false)) || blockOf(words.el);
    const last = at(boundaryNode(range.endContainer, range.endOffset, true)) || first;
    if (!first) return;
    const a = blockLines(first);
    const b = blockLines(last);
    send('ruddrNote', {
      path: cssPath(first), tag: first.localName, text: textOf(first),
      rect: rangeRect(range) || rectOf(first),
      ...standing(first),
      viewport: [innerWidth, innerHeight],
      lines: Math.min(a[0], b[0]) + '-' + Math.max(a[1], b[1]),
    });
    getSelection().removeAllRanges();
    chipped();
  }
  // The block a note or the ring on [lines], first and last, is found on:
  // the innermost holding the first of them; else, for a first line no
  // block holds, as a blank one, the first block that starts among them;
  // null for none.
  function byLines(lines) {
    const all = Array.from(document.querySelectorAll('[data-lines]')).filter((e) => !inLayer(e));
    let found = null;
    for (const e of all) {
      const l = blockLines(e);
      if (l && l[0] <= lines[0] && lines[0] <= l[1] && (!found || found.contains(e))) found = e;
    }
    return found || all.find((e) => {
      const l = blockLines(e);
      return l && lines[0] <= l[0] && l[0] <= lines[1];
    }) || null;
  }
  // The block a go to [lines] lands on, and the ring with it (A340): the
  // one [byLines] finds; else, for lines no block holds any more, as the
  // file changed, the nearest block before them, the innermost holding the
  // last line a block ends on before them; null for none.
  function landingOn(lines) {
    const found = byLines(lines);
    if (found) return found;
    let before = 0;
    for (const e of document.querySelectorAll('[data-lines]')) {
      const l = inLayer(e) ? null : blockLines(e);
      if (l && l[1] < lines[0] && l[1] > before) before = l[1];
    }
    return before ? byLines([before, before]) : null;
  }

  // ---- Clicks to note: with note mode on or Ctrl held alone, the page
  // never sees them. A pointer's own Ctrl counts too, for a Ctrl+click
  // that comes before the page is told of the key.

  const noting = (e) => state.noting || state.ctrl || (!!e && e[primary.held] && !state.spent);
  // Ctrl held alone, or not: held, what's under the pointer takes the
  // outline as it rests there; let go, or gone with another key as a
  // shortcut, the outline goes at once.
  function ctrlHeld(held, spent) {
    state.ctrl = held;
    state.spent = spent;
    if (held) hoverOn(noteTarget(state.under));
    else if (!state.noting) hoverOn(null);
  }
  const swallow = (e) => {
    if (inLayer(e.target) || !noting(e)) return;
    e.preventDefault();
    e.stopImmediatePropagation();
  };
  for (const type of ['pointerdown', 'pointerup', 'mousedown', 'mouseup', 'dblclick', 'auxclick', 'contextmenu']) {
    addEventListener(type, swallow, true);
  }
  // The layer's notes that a note on [el], or on [range] of its words, takes
  // in whole, their element inside it or their words, whose begun ones come
  // along (A704): by where each of them is now.
  function takenIn(el, range) {
    fresh();
    const has = (node, at) => range.isPointInRange(node, at);
    return layer.notes.filter((n) => {
      if (!n.el || !el.contains(n.el)) return false;
      if (!range) return true;
      const own = n.range;
      if (own) return has(own.startContainer, own.startOffset) && has(own.endContainer, own.endOffset);
      const at = textMap(n.el).at;
      return at.length > 0 && has(...at[0]) && has(at[at.length - 1][0], at[at.length - 1][1] + 1);
    }).map((n) => n.id);
  }
  // Tells the app of a note on what [e] is on: the page's, a question's
  // element included (decisions.md, A note on any element starts its own
  // thread).
  function noteOn(e) {
    const first = e.composedPath()[0];
    const el = noteTarget(first instanceof Element ? first : e.target);
    if (!(el instanceof Element)) return;
    send('ruddrNote', {
      path: cssPath(el), tag: el.localName, text: textOf(el), rect: rectOf(el),
      ...standing(el),
      viewport: [innerWidth, innerHeight],
      ...(lined.on ? { lines: el.getAttribute('data-lines') } : { takesIn: takenIn(el, null) }),
    });
  }
  // A click to note inside the words you selected notes them; anywhere
  // else, what it is on.
  addEventListener('click', (e) => {
    if (inLayer(e.target) || !noting(e)) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    if (e.button !== 0) return;
    const words = selectedWords();
    if (words && !lined.on && inside(words.range, e.clientX, e.clientY)) noteWords(words);
    else noteOn(e);
  }, true);

  // ---- Its links (live.md, A link on a page): the page never leaves its
  // view, and what it would go to opens beside it.

  // Whether [href] is a part of the page, or the page itself; but a heading of
  // a Markdown file in Files is the app's to go to, where nothing here has its
  // id.
  const bare = (href) => href.split('#')[0];
  const part = (href) => bare(href) === bare(location.href) && !(lined.on && lacks(href));
  const lacks = (href) => {
    let id = href.split('#')[1] || '';
    try { id = decodeURIComponent(id); } catch (_) {}
    return id !== '' && !/^top$/i.test(id) && !document.getElementById(id);
  };
  // The address of [link] as its Markdown file has it, in Files.
  const written = (link) => lined.on ? [link.getAttribute('href')] : null;
  // The files of the version the app serves the page from,
  // /<its word>/p<page>/v<version>/.
  const files = location.origin + location.pathname.split('/').slice(0, 4).join('/') + '/';
  // Whether [form], sent by its button [by] or by a script, goes on as it is:
  // to the page's own files, to a frame of its, or to a window of its own,
  // which one sent elsewhere is given here, for that once: the browser names
  // the press that began it, if any, as it asks for the window.
  const sends = (form, by) => {
    const of = (name) => (by && by.getAttribute('form' + name)) ?? form.getAttribute(name) ?? '';
    const method = of('method').toLowerCase();
    if (method === 'dialog' || !/^(|_self|_top|_parent)$/i.test(of('target'))) return true;
    let to;
    try { to = new URL(of('action') || location.href, document.baseURI).href; } catch (_) { return true; }
    if (part(to) || to.startsWith(files)) return true;
    if (!windows) return method !== 'post';
    const [node, name] = by && by.hasAttribute('formtarget') ? [by, 'formtarget'] : [form, 'target'];
    const was = node.getAttribute(name);
    node.setAttribute(name, '_blank');
    setTimeout(() => was === null ? node.removeAttribute(name) : node.setAttribute(name, was));
    return true;
  };
  addEventListener('submit', (e) => {
    if (!e.defaultPrevented && !sends(e.target, e.submitter)) e.preventDefault();
  });
  const submit = HTMLFormElement.prototype.submit;
  HTMLFormElement.prototype.submit = function () {
    if (sends(this)) submit.call(this);
  };

  // ---- Words you select (docs.md, A note on words): the Note chip beside
  // them, which notes them, as a click to note inside them does.

  // The words the page's selection holds, as a note on them keeps them
  // (S409's QuotedWords): the element that holds them all, their range,
  // their text a reader sees, each run of whitespace one space, and where
  // they start in that element's, as [textMap] reads both; null for none,
  // for a selection in a box you write in, whose words are the box's, and
  // while Edit is on, where a click opens a block (A289's round 2).
  function selectedWords() {
    const selection = getSelection();
    if (!selection || selection.isCollapsed || !selection.rangeCount || edit.on || boxHasCursor()) return null;
    const range = selection.getRangeAt(0);
    const el = elementOf(range.commonAncestorContainer);
    if (!el || inLayer(el)) return null;
    const map = textMap(el);
    const holds = ([node, i]) => range.comparePoint(node, i) === 0 && range.comparePoint(node, i + 1) === 0;
    let first = -1;
    let last = -1;
    for (let k = 0; k < map.at.length; k++) {
      if (map.text[k] === ' ' || !holds(map.at[k])) continue;
      if (first < 0) first = k;
      last = k;
    }
    if (first < 0) return null;
    return { el, range, text: map.text.slice(first, last + 1), start: first };
  }
  // Whether [x], [y] in the window falls on one of [range]'s lines.
  const inside = (range, x, y) => Array.from(range.getClientRects()).some(
    (r) => x >= r.left && x <= r.right && y >= r.top && y <= r.bottom);
  // Tells the app of a note on [words], as on their element, with the
  // words and where they start in it, and their place for its rect; the
  // selection goes, the words marked once the app opens their note.
  function noteWords(words) {
    if (lined.on) return noteWordsLines(words);
    const el = words.el;
    send('ruddrNote', {
      path: cssPath(el), tag: el.localName, text: textOf(el),
      rect: rangeRect(words.range) || rectOf(el),
      ...standing(el),
      viewport: [innerWidth, innerHeight],
      words: { text: words.text, start: words.start },
      takesIn: takenIn(el, words.range),
    });
    getSelection().removeAllRanges();
    chipped();
  }
  // The chip: one for the page's life, above the selection's first line,
  // in from its start, or under its last where the window has no room
  // above (design page 73's `.ntc`), once the pointer that selects lets go.
  // Words a touch selects have the system's handles at their ends and its
  // menu beside them: there it stands under them, clear of both, or above
  // them where the window has no room under (A582).
  // It comes in over motion.md's short time, follows the words as the page
  // scrolls, and goes at once with them.
  const chip = { box: null, pressing: false, shown: false };
  // How far the chip stands above the words and in from their start.
  const chipGap = 3;
  const chipIn = 8;
  // The room the system's handle takes at the end of a touch's words, and
  // its menu with it, past them.
  const handleRoom = 24;
  const menuRoom = 66;
  function chipBox() {
    if (chip.box) return chip.box;
    const box = made('chip off', '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M3 12.5V9.2C3 6.6 4.2 5 ' +
      '6.4 4.4M3 9.2h3.2v3.3H3zM9.4 12.5V9.2c0-2.6 1.2-4.2 3.4-4.8M9.4 9.2h3.2v3.3H9.4z" fill="none" ' +
      'stroke="currentColor" stroke-width="1.3" stroke-linejoin="round"/></svg><span>Note</span>' +
      '<span class="k">on these words</span>');
    box.setAttribute('role', 'button');
    // Its press keeps the selection, and the page never sees it.
    for (const type of ['pointerdown', 'mousedown', 'pointerup', 'mouseup']) {
      box.addEventListener(type, (e) => { e.preventDefault(); e.stopPropagation(); });
    }
    box.addEventListener('click', (e) => {
      e.preventDefault();
      e.stopPropagation();
      const words = selectedWords();
      if (words) noteWords(words);
    });
    // A touch on it is its own: the system neither scrolls by it nor lets
    // the words go for it, and no click follows, so it notes as the finger
    // lifts on it.
    box.addEventListener('touchstart', (e) => { e.preventDefault(); e.stopPropagation(); }, { passive: false });
    box.addEventListener('pointerup', (e) => {
      if (e.pointerType !== 'touch') return;
      const r = box.getBoundingClientRect();
      const on = e.clientX >= r.left && e.clientX <= r.right && e.clientY >= r.top && e.clientY <= r.bottom;
      const words = on ? selectedWords() : null;
      if (words) noteWords(words);
    });
    chip.box = box;
    return box;
  }
  // Where the chip stands in the window, from its left and its top, [wide]
  // and [high], beside words from [first]'s line to [last]'s. An iPhone's
  // menu stands under words in the upper part of its screen, and above the
  // others, which no page is told: there the chip keeps its room on either
  // side. Android's stands above them. Words that leave room for it on
  // neither have it at the window's end, past the handle that widens them
  // down, or before it, or over that handle's line where neither has room.
  function chipPlace(first, last, wide, high) {
    const left = Math.max(0, Math.min(first.left + chipIn, innerWidth - wide));
    if (!touched) {
      const above = first.top - chipGap - high;
      return [left, above >= 0 ? above : last.bottom + chipGap];
    }
    const under = last.bottom + (presses ? menuRoom : handleRoom);
    const end = innerHeight - (foot ? foot.offsetHeight : 0) - high;
    if (under <= end) return [left, under];
    const above = first.top - menuRoom - high;
    if (above >= 0) return [left, above];
    const past = last.right + handleRoom;
    const before = last.right - handleRoom - wide;
    if (left >= past || left <= before) return [left, end];
    if (past + wide <= innerWidth) return [past, end];
    if (before >= 0) return [before, end];
    return [left, Math.min(end, last.top - handleRoom - high)];
  }
  function chipped() {
    const words = chip.pressing ? null : selectedWords();
    const lines = words ? Array.from(words.range.getClientRects()).filter((r) => r.width > 0) : [];
    if (!lines.length) {
      chip.shown = false;
      if (chip.box) chip.box.classList.add('off');
      return;
    }
    const box = chipBox();
    const anew = !chip.shown;
    chip.shown = true;
    box.classList.remove('off');
    const first = lines[0];
    const last = lines[lines.length - 1];
    const [left, top] = chipPlace(first, last, box.offsetWidth, box.offsetHeight);
    box.style.transform = 'translate(' + left + 'px, ' + top + 'px)';
    if (anew) {
      box.classList.remove('fades');
      box.classList.add('out');
      box.getBoundingClientRect();
      box.classList.add('fades');
      box.classList.remove('out');
    }
  }
  // A selection that changes moves the chip at the next frame; the
  // pointer's press holds it back until it lets go.
  document.addEventListener('selectionchange', () => soon());
  addEventListener('pointerdown', (e) => {
    if (inLayer(e.target) || e.button !== 0 || e.pointerType === 'touch') return;
    chip.pressing = true;
    soon();
  }, true);
  addEventListener('pointerup', () => {
    if (!chip.pressing) return;
    chip.pressing = false;
    soon();
  }, true);
  // A long press notes what it's on, as a touch's context menu comes after
  // the page's own handlers, unless one of them took it for the page
  // (L56): a mouse's right click stays the page's. The page's may listen on
  // its window too, after this script began to, so this listens anew as
  // each menu comes, and hears it last. A word the system selected under
  // the finger goes, as the note is on what it's in.
  let touched = false;
  // Whether that touch noted what it held, until the next.
  let noted = false;
  addEventListener('pointerdown', (e) => {
    noted = false;
    if (!inLayer(e.target)) touched = e.pointerType === 'touch';
  }, true);
  function noteHeld(e) {
    if (!touched || e.defaultPrevented || inLayer(e.target)) return;
    e.preventDefault();
    noted = true;
    noteOn(e);
    getSelection().removeAllRanges();
  }
  addEventListener('contextmenu', () => {
    removeEventListener('contextmenu', noteHeld);
    addEventListener('contextmenu', noteHeld);
  }, true);

  // ---- A finger held down, where the web view tells none (A582): an
  // iPhone's WebKit sends no context menu for a touch, but selects the word
  // under it, with the system's menu, or opens a link's own. There the
  // script sends the event itself, to what the finger went down on, once it
  // rested there, so that everything after is what Android's does.
  //
  // WebKit asks whether a point's words may be selected before the page
  // hears of the touch, so none may until some are selected: two taps on a
  // word select it, which WebKit has for a box's words alone, and then each
  // touch on them and their handles is the system's, until they go. One
  // beside them is as any other, but for a tap, which lets them go.
  function tellHolds() {
    // [touch]: the touch it is, which a page may take for itself; [lets]: a
    // tap that lets the selected words go; [told]: held, until
    // the next press.
    const press = { timer: 0, el: null, touch: null, x: 0, y: 0, lets: false, told: false };
    const selecting = () => { const s = getSelection(); return !!s && !s.isCollapsed; };
    let still = null;
    const free = (on) => { if (still) still.disabled = on; };
    addEventListener('DOMContentLoaded', () => {
      // In the layer's own element, which is none of the page's.
      still = document.createElement('style');
      still.textContent = ':root { -webkit-user-select: none; -webkit-touch-callout: none; }';
      layerRoot().host.appendChild(still);
      free(selecting());
      // WebKit tells two taps to a page that listens for them on its body or
      // in it, and none of a second tap's own touches.
      document.body.addEventListener('dblclick', (e) => {
        if (e.defaultPrevented || edit.on || writes(e.target)) return;
        // A word that may not be selected isn't found either.
        free(true);
        const word = wordAt(e.target, e.clientX, e.clientY);
        if (!word) { free(selecting()); return; }
        getSelection().removeAllRanges();
        getSelection().addRange(word);
      });
    });
    document.addEventListener('selectionchange', () => {
      // With some words selected, the system's own long press selects the
      // word under it too, which goes once it's noted, as it does on
      // Android. A page that took the press may select what it likes.
      if (noted && selecting()) getSelection().removeAllRanges();
      free(selecting());
    });

    function letGo() {
      clearTimeout(press.timer);
      press.timer = 0;
    }
    function held() {
      letGo();
      // Android sends no menu for a touch the page took either.
      if (press.touch && press.touch.defaultPrevented) return;
      press.told = true;
      press.el.dispatchEvent(new PointerEvent('contextmenu', {
        bubbles: true, cancelable: true, composed: true, pointerType: 'touch', isPrimary: true,
        clientX: press.x, clientY: press.y,
      }));
    }
    addEventListener('pointerdown', (e) => {
      letGo();
      press.told = false;
      const el = e.composedPath()[0];
      if (e.pointerType !== 'touch' || !e.isPrimary || !(el instanceof Element) || inLayer(e.target)) return;
      const lets = selecting();
      // A box you write in keeps the system's own, which pastes in it, as
      // the words selected and their handles do.
      if (writes(el) || (lets && !beside(e))) return;
      Object.assign(press, { el, touch: null, x: e.clientX, y: e.clientY, lets,
        timer: setTimeout(held, presses.hold) });
    }, true);
    addEventListener('touchstart', (e) => { press.touch = e; }, { capture: true, passive: true });
    addEventListener('pointermove', (e) => {
      if (press.timer && Math.hypot(e.clientX - press.x, e.clientY - press.y) > presses.slop) letGo();
    }, true);
    addEventListener('pointerup', () => {
      const tap = press.timer !== 0;
      letGo();
      if (tap && press.lets) getSelection().removeAllRanges();
    }, true);
    addEventListener('pointercancel', letGo, true);
    addEventListener('scroll', (e) => { if (press.timer && e.target.contains(press.el)) letGo(); },
      { capture: true, passive: true });
    // Whether [e] is beside the words selected and their handles: a tap
    // there lets them go, which WebKit does for a selection of its own.
    const beside = (e) => Array.from(getSelection().getRangeAt(0).getClientRects()).every(
      (r) => e.clientX < r.left - handleRoom || e.clientX > r.right + handleRoom ||
        e.clientY < r.top - handleRoom || e.clientY > r.bottom + handleRoom);
    // The word of [el]'s at [x], [y] in the window; null for none there,
    // and on what a tap works, as a link or a button, whose two are its own.
    function wordAt(el, x, y) {
      if (el.closest('button, summary, label') || getComputedStyle(el).cursor === 'pointer') return null;
      const range = document.caretRangeFromPoint(x, y);
      if (!range) return null;
      range.expand('word');
      return norm(range.toString()) && inside(range, x, y) ? range : null;
    }
    // The click WebKit sends as a finger lifts from what it held is no
    // tap's: the hold was told.
    for (const type of ['mousedown', 'mouseup', 'click']) {
      addEventListener(type, (e) => {
        if (!press.told || !e.isTrusted) return;
        e.preventDefault();
        e.stopImmediatePropagation();
      }, true);
    }
  }
  if (presses) tellHolds();
  // Where a mouse's pointer stands on the page, for what a scroll brings
  // under it; null off the page, or for a touch, which scrolls the page
  // under itself.
  let pointerAt = null;
  addEventListener('pointermove', (e) => {
    // A pointer without Ctrl tells it was let go.
    if (!e[primary.held]) state.spent = false;
    pointerAt = e.pointerType === 'touch' ? null : [e.clientX, e.clientY];
    state.under = e.target instanceof Element && !inLayer(e.target) ? e.target : null;
    hoverOn(noting(e) ? noteTarget(state.under) : null);
  }, true);
  // The pointer gone off the page leaves nothing under it for Ctrl.
  addEventListener('pointerout', (e) => {
    if (e.relatedTarget) return;
    state.under = null;
    pointerAt = null;
  }, true);
  // A page that scrolls under a still pointer brings another element under
  // it, which takes the outline as the pointer's own move there would,
  // once it rests there (flag 46): the browser tells no move of a pointer
  // that stood still.
  addEventListener('scroll', () => {
    if (!pointerAt) return;
    const el = document.elementFromPoint(pointerAt[0], pointerAt[1]);
    state.under = el && !inLayer(el) ? el : null;
    hoverOn(noting(null) ? noteTarget(state.under) : null);
  }, { capture: true, passive: true });
  addEventListener('keydown', (e) => {
    if (e.key === primary.key) {
      if (!e.repeat) ctrlHeld(true, false);
    } else if (state.ctrl || e[primary.held]) {
      ctrlHeld(false, true);
    }
  }, true);
  addEventListener('keyup', (e) => { if (e.key === primary.key) ctrlHeld(false, false); }, true);
  addEventListener('blur', () => ctrlHeld(false, false));

  // ---- At rest (A735): what moves with no end, as a face that bobs or a caret
  // that blinks, stands still where it is once you've left the page alone, and
  // goes on from there at your next touch. What ends by itself runs to its end.
  // It stands by its rate, each one's own kept beside it: paused, it would no
  // longer follow its page's animation-play-state, by which the kit's faces
  // move under the pointer alone. One its page holds still by that as the rest
  // comes stands too, for when its page lets it go.
  const stood = new Map();
  let atRest = false;
  let rests = 0;
  function holdStill() {
    for (const each of document.getAnimations()) {
      if (!each.playbackRate || each.effect?.getComputedTiming().endTime !== Infinity) continue;
      stood.set(each, each.playbackRate);
      each.playbackRate = 0;
    }
  }
  // At rest, it looks again now and then for one that began since: a style's
  // tells that it starts, but one a script plays tells nobody.
  function rest() {
    atRest = true;
    holdStill();
    rests = setTimeout(rest, times.look);
  }
  addEventListener('animationstart', () => { if (atRest) holdStill(); }, true);
  function stir() {
    clearTimeout(rests);
    rests = setTimeout(rest, times.still);
    if (!atRest) return;
    atRest = false;
    // But one its page set to a rate since.
    for (const [each, rate] of stood) if (!each.playbackRate) each.playbackRate = rate;
    stood.clear();
  }
  // Your own touch, never an event the page's script made.
  const touches = (e) => { if (e.isTrusted) stir(); };
  for (const own of ['pointerdown', 'wheel', 'keydown', 'touchstart', 'touchmove']) {
    addEventListener(own, touches, { capture: true, passive: true });
  }
  // A browser tells a still pointer's move too, as what's under it changes.
  let movedTo = '';
  addEventListener('pointermove', (e) => {
    const at = e.screenX + ',' + e.screenY;
    if (at !== movedTo) touches(e);
    movedTo = at;
  }, { capture: true, passive: true });
  addEventListener('load', stir);
  stir();

  // ---- Where the page is.

  function tellAddress() {
    send('ruddrAddress', { address: location.hash, name: nameOf(location.hash), y: scrollY });
  }
  function moved() {
    // The page's own handler shows the state first, and the layer finds its
    // elements again in it.
    stale = true;
    requestAnimationFrame(() => requestAnimationFrame(() => { tellAddress(); soon(); }));
  }
  addEventListener('hashchange', moved);
  // An address the page writes itself, as the kit's tabs do, comes with no
  // hashchange (A704).
  for (const writes of ['pushState', 'replaceState']) {
    const own = window.history[writes];
    window.history[writes] = function (...given) {
      const was = location.hash;
      own.apply(this, given);
      if (location.hash !== was) moved();
    };
  }
  addEventListener('flutterInAppWebViewPlatformReady', () => {
    state.ready = true;
    send('ruddrReady', { address: location.hash, name: nameOf(location.hash), path: location.pathname });
    tellTitle();
    tellBox();
  });

  // ---- Its title: the document's own (L286), told once its head is in and
  // again as it changes. Never the view's, which reads as the page's
  // address until the document gives one.

  let toldTitle = null;
  function tellTitle() {
    if (!state.ready || document.readyState === 'loading') return;
    const title = document.title;
    if (title === toldTitle) return;
    toldTitle = title;
    send('ruddrTitle', { title });
  }
  addEventListener('DOMContentLoaded', tellTitle);

  // ---- A box with the cursor (L355): one of the page's fields, told as
  // the focus moves, once it has moved, so that Ctrl+Enter stays the
  // page's while one has it.

  // The inputs that take no text.
  const pressed = new Set(['button', 'submit', 'reset', 'checkbox', 'radio',
    'file', 'image', 'range', 'color', 'hidden']);
  // Whether [el] is a box you write in, or stands in one.
  const writes = (el) => el.isContentEditable || el instanceof HTMLTextAreaElement ||
    (el instanceof HTMLInputElement && !pressed.has(el.type));
  function boxHasCursor() {
    let el = document.activeElement;
    while (el && el.shadowRoot && el.shadowRoot.activeElement) el = el.shadowRoot.activeElement;
    return !!el && writes(el);
  }
  let toldBox = null;
  function tellBox() {
    if (!state.ready) return;
    const box = boxHasCursor();
    if (box === toldBox) return;
    toldBox = box;
    send('ruddrBox', { box });
  }
  addEventListener('focusin', () => setTimeout(tellBox), true);
  addEventListener('focusout', () => setTimeout(tellBox), true);

  // ---- Edit (docs.md, *Read, Edit, Markdown*; A268): with Edit on, a
  // click in a Markdown page's block opens its lines where it stands, as
  // the app gives them, its Markdown, its marks muted as the app's composer
  // mutes them (composer_text.dart), the app styling it again as you type.
  // A block is an element naming its lines in its file (S408's
  // `data-lines`): the innermost holding the click, or the whole of a
  // block you changed. Esc, or a click elsewhere, closes it, and tells the
  // app its words: the lines after it move by as many as it gained or lost,
  // and it stands as you left it until the app draws it again from the
  // page's Markdown ([draw]). Nothing changes until a click. What you type
  // is the script's own to apply, as the browser would, so that the app's
  // styling never loses a word: each edit is undone and done again with
  // Ctrl+Z, Ctrl+Shift+Z and Ctrl+Y. Ctrl+S saves, as the app's Save,
  // while the app has changes to save or a block is open.

  const edit = { on: false, saves: false, asked: null, open: null, closed: 0 };
  let editStyled = false;
  function editStyle() {
    if (editStyled) return;
    editStyled = true;
    const style = document.createElement('style');
    style.setAttribute('data-ruddr', '');
    // design page 73's `.blk` and `.hint`, in the page's own tokens, which
    // are the app's.
    style.textContent = `
      .ruddr-editing [data-lines] { cursor: text; }
      .ruddr-ed { list-style: none; }
      .ruddr-ed > .ruddr-blk { position: relative; margin: -6px -10px 0; padding: 6px 10px; border-radius: 8px;
        background: var(--surface); box-shadow: 0 0 0 1.5px color-mix(in srgb, var(--accent) 75%, transparent);
        color: var(--ink-2); }
      li.ruddr-ed > .ruddr-blk { margin-left: -30px; padding-left: 30px; }
      .ruddr-closed > .ruddr-blk { background: none; box-shadow: none; }
      .ruddr-tx { white-space: pre-wrap; outline: none; min-height: 1em; }
      .md .ruddr-tx span { pointer-events: auto; }
      .ruddr-tx .b { font-weight: 600; color: var(--ink); }
      .ruddr-tx .i { font-style: italic; }
      .ruddr-tx .s { text-decoration: line-through; }
      .ruddr-tx .u { text-decoration: underline; text-decoration-color: var(--accent); }
      .ruddr-tx .c { font: 13px/1.4 var(--font-code); color: var(--code); }
      .ruddr-tx .m.m { color: var(--ink-4); font-weight: 400; font-style: normal; }
      .ruddr-hint { position: absolute; right: 10px; bottom: 7px; font-size: 11px; line-height: 16px;
        font-weight: 400; color: var(--ink-4); pointer-events: none; user-select: none; }
      .ruddr-hint kbd { font: 500 10.5px var(--font-ui); padding: 1px 4px; border-radius: 4px;
        background: var(--surface); color: var(--ink-3); }`;
    (document.head || document.documentElement).appendChild(style);
  }
  // An element's lines, first and last, from its `data-lines`; null for
  // none.
  function blockLines(el) {
    const m = /^(\d+)-(\d+)$/.exec((el.getAttribute && el.getAttribute('data-lines')) || '');
    return m ? [parseInt(m[1], 10), parseInt(m[2], 10)] : null;
  }
  // The block a click on [target] opens: the whole of a block you changed
  // it's in, else the innermost element naming its lines that holds it.
  function blockAt(target) {
    let changed = null, block = null;
    for (let e = target; e && e !== document.body && e !== document.documentElement; e = e.parentElement) {
      if (!blockLines(e)) continue;
      if (e.hasAttribute('data-ruddr-changed')) changed = e;
      if (!block) block = e;
    }
    return changed || block;
  }
  // Where [node]'s [offset] stands in [root]'s text, from 0: a line's end
  // is its newline, and a pad that only shows an empty last line is none.
  function offsetIn(root, node, offset) {
    let count = 0;
    let found = null;
    const lengthOf = (n) => (n.nodeType === 3 ? n.nodeValue.length
      : Array.from(n.childNodes).reduce((sum, c) => sum + lengthOf(c), 0));
    const walk = (n) => {
      if (found !== null) return;
      if (n === node) {
        if (n.nodeType === 3) { found = count + offset; return; }
        for (let i = 0; i < offset && i < n.childNodes.length; i++) count += lengthOf(n.childNodes[i]);
        found = count;
        return;
      }
      if (n.nodeType === 3) { count += n.nodeValue.length; return; }
      for (const c of n.childNodes) walk(c);
    };
    walk(root);
    return found === null ? count : found;
  }
  // The open block's selection, its start and end in its text, the start
  // where it was anchored; its text's end when it holds none.
  function selectedIn(open) {
    const s = getSelection();
    if (!s || !s.anchorNode || !open.tx.contains(s.anchorNode) || !open.tx.contains(s.focusNode)) {
      return [open.text.length, open.text.length];
    }
    return [offsetIn(open.tx, s.anchorNode, s.anchorOffset), offsetIn(open.tx, s.focusNode, s.focusOffset)];
  }
  // The text node and offset [at] stands in, in [root].
  function nodeAt(root, at) {
    let left = at;
    let last = null;
    const walk = (n) => {
      for (const c of n.childNodes) {
        if (c.nodeType === 3) {
          if (left <= c.nodeValue.length) return [c, left];
          left -= c.nodeValue.length;
          last = c;
        } else if (c.nodeType === 1) {
          const found = walk(c);
          if (found) return found;
        }
      }
      return null;
    };
    return walk(root) || (last ? [last, last.nodeValue.length] : [root, 0]);
  }
  function placeIn(open, start, end) {
    const s = getSelection();
    if (!s) return;
    const [a, ao] = nodeAt(open.tx, start);
    const [f, fo] = nodeAt(open.tx, end);
    s.setBaseAndExtent(a, ao, f, fo);
  }
  // Draws the open block's text with its styling, each run its marks'
  // classes, and the selection from [start] to [end].
  function render(open, start, end) {
    const text = open.text;
    const frag = document.createDocumentFragment();
    let at = 0;
    for (const [from, to, marks] of open.runs) {
      const f = Math.max(from, at), t = Math.min(to, text.length);
      if (t <= f) continue;
      if (f > at) frag.appendChild(document.createTextNode(text.slice(at, f)));
      const span = document.createElement('span');
      span.className = marks.split('').join(' ');
      span.textContent = text.slice(f, t);
      frag.appendChild(span);
      at = t;
    }
    if (at < text.length) frag.appendChild(document.createTextNode(text.slice(at)));
    // An empty last line shows only with something after it.
    if (text === '' || text.endsWith('\n')) {
      const pad = document.createElement('br');
      pad.setAttribute('data-ruddr-pad', '');
      frag.appendChild(pad);
    }
    open.tx.replaceChildren(frag);
    placeIn(open, start, end);
  }
  // [runs] as they stand once [removed] characters at [at] became
  // [inserted] ones, until the app styles the text again: what a run
  // holds grows with what's typed inside it.
  function shifted(runs, at, removed, inserted) {
    const end = at + removed, by = inserted - removed;
    const out = [];
    for (const [f, t, marks] of runs) {
      let nf = f, nt = t;
      if (t <= at) {
        // Before it.
      } else if (f >= end) {
        nf = f + by; nt = t + by;
      } else if (f < at) {
        nt = t >= end ? t + by : at + inserted;
      } else {
        nf = at + inserted; nt = t >= end ? t + by : nf;
      }
      if (nt > nf) out.push([nf, nt, marks]);
    }
    return out;
  }
  // Puts [put] in place of the open block's text from [from] to [to], as
  // an edit of [type], the caret after it, kept for Ctrl+Z, and tells the
  // app its text.
  function changeText(open, from, to, put, type) {
    const was = open.text;
    const text = was.slice(0, from) + put + was.slice(to);
    if (text === was) { placeIn(open, from + put.length, from + put.length); return; }
    const now = Date.now();
    const typing = type === 'insertText' && open.lastType === 'insertText' &&
      now - open.lastAt < 1000 && from === open.caret;
    if (!typing) {
      open.undo.push({ text: was, selection: selectedIn(open) });
      open.redo = [];
    }
    open.lastType = type;
    open.lastAt = now;
    open.runs = shifted(open.runs, from, to - from, put.length);
    open.text = text;
    open.caret = from + put.length;
    render(open, open.caret, open.caret);
    send('ruddrTyped', { text });
  }
  // Ctrl+Z, or Ctrl+Shift+Z and Ctrl+Y: back to the text before the last
  // edit, or forward again.
  function history(open, back) {
    const from = back ? open.undo : open.redo;
    const to = back ? open.redo : open.undo;
    const step = from.pop();
    if (!step) return;
    to.push({ text: open.text, selection: selectedIn(open) });
    open.text = step.text;
    open.runs = [];
    open.lastType = null;
    render(open, step.selection[0], step.selection[1]);
    send('ruddrTyped', { text: open.text });
  }
  // The open block's text as its field holds it now, after the browser
  // wrote in it itself, as for a word an input method composed.
  function textIn(root) {
    let t = '';
    const walk = (n) => {
      for (const c of n.childNodes) {
        if (c.nodeType === 3) t += c.nodeValue;
        else if (c.nodeName === 'BR') { if (!c.hasAttribute('data-ruddr-pad') && c.nextSibling) t += '\n'; }
        else if (c.nodeType === 1) walk(c);
      }
    };
    walk(root);
    return t;
  }
  function synced(open) {
    const text = textIn(open.tx);
    if (text === open.text) return;
    open.undo.push({ text: open.text, selection: [open.caret, open.caret] });
    open.redo = [];
    open.text = text;
    open.runs = [];
    open.lastType = null;
    const [s, t] = selectedIn(open);
    open.caret = t;
    render(open, s, t);
    send('ruddrTyped', { text });
  }
  // Closes the open block: unchanged, it stands as it was; changed, as you
  // left it until the app draws it again ([draw]), named as changed, its
  // lines what they became, and those after it moved by as many as it
  // gained or lost, and the app is told, when [tell], its words and which
  // it was. What it closed, for the app; null for none, or no change.
  function shut(tell) {
    const open = edit.open;
    if (!open) return null;
    edit.open = null;
    const text = open.text;
    if (text === open.opened) {
      open.host.replaceWith(open.was);
      return null;
    }
    const [a, b] = open.lines;
    const count = text === '' ? 0 : text.split('\n').length;
    const by = count - (b - a + 1);
    const id = ++edit.closed;
    open.tx.removeAttribute('contenteditable');
    open.hint.remove();
    open.host.classList.add('ruddr-closed');
    open.host.setAttribute('data-ruddr-closed', String(id));
    open.host.setAttribute('data-ruddr-changed', '');
    for (const e of document.querySelectorAll('[data-lines]')) {
      if (e === open.host || inLayer(e)) continue;
      const l = blockLines(e);
      if (!l) continue;
      if (l[0] > b) e.setAttribute('data-lines', (l[0] + by) + '-' + (l[1] + by));
      else if (l[0] <= a && l[1] >= b) e.setAttribute('data-lines', l[0] + '-' + (l[1] + by));
    }
    if (count > 0) open.host.setAttribute('data-lines', a + '-' + (a + count - 1));
    else open.host.removeAttribute('data-lines');
    const said = { id, lines: a + '-' + b, text, item: open.item };
    if (tell) send('ruddrEdited', said);
    return said;
  }
  // Opens [el] as its lines' [text], styled as [runs] say.
  function openBlock(el, text, runs) {
    if (edit.open) shut(true);
    editStyle();
    const keeps = /^(li|p|h[1-6])$/.test(el.localName);
    const host = keeps ? el.cloneNode(false) : document.createElement('div');
    host.setAttribute('data-lines', el.getAttribute('data-lines'));
    if (el.hasAttribute('data-ruddr-changed')) host.setAttribute('data-ruddr-changed', '');
    host.classList.add('ruddr-ed');
    const box = document.createElement('div');
    box.className = 'ruddr-blk';
    const tx = document.createElement('div');
    tx.className = 'ruddr-tx';
    tx.setAttribute('contenteditable', 'plaintext-only');
    tx.spellcheck = false;
    const hint = document.createElement('span');
    hint.className = 'ruddr-hint';
    hint.setAttribute('contenteditable', 'false');
    hint.innerHTML = '<kbd>Esc</kbd> keeps it · <kbd>' +
      (primary.key === 'Meta' ? '⌘' : 'Ctrl') + '</kbd> <kbd>S</kbd> saves';
    box.append(tx, hint);
    host.appendChild(box);
    el.replaceWith(host);
    edit.open = {
      host, tx, hint, was: el, lines: blockLines(el), item: el.localName === 'li',
      text, opened: text, runs: runs || [], undo: [], redo: [],
      lastType: null, lastAt: 0, caret: text.length, composing: false,
    };
    tx.focus({ preventScroll: true });
    render(edit.open, text.length, text.length);
    return true;
  }
  const inOpen = (node) => !!(edit.open && node && edit.open.tx.contains(node));
  addEventListener('click', (e) => {
    if (!edit.on || inLayer(e.target) || noting(e)) return;
    if (edit.open && edit.open.host.contains(e.target)) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    if (e.button !== 0) return;
    if (edit.open) shut(true);
    const block = e.target instanceof Element ? blockAt(e.target) : null;
    edit.asked = block;
    if (!block) return;
    const [first, last] = blockLines(block);
    send('ruddrEdit', { first, last, item: block.localName === 'li' });
  }, true);
  addEventListener('keydown', (e) => {
    const key = e.key.length === 1 ? e.key.toLowerCase() : e.key;
    const held = e[primary.held] && !e.altKey;
    if (held && key === primary.save && !e.shiftKey && (edit.saves || edit.open)) {
      e.preventDefault();
      e.stopImmediatePropagation();
      shut(true);
      send('ruddrSave', {});
      return;
    }
    const open = edit.open;
    if (!open || !inOpen(e.target)) return;
    if (key === 'Escape' && !e.ctrlKey && !e.altKey && !e.shiftKey && !e.metaKey) {
      e.preventDefault();
      e.stopImmediatePropagation();
      shut(true);
    } else if (held && (key === 'z' || key === 'y')) {
      e.preventDefault();
      e.stopImmediatePropagation();
      history(open, key === 'z' && !e.shiftKey);
    }
  }, true);
  addEventListener('beforeinput', (e) => {
    const open = edit.open;
    if (!open || !inOpen(e.target)) return;
    const type = e.inputType;
    // An input method's words are the browser's to write, read once it's
    // done ([synced]).
    if (type === 'insertCompositionText') return;
    e.preventDefault();
    const [s, t] = selectedIn(open);
    let from = Math.min(s, t), to = Math.max(s, t);
    const ranged = () => {
      const r = e.getTargetRanges ? e.getTargetRanges()[0] : null;
      if (!r) return;
      from = offsetIn(open.tx, r.startContainer, r.startOffset);
      to = offsetIn(open.tx, r.endContainer, r.endOffset);
    };
    const pasted = () => (e.dataTransfer ? e.dataTransfer.getData('text/plain') : '') || '';
    let put = '';
    if (type === 'insertText') put = e.data || pasted();
    else if (type === 'insertReplacementText') { ranged(); put = e.data || pasted(); }
    else if (type === 'insertParagraph' || type === 'insertLineBreak') put = '\n';
    else if (type === 'insertFromPaste' || type === 'insertFromDrop' || type === 'insertFromYank') put = pasted();
    else if (type.startsWith('delete')) { if (from === to) ranged(); }
    else if (type === 'historyUndo' || type === 'historyRedo') { history(open, type === 'historyUndo'); return; }
    else return;
    changeText(open, from, to, put.replace(/\r\n?/g, '\n'), type);
  }, true);
  addEventListener('compositionstart', (e) => { if (inOpen(e.target)) edit.open.composing = true; }, true);
  addEventListener('compositionend', (e) => {
    if (!inOpen(e.target)) return;
    edit.open.composing = false;
    synced(edit.open);
  }, true);
  addEventListener('input', (e) => {
    const open = edit.open;
    if (!open || open.composing || !inOpen(e.target)) return;
    synced(open);
  }, true);

  // ---- As rendered, for comparing versions.

  function fnv(s) {
    let h = 0x811c9dc5;
    for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 0x01000193); }
    return (h >>> 0).toString(36);
  }
  function ownText(el) {
    let t = '';
    for (const n of el.childNodes) if (n.nodeType === 3) t += n.nodeValue;
    return norm(t);
  }
  // Its attributes but its style, and a Markdown block's lines (S408):
  // where it sits in its file, never what it says.
  function attrs(el) {
    const a = [];
    for (const at of el.attributes) if (at.name !== 'style' && at.name !== 'data-lines') a.push(at.name + '=' + at.value);
    return a.sort().join('&');
  }

  // What a touchpad's pan left of a pixel, by what it scrolled.
  const panRests = new WeakMap();

  // Where the wheel's notches over the app's margin take the page, while it
  // still glides there; none once it stands (L113).
  let wheelTo = null;
  addEventListener('scrollend', () => { wheelTo = null; }, { passive: true });

  // ---- What a scroll of yours draws (A746): by a finger, the wheel or a
  // touchpad, never the app's own nor the page's. Each frame that scrolls
  // counts, by how long it stood until the next, which the layer asks for after
  // each ([place]): this asks for none. It's over once [restsAfter] ms went by
  // with no scroll, as a finger's moves come further apart than a fast screen's
  // frames; or once what isn't its own takes over, none of whose frames count.
  const restsAfter = 150;
  // How long after your hand's move, at the most, a scroll is still its own.
  const handFor = 500;
  let hand = -Infinity;
  let run = null;
  const byHand = () => { hand = performance.now(); };
  addEventListener('scroll', () => {
    const now = performance.now();
    if (!run && now - hand < handFor) run = { began: null, at: null, until: 0, stood: {}, rest: 0, due: false, scrolledAt: 0 };
    if (run) run.scrolledAt = now;
  }, { capture: true, passive: true });
  // The frame that scrolled last stood until [now].
  function stoodUntil(now) {
    if (run.at === null) return;
    const ms = Math.round(now - run.at);
    run.stood[ms] = (run.stood[ms] || 0) + 1;
    run.until = now;
    run.at = null;
  }
  function counts(now) {
    if (!run) return;
    stoodUntil(now);
    if (!scrolled) {
      if (run.due) rested();
      return;
    }
    if (run.began === null) run.began = now;
    run.at = now;
    run.due = false;
    clearTimeout(run.rest);
    run.rest = setTimeout(timeUp, restsAfter);
  }
  // A page held longer than that hasn't drawn its next frame yet, which says
  // whether it scrolls on.
  function timeUp() {
    if (run.at === null) rested();
    else run.due = true;
  }
  // Your hand's move that scrolled it is spent with it; a newer one, whose scroll
  // the browser is yet to tell, begins the next.
  function rested() {
    if (!run) return;
    if (hand <= run.scrolledAt) hand = -Infinity;
    stoodUntil(performance.now());
    clearTimeout(run.rest);
    const { began, until, stood } = run;
    run = null;
    if (began !== null) send('ruddrDrew', { stood, took: Math.round(until - began) });
  }
  // Out of sight, a page draws no frame.
  document.addEventListener('visibilitychange', rested);

  // The frame that takes the page on after a flick over the app's margin
  // (A694); 0 once it stands. A touch, the wheel or a key on the page ends
  // it, as does each scroll the app asks for. While it goes, a notch of the
  // wheel waits for it to end: for a passive listener the browser scrolls at
  // once, beside the script, and the flight's next frame took that back.
  let flight = 0;
  const wheelWaits = { capture: true, passive: false };
  const stops = () => {
    cancelAnimationFrame(flight);
    flight = 0;
    removeEventListener('wheel', stops, wheelWaits);
  };
  const lands = () => { stops(); rested(); hand = -Infinity; };
  for (const own of ['pointerdown', 'touchstart', 'keydown']) {
    addEventListener(own, lands, { capture: true, passive: true });
  }
  // Your hand scrolls it, as the browser tells; the app's calls that take your
  // hand's moves to the page say so themselves.
  for (const own of ['wheel', 'touchmove']) {
    addEventListener(own, (e) => { if (e.isTrusted) byHand(); }, { capture: true, passive: true });
  }

  let scalableText = false;
  function textScale(page, scale) {
    if (location.href.split('#')[0] !== page) return;
    const text = document.querySelector('body > main.md');
    const sheet = document.head.querySelector('style')?.sheet;
    if (!text || !sheet) return;
    // WebKit leaves scrollY at the same pixel when the words above it
    // reflow. Keep the first block in sight at its old viewport position.
    const inSight = (el) => el.getBoundingClientRect().bottom > 0;
    const section = scrollY > 0 && Array.from(text.children).find(inSight);
    const block = section &&
      (Array.from(section.querySelectorAll('[data-lines]')).find(inSight) || section);
    const top = block && block.getBoundingClientRect().top;
    // Read the generated Markdown stylesheet's own sizes. Reflowing those
    // sizes works even in WebViews that ignore text-size-adjust percentages.
    if (!scalableText) {
      const scaled = (size) => 'calc(' + size + ' * var(--ruddr-text-scale, 1))';
      for (const { style } of sheet.cssRules) {
        if (!style) continue;
        if (style.fontSize.endsWith('px')) {
          style.fontSize = scaled(style.fontSize);
        } else if (style.font) {
          // A font shorthand with a variable family has no CSSOM fontSize.
          style.font = style.font.replace(/\b\d+(?:\.\d+)?px(?=\/)/, scaled);
        }
      }
      scalableText = true;
    }
    if (scale == null) {
      text.style.removeProperty('--ruddr-text-scale');
      text.style.removeProperty('-webkit-text-size-adjust');
    } else {
      text.style.setProperty('--ruddr-text-scale', scale);
      text.style.setProperty('-webkit-text-size-adjust', '100%');
    }
    if (block) {
      const by = block.getBoundingClientRect().top - top;
      if (by) scrollBy({ top: by, behavior: 'instant' });
    }
    soon();
  }

  window.__ruddr = {
    textScale,
    // Whether an address is a part of the page (A727), and a link's as its
    // file has it (A731).
    part, written,
    // Note mode, which the bar's toggle sets.
    noting(on) {
      state.noting = !!on;
      if (!on && !state.ctrl) hoverOn(null);
      return state.noting;
    },
    // Notes on a file's lines, as Files reads a Markdown file (A301), or
    // on elements, as on a page.
    onLines(on) {
      lined.on = !!on;
      return lined.on;
    },
    // The layer's colours: the app's, in its theme.
    theme(colors) { Object.assign(theme, colors); paint(); markSheet(); return true; },
    // Ctrl as the app's window holds it, where the page has no keys: held
    // alone, or not, let go or gone with another key, until the pointer
    // tells it was let go.
    ctrl(held) {
      ctrlHeld(!!held, !held);
      return state.ctrl;
    },
    // Puts the layer as the app has it: each note's element and each
    // question's, whose places it tells while the app [follows] them, all
    // of them now to begin with; the outlines of what changed, by
    // their paths as rendered, and the ring; a note and the ring on words
    // with them; and room under the page's end while a sheet stands over
    // its foot. Says which it found, and where each is in the page's
    // order.
    layer(spec) {
      layerRoot();
      underSheet(spec.under || 0);
      clear(layer.notes); clear(layer.marks); clear(layer.changes);
      for (const n of spec.notes || []) {
        layer.notes.push({ id: n.id, path: n.path, text: n.text, words: n.words || null,
          lines: n.lines || null, el: null, range: null });
      }
      for (const q of spec.questions || []) {
        layer.marks.push({ id: q.id, on: q.on, el: null });
      }
      for (const p of spec.changes || []) {
        layer.changes.push({ path: p, make: () => made('box chg'), box: null, el: null });
      }
      layer.ring = spec.ring
        ? { path: spec.ring.path, text: spec.ring.text, words: spec.ring.words || null,
          lines: spec.ring.lines || null, lands: true, moment: spec.ring.moment ?? null, el: null, range: null }
        : null;
      layer.follows = !!spec.follows;
      const out = refind();
      foundSaid = JSON.stringify(out);
      stand(true);
      return out;
    },
    // Goes to [address], as the page's own links do, then brings the
    // element at [path] with [text], or its [words] in it, or the block on
    // [lines] (A301), to the window's
    // middle, or, with the share [covered] of the window under the app's
    // sheet at its foot, to the middle of the room above it (L55), its top
    // there once it is taller than that room. [words] come into sight on
    // both axes, the page's own scroll first, as the page scrolls to an
    // element (A289's round 4), then to the middle of each region that
    // scrolls around them, the innermost first, and across the window,
    // whose whole width the sheet leaves them.
    async go(address, path, text, covered, words, lines) {
      lands();
      if (address && address !== location.hash) {
        location.hash = address;
        await new Promise((r) => setTimeout(r, 0));
        await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
      }
      const at = { path, text, words: words || null, lines: lines || null, lands: true, el: null, range: null };
      if (path || at.lines) refound(at);
      const el = at.el;
      if (el && shows(el)) {
        if (covered > 0 || at.range) {
          if (at.range) {
            el.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'instant' });
            reveal(at.range);
          } else {
            el.scrollIntoView({ block: 'center', behavior: 'instant' });
          }
          const [left, top, width, height] = placeOf(at) || rectOf(el);
          const room = innerHeight * (1 - covered);
          scrollBy({
            top: top - Math.max(0, (room - height) / 2),
            left: at.range ? left - Math.max(0, (innerWidth - width) / 2) : 0,
            behavior: covered > 0 ? 'instant' : 'auto',
          });
        } else {
          el.scrollIntoView({ block: 'center' });
        }
      }
      await new Promise((r) => requestAnimationFrame(r));
      stand();
      return { found: !!el, shows: shows(el) };
    },
    // The first change, brought to the window's middle.
    firstChange() {
      lands();
      fresh();
      const c = layer.changes.find((item) => shows(item.el));
      if (c) c.el.scrollIntoView({ block: 'center' });
      return !!c;
    },
    // Tells the app where the element at [path] is, or its [words] in it,
    // now and as it moves, for what the app floats over it; none stops.
    anchor(path, text, words) {
      layer.anchor = path ? { path, text, words: words || null, el: null, range: null } : null;
      if (layer.anchor) refound(layer.anchor);
      layer.anchorRect = '';
      stand();
      return !!(layer.anchor && layer.anchor.el);
    },
    names(addresses) {
      const out = {};
      for (const a of addresses) out[a] = nameOf(a);
      return out;
    },
    scrollY() { return scrollY; },
    scrollTo(y) { lands(); scrollTo(0, y); return scrollY; },
    // The block of a file's lines you read (A625): the first in sight that
    // holds no other, its lines, and how far down the window it stands; null
    // for none, and at the page's very top, where what comes first is read.
    blockRead() {
      if (scrollY <= 0) return null;
      for (const e of document.querySelectorAll('[data-lines]')) {
        const l = inLayer(e) || e.querySelector('[data-lines]') ? null : blockLines(e);
        const r = e.getBoundingClientRect();
        if (l && r.height > 0 && r.bottom > 0 && r.top < innerHeight) return { lines: l, at: r.top };
      }
      return null;
    },
    // Scrolls the page so that the block of [lines], or the nearest before
    // them, stands [at] down the window; how far down the page is then.
    standBlock(lines, at) {
      lands();
      const el = landingOn(lines);
      if (el) scrollBy({ top: el.getBoundingClientRect().top - at, left: 0, behavior: 'instant' });
      return scrollY;
    },
    // Scrolls the page itself [by] down, whatever is under the pointer: a
    // wheel's turn over the app's margin, eased in as Edge eases a notch
    // when it [glides], else a touchpad's move there, at once (L95). A
    // notch that comes while the last still glides goes on from where that
    // one takes the page, as Edge's do, not from where the page stands on
    // its way (L113).
    scrollDown(by, glides) {
      stops();
      stir();
      byHand();
      const root = document.scrollingElement;
      if (!glides) {
        wheelTo = null;
        scrollBy({ top: by, behavior: 'instant' });
        return true;
      }
      const most = Math.max(0, root.scrollHeight - root.clientHeight);
      wheelTo = Math.min(most, Math.max(0, (wheelTo ?? root.scrollTop) + by));
      root.scrollTo({ top: wheelTo, behavior: 'smooth' });
      return true;
    },
    // Flies the page on [by] down, [speed] pixels a second as it begins,
    // slowing as the app's own scrolls do (Flutter's
    // ClampingScrollSimulation), after a flick over the app's margin (A694).
    flyOn(by, speed) {
      stops();
      stir();
      byHand();
      wheelTo = null;
      const root = document.scrollingElement;
      const from = root.scrollTop;
      const slows = Math.log(0.78) / Math.log(0.9);
      const takes = 1000 * slows * by / speed;
      const began = performance.now();
      const frame = (now) => {
        const t = Math.min(1, Math.max(0, now - began) / takes);
        root.scrollTo({ top: from + by * (1 - Math.pow(1 - t, slows)), behavior: 'instant' });
        if (t < 1) flight = requestAnimationFrame(frame);
        else stops();
      };
      addEventListener('wheel', stops, wheelWaits);
      flight = requestAnimationFrame(frame);
      return true;
    },
    // Stands the page where a flick has flown it to.
    land() { lands(); return true; },
    // The page's own scrollbar, which hides while the app draws one beside
    // its margin (L95).
    bar(shows) {
      const style = document.documentElement.style;
      if (shows) style.removeProperty('scrollbar-width');
      else style.setProperty('scrollbar-width', 'none', 'important');
      return true;
    },
    // A touchpad's pan, as it comes: scrolls by [dx], [dy] the innermost
    // element under [x], [y] that can still scroll that way, or the page,
    // at once, as Edge follows the fingers. Where it lands on a whole
    // pixel short of or past the move, the difference goes with the next.
    pan(x, y, dx, dy) {
      stops();
      stir();
      byHand();
      const by = (el, left, top) => {
        const rest = panRests.get(el) || { left: 0, top: 0 };
        const want = { left: el.scrollLeft + left + rest.left, top: el.scrollTop + top + rest.top };
        el.scrollTo({ left: want.left, top: want.top, behavior: 'instant' });
        // A pixel or more short is its end, not a pixel's part.
        const keep = (d) => (Math.abs(d) < 1 ? d : 0);
        panRests.set(el, { left: keep(want.left - el.scrollLeft), top: keep(want.top - el.scrollTop) });
      };
      const can = (el, across, d) => {
        const style = getComputedStyle(el);
        if (!/(auto|scroll|overlay)/.test(across ? style.overflowX : style.overflowY)) return false;
        if (across) return d < 0 ? el.scrollLeft > 0 : el.scrollLeft + el.clientWidth < el.scrollWidth - 1;
        return d < 0 ? el.scrollTop > 0 : el.scrollTop + el.clientHeight < el.scrollHeight - 1;
      };
      const scroller = (across, d) => {
        for (let el = document.elementFromPoint(x, y); el && el !== document.body
            && el !== document.documentElement; el = el.parentElement) {
          if (can(el, across, d)) return el;
        }
        return document.scrollingElement;
      };
      const sx = dx ? scroller(true, dx) : null;
      const sy = dy ? scroller(false, dy) : null;
      if (sx && sx === sy) {
        by(sx, dx, dy);
      } else {
        if (sx) by(sx, dx, 0);
        if (sy) by(sy, 0, dy);
      }
      return true;
    },
    // Edit on or off (A268), and whether Ctrl+S is the app's Save: while
    // it has changes to save.
    edit(on, saves) {
      edit.on = !!on;
      edit.saves = !!saves;
      if (edit.on) editStyle();
      document.documentElement.classList.toggle('ruddr-editing', edit.on);
      return true;
    },
    // Opens the block a click asked for, or [startsAt] found, whose lines
    // are [lines], as `3-4`, as [text], styled as [runs] say: each
    // `[from, to, marks]`, its marks' letters. Whether it opened.
    open(lines, text, runs) {
      const el = edit.asked;
      edit.asked = null;
      if (!el || !el.isConnected || el.getAttribute('data-lines') !== lines) return false;
      return openBlock(el, text, runs);
    },
    // Styles the open block again as [runs] say, while its text is still
    // [text] and no input method writes in it.
    style(text, runs) {
      const open = edit.open;
      if (!open || open.text !== text || open.composing) return false;
      if (JSON.stringify(open.runs) === JSON.stringify(runs)) return true;
      const [s, t] = selectedIn(open);
      open.runs = runs;
      render(open, s, t);
      return true;
    },
    // Closes the open block, as Esc does, the app not told: what it
    // closed, null for none or no change.
    close() { return shut(false); },
    // Draws the block closed as [id] as [html], whose blocks name their
    // lines from [first], in its place, as many lines on as the lines
    // before it moved since; none for [html] null. Each block of it is
    // named changed. Whether it was there.
    draw(id, html, first) {
      const host = document.querySelector('[data-ruddr-closed="' + id + '"]');
      if (!host) return false;
      const now = blockLines(host);
      const by = now ? now[0] - first : 0;
      const t = document.createElement('template');
      t.innerHTML = html || '';
      for (const e of t.content.querySelectorAll('[data-lines]')) {
        const l = blockLines(e);
        if (l) e.setAttribute('data-lines', (l[0] + by) + '-' + (l[1] + by));
      }
      for (const e of t.content.children) e.setAttribute('data-ruddr-changed', '');
      host.replaceWith(t.content);
      return true;
    },
    // The whole page drawn again as [html], as after the whole Markdown
    // changed, a block open closed with no word of it told; each block
    // whose lines [changed] holds, `[first, last]` each, named changed, a
    // list's items each its own.
    drawAll(html, changed) {
      edit.open = null;
      edit.asked = null;
      const main = document.querySelector('main') || document.body;
      const t = document.createElement('template');
      t.innerHTML = html || '';
      const touched = (e) => {
        const l = blockLines(e);
        return !!l && changed.some(([a, b]) => l[0] <= b && a <= l[1]);
      };
      for (const e of t.content.children) {
        const items = /^(ul|ol)$/.test(e.localName)
          ? Array.from(e.children).filter((c) => c.localName === 'li' && blockLines(c))
          : [];
        for (const item of items.length ? items : [e]) {
          if (touched(item)) item.setAttribute('data-ruddr-changed', '');
        }
      }
      main.replaceChildren(t.content);
      return true;
    },
    // The block that starts at line [first], for the app to open it: the
    // whole of a block you changed, else the innermost; its lines, as
    // `3-4`, null for none.
    startsAt(first) {
      let found = null;
      for (const e of document.querySelectorAll('[data-lines]')) {
        const l = blockLines(e);
        if (!l || l[0] !== first || inLayer(e)) continue;
        if (!found || !found.hasAttribute('data-ruddr-changed')) found = e;
      }
      edit.asked = found;
      return found ? found.getAttribute('data-lines') : null;
    },
    rendered() {
      const out = [];
      const walk = (el, path, depth) => {
        if (el.localName === 'ruddr-layer' || el.localName === 'ruddr-foot') return;
        const text = ownText(el);
        out.push([depth, path, el.localName, fnv(attrs(el)), fnv(text), text.slice(0, 80)]);
        let i = 0;
        for (const c of el.children) { i++; walk(c, path + '>' + c.localName + ':' + i, depth + 1); }
      };
      walk(document.documentElement, 'html', 0);
      return out;
    },
  };
})''';

/// The handlers the page script calls, by name, read from the script
/// itself: each `send('<name>', …)` in it.
final Set<String> pageScriptSends = {
  for (final call in RegExp(r"(?<![\w.])send\('(\w+)'").allMatches(pageScript))
    call[1]!,
};
