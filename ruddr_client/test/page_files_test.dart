import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/page_files.dart';
import 'package:test/test.dart';

/// What a request got: its status, its body as text, and what its headers
/// say of the part it is.
typedef Answer = ({
  int status,
  String body,
  String? contentRange,
  String? acceptRanges,
  String? type,
  String? mark,
});

/// A page's file answered over HTTP (L557), whole or the part a request
/// asks, as the app and the server's pictures of pages both answer it.
void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('page_files_test');
  });

  tearDown(() => folder.delete(recursive: true));

  group('Given a page\'s clip.mp4 of the ten bytes "0123456789",', () {
    late File clip;
    late Uri url;

    setUp(() async {
      clip = File('${folder.path}/clip.mp4');
      await clip.writeAsString('0123456789');
      url = await _served(clip);
    });

    test(
      'when it is asked with no range, '
      'then it comes whole, as an MP4 that takes ranges.',
      () async {
        final answer = await _ask(url);

        expect(
          (answer.status, answer.body, answer.type, answer.acceptRanges),
          (200, '0123456789', 'video/mp4', 'bytes'),
        );
      },
    );

    test(
      'when its bytes 2 to 5 are asked, '
      'then those four come, as that part of its ten.',
      () async {
        final answer = await _ask(url, range: 'bytes=2-5');

        expect(
          (answer.status, answer.body, answer.contentRange, answer.type),
          (206, '2345', 'bytes 2-5/10', 'video/mp4'),
        );
      },
    );

    test(
      'when its bytes from 6 are asked, '
      'then the rest of it comes.',
      () async {
        final answer = await _ask(url, range: 'bytes=6-');

        expect(
          (answer.status, answer.body, answer.contentRange),
          (206, '6789', 'bytes 6-9/10'),
        );
      },
    );

    test(
      'when its last 3 bytes are asked, '
      'then its end comes.',
      () async {
        final answer = await _ask(url, range: 'bytes=-3');

        expect(
          (answer.status, answer.body, answer.contentRange),
          (206, '789', 'bytes 7-9/10'),
        );
      },
    );

    test(
      'when its last 50 bytes are asked, more than it has, '
      'then all ten come, as a part.',
      () async {
        final answer = await _ask(url, range: 'bytes=-50');

        expect(
          (answer.status, answer.body, answer.contentRange),
          (206, '0123456789', 'bytes 0-9/10'),
        );
      },
    );

    test(
      'when its bytes 8 to 50 are asked, past its end, '
      'then those it has from 8 come.',
      () async {
        final answer = await _ask(url, range: 'bytes=8-50');

        expect(
          (answer.status, answer.body, answer.contentRange),
          (206, '89', 'bytes 8-9/10'),
        );
      },
    );

    test(
      'when its bytes from 10 are asked, all past its end, '
      'then none come, and the answer says it has ten.',
      () async {
        final answer = await _ask(url, range: 'bytes=10-');

        expect(
          (answer.status, answer.body, answer.contentRange),
          (416, '', 'bytes */10'),
        );
      },
    );

    test(
      'when two ranges of it are asked at once, '
      'then it comes whole.',
      () async {
        final answer = await _ask(url, range: 'bytes=0-1,4-5');

        expect((answer.status, answer.body), (200, '0123456789'));
      },
    );

    test(
      'when a range that ends before it starts is asked, '
      'then it comes whole.',
      () async {
        final answer = await _ask(url, range: 'bytes=5-2');

        expect((answer.status, answer.body), (200, '0123456789'));
      },
    );
  });

  group(
    'Given a page\'s clip.mp4 of the ten bytes "0123456789", its bytes 0 to 4 had,',
    () {
      late File clip;
      late Uri url;
      late Answer had;

      setUp(() async {
        clip = File('${folder.path}/clip.mp4');
        await clip.writeAsString('0123456789');
        url = await _served(clip);
        had = await _ask(url, range: 'bytes=0-4');
      });

      test(
        'when the rest is asked of the same file, '
        'then it comes.',
        () async {
          final rest = await _ask(url, range: 'bytes=5-', of: had.mark);

          expect((rest.status, rest.body), (206, '56789'));
        },
      );

      test(
        'when it is written again as "abcdefghijkl" and the rest is asked of the file as it was, '
        'then the new one comes whole, never its end after the old one\'s start.',
        () async {
          await clip.writeAsString('abcdefghijkl');
          final rest = await _ask(url, range: 'bytes=5-', of: had.mark);

          expect((rest.status, rest.body), (200, 'abcdefghijkl'));
        },
      );
    },
  );

  group('Given a page\'s clip.mp4 of two and a half reads,', () {
    late File clip;
    late Uint8List bytes;

    setUp(() async {
      clip = File('${folder.path}/clip.mp4');
      bytes = Uint8List.fromList([
        for (var at = 0; at < mostOfPart * 5 ~/ 2; at++) at % 251,
      ]);
      await clip.writeAsBytes(bytes);
    });

    group('when its bytes from 100 are asked,', () {
      late Uint8List got;
      late List<int> reads;

      setUp(() async {
        reads = [];
        final url = await _served(clip, onRead: (part) => reads.add(part));
        got = await _bytesFrom(url, 'bytes=100-');
      });

      test('then all of them come, in order.', () {
        expect(got, bytes.sublist(100));
      });

      test('then no read held more of it than one read may.', () {
        expect(reads, [mostOfPart, mostOfPart, mostOfPart ~/ 2 - 100]);
      });
    });

    test(
      'when it is written again after the first read of a range, '
      'then the connection ends there, short of what it said would come.',
      () async {
        final url = await _served(
          clip,
          onRead: (_) => clip.writeAsStringSync('another'),
        );

        final got = _bytesFrom(url, 'bytes=0-');

        await expectLater(got, throwsA(isA<HttpException>()));
      },
    );
  });

  test(
    'Given a page\'s index.html drawn as it\'s asked for, which has no parts to give, '
    'when its bytes from 2 are asked, '
    'then it comes whole.',
    () async {
      final url = await _serving(
        (request) => answerPageFile(
          request,
          'index.html',
          whole: () async => Stream.value(utf8.encode('<p>Drawn</p>')),
          part: (_) async => null,
        ),
      );

      final answer = await _ask(url, range: 'bytes=2-');

      expect((answer.status, answer.body), (200, '<p>Drawn</p>'));
    },
  );
}

/// The address [file] is answered at, [onRead] told each read of a part's
/// length, once it's read.
Future<Uri> _served(File file, {void Function(int length)? onRead}) => _serving(
  (request) => answerPageFile(
    request,
    file.uri.pathSegments.last,
    whole: () async => file.openRead(),
    part: (range) async {
      final part = await partOfFile(file, range);
      onRead?.call(part.bytes.length);
      return part;
    },
  ),
);

/// The address of a server that answers each request with [answer], until
/// the test ends.
Future<Uri> _serving(Future<void> Function(HttpRequest request) answer) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    await answer(request);
    await request.response.close();
  });
  return Uri.parse('http://127.0.0.1:${server.port}/');
}

/// What [url] answers, asked for [range] of the file [of] marks.
Future<Answer> _ask(Uri url, {String? range, String? of}) async {
  final response = await _get(url, range, of: of);
  final headers = response.headers;
  return (
    status: response.statusCode,
    body: await utf8.decodeStream(response),
    contentRange: headers.value(HttpHeaders.contentRangeHeader),
    acceptRanges: headers.value(HttpHeaders.acceptRangesHeader),
    type: headers.contentType?.mimeType,
    mark: headers.value(HttpHeaders.etagHeader),
  );
}

/// The bytes [url] answers [range] with.
Future<Uint8List> _bytesFrom(Uri url, String range) async {
  final response = await _get(url, range);
  final bytes = await response
      .fold(BytesBuilder(), (all, some) => all..add(some))
      .timeout(const Duration(seconds: 20));
  return bytes.takeBytes();
}

Future<HttpClientResponse> _get(Uri url, String? range, {String? of}) async {
  final client = HttpClient();
  addTearDown(() => client.close(force: true));
  final request = await client.getUrl(url);
  if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
  if (of != null) request.headers.set(HttpHeaders.ifRangeHeader, of);
  return request.close();
}
