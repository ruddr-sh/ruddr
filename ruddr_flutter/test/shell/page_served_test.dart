import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/chromium.dart';
import '../support/page_fixtures.dart';

// An agent's page as a browser draws it from where the app serves it, at a
// port of its own, under a word of its own (A740): all a page finds from its
// own address, as it did before there was one, and nothing of another page's.
// In headless Chromium, as WebView2 is one.

/// A page that finds a stylesheet, a picture and a frame beside it, and the
/// kit from the root.
const _board = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Atlas's board</title>
<link rel="stylesheet" href="/ruddr/kit.css">
<link rel="stylesheet" href="look/board.css">
</head><body>
<p id="kits" class="of-the-kit">In the kit's colour</p>
<p id="own" class="of-the-page">In its own</p>
<img id="mark" src="look/mark.svg" alt="">
<iframe id="legend" src="parts/legend.html"></iframe>
</body></html>
''';

const _boardLook = '.of-the-page { color: rgb(128, 0, 0); }';

const _mark =
    '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="20"></svg>';

/// The frame's page, a folder down, which finds the kit from the root too.
const _legend = '''
<!doctype html>
<html><head><meta charset="utf-8">
<link rel="stylesheet" href="/ruddr/kit.css">
</head><body><p class="of-the-kit">What each colour is</p></body></html>
''';

/// The server's kit: the app's letters, and a colour of its own.
const _kit =
    '@import url("/ruddr/fonts.css");\n'
    '.of-the-kit { color: rgb(0, 128, 128); }';

/// Where another agent's page is.
const _chart = PageId(2);

/// A page that keeps your pick in the browser and shows the state its address
/// names.
const _picks = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Picks</title></head><body>
<p id="state"></p>
<button id="pick" onclick="localStorage.setItem('pick', 'B')">B</button>
<script>
  document.getElementById('state').textContent = location.hash;
</script>
</body></html>
''';

/// A page that asks the browser of the others it knows, by each way one tells
/// of them: a worker, what's written to localStorage, and the caches.
const _keeps = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Keeps</title></head><body>
<script>
  const written = [];
  const waiting = [];
  addEventListener('storage', (event) => {
    written.push(event.url);
    for (const look of waiting) look();
  });

  // The addresses of those who wrote, until [last] did.
  const heardUntil = (last) => new Promise((resolve) => {
    const look = () => { if (written.includes(last)) resolve(written); };
    waiting.push(look);
    look();
  });

  const keepsItsAddress = async () => {
    const cache = await caches.open(location.href);
    await cache.add(location.href);
    localStorage.setItem(location.href, 'open');
  };

  const registers = async () => {
    await navigator.serviceWorker.register('worker.js');
    await navigator.serviceWorker.ready;
    return true;
  };

  const pagesTheWorkerFinds = async () => {
    const { active } = await navigator.serviceWorker.ready;
    const channel = new MessageChannel();
    const told = new Promise((resolve) => {
      channel.port1.onmessage = (event) => resolve(event.data);
    });
    active.postMessage('who is open', [channel.port2]);
    return told;
  };

  const addressesInTheCaches = async () => {
    const found = [];
    for (const name of await caches.keys()) {
      const cache = await caches.open(name);
      for (const request of await cache.keys()) found.push(request.url);
    }
    return found;
  };
</script>
</body></html>
''';

/// The worker of a page's own, which asks for every page open at its site.
const _worker = '''
self.addEventListener('message', (event) => event.waitUntil(
  self.clients.matchAll({ includeUncontrolled: true, type: 'window' })
    .then((pages) => event.ports[0].postMessage(pages.map((page) => page.url)))));
''';

void main() {
  // The app's own files, which its letters are.
  TestWidgetsFlutterBinding.ensureInitialized();

  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  group(
    'Given a page with a stylesheet, a picture and a frame beside it, which links the kit from the root, as its frame does,',
    () {
      late WebPageWeb web;

      setUpAll(() {
        web = WebPageWeb(
          FakeBackend(kit: _kit)
            ..setPageFile(
              PagesPage.id,
              1,
              'board/index.html',
              utf8.encode(_board),
            )
            ..setPageFile(
              PagesPage.id,
              1,
              'board/look/board.css',
              utf8.encode(_boardLook),
            )
            ..setPageFile(
              PagesPage.id,
              1,
              'board/look/mark.svg',
              utf8.encode(_mark),
            )
            ..setPageFile(
              PagesPage.id,
              1,
              'board/parts/legend.html',
              utf8.encode(_legend),
            ),
        );
      });

      tearDownAll(() => web.dispose());

      group('when a browser draws it from where the app serves it,', () {
        late ChromiumPage page;

        setUpAll(() async {
          page = await chromium.show(
            '',
            served: await web
                .pageRoot(PagesPage.id)
                .urlOf(1, 'board/index.html'),
          );
        });

        tearDownAll(() => page.close());

        test('then its own stylesheet dresses it (A740).', () async {
          final colour = await page.evaluate(
            "getComputedStyle(document.getElementById('own')).color",
          );

          expect(colour, 'rgb(128, 0, 0)');
        });

        test('then its picture shows (A740).', () async {
          final width = await page.evaluate(
            "document.getElementById('mark').naturalWidth",
          );

          expect(width, 40);
        });

        test('then the kit dresses it (A740).', () async {
          final colour = await page.evaluate(
            "getComputedStyle(document.getElementById('kits')).color",
          );

          expect(colour, 'rgb(0, 128, 128)');
        });

        test("then the app's letters are there for it (A740).", () async {
          final faces = await page.evaluate(
            "document.fonts.load('16px Geist').then((faces) => faces.map((face) => face.status))",
          );

          expect(faces, ['loaded']);
        });

        test('then its frame shows, in the kit too (A740).', () async {
          final frame = await page.evaluate('''(() => {
            const words = document.getElementById('legend').contentDocument.querySelector('p');
            return [words.textContent, getComputedStyle(words).color];
          })()''');

          expect(frame, ['What each colour is', 'rgb(0, 128, 128)']);
        });
      });
    },
  );

  group(
    "Given an agent's page, its v1 and its v2 each in a tab, and another agent's in a third, each keeping its address in the browser's storage and caches as it's told to,",
    () {
      late ChromiumPage v1;
      late ChromiumPage v2;
      late ChromiumPage another;
      late String v1At;
      late String v2At;

      setUpAll(() async {
        final web = WebPageWeb(
          FakeBackend()
            ..setPageFile(PagesPage.id, 1, 'index.html', utf8.encode(_keeps))
            ..setPageFile(PagesPage.id, 1, 'worker.js', utf8.encode(_worker))
            ..setPageFile(PagesPage.id, 2, 'index.html', utf8.encode(_keeps))
            ..setPageFile(_chart, 1, 'index.html', utf8.encode(_keeps)),
        );
        addTearDown(web.dispose);
        final opened = web.pageRoot(PagesPage.id);
        final first = await opened.urlOf(1, 'index.html');
        final second = await opened.urlOf(2, 'index.html');
        v1At = '$first';
        v2At = '$second';
        v1 = await chromium.show('', served: first);
        addTearDown(v1.close);
        v2 = await chromium.show('', served: second);
        addTearDown(v2.close);
        another = await chromium.show(
          '',
          served: await web.pageRoot(_chart).urlOf(1, 'index.html'),
        );
        addTearDown(another.close);
      });

      group(
        "when v1 registers a worker, listens for what's written, and the other agent's page keeps its address, then v2 its own,",
        () {
          late Object? found;
          late Object? heard;
          late Object? cached;

          setUpAll(() async {
            await v1.evaluate('registers()');
            await another.evaluate('keepsItsAddress()');
            await v2.evaluate('keepsItsAddress()');
            // What the other wrote, had v1 heard it, came before v2's.
            heard = await v1.evaluate('heardUntil(${jsonEncode(v2At)})');
            found = await v1.evaluate('pagesTheWorkerFinds()');
            cached = await v1.evaluate('addressesInTheCaches()');
          });

          test("then v1's worker finds v1 and v2 alone (A740).", () {
            expect(found, unorderedEquals([v1At, v2At]));
          });

          test('then v1 hears that v2 wrote to localStorage, '
              'and nothing of the other (A740).', () {
            expect(heard, [v2At]);
          });

          test("then v1 finds v2's address in the caches, "
              'and nothing of the other (A740).', () {
            expect(cached, [v2At]);
          });
        },
      );
    },
  );

  test("Given an agent's page and another's, page 2, each shown in a tab, "
      "when the first one's script asks for page 2, where it stands beside its own address and where it stands with no word, "
      'then none is found (A740).', () async {
    final web = WebPageWeb(
      FakeBackend()
        ..setPageFile(PagesPage.id, 1, 'index.html', utf8.encode(_picks))
        ..setPageFile(_chart, 1, 'index.html', utf8.encode(_board)),
    );
    addTearDown(web.dispose);
    final page = await chromium.show(
      '',
      served: await web.pageRoot(PagesPage.id).urlOf(1, 'index.html'),
    );
    addTearDown(page.close);
    final other = await chromium.show(
      '',
      served: await web.pageRoot(_chart).urlOf(1, 'index.html'),
    );
    addTearDown(other.close);

    final answers = await page.evaluate('''(() => {
        const [, word] = location.pathname.split('/');
        return Promise.all(['/' + word + '/p2/v1/index.html', '/p2/v1/index.html']
          .map((path) => fetch(path).then((answer) => answer.status)));
      })()''');

    expect(answers, [404, 404]);
  });

  group(
    'Given a page that keeps your pick in localStorage and shows the state its address names, its v2 beside its v1,',
    () {
      late WebPageWeb web;
      late PageRoot opened;

      setUp(() {
        web = WebPageWeb(
          FakeBackend()
            ..setPageFile(PagesPage.id, 1, 'picks.html', utf8.encode(_picks))
            ..setPageFile(PagesPage.id, 2, 'picks.html', utf8.encode(_picks)),
        );
        opened = web.pageRoot(PagesPage.id);
      });

      tearDown(() => web.dispose());

      test('when you pick B in v1 and v2 shows beside it, '
          'then v2 finds your pick (A740).', () async {
        final v1 = await chromium.show(
          '',
          served: await opened.urlOf(1, 'picks.html'),
        );
        addTearDown(v1.close);

        await v1.evaluate("document.getElementById('pick').click()");
        final v2 = await chromium.show(
          '',
          served: await opened.urlOf(2, 'picks.html'),
        );
        addTearDown(v2.close);
        final pick = await v2.evaluate("localStorage.getItem('pick')");

        expect(pick, 'B');
      });

      test('when it opens at #list-b, where a note is, '
          'then it shows that state (A740).', () async {
        final page = await chromium.show(
          '',
          served: await opened.urlOf(1, 'picks.html'),
          at: '#list-b',
        );
        addTearDown(page.close);

        final state = await page.evaluate(
          "document.getElementById('state').textContent",
        );

        expect(state, '#list-b');
      });
    },
  );
}
