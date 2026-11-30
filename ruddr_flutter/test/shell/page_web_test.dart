import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/shell/page_script.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/page_fixtures.dart';

/// What the app's server answers for [url]: its status, content type and
/// body.
Future<(int, String?, String)> fetch(Uri url) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(url)).close();
    final body = await utf8.decodeStream(response);
    return (response.statusCode, response.headers.contentType?.mimeType, body);
  } finally {
    client.close(force: true);
  }
}

/// A server whose read of each page's file fails with [error].
class _FailingBackend extends FakeBackend {
  _FailingBackend(this.error);

  final Object error;

  @override
  Future<Uint8List> agentPageFile(PageId id, int version, String path) =>
      Future.error(error);
}

void main() {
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
