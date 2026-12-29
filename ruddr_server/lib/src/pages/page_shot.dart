import 'dart:convert';
import 'dart:typed_data';

import 'headless_chromium.dart';

/// The size and theme a state of a page's drawing is shot at (L305): a
/// capture's of the app, [width] by [height] logical pixels at [ratio]
/// pixels each, [dark] or light.
typedef ShotSize = ({double width, double height, double ratio, bool dark});

/// Why a page can't be shot at a state: its words, for the CLI.
final class ShotFault implements Exception {
  const ShotFault(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Shoots the state at [address] of the page [tab] opens at [url], as
/// `ruddr page shot` does (L305; pages.md, *A drawing stays true to the
/// app*), and returns it as PNG.
///
/// The page is opened at its address, `#<section>-<state>`, in [size]'s
/// theme, so its own script shows the state as it does for a reader who
/// follows a link to it; nothing of the command's sets it. Its drawing is
/// the section's stage's, the child of its `.dp-fit` the state shows, or
/// the element at [on] in the section when given. It's laid out alone at
/// the window's top left corner at [size], at real size (scale 1), the
/// rest of the page hidden over the page's ground, and shot once its
/// fonts, its images and its transitions are done.
///
/// Throws [ShotFault] for an address no section of the page holds, a
/// state its section doesn't have or its script didn't show, or a state
/// that shows no drawing.
Future<Uint8List> shootState(
  ChromiumTab tab,
  Uri url, {
  required String address,
  required ShotSize size,
  String? on,
}) async {
  // A window as big as the drawing, and as a desktop page's at least, so
  // the page around it lays out as it does for a reader.
  await tab.open(
    url.replace(fragment: address),
    dark: size.dark,
    width: [size.width.ceil(), ChromiumTab.width].reduce(_larger),
    height: [size.height.ceil(), ChromiumTab.height].reduce(_larger),
    scale: size.ratio,
  );
  final spec = jsonEncode({
    'address': address,
    'on': on,
    'width': size.width,
    'height': size.height,
  });
  final fault = await tab.evaluate('($_aloneScript)($spec)');
  if (fault is String) throw ShotFault(fault);
  return tab.shot(width: size.width, height: size.height);
}

int _larger(int a, int b) => a > b ? a : b;

/// Finds the drawing of the state the page's address showed, lays it out
/// alone at the window's top left corner at the shot's size, and waits for
/// its fonts, images and transitions to be done. Gives why it can't, or
/// null.
///
/// The section is the frame's: the one whose id and a `-` start the
/// address, the longest when two ids start alike, the rest its state.
const _aloneScript = r'''
async (spec) => {
  const at = spec.address;
  const sec = Array.from(document.querySelectorAll('.dp-sec[id]'))
    .filter((s) => at.startsWith(s.id + '-'))
    .sort((a, b) => b.id.length - a.id.length)[0];
  if (!sec) return 'the page has no section #' + at + ' names: an address is #<section>-<state>';
  const state = at.slice(sec.id.length + 1);
  const states = (sec.dataset.states || '').trim().split(/\s+/).filter(Boolean);
  if (states.length && !states.includes(state)) {
    return 'its section ' + sec.id + ' has no state ' + state + ': its states are ' + states.join(', ');
  }
  const tab = Array.from(sec.querySelectorAll('[data-go]'))
    .find((t) => t.closest('.dp-sec') === sec && t.dataset.go === state);
  if (tab && tab.getAttribute('aria-selected') !== 'true') {
    return 'the page\'s script didn\'t show ' + state + ' at #' + at + ': its tab isn\'t selected';
  }
  const shown = (el) => el.getClientRects().length > 0;
  let drawing;
  if (spec.on) {
    let found;
    try { found = Array.from(sec.querySelectorAll(spec.on)); } catch (e) { return spec.on + ' is no selector'; }
    drawing = found.find(shown);
    if (!drawing) return 'its section ' + sec.id + ' shows nothing at ' + spec.on + ' in ' + state;
  } else {
    const fit = Array.from(sec.querySelectorAll('.dp-fit')).find(shown);
    drawing = fit && fit.firstElementChild;
    if (!drawing) return 'its section ' + sec.id + ' draws no stage in ' + state + ': name what to shoot with --on <selector>';
  }
  // Alone: every other element hidden, and what holds it neither moved nor
  // scaled, over a ground of the page's own colour.
  const ground = document.createElement('div');
  ground.setAttribute('data-ruddr-ground', '');
  ground.style.setProperty('background', getComputedStyle(document.documentElement).backgroundColor, 'important');
  // Beside the drawing, so both stand in whatever stacking context holds it.
  drawing.before(ground);
  for (let el = drawing; el.parentElement; el = el.parentElement) {
    for (const other of el.parentElement.children) {
      if (other !== el && other !== ground) other.style.setProperty('visibility', 'hidden', 'important');
    }
    if (el !== drawing) {
      for (const property of ['transform', 'filter', 'contain', 'perspective']) {
        el.style.setProperty(property, 'none', 'important');
      }
    }
  }
  const style = document.createElement('style');
  style.textContent = `
    html, body { overflow: hidden !important; }
    [data-ruddr-ground] { position: fixed !important; inset: 0 !important; z-index: 2147483646 !important; visibility: visible !important; }
    [data-ruddr-drawing] { position: fixed !important; left: 0 !important; top: 0 !important; right: auto !important; bottom: auto !important;
      margin: 0 !important; width: ${spec.width}px !important; height: ${spec.height}px !important; min-width: 0 !important;
      max-width: none !important; min-height: 0 !important; max-height: none !important; box-sizing: border-box !important;
      transform: none !important; z-index: 2147483647 !important; visibility: visible !important; }`;
  document.head.append(style);
  drawing.setAttribute('data-ruddr-drawing', '');
  // Done: its fonts, its images, then each transition and animation that
  // ends, those its new place started too; one that runs for ever is shot
  // as it stands.
  await document.fonts.ready;
  await Promise.all(Array.from(drawing.querySelectorAll('img')).map((img) => img.decode().catch(() => null)));
  const frame = () => new Promise((done) => requestAnimationFrame(() => done()));
  for (let round = 0; round < 20; round++) {
    await frame();
    const running = document.getAnimations().filter((a) => a.playState === 'running'
      && a.effect && a.effect.getComputedTiming().endTime !== Infinity);
    if (!running.length) break;
    await Promise.all(running.map((a) => a.finished.catch(() => null)));
  }
  // The page at its top, where the shot is taken: its script may have
  // scrolled it to the section, which here it does at once
  // (HeadlessChromium's launch).
  document.documentElement.style.setProperty('scroll-behavior', 'auto', 'important');
  window.scrollTo(0, 0);
  await frame();
  await frame();
  return null;
}
''';
