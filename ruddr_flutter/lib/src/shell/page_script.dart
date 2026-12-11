import 'dart:convert';

import '../theme/motion.dart';
import 'page_web.dart' show handedKeys;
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
///   address with its state's name, and the question whose element holds
///   it, if one does. With either, what's under the pointer takes an
///   outline once the pointer rests on it, which glides from one element
///   to the next (A49, A51), what a scroll brings under a still pointer
///   too. Ctrl with another key is a shortcut: the
///   outline goes at once, and clicks are the page's until Ctrl is let go
///   (decisions.md, *Ctrl to note*). On the phone, a long press notes what
///   it's on, unless the page took its context menu for itself (L56).
/// - **The layer:** the app's own, in a shadow root outside the page's
///   body, which the page's styles never reach: the ring on what you have
///   open, which glides to the next as that changes, and the outlines of
///   what changed since you last looked. No dots or markers (L47): it tells
///   the app `ruddrPlaces`, where each note's and question's element is in
///   the page's window, or that it doesn't show, for the cards the app sets
///   level with them. It follows scroll, resize, the page's own changes and
///   its states, and finds each element again as the page changes, by its
///   text first, then its path, telling the app `ruddrFound` when what it
///   finds changes, with each question's element's words.
/// - **Where the page is:** `ruddrAddress` as the page loads and at each
///   address it goes to, with the state's name: the text of the page's tab
///   for it (`[role=tab]`), as design pages mark them.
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
/// - **As rendered:** `rendered()`, each element in document order, for
///   comparing two versions.
/// - **A touchpad's pans:** `pan(x, y, dx, dy)` scrolls what is under the
///   fingers by their move at once, as Edge does (L45): WebView2 eases in
///   each wheel event the app could send it instead.
/// - **Beside the margin** (L95): `scrollDown(by, glides)` scrolls the page
///   itself, as a wheel or a touchpad over the app's margin moves it, and
///   `bar(shows)` hides the page's own scrollbar while the app draws one
///   at the margin's end; `ruddrPlaces` tells how tall the page is too.
/// - **Its images** load as the page does, never lazily as you scroll near
///   them (L177), so that one with no size given moves nothing mid-scroll.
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
    '$_script(${jsonEncode(_times)}, ${jsonEncode(_primary)});\n'
    '${handedKeys(head: false)}';

/// The primary key, Ctrl or ⌘ on macOS (A123), as the script reads it: as
/// a pointer's or a key's event names it held, and as its key's own event
/// names it.
Map<String, String> get _primary => primaryIsCommand
    ? {'held': 'metaKey', 'key': 'Meta'}
    : {'held': 'ctrlKey', 'key': 'Control'};

/// How long the pointer rests on an element before the outline goes there
/// (decisions.md, *Hovering to note*), so that what it only crosses on its
/// way moves nothing.
const hoverRest = Duration(milliseconds: 80);

/// The script's times, the app's own: the outline's rest, its glide over
/// motion.md's medium time, and a moment's ring's fade in and out over its
/// short time (asks/p1 n3).
final _times = {
  'rest': hoverRest.inMilliseconds,
  'glide': Motion.full.medium.inMilliseconds,
  'fade': Motion.full.short.inMilliseconds,
};

/// [pageScript] as a function of [_times] and [_primary].
const _script = r'''
((times, primary) => {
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

  // ---- A state's name: the page's tab for its address.

  function keyOf(tab) {
    return tab.dataset.go || tab.getAttribute('aria-controls') ||
      (tab.getAttribute('href') || '').replace(/^#/, '') || tab.id || '';
  }
  function nameOf(address) {
    const bare = (address || '').replace(/^#/, '');
    if (!bare) return null;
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
  const inLayer = (el) => !!(el && el.closest && el.closest('ruddr-layer'));

  // What the layer follows: each note's and question's element, whose
  // place it tells, and each box over an element of the page, as the app
  // gave them. Each finds its element again whenever the page changes or
  // goes to another state, never keeping the one it found: a page's script
  // may build a state anew, with the same path and text.
  const layer = { notes: [], marks: [], changes: [], ring: null, anchor: null, anchorRect: '' };
  // Whether the page changed since the layer's elements were found, and
  // what the app was last told it found, and where.
  let stale = false;
  let foundSaid = '';
  let placesSaid = '';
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
      n.el = find(n.path, n.text);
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
    if (layer.ring) layer.ring.el = find(layer.ring.path, layer.ring.text);
    if (layer.anchor) layer.anchor.el = find(layer.anchor.path, layer.anchor.text);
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
  // Where each note's and question's element is in the window, or null
  // while it doesn't show, as the app's cards stand level with them, and
  // how far down the page is, which the app keeps as it leaves the page.
  function tellPlaces() {
    const at = (item) => (shows(item.el) ? rectOf(item.el) : null);
    const places = {
      notes: {}, questions: {}, viewport: [innerWidth, innerHeight], y: scrollY,
      height: document.scrollingElement ? document.scrollingElement.scrollHeight : innerHeight,
    };
    for (const n of layer.notes) places.notes[n.id] = at(n);
    for (const m of layer.marks) places.questions[m.id] = at(m);
    const said = JSON.stringify(places);
    if (said === placesSaid) return;
    placesSaid = said;
    send('ruddrPlaces', places);
  }
  let placing = 0;
  function place() {
    placing = 0;
    fresh();
    for (const c of layer.changes) boxOver(c, 3);
    ringed();
    outlined();
    tellPlaces();
    if (layer.anchor) {
      const rect = shows(layer.anchor.el) ? rectOf(layer.anchor.el) : null;
      const said = JSON.stringify(rect);
      if (said !== layer.anchorRect) {
        layer.anchorRect = said;
        send('ruddrRect', { rect, viewport: [innerWidth, innerHeight] });
      }
    }
  }
  const soon = () => { if (!placing) placing = requestAnimationFrame(place); };
  addEventListener('scroll', soon, { capture: true, passive: true });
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
  // or says, or to an id, may change which element is whose.
  new MutationObserver((records) => {
    const page = records.filter((r) => !inLayer(r.target));
    if (!page.length) return;
    tellTitle();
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
    const el = layer.ring ? layer.ring.el : null;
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
    if (held) hoverOn(state.under);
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
  // Tells the app of a note on what [e] is on: the page's, a question's
  // element included (decisions.md, A note on any element starts its own
  // thread).
  function noteOn(e) {
    const first = e.composedPath()[0];
    const el = first instanceof Element ? first : e.target;
    if (!(el instanceof Element)) return;
    send('ruddrNote', {
      path: cssPath(el), tag: el.localName, text: textOf(el), rect: rectOf(el),
      address: location.hash, name: nameOf(location.hash) || nearestName(el),
      viewport: [innerWidth, innerHeight],
    });
  }
  addEventListener('click', (e) => {
    if (inLayer(e.target) || !noting(e)) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    if (e.button !== 0) return;
    noteOn(e);
  }, true);
  // A long press notes what it's on, as a touch's context menu comes after
  // the page's own handlers, unless one of them took it for the page
  // (L56): a mouse's right click stays the page's.
  let touched = false;
  addEventListener('pointerdown', (e) => { touched = e.pointerType === 'touch'; }, true);
  addEventListener('contextmenu', (e) => {
    if (!touched || e.defaultPrevented || inLayer(e.target)) return;
    e.preventDefault();
    noteOn(e);
  });
  // Where a mouse's pointer stands on the page, for what a scroll brings
  // under it; null off the page, or for a touch, which scrolls the page
  // under itself.
  let pointerAt = null;
  addEventListener('pointermove', (e) => {
    // A pointer without Ctrl tells it was let go.
    if (!e[primary.held]) state.spent = false;
    pointerAt = e.pointerType === 'touch' ? null : [e.clientX, e.clientY];
    state.under = e.target instanceof Element && !inLayer(e.target) ? e.target : null;
    hoverOn(noting(e) ? state.under : null);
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
    hoverOn(noting(null) ? state.under : null);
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

  // ---- Where the page is.

  function tellAddress() {
    send('ruddrAddress', { address: location.hash, name: nameOf(location.hash), y: scrollY });
  }
  addEventListener('hashchange', () => {
    // The page's own handler shows the state first, and the layer finds its
    // elements again in it.
    stale = true;
    requestAnimationFrame(() => requestAnimationFrame(() => { tellAddress(); soon(); }));
  });
  addEventListener('flutterInAppWebViewPlatformReady', () => {
    state.ready = true;
    send('ruddrReady', { address: location.hash, name: nameOf(location.hash) });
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
  function boxHasCursor() {
    let el = document.activeElement;
    while (el && el.shadowRoot && el.shadowRoot.activeElement) el = el.shadowRoot.activeElement;
    if (!el) return false;
    if (el.isContentEditable || el instanceof HTMLTextAreaElement) return true;
    return el instanceof HTMLInputElement && !pressed.has(el.type);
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
    if (held && key === 's' && !e.shiftKey && (edit.saves || edit.open)) {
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

  window.__ruddr = {
    // Note mode, which the bar's toggle sets.
    noting(on) {
      state.noting = !!on;
      if (!on && !state.ctrl) hoverOn(null);
      return state.noting;
    },
    // The layer's colours: the app's, in its theme.
    theme(colors) { Object.assign(theme, colors); paint(); return true; },
    // Ctrl as the app's window holds it, where the page has no keys: held
    // alone, or not, let go or gone with another key, until the pointer
    // tells it was let go.
    ctrl(held) {
      ctrlHeld(!!held, !held);
      return state.ctrl;
    },
    // Puts the layer as the app has it: each note's element and each
    // question's, whose places it tells, the outlines of what changed, by
    // their paths as rendered, and the ring. Says which it found, and where
    // each is in the page's order.
    layer(spec) {
      layerRoot();
      clear(layer.notes); clear(layer.marks); clear(layer.changes);
      for (const n of spec.notes || []) {
        layer.notes.push({ id: n.id, path: n.path, text: n.text, el: null });
      }
      for (const q of spec.questions || []) {
        layer.marks.push({ id: q.id, on: q.on, el: null });
      }
      for (const p of spec.changes || []) {
        layer.changes.push({ path: p, make: () => made('box chg'), box: null, el: null });
      }
      layer.ring = spec.ring
        ? { path: spec.ring.path, text: spec.ring.text, moment: spec.ring.moment ?? null, el: null }
        : null;
      const out = refind();
      foundSaid = JSON.stringify(out);
      place();
      return out;
    },
    // Goes to [address], as the page's own links do, then brings the
    // element at [path] with [text] to the window's middle, or, with the
    // share [covered] of the window under the app's sheet at its foot, to
    // the middle of the room above it (L55), its top there once it is
    // taller than that room.
    async go(address, path, text, covered) {
      if (address && address !== location.hash) {
        location.hash = address;
        await new Promise((r) => setTimeout(r, 0));
        await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
      }
      const el = path ? find(path, text) : null;
      if (el && shows(el)) {
        if (covered > 0) {
          el.scrollIntoView({ block: 'center', behavior: 'instant' });
          const r = el.getBoundingClientRect();
          const room = innerHeight * (1 - covered);
          scrollBy({ top: r.top - Math.max(0, (room - r.height) / 2), behavior: 'instant' });
        } else {
          el.scrollIntoView({ block: 'center' });
        }
      }
      await new Promise((r) => requestAnimationFrame(r));
      place();
      return { found: !!el, shows: shows(el) };
    },
    // The first change, brought to the window's middle.
    firstChange() {
      fresh();
      const c = layer.changes.find((item) => shows(item.el));
      if (c) c.el.scrollIntoView({ block: 'center' });
      return !!c;
    },
    // Tells the app where the element at [path] is, now and as it moves,
    // for what the app floats over it; none stops.
    anchor(path, text) {
      layer.anchor = path ? { path, text, el: find(path, text) } : null;
      layer.anchorRect = '';
      place();
      return !!(layer.anchor && layer.anchor.el);
    },
    names(addresses) {
      const out = {};
      for (const a of addresses) out[a] = nameOf(a);
      return out;
    },
    scrollY() { return scrollY; },
    scrollTo(y) { scrollTo(0, y); return scrollY; },
    // Scrolls the page itself [by] down, whatever is under the pointer: a
    // wheel's turn over the app's margin, eased in as Edge eases a notch
    // when it [glides], else a touchpad's move there, at once (L95). A
    // notch that comes while the last still glides goes on from where that
    // one takes the page, as Edge's do, not from where the page stands on
    // its way (L113).
    scrollDown(by, glides) {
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
        if (el.localName === 'ruddr-layer') return;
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
