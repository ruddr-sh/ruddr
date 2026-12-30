import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/pages/headless_chromium.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/tools_here.dart';
import 'support/shots.dart';

/// A page being pictured is served on 127.0.0.1, which every account of a
/// computer shares (S956): its own browser alone is given its files, by the
/// address made for that picture.
void main() {
  group(
    'Given a page being drawn for its picture, the image it waits for held,',
    () {
      late Shots shots;
      late Uri served;

      setUpAll(() async {
        shots = await Shots.of({
          'strip.html': strip(rest: '<img src="held:late.png">'),
        });
        final drawn = shots.shot('strip.html');
        addTearDown(() async {
          shots.letGo('late.png');
          await drawn;
        });
        await until(
          () => shots.servedAt.containsKey('late.png'),
          what: 'the page to wait for its image',
        );
        served = shots.servedAt['late.png']!;
      });

      test(
        'when another account of the computer asks for the page at 127.0.0.1, '
        'then it finds nothing.',
        () async {
          final answer = await _askedAs(
            '127.0.0.1:${served.port}',
            port: served.port,
          );

          expect(answer, (HttpStatus.notFound, ''));
        },
      );

      test(
        'when another account of the computer asks for the page by a key of its own making, '
        'then it finds nothing.',
        () async {
          final answer = await _askedAs(
            '${'a' * 32}.localhost:${served.port}',
            port: served.port,
          );

          expect(answer, (HttpStatus.notFound, ''));
        },
      );

      test(
        'when its own browser asks for the page at the address made for it, '
        'then it is given.',
        () async {
          final (status, page) = await _askedAs(
            served.authority,
            port: served.port,
          );

          expect(
            (status, page.contains('<title>Strip</title>')),
            (HttpStatus.ok, true),
          );
        },
      );
    },
  );

  test(
    'Given another account\'s program that listens on ::1, at the port the page is served at on 127.0.0.1, '
    'when the page is opened by its name under localhost in Ruddr\'s Chromium, '
    'then 127.0.0.1 alone is asked.',
    () async {
      final (yours, theirs) = await _bothAtOnePort();
      final asked = <String>[];
      void answers(HttpServer server, String name) =>
          server.listen((request) async {
            asked.add(name);
            request.response.headers.contentType = ContentType.html;
            request.response.write('<title>$name</title>');
            await request.response.close();
          });
      answers(yours, 'yours');
      answers(theirs, 'theirs');
      final home = await Directory(
        Platform.environment['HOME']!,
      ).createTemp('ruddr-shots-test-');
      addTearDown(() => home.delete(recursive: true));
      final chromium = await HeadlessChromium.launch(
        toolHere(Tool.chromium) ??
            (throw StateError('the pictures\' tests need Chromium')),
        home: home.path,
      );
      addTearDown(chromium.stop);
      final tab = await chromium.tab();

      await tab.open(
        Uri.parse('http://${'a' * 32}.localhost:${yours.port}/'),
        dark: false,
      );

      expect(asked.toSet(), {'yours'});
    },
  );
}

/// Both of this computer's own addresses at one free port: yours at 127.0.0.1,
/// and another account's at ::1, each until the test's end.
Future<(HttpServer yours, HttpServer theirs)> _bothAtOnePort() async {
  for (var tries = 0; tries < 20; tries++) {
    final yours = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    try {
      final theirs = await HttpServer.bind(
        InternetAddress.loopbackIPv6,
        yours.port,
      );
      addTearDown(() => yours.close(force: true));
      addTearDown(() => theirs.close(force: true));
      return (yours, theirs);
    } on SocketException {
      // Another program's: at the next.
      await yours.close(force: true);
    }
  }
  throw StateError('no port is free at both: this machine may have no ::1');
}

/// What this computer's [port] answers one who asks it for strip.html as
/// [host].
Future<(int, String)> _askedAs(String host, {required int port}) async {
  final client = HttpClient();
  try {
    final request = await client.get('127.0.0.1', port, '/strip.html');
    request.headers.set(HttpHeaders.hostHeader, host);
    final response = await request.close();
    return (response.statusCode, await utf8.decodeStream(response));
  } finally {
    client.close(force: true);
  }
}
