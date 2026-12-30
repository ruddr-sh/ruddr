import 'dart:async';
import 'dart:convert' show base64Encode;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_change.dart';
import 'package:ruddr_flutter/src/shell/page_pictures.dart';
import 'package:ruddr_flutter/src/shell/page_row.dart';
import 'package:ruddr_flutter/src/shell/page_texts.dart';

import '../support/local_servers.dart' show reachLoopback;
import '../support/pixels.dart';
import '../support/readme_page.dart' show badge;

// The pictures of a Markdown page where you read it (docs.md, *You type into the
// page*; A756): those that stand beside its file, and the web's, which a page has
// shown since a browser drew it.

final Uint8List _pier = (Pixels(
  320,
  200,
)..photograph(const Rect.fromLTWH(0, 0, 320, 200))).png;

/// The one row of a page that is a picture at [address].
PageRowRead _rowOf(String address) {
  final page = PageChange.whole('![The pier]($address)\n')!;
  return PageRowRead(page.parts.single, id: 0, cardParts: page.parts);
}

/// How large the picture of [row] is drawn, once it came or couldn't; null for one
/// whose name stands.
Future<Size?> _drawn(PagePictures pictures, PageRowRead row) async {
  final came = Completer<void>();
  pictures
    ..addListener(came.complete)
    ..wants(row);
  await came.future.timeout(const Duration(seconds: 10));
  return pictures.framesOf(row, diff: false)?.single.size;
}

void main() {
  group(
    'Given a page beside nothing, and a site that has a picture of the pier,',
    () {
      late HttpServer site;
      late PagePictures pictures;

      setUp(() async {
        reachLoopback();
        site = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        site.listen((request) async {
          final response = request.response;
          switch (request.uri.path) {
            case '/pier.png':
              response.headers.contentType = ContentType('image', 'png');
              response.add(_pier);
            case '/badge':
              response.headers.contentType = ContentType('image', 'svg+xml');
              response.add(badge('build', 'passing', width: 96));
            case '/page.png':
              response.headers.contentType = ContentType.binary;
              // Many comments, as what a tool made has, and no picture.
              response.write('${'<!-- made by hand -->' * 180}<html></html>');
            case '/cut.svg':
              response.headers.contentType = ContentType('image', 'svg+xml');
              response.write('<svg width="96" height="20"><rect width="4');
            default:
              response.statusCode = HttpStatus.notFound;
          }
          await response.close();
        });
        pictures = picturesBeside(
          'README.md',
          at: '1',
          read: (path) async => throw StateError('$path is beside no page'),
        );
      });

      tearDown(() async {
        pictures.dispose();
        await site.close(force: true);
      });

      test("when the page shows the site's picture, "
          'then it is drawn, as large as the site has it.', () async {
        final row = _rowOf('http://127.0.0.1:${site.port}/pier.png');

        final drawn = await _drawn(pictures, row);

        expect(drawn, const Size(320, 200));
      });

      test("when the page shows the site's picture by its host alone, "
          'then it is drawn.', () async {
        final row = _rowOf('//127.0.0.1:${site.port}/pier.png');

        final drawn = await _drawn(pictures, row);

        expect(drawn, const Size(320, 200));
      });

      test('when the page shows one the site no longer has, '
          'then its name stands for it.', () async {
        final row = _rowOf('http://127.0.0.1:${site.port}/gone.png');

        final drawn = await _drawn(pictures, row);

        expect(drawn, isNull);
      });

      test('when the page shows one written whole in its address, '
          'then it is drawn.', () async {
        final row = _rowOf('data:image/png;base64,${base64Encode(_pier)}');

        final drawn = await _drawn(pictures, row);

        expect(drawn, const Size(320, 200));
      });

      test(
        "when the page shows the site's badge, an SVG with no ending of one, "
        'then it is drawn, as large as it says.',
        () async {
          final row = _rowOf('http://127.0.0.1:${site.port}/badge?style=flat');

          final drawn = await _drawn(pictures, row);

          expect(drawn, const Size(96, 20));
        },
      );

      test("when the page shows a page of the site's as a picture, "
          'then its name stands for it.', () async {
        final row = _rowOf('http://127.0.0.1:${site.port}/page.png');

        final drawn = await _drawn(pictures, row);

        expect(drawn, isNull);
      });

      test('when the page shows an SVG cut short, '
          'then its name stands for it.', () async {
        final row = _rowOf('http://127.0.0.1:${site.port}/cut.svg');

        final drawn = await _drawn(pictures, row);

        expect(drawn, isNull);
      });
    },
  );

  group(
    'Given a page not read yet, whose version before drew a picture of the pier beside it,',
    () {
      late PagePictures now;

      setUp(() async {
        final shown = PicturesShown();
        final before = picturesBeside(
          'README.md',
          at: '1',
          before: shown,
          read: (path) async => _pier,
        );
        await _drawn(before, _rowOf('pier.png'));
        before.dispose();
        now = picturesBeside(
          'README.md',
          at: '2',
          before: shown,
          read: (path) => Completer<Uint8List>().future,
        );
        addTearDown(now.dispose);
      });

      test('when the page shows it, '
          'then it stands as large as it was, drawn from what it was.', () {
        final frame = now.framesOf(_rowOf('pier.png'), diff: false)!.single;

        expect(frame.size, const Size(320, 200));
        expect(now.bytesOf(frame.blob!), _pier);
      });

      test('when the page shows another, '
          'then it waits for that one.', () {
        final frame = now.framesOf(_rowOf('quay.png'), diff: false)!.single;

        expect((frame.waits, frame.size), (true, null));
      });
    },
  );
}
