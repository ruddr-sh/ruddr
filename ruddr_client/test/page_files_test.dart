import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_client/page_kit.dart';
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

  test(
    "Given a page an agent made with Ruddr's kit before A633, whose base loads its letters at Google, "
    'when it is served, '
    'then it loads them from Ruddr, and nothing else of it changed (A633).',
    () async {
      final page = File('${folder.path}/lands.html');
      await page.writeAsString(
        '<style>\n@import url("$_atGoogle");\n</style>\n<p>✓ Landed</p>\n',
      );

      final answer = await _ask(await _served(page));

      expect(
        answer.body,
        '<style>\n@import url("/ruddr/fonts.css");\n</style>\n<p>✓ Landed</p>\n',
      );
    },
  );

  test(
    'Given a Markdown page drawn before A633, whose link loads its letters at Google, '
    'when it is served, '
    'then its link loads them from Ruddr (A633).',
    () async {
      final page = File('${folder.path}/notes.md.html');
      final link = _atGoogle.replaceAll('&', '&amp;');
      await page.writeAsString('<link rel="stylesheet" href="$link">\n');

      final answer = await _ask(await _served(page));

      expect(
        answer.body,
        '<link rel="stylesheet" href="/ruddr/fonts.css">\n',
      );
    },
  );

  test(
    'Given a page that greets Google, then loads Geist Mono at four weights and Literata in italics from there, '
    'when it is served, '
    "then it loads both from Ruddr, at the weights it has, and greets Google no more (A633).",
    () async {
      final page = File('${folder.path}/board.html');
      await page.writeAsString(
        '<link rel="preconnect" href="https://fonts.googleapis.com">\n'
        '<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>\n'
        '<link href="https://fonts.googleapis.com/css2?family=Geist+Mono:wght@400;500;600;700&family=Literata:ital,opsz,wght@1,7..72,400&display=swap" rel="stylesheet">\n'
        '<p>Board</p>\n',
      );

      final answer = await _ask(await _served(page));

      expect(
        answer.body,
        '<link href="/ruddr/fonts.css" rel="stylesheet">\n<p>Board</p>\n',
      );
    },
  );

  test(
    'Given a page that loads Geist and Inter from Google by one address, '
    'when it is served, '
    'then it is as its agent wrote it, as Ruddr has no Inter (A633).',
    () async {
      const written =
          '<link rel="preconnect" href="https://fonts.googleapis.com">\n'
          '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Geist:wght@400&family=Inter:wght@400;700">\n';
      final page = File('${folder.path}/fonts.html');
      await page.writeAsString(written);

      final answer = await _ask(await _served(page));

      expect(answer.body, written);
    },
  );

  test(
    'Given a page that loads its letters at Google, and shows the same link in a text box, a script, a comment and a tip, '
    'when it is served, '
    'then its own link alone loads them from Ruddr (A633).',
    () async {
      const link = '<link rel="stylesheet" href="$_atGoogle">';
      const shown =
          '<textarea>$link</textarea>\n'
          "<script>const old = '$link';</script>\n"
          '<!-- $link -->\n'
          "<p title='$link'>Before</p>\n";
      final page = File('${folder.path}/example.html');
      await page.writeAsString('$link\n$shown');

      final answer = await _ask(await _served(page));

      expect(
        answer.body,
        '<link rel="stylesheet" href="/ruddr/fonts.css">\n$shown',
      );
    },
  );

  test(
    'Given a page that loads its letters from Ruddr, and shows the same link in a text box, '
    'when it is given to an app from before A633, '
    'then its own link alone loads them from Google (A633).',
    () {
      const link = '<link rel="stylesheet" href="/ruddr/fonts.css">';
      const shown = '<textarea>$link</textarea>\n';

      final given = lettersFound(
        'example.html',
        utf8.encode('$link\n$shown'),
        withGooglesLetters,
      );

      expect(
        utf8.decode(given),
        '<link rel="stylesheet" href="${_atGoogle.replaceAll('&', '&amp;')}">\n$shown',
      );
    },
  );

  test(
    "Given a page that greets Google's host of letters, its letters loaded by a stylesheet beside it, "
    'when it is served, '
    'then it greets Google no more (A633).',
    () async {
      final page = File('${folder.path}/beside.html');
      await page.writeAsString(
        '<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>\n'
        '<link rel="stylesheet" href="app.css">\n',
      );

      final answer = await _ask(await _served(page));

      expect(answer.body, '<link rel="stylesheet" href="app.css">\n');
    },
  );

  test(
    'Given a page that loads Literata upright from Google, which Ruddr has in italics alone, '
    'when it is served, '
    'then it loads it from Google still (A633).',
    () async {
      const written =
          '<style>@import "https://fonts.googleapis.com/css2?family=Literata";</style>\n';
      final page = File('${folder.path}/read.html');
      await page.writeAsString(written);

      final answer = await _ask(await _served(page));

      expect(answer.body, written);
    },
  );

  test(
    "Given a page's stylesheet that imports JetBrains Mono from Google, at 400, 500 and 700, "
    'when it is served, '
    'then it imports it from Ruddr (A633).',
    () async {
      final sheet = File('${folder.path}/app.css');
      await sheet.writeAsString(
        "@import url('https://fonts.googleapis.com/css2?family=JetBrains+Mono:wght@400;500;700&display=swap');\n"
        'body { color: teal; }\n',
      );

      final answer = await _ask(await _served(sheet));

      expect(
        answer.body,
        "@import url('/ruddr/fonts.css');\nbody { color: teal; }\n",
      );
    },
  );

  test(
    "Given a page's stylesheet that imports Geist from Google by an address in no quotes, two weights in it, "
    'when it is served, '
    'then it imports it from Ruddr (A633).',
    () async {
      final sheet = File('${folder.path}/bare.css');
      await sheet.writeAsString(
        '@import url(https://fonts.googleapis.com/css2?family=Geist:wght@400;500&display=swap);\n'
        'body { color: teal; }\n',
      );

      final answer = await _ask(await _served(sheet));

      expect(
        answer.body,
        '@import url(/ruddr/fonts.css);\nbody { color: teal; }\n',
      );
    },
  );

  test(
    "Given a page's stylesheet that imports its letters from Google, "
    'when its bytes from 0 are asked, as a part, '
    'then it comes whole, its letters from Ruddr, and says it has no parts (A633).',
    () async {
      final sheet = File('${folder.path}/app.css');
      await sheet.writeAsString('@import url("$_atGoogle");\n');

      final answer = await _ask(await _served(sheet), range: 'bytes=0-');

      expect(
        (answer.status, answer.body, answer.contentRange, answer.acceptRanges),
        (200, '@import url("/ruddr/fonts.css");\n', null, 'none'),
      );
    },
  );

  group("Given what serves Ruddr's pages,", () {
    late Uri at;
    late List<String> read;

    setUp(() async {
      read = [];
      at = await _serving((request) async {
        final answered = await answerKit(
          request,
          kit: () => 'html { color: teal; }',
          letters: (file) async {
            read.add(file);
            return utf8.encode('the letters of $file');
          },
        );
        if (!answered) request.response.statusCode = HttpStatus.notFound;
      });
    });

    test(
      'when a page asks for each file its letters\' stylesheet names, '
      'then it gets each of the files the app has for Geist, Geist Mono, JetBrains Mono and Literata (A633).',
      () async {
        final sheet = at.resolve(kitFonts);
        final named = RegExp(
          r'url\("([^"]+)"\)',
        ).allMatches((await _ask(sheet)).body);
        final answers = [
          for (final each in named) await _ask(sheet.resolve(each[1]!)),
        ];

        expect(read, [
          'geist/Geist-Regular.ttf',
          'geist/Geist-Medium.ttf',
          'geist/Geist-SemiBold.ttf',
          'geist_mono/GeistMono-Regular.ttf',
          'geist_mono/GeistMono-Medium.ttf',
          'geist_mono/GeistMono-SemiBold.ttf',
          'jetbrains_mono/JetBrainsMono-Regular.ttf',
          'jetbrains_mono/JetBrainsMono-Medium.ttf',
          'literata/Literata-Italic.ttf',
        ]);
        expect(
          [for (final answer in answers) (answer.type, answer.body)],
          [for (final file in read) ('font/ttf', 'the letters of $file')],
        );
      },
    );

    test(
      "when a page asks for another file beside them, as the app's own mark of a file, "
      'then it gets none (A633).',
      () async {
        final answer = await _ask(at.resolve('/ruddr/fonts/seti.ttf'));

        expect((answer.status, read.length), (404, 0));
      },
    );
  });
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

/// Where the kit and a Markdown page loaded their letters before A633, at
/// Google.
const _atGoogle =
    'https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600'
    '&family=JetBrains+Mono:wght@400;500&display=swap';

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
