import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show formsByName;

import '../support/chromium.dart';

// On an iPhone, whose proxy to the PC takes names alone, a form a page posts
// to a loopback address goes to localhost, all it sends with it (L696): the
// lines the app's view runs there, in headless Chromium.

/// A dev server on this machine, and what each form posted to it: the host it
/// was asked by, without its port, and what it sent.
class PostedTo {
  PostedTo._(this._server) {
    _server.listen((request) async {
      final sent = await utf8.decodeStream(request);
      if (request.method == 'POST' && !_posted.isCompleted) {
        _posted.complete((request.headers.host, sent));
      }
      await request.response.close();
    });
  }

  static Future<PostedTo> start() async {
    final server = PostedTo._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    addTearDown(() => server._server.close(force: true));
    return server;
  }

  final HttpServer _server;
  final _posted = Completer<(String?, String)>();

  /// Its address, by its number.
  String get address => 'http://127.0.0.1:${_server.port}/sign-in';

  /// The first form posted to it, once it comes.
  Future<(String?, String)> get posted =>
      _posted.future.timeout(const Duration(seconds: 20));
}

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  group(
    "Given a site's page whose form posts user=ada to a dev server at 127.0.0.1, the iPhone's lines on it,",
    () {
      late PostedTo server;
      late ChromiumPage page;

      setUp(() async {
        server = await PostedTo.start();
        page = await chromium.show('''
<!doctype html>
<html><head><meta charset="utf-8"><title>Sign in</title></head>
<body>
<form method="post" action="${server.address}">
<input name="user" value="ada"><button>Sign in</button>
</form>
</body></html>
''', site: true);
        await page.evaluate('(() => { $formsByName; return true; })()');
      });

      test('when its button is pressed, '
          'then the server is asked by localhost, and has user=ada.', () async {
        await page.click((await page.rectOf('button')).center);
        final posted = await server.posted;

        expect(posted, ('localhost', 'user=ada'));
      });

      test("when the page's own script submits it, "
          'then the server is asked by localhost, and has user=ada.', () async {
        await page.evaluate(
          '(() => { document.forms[0].submit(); return 1; })()',
        );
        final posted = await server.posted;

        expect(posted, ('localhost', 'user=ada'));
      });
    },
  );
}
