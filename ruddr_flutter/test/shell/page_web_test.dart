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
      final url = await web.urlOf(
        PagesPage.id,
        1,
        PagesPage.file,
        address: '#d-card',
      );

      final fetched = await fetch(url);

      expect(fetched, (200, 'text/html', PagesPage.v1Html));
    });

    test(
      'when the address a question pinned to the state "#list-a" opens at is asked, '
      "then it is v1's file's address, then #list-a.",
      () async {
        final page = await web.urlOf(PagesPage.id, 1, PagesPage.file);

        final url = await web.urlOf(
          PagesPage.id,
          1,
          PagesPage.file,
          address: '#list-a',
        );

        expect(url.toString(), '$page#list-a');
      },
    );

    test("when v2's file is fetched, "
        'then it is v2 that is served.', () async {
      final url = await web.urlOf(PagesPage.id, 2, PagesPage.file);

      final (status, _, body) = await fetch(url);

      expect((status, body), (200, PagesPage.v2Html));
    });

    test('when a file the version never kept is fetched, '
        'then none is found.', () async {
      final url = await web.urlOf(PagesPage.id, 1, 'design/decisions/app.css');

      final (status, _, _) = await fetch(url);

      expect(status, 404);
    });

    test(
      "when a file the version never kept is fetched, "
      "then why it wasn't served is the server's refusal, which trying again can't change.",
      () async {
        final url = await web.urlOf(
          PagesPage.id,
          1,
          'design/decisions/app.css',
        );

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
      final page = await web.urlOf(PagesPage.id, 1, PagesPage.file);

      final (status, _, _) = await fetch(page.replace(path: '/settings'));

      expect(status, 404);
    });

    test('when the server is asked where a version is, '
        'then it is on 127.0.0.1 alone.', () async {
      final url = await web.urlOf(PagesPage.id, 1, PagesPage.file);

      expect(url.host, '127.0.0.1');
    });
  });

  group(
    "Given the app serving kestrel's docs/features/threads.md for Files over 127.0.0.1, its version 1 drawn, which names thread.png beside it, the server drawing the file otherwise now,",
    () {
      late WebPageWeb web;
      late FilePageRoot threads;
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
          'then none is found (A269).', () async {
        final url = await threads.urlOf(1, 'docs/features/threads.md.html');

        threads.drop();
        final (status, _, _) = await fetch(url);

        expect(status, 404);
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
          final url = await web.urlOf(PagesPage.id, 1, PagesPage.file);

          final (status, _, _) = await fetch(url);

          expect((status, web.whyFailed(url)), (502, slow));
        },
      );
    },
  );

  group(
    "Given the app serving pages, the server's kit a rule of its own (S208),",
    () {
      late WebPageWeb web;

      setUp(() => web = WebPageWeb(FakeBackend(kit: '.dp { color: teal; }')));

      tearDown(() => web.dispose());

      test(
        "when a page's link to the kit is fetched from the address the window shows the page at, "
        "then the server's kit is served, as CSS.",
        () async {
          final page = await web.urlOf(PagesPage.id, 1, PagesPage.file);

          final fetched = await fetch(page.resolve(kitAddress));

          expect(fetched, (200, 'text/css', '.dp { color: teal; }'));
        },
      );

      test(
        "when each file its letters' stylesheet names is fetched from the address the window shows the page at, "
        "then it is the app's own, as its fonts are (A633).",
        () async {
          final page = await web.urlOf(PagesPage.id, 1, PagesPage.file);

          final sheet = page.resolve(kitFonts);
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
      final page = await web.urlOf(PagesPage.id, 1, 'before.html');

      final (_, _, drawn) = await fetch(page);
      final (_, _, kit) = await fetch(page.resolve(kitAddress));
      final (_, _, file) = await fetch(await notes.urlOf(1, 'notes.md.html'));

      expect(
        [drawn, kit, file],
        [
          '<style>@import url("/ruddr/fonts.css");</style>',
          '@import url("/ruddr/fonts.css");',
          '<link rel="stylesheet" href="/ruddr/fonts.css">',
        ],
      );
    },
  );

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
        clip = await web.urlOf(PagesPage.id, 1, 'clip.mp4');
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
        final other = await web.urlOf(PagesPage.id, 1, 'other.mp4');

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
