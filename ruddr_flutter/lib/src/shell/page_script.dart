import 'dart:convert';

import '../theme/motion.dart';

/// The app's script on an agent's page (decisions.md, *A page in the app*;
/// pages.md, *K4's results*): a user script in the page's own world, added
/// at the document's start, since an isolated world has no bridge on
/// Windows. It talks to the app through JavaScript handlers, and the app to
/// it by calling `window.__ruddr`:
///
/// - **Notes:** with note mode on, or Alt held, a click pins a note: the
///   page never sees it, and the app hears `ruddrNote` with the element's
///   id-anchored path, its tag, its text, its rect, the page's address
///   with its state's name, and the question whose element holds it, if
///   one does. With either, what's under the pointer takes an outline once
///   the pointer rests on it, which glides from one element to the next
///   (A49, A51).
/// - **The layer:** the app's own, in a shadow root outside the page's
///   body, which the page's styles never reach: each note's dot, each
///   question's marker, which the app hears as `ruddrPick`, the ring on what
///   you have open, and the outlines of what changed since you last looked.
///   It follows scroll, resize, the page's own changes and its states, and
///   finds each element again as the page changes, by its text first, then
///   its path, telling the app `ruddrFound` when what it finds changes.
/// - **Where the page is:** `ruddrAddress` as the page loads and at each
///   address it goes to, with the state's name: the text of the page's tab
///   for it (`[role=tab]`), as design pages mark them.
/// - **As rendered:** `rendered()`, each element in document order, for
///   comparing two versions.
/// - **A touchpad's pans:** `pan(x, y, dx, dy)` scrolls what is under the
///   fingers by their move at once, as Edge does (L45): WebView2 eases in
///   each wheel event the app could send it instead.
///
/// The page's own script sees all of it, and can call the handlers itself:
/// what a note says comes from the page, not from a proven click.
final pageScript = '$_script(${jsonEncode(_times)});';

/// How long the pointer rests on an element before the outline goes there
/// (decisions.md, *Hovering to note*), so that what it only crosses on its
/// way moves nothing.
const hoverRest = Duration(milliseconds: 80);

/// The script's times, the app's own: the outline's rest, and its glide over
/// motion.md's medium time.
final _times = {
  'rest': hoverRest.inMilliseconds,
  'glide': Motion.full.medium.inMilliseconds,
};

/// [pageScript] as a function of [_times].
const _script = r'''
((times) => {
  if (window.__ruddr) return;
  const send = (name, data) => {
    try { window.flutter_inappwebview.callHandler(name, data); } catch (_) {}
  };
  const norm = (s) => (s || '').replace(/\s+/g, ' ').trim();
  const state = { noting: false, alt: false, hovered: null, ready: false };
  const theme = {
    accent: '#F7A400', ink2: '#A1A1AA', surface: '#1C1D21', line2: '#3F3F46',
    ink: '#F4F4F5', shadow: '0 1px 2px rgba(0,0,0,.3)',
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
      .hover { left: 0; top: 0; border: 1.5px solid var(--ink2); border-radius: 7px; }
      /* motion.md's medium time on the app's one curve, as app.css writes it */
      .hover.glide { transition: transform ${times.glide}ms cubic-bezier(.2, 0, 0, 1),
        width ${times.glide}ms cubic-bezier(.2, 0, 0, 1), height ${times.glide}ms cubic-bezier(.2, 0, 0, 1); }
      @media (prefers-reduced-motion: reduce) { .hover.glide { transition: none; } }
      .ring { border: 2px solid var(--ink2); }
      .chg { border: 2px solid var(--accent); }
      .dot, .mark { position: fixed; pointer-events: auto; cursor: pointer; box-sizing: border-box;
        background: var(--surface); box-shadow: 0 0 0 1px var(--line2), var(--shadow); color: var(--ink2); }
      .dot { width: 22px; height: 22px; border-radius: 50%; display: grid; place-items: center; }
      .dot svg { width: 12px; height: 12px; }
      .dot.done { opacity: .55; }
      .mark { height: 22px; padding: 0 9px; border-radius: 999px; display: inline-flex; align-items: center; gap: 6px;
        font: 600 11px/1 ui-monospace, 'Geist Mono', monospace; color: var(--ink); white-space: nowrap; }
      .mark::before { content: ''; width: 7px; height: 7px; border-radius: 50%; background: var(--accent); }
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
  const user = '<svg viewBox="0 0 16 16"><circle cx="8" cy="5.6" r="2.8" fill="currentColor"/><path d="M2.8 14a5.2 5.2 0 0 1 10.4 0z" fill="currentColor"/></svg>';
  const inLayer = (el) => !!(el && el.closest && el.closest('ruddr-layer'));

  // What the layer shows: each a box or a pin over an element of the page,
  // as the app gave it. Each finds its element again whenever the page
  // changes or goes to another state, never keeping the one it found: a
  // page's script may build a state anew, with the same path and text.
  const layer = { notes: [], marks: [], changes: [], ring: null, anchor: null, anchorRect: '' };
  // Whether the page changed since the layer's elements were found, and
  // what the app was last told it found.
  let stale = false;
  let foundSaid = '';
  function orderOf() {
    const order = new Map();
    let i = 0;
    for (const el of document.getElementsByTagName('*')) order.set(el, i++);
    return order;
  }
  // Finds each of the layer's elements again, and says what it found: each
  // note's place in the page and its path, each question's place, and how
  // many changes it has.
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
      out.questions[m.id] = m.el ? { order: order.get(m.el) } : null;
    }
    for (const c of layer.changes) {
      const el = byIndexPath(c.path);
      c.el = el && el !== document.documentElement && el !== document.body ? el : null;
      if (c.el) out.changes++;
    }
    if (layer.ring) layer.ring.el = find(layer.ring.path, layer.ring.text);
    if (layer.anchor) layer.anchor.el = find(layer.anchor.path, layer.anchor.text);
    for (const item of [...layer.notes, ...layer.marks, ...layer.changes, layer.ring]) {
      if (item) boxed(item);
    }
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
  // A pin just past an element's top right, kept inside the window, and
  // moved down past the pins before it on that spot.
  function pinBeside(item, taken) {
    if (!item.box) return;
    if (!shows(item.el)) { item.box.classList.add('off'); return; }
    item.box.classList.remove('off');
    const r = item.el.getBoundingClientRect();
    const w = item.box.offsetWidth || 22;
    let left = Math.min(r.right + 10, innerWidth - w - 4);
    let top = r.top + 1;
    const key = Math.round(left) + ':' + Math.round(top);
    const n = taken.get(key) || 0;
    taken.set(key, n + 1);
    top += n * 26;
    item.box.style.left = left + 'px';
    item.box.style.top = top + 'px';
  }
  let placing = 0;
  function place() {
    placing = 0;
    fresh();
    for (const c of layer.changes) boxOver(c, 3);
    if (layer.ring) boxOver(layer.ring, 4);
    outlined();
    const taken = new Map();
    for (const m of layer.marks) pinBeside(m, taken);
    for (const d of layer.notes) pinBeside(d, taken);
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
  // The page's own changes move what the layer shows; those to what it holds
  // or says, or to an id, may change which element is whose.
  new MutationObserver((records) => {
    const page = records.filter((r) => !inLayer(r.target));
    if (!page.length) return;
    if (page.some((r) => r.type !== 'attributes' || r.attributeName === 'id')) stale = true;
    soon();
  }).observe(document, { subtree: true, childList: true, attributes: true, characterData: true });

  function clear(list) { for (const item of list) if (item.box) item.box.remove(); list.length = 0; }

  // The outline on what's under the pointer, with note mode on or Alt
  // held: one box for the page's life. It goes to an element only once the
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

  // ---- Clicks to note: with note mode on or Alt held, the page never
  // sees them.

  const noting = (e) => state.noting || state.alt || e.altKey;
  const swallow = (e) => {
    if (inLayer(e.target) || !noting(e)) return;
    e.preventDefault();
    e.stopImmediatePropagation();
  };
  for (const type of ['pointerdown', 'pointerup', 'mousedown', 'mouseup', 'dblclick', 'auxclick', 'contextmenu']) {
    addEventListener(type, swallow, true);
  }
  addEventListener('click', (e) => {
    if (inLayer(e.target) || !noting(e)) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    if (e.button !== 0) return;
    const first = e.composedPath()[0];
    const el = first instanceof Element ? first : e.target;
    if (!(el instanceof Element)) return;
    // A note on a question's element, or in it, goes to that question.
    fresh();
    const on = layer.marks.find((m) => m.el && (m.el === el || m.el.contains(el)));
    send('ruddrNote', {
      path: cssPath(el), tag: el.localName, text: textOf(el), rect: rectOf(el),
      address: location.hash, name: nameOf(location.hash) || nearestName(el),
      viewport: [innerWidth, innerHeight], question: on ? on.id : null,
    });
  }, true);
  addEventListener('pointermove', (e) => {
    const el = noting(e) && e.target instanceof Element && !inLayer(e.target) ? e.target : null;
    hoverOn(el);
  }, true);
  addEventListener('keydown', (e) => { if (e.key === 'Alt') { state.alt = true; e.preventDefault(); } }, true);
  addEventListener('keyup', (e) => {
    if (e.key !== 'Alt') return;
    state.alt = false;
    e.preventDefault();
    if (!state.noting) hoverOn(null);
  }, true);
  addEventListener('blur', () => { state.alt = false; if (!state.noting) hoverOn(null); });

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
    send('ruddrReady', { address: location.hash, name: nameOf(location.hash), title: document.title });
  });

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
  function attrs(el) {
    const a = [];
    for (const at of el.attributes) if (at.name !== 'style') a.push(at.name + '=' + at.value);
    return a.sort().join('&');
  }

  // What a touchpad's pan left of a pixel, by what it scrolled.
  const panRests = new WeakMap();

  window.__ruddr = {
    // Note mode, which the bar's toggle sets.
    noting(on) {
      state.noting = !!on;
      if (!on && !state.alt) hoverOn(null);
      return state.noting;
    },
    // The layer's colours: the app's, in its theme.
    theme(colors) { Object.assign(theme, colors); paint(); return true; },
    // Alt as the app's window holds it, where the page has no keys.
    alt(on) {
      state.alt = !!on;
      if (!on && !state.noting) hoverOn(null);
      return state.alt;
    },
    // Puts the layer as the app has it: each note's dot, each question's
    // marker, the outlines of what changed, by their paths as rendered,
    // and the ring. Says which it found, and where each is in the page.
    layer(spec) {
      layerRoot();
      clear(layer.notes); clear(layer.marks); clear(layer.changes);
      for (const n of spec.notes || []) {
        const make = () => {
          const box = made('dot' + (n.open ? '' : ' done'), user);
          box.title = n.title || '';
          box.addEventListener('click', (e) => { e.stopPropagation(); send('ruddrPick', { kind: 'note', id: n.id }); });
          return box;
        };
        layer.notes.push({ id: n.id, path: n.path, text: n.text, make, box: null, el: null });
      }
      for (const q of spec.questions || []) {
        const make = () => {
          const box = made('mark');
          box.textContent = q.code;
          box.addEventListener('click', (e) => { e.stopPropagation(); send('ruddrPick', { kind: 'question', id: q.id }); });
          return box;
        };
        layer.marks.push({ id: q.id, on: q.on, make, box: null, el: null });
      }
      for (const p of spec.changes || []) {
        layer.changes.push({ path: p, make: () => made('box chg'), box: null, el: null });
      }
      if (layer.ring && layer.ring.box) layer.ring.box.remove();
      layer.ring = spec.ring
        ? { path: spec.ring.path, text: spec.ring.text, make: () => made('box ring'), box: null, el: null }
        : null;
      const out = refind();
      foundSaid = JSON.stringify(out);
      place();
      return out;
    },
    // Goes to [address], as the page's own links do, then brings the
    // element at [path] with [text] to the window's middle.
    async go(address, path, text) {
      if (address && address !== location.hash) {
        location.hash = address;
        await new Promise((r) => setTimeout(r, 0));
        await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
      }
      const el = path ? find(path, text) : null;
      if (el && shows(el)) el.scrollIntoView({ block: 'center' });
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
