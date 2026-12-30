import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show consolidateHttpClientResponseBytes;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/shell/page_script.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/page_fixtures.dart';
import '../support/pages.dart' show fetch;

/// A server whose read of each page's file fails with [error].
class _FailingBackend extends FakeBackend {
  _FailingBackend(this.error);

  final Object error;

  @override
  Future<Uint8List> agentPageFile(PageId id, int version, String path) =>
      Future.error(error);
}

/// What [url] answers [range] with: its status, its type, the part it says
/// it is, and its body.
Future<(int, String?, String?, String)> _fetchRange(
  Uri url,
  String range,
) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(url);
    request.headers.set(HttpHeaders.rangeHeader, range);
    final response = await request.close();
    return (
      response.statusCode,
      response.headers.contentType?.mimeType,
      response.headers.value(HttpHeaders.contentRangeHeader),
      await utf8.decodeStream(response),
    );
  } finally {
    client.close(force: true);
  }
}

/// What [url] answers one who asks for it at [host], its own unless named:
/// its status, and how many bytes it says.
Future<(int, int)> _answered(Uri url, {String? host}) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(url);
    if (host != null) request.headers.set(HttpHeaders.hostHeader, host);
    final response = await request.close();
    final said = await consolidateHttpClientResponseBytes(response);
    return (response.statusCode, said.length);
  } finally {
    client.close(force: true);
  }
}

/// Where the page at [url] has a browser load [address] from, which its agent
/// wrote from the root.
Future<Uri> _loadsFrom(Uri url, String address) async {
  final (_, _, text) = await fetch(url);
  final written = RegExp('[^"]*${RegExp.escape(address)}').firstMatch(text);
  return url.resolve(written![0]!);
}

/// Whether anything answers at [url]'s port.
Future<bool> _answersAt(Uri url) async {
  try {
    final socket = await Socket.connect(url.host, url.port);
    socket.destroy();
    return true;
  } on SocketException {
    return false;
  }
}

/// The word [url], an address the app gave, starts with, its page's own.
String _wordOf(Uri url) => url.pathSegments.first;

/// [url] with [segments] for its path, on the same port.
Uri _at(Uri url, Iterable<String> segments) =>
    Uri.parse('http://${url.host}:${url.port}/${segments.join('/')}');

/// The bytes [url] answers.
Future<Uint8List> _bytesAt(Uri url) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(url)).close();
    return await consolidateHttpClientResponseBytes(response);
  } finally {
    client.close(force: true);
  }
}

/// Where the kit loaded its letters before A633, at Google, and how a
/// Markdown page linked them.
const _atGoogle =
    'https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600'
    '&family=JetBrains+Mono:wght@400;500&display=swap';
final _linkBefore =
    '<link rel="stylesheet" href="${_atGoogle.replaceAll('&', '&amp;')}">';

void main() {
  // The app's own files, which its letters are.
  TestWidgetsFlutterBinding.ensureInitialized();

  // The test binding answers every request a test makes with 400; these
  // ask the app's own server.
  setUpAll(() => HttpOverrides.global = null);

  group("Given the app serving the page's versions over 127.0.0.1,", () {
    late WebPageWeb web;

    setUp(() => web = WebPageWeb(PagesPage.backend()));

    tearDown(() => web.dispose());

    test("when v1's file is fetched at the address the window shows it at, "
        'then it is served as the server keeps it, as HTML.', () async {
      final url = await web
          .pageRoot(PagesPage.id)
          .urlOf(1, PagesPage.file, address: '#d-card');

      final fetched = await fetch(url);

      expect(fetched, (200, 'text/html', PagesPage.v1Html));
    });

    test(
      'when the address a question pinned to the state "#list-a" opens at is asked, '
      "then it is v1's file's address, then #list-a.",
      () async {
        final opened = web.pageRoot(PagesPage.id);
        final page = await opened.urlOf(1, PagesPage.file);

        final url = await opened.urlOf(1, PagesPage.file, address: '#list-a');

        expect(url.toString(), '$page#list-a');
      },
    );

    test("when v2's file is fetched, "
        'then it is v2 that is served.', () async {
      final url = await web.pageRoot(PagesPage.id).urlOf(2, PagesPage.file);

      final (status, _, body) = await fetch(url);

      expect((status, body), (200, PagesPage.v2Html));
    });

    test('when a file the version never kept is fetched, '
        'then none is found.', () async {
      final url = await web
          .pageRoot(PagesPage.id)
          .urlOf(1, 'design/decisions/app.css');

      final (status, _, _) = await fetch(url);

      expect(status, 404);
    });

    test(
      "when a file the version never kept is fetched, "
      "then why it wasn't served is the server's refusal, which trying again can't change.",
      () async {
        final url = await web
            .pageRoot(PagesPage.id)
            .urlOf(1, 'design/decisions/app.css');

        await fetch(url);

        expect(
          switch (web.whyFailed(url)) {
            Refused(:final passes) => (refused: true, passes: passes),
            _ => (refused: false, passes: false),
          },
          (refused: true, passes: false),
        );
      },
    );

    test('when an address outside its versions is fetched, '
        'then none is found.', () async {
      final page = await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file);

      final (status, _, _) = await fetch(
        _at(page, [_wordOf(page), 'settings']),
      );

      expect(status, 404);
    });

    test('when the server is asked where a version is, '
        'then it is on 127.0.0.1 alone.', () async {
      final url = await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file);

      expect(url.host, '127.0.0.1');
    });
  });

  group(
    "Given the app serving kestrel's docs/features/threads.md for Files over 127.0.0.1, its version 1 drawn, which names thread.png beside it, the server drawing the file otherwise now,",
    () {
      late WebPageWeb web;
      late PageRoot threads;
      const kestrel = '/home/you/code/kestrel';
      const drawnAsV1 = "<!doctype html>\n<title>A chat's threads</title>\n";
      const drawnNow =
          "<!doctype html>\n<title>A chat's threads, renamed</title>\n";

      setUp(() {
        web = WebPageWeb(
          FakeBackend()
            ..filesPages[(kestrel, 'docs/features/threads.md')] = drawnNow
            ..filesPageFiles[(kestrel, 'docs/features/thread.png')] = utf8
                .encode('a picture of a thread'),
        );
        threads = web.fileRoot(
          const ProjectId(3),
          kestrel,
          'docs/features/threads.md',
          drawn: (version) => version == 1 ? drawnAsV1 : null,
        );
      });

      tearDown(() => web.dispose());

      test(
        "when version 1's page is fetched at the address Files shows it at, "
        "then version 1's drawing is served, as HTML, not the server's drawing of the file now (A269, round 1's finding 1).",
        () async {
          final url = await threads.urlOf(1, 'docs/features/threads.md.html');

          final fetched = await fetch(url);

          expect(fetched, (200, 'text/html', drawnAsV1));
        },
      );

      test("when version 2's page, which it keeps no drawing of, is fetched, "
          'then none is found (A269).', () async {
        final url = await threads.urlOf(2, 'docs/features/threads.md.html');

        final (status, _, _) = await fetch(url);

        expect(status, 404);
      });

      test("when its root is let go and version 1's page fetched, "
          'then nothing answers there (A269; A740).', () async {
        final url = await threads.urlOf(1, 'docs/features/threads.md.html');

        await threads.drop();
        final answers = await _answersAt(url);

        expect(answers, isFalse);
      });

      test('when thread.png is fetched at its address from the page, '
          'then the file beside it is served, as PNG (A269; S433).', () async {
        final page = await threads.urlOf(1, 'docs/features/threads.md.html');

        final fetched = await fetch(page.resolve('thread.png'));

        expect(fetched, (200, 'image/png', 'a picture of a thread'));
      });

      test('when a file kestrel hasn\'t is fetched from the page, '
          'then none is found (A269).', () async {
        final page = await threads.urlOf(1, 'docs/features/threads.md.html');

        final (status, _, _) = await fetch(page.resolve('app.css'));

        expect(status, 404);
      });
    },
  );

  group(
    "Given the app serving the page's versions over 127.0.0.1, the server's reads of them not answering in 20 s,",
    () {
      late WebPageWeb web;
      final slow = TimeoutException('pages.file', const Duration(seconds: 20));

      setUp(() => web = WebPageWeb(_FailingBackend(slow)));

      tearDown(() => web.dispose());

      test(
        "when v1's file is fetched, "
        "then it is answered as a bad gateway, why it wasn't served the server's timeout.",
        () async {
          final url = await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file);

          final (status, _, _) = await fetch(url);

          expect((status, web.whyFailed(url)), (502, slow));
        },
      );
    },
  );

  group(
    "Given the app serving a page that links the kit and its letters, the server's kit a rule of its own (S208),",
    () {
      late WebPageWeb web;

      setUp(
        () => web = WebPageWeb(
          FakeBackend(kit: '.dp { color: teal; }')..setPageFile(
            PagesPage.id,
            1,
            PagesPage.file,
            utf8.encode(
              '<link rel="stylesheet" href="$kitAddress">'
              '<style>@import url("$kitFonts");</style>',
            ),
          ),
        ),
      );

      tearDown(() => web.dispose());

      test(
        "when a page's link to the kit is fetched from the address the window shows the page at, "
        "then the server's kit is served, as CSS.",
        () async {
          final page = await web
              .pageRoot(PagesPage.id)
              .urlOf(1, PagesPage.file);

          final fetched = await fetch(await _loadsFrom(page, kitAddress));

          expect(fetched, (200, 'text/css', '.dp { color: teal; }'));
        },
      );

      test(
        "when each file its letters' stylesheet names is fetched from the address the window shows the page at, "
        "then it is the app's own, as its fonts are (A633).",
        () async {
          final page = await web
              .pageRoot(PagesPage.id)
              .urlOf(1, PagesPage.file);

          final sheet = await _loadsFrom(page, kitFonts);
          final (_, type, faces) = await fetch(sheet);
          final served = [
            for (final face in RegExp(r'url\("([^"]+)"\)').allMatches(faces))
              await _bytesAt(sheet.resolve(face[1]!)),
          ];

          expect((type, served.length), ('text/css', kitLetters.length));
          expect(served, [
            for (final file in kitLetters.values)
              File('assets/fonts/$file').readAsBytesSync(),
          ]);
        },
      );
    },
  );

  test(
    'Given a page made before A633, and its server from before it too, both with their letters at Google, '
    'when the app serves the page, its kit, and a Markdown file for Files, '
    "then each finds the app's own (A633).",
    () async {
      final web = WebPageWeb(
        FakeBackend(kit: '@import url("$_atGoogle");')..setPageFile(
          PagesPage.id,
          1,
          'before.html',
          utf8.encode('<style>@import url("$_atGoogle");</style>'),
        ),
      );
      addTearDown(web.dispose);
      final notes = web.fileRoot(
        const ProjectId(3),
        '/home/you/code/kestrel',
        'notes.md',
        drawn: (_) => _linkBefore,
      );
      final page = await web.pageRoot(PagesPage.id).urlOf(1, 'before.html');

      final (_, _, drawn) = await fetch(page);
      final root = '/${_wordOf(page)}';
      final (_, _, kit) = await fetch(page.resolve('$root$kitAddress'));
      final inFiles = await notes.urlOf(1, 'notes.md.html');
      final (_, _, file) = await fetch(inFiles);

      expect(
        [drawn, kit, file],
        [
          '<style>@import url("$root/ruddr/fonts.css");</style>',
          '@import url("$root/ruddr/fonts.css");',
          '<link rel="stylesheet" href="/${_wordOf(inFiles)}/ruddr/fonts.css">',
        ],
      );
    },
  );

  group(
    "Given the app serving Design pages' page, app.css beside it, kestrel's notes.md for Files, notes.png beside it, the kit and the letters, over 127.0.0.1,",
    () {
      late WebPageWeb web;
      late List<Uri> served;
      const kestrel = '/home/you/code/kestrel';

      setUp(() async {
        web = WebPageWeb(
          PagesPage.backend()
            ..setPageFile(
              PagesPage.id,
              1,
              'design/decisions/app.css',
              utf8.encode('main { color: teal; }'),
            )
            ..filesPageFiles[(kestrel, 'notes.png')] = utf8.encode('a picture'),
        );
        final page = await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file);
        final notes = await web
            .fileRoot(
              const ProjectId(3),
              kestrel,
              'notes.md',
              drawn: (_) => '<p>Notes</p>',
            )
            .urlOf(1, 'notes.md.html');
        served = [
          page,
          page.resolve('app.css'),
          notes,
          notes.resolve('notes.png'),
          for (final address in [kitAddress, kitFonts, ...kitLetters.keys]) ...[
            page.resolve('/${_wordOf(page)}$address'),
            notes.resolve('/${_wordOf(notes)}$address'),
          ],
        ];
      });

      tearDown(() => web.dispose());

      test('when each is asked for where its views find it, '
          'then each is served (A740).', () async {
        final statuses = [for (final url in served) (await _answered(url)).$1];

        expect(statuses, [for (final _ in served) 200]);
      });

      test("when each is asked for without its word, "
          'then none is found, and nothing is said of it (A740).', () async {
        final answers = [
          for (final url in served)
            await _answered(_at(url, url.pathSegments.skip(1))),
        ];

        expect(answers, [for (final _ in served) (404, 0)]);
      });

      test("when each is asked for with an earlier run's word, "
          'then none is found, and nothing is said of it (A740).', () async {
        final earlier = WebPageWeb(PagesPage.backend());
        final word = _wordOf(
          await earlier.pageRoot(PagesPage.id).urlOf(1, PagesPage.file),
        );
        earlier.dispose();

        final answers = [
          for (final url in served)
            await _answered(_at(url, [word, ...url.pathSegments.skip(1)])),
        ];

        expect(answers, [for (final _ in served) (404, 0)]);
      });

      test(
        'when each is asked for at atlas.test, a site whose name leads to this computer, '
        'then none is found, and nothing is said of it (A740).',
        () async {
          final answers = [
            for (final url in served)
              await _answered(url, host: 'atlas.test:${url.port}'),
          ];

          expect(answers, [for (final _ in served) (404, 0)]);
        },
      );
    },
  );

  group(
    "Given the app serving Design pages' page, the harbor chart of another agent's, and kestrel's notes.md and ideas.md for Files, a file beside each,",
    () {
      late WebPageWeb web;
      late List<Uri> shown;
      const kestrel = '/home/you/code/kestrel';
      const chart = PageId(2);

      setUp(() async {
        web = WebPageWeb(
          PagesPage.backend()
            ..setPageFile(
              PagesPage.id,
              1,
              'design/decisions/beside.txt',
              utf8.encode('Beside the page'),
            )
            ..setPageFile(chart, 1, 'chart.html', utf8.encode('<p>Chart</p>'))
            ..setPageFile(chart, 1, 'beside.txt', utf8.encode('Beside it'))
            ..filesPageFiles[(kestrel, 'beside.txt')] = utf8.encode('In both'),
        );
        Future<Uri> inFiles(String path) => web
            .fileRoot(
              const ProjectId(3),
              kestrel,
              path,
              drawn: (_) => '<p>$path</p>',
            )
            .urlOf(1, '$path.html');
        shown = [
          await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file),
          await web.pageRoot(chart).urlOf(1, 'chart.html'),
          await inFiles('notes.md'),
          await inFiles('ideas.md'),
        ];
      });

      tearDown(() => web.dispose());

      test(
        'when each, and the file beside it, is asked for where its own view finds it, '
        'then each is served (A740).',
        () async {
          final statuses = [
            for (final url in shown) ...[
              (await _answered(url)).$1,
              (await _answered(url.resolve('beside.txt'))).$1,
            ],
          ];

          expect(statuses, [
            for (final _ in shown) ...[200, 200],
          ]);
        },
      );

      test('when a browser is given the address of each, '
          'then each is a site of its own to it (A740).', () {
        final sites = {for (final url in shown) url.origin};

        expect(sites, hasLength(shown.length));
      });

      test(
        "when each, and the file beside it, is asked for under each other's word, at its own port and at that one's, "
        'then none is found, and nothing is said of it (A740).',
        () async {
          final answers = [
            for (final url in shown)
              for (final other in shown)
                if (other != url)
                  for (final asked in [url, url.resolve('beside.txt')])
                    for (final port in [url, other])
                      await _answered(
                        _at(port, [
                          _wordOf(other),
                          ...asked.pathSegments.skip(1),
                        ]),
                      ),
          ];

          expect(answers, List.filled(48, (404, 0)));
        },
      );
    },
  );

  group(
    "Given the app serving Design pages' page as its chat's panel opened it, and again as another place did, its v1 and its v2 at each,",
    () {
      late WebPageWeb web;
      late PageRoot panel;
      late PageRoot elsewhere;
      late List<Uri> inPanel;
      late Uri there;

      setUp(() async {
        web = WebPageWeb(PagesPage.backend());
        panel = web.pageRoot(PagesPage.id);
        elsewhere = web.pageRoot(PagesPage.id);
        inPanel = [
          await panel.urlOf(1, PagesPage.file),
          await panel.urlOf(2, PagesPage.file),
        ];
        there = await elsewhere.urlOf(1, PagesPage.file);
      });

      tearDown(() => web.dispose());

      test('when a browser is given the addresses of both, '
          'then each place is a site of its own to it (A740).', () {
        expect(there.origin, isNot(inPanel.first.origin));
      });

      test("when a browser is given the panel's v2 beside its v1, "
          'then both are one site to it, which keeps your picks (A740).', () {
        expect(inPanel.last.origin, inPanel.first.origin);
      });

      test('when the panel closes, '
          'then nothing answers where it stood (A740).', () async {
        await panel.drop();

        final answers = await _answersAt(inPanel.first);

        expect(answers, isFalse);
      });

      test('when the panel closes, '
          'then the other place still finds the page (A740).', () async {
        await panel.drop();

        final fetched = await fetch(there);

        expect(fetched, (200, 'text/html', PagesPage.v1Html));
      });
    },
  );

  test(
    "Given a page that links the kit, and names the kit's address in its words and its script, "
    'when it is fetched at the address the window shows it at, '
    'then its link alone leads where the kit is served to it, the rest as its agent wrote it (A740).',
    () async {
      const rest =
          '<p>The kit is at /ruddr/kit.css.</p>'
          '<script>const kit = "/ruddr/kit.css";</script>';
      final web = WebPageWeb(
        FakeBackend()..setPageFile(
          PagesPage.id,
          1,
          PagesPage.file,
          utf8.encode('<link rel="stylesheet" href="/ruddr/kit.css">$rest'),
        ),
      );
      addTearDown(web.dispose);
      final page = await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file);

      final (_, _, html) = await fetch(page);

      expect(
        html,
        '<link rel="stylesheet" href="/${_wordOf(page)}/ruddr/kit.css">$rest',
      );
    },
  );

  group('Given a page the app showed at #list-a before a Reopen,', () {
    late Uri before;
    late WebPageWeb web;

    setUp(() async {
      final earlier = WebPageWeb(PagesPage.backend());
      before = await earlier
          .pageRoot(PagesPage.id)
          .urlOf(1, PagesPage.file, address: '#list-a');
      await fetch(before);
      earlier.dispose();
      web = WebPageWeb(PagesPage.backend());
    });

    tearDown(() => web.dispose());

    test('when the app shows it there again after it, '
        'then it is served, at #list-a (A740).', () async {
      final url = await web
          .pageRoot(PagesPage.id)
          .urlOf(1, PagesPage.file, address: '#list-a');

      final (status, _, html) = await fetch(url);

      expect(
        (status: status, html: html, at: url.fragment),
        (status: 200, html: PagesPage.v1Html, at: 'list-a'),
      );
    });

    test('when the app after it is asked for the address from before, '
        'then none is found, and nothing is said of it (A740).', () async {
      final now = await web.pageRoot(PagesPage.id).urlOf(1, PagesPage.file);

      final answer = await _answered(before.replace(port: now.port));

      expect(answer, (404, 0));
    });
  });

  group(
    'Given the app serving a page whose v1 keeps clip.mp4, "0123456789",',
    () {
      late FakeBackend backend;
      late WebPageWeb web;
      late Uri clip;

      setUp(() async {
        backend = PagesPage.backend()
          ..setPageFile(PagesPage.id, 1, 'clip.mp4', utf8.encode('0123456789'));
        web = WebPageWeb(backend);
        clip = await web.pageRoot(PagesPage.id).urlOf(1, 'clip.mp4');
      });

      tearDown(() => web.dispose());

      test('when its bytes from 6 are asked, as a video moved on asks them, '
          'then those are served, as a part of an MP4.', () async {
        final answer = await _fetchRange(clip, 'bytes=6-');

        expect(answer, (206, 'video/mp4', 'bytes 6-9/10', '6789'));
      });

      test('when its bytes from 6 are asked of a server that gives no parts, '
          'then it is served whole.', () async {
        backend.givesParts = false;

        final answer = await _fetchRange(clip, 'bytes=6-');

        expect(answer, (200, 'video/mp4', null, '0123456789'));
      });

      test('when a part of a file v1 never kept is asked, '
          'then none is found.', () async {
        final other = await web.pageRoot(PagesPage.id).urlOf(1, 'other.mp4');

        final (status, _, _, _) = await _fetchRange(other, 'bytes=6-');

        expect(status, 404);
      });
    },
  );

  group(
    'Given the app serving kestrel\'s notes.md for Files, which shows clip.mp4, "0123456789", beside it,',
    () {
      late WebPageWeb web;
      late Uri clip;
      const kestrel = '/home/you/code/kestrel';

      setUp(() async {
        web = WebPageWeb(
          FakeBackend()
            ..filesPageFiles[(kestrel, 'clip.mp4')] = utf8.encode('0123456789'),
        );
        final notes = web.fileRoot(
          const ProjectId(3),
          kestrel,
          'notes.md',
          drawn: (_) => '<p>Notes</p>',
        );
        clip = (await notes.urlOf(1, 'notes.md.html')).resolve('clip.mp4');
      });

      tearDown(() => web.dispose());

      test('when its bytes 2 to 5 are asked, '
          'then those are served, as a part of an MP4.', () async {
        final answer = await _fetchRange(clip, 'bytes=2-5');

        expect(answer, (206, 'video/mp4', 'bytes 2-5/10', '2345'));
      });
    },
  );

  test('Given the page script, '
      'when a render off the window gives the page its handlers, '
      'then every message the script sends has one.', () {
    final sent = {
      for (final call in RegExp(
        r'(?<![\w.])send\(\s*([^,)]+)',
      ).allMatches(pageScript))
        call[1]!.trim(),
    };

    final handled = {for (final name in renderHandlers(() {}).keys) "'$name'"};

    expect(sent, contains("'ruddrReady'"));
    expect(sent.difference(handled), isEmpty);
  });
}
