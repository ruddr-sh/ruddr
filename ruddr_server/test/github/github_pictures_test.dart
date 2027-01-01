import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/words_on_github.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/github/github_pictures.dart';
import 'package:test/test.dart';

import '../chats/support/pictures_kept.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/drawn_words.dart';
import 'support/fake_github.dart';

/// The pictures in words on GitHub (S1037; github.md, *GitHub's words*): found by
/// the address the words have, read where GitHub's own drawing of them says, and
/// kept on this computer. Against a fake GitHub with made-up words and pictures.
void main() {
  const issue = '/repos/harbor-dev/harbor/issues/7';
  const words = GitHubWords.opening('harbor-dev/harbor', 7);

  // Two pictures put up on GitHub, as words name them, and a badge of another
  // site's.
  const chartId = '5052e2fe-4bb2-4d9a-b7b2-1c1fa37b797d';
  const chart = 'https://github.com/user-attachments/assets/$chartId';
  const mapId = 'b8d2d5c2-fe59-44ae-a40d-e3f7d690edf2';
  const map = 'https://github.com/user-attachments/assets/$mapId';
  const badge = 'https://ci.example.com/harbor.svg?branch=main&style=flat';

  final chartBytes = pngOf('the tide chart', size: 5000);
  final mapBytes = pngOf('the harbor map', size: 7000);

  /// A badge that says [said].
  Uint8List badgeOf(String said) => utf8.encode(
    '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="20">'
    '<text>$said</text></svg>',
  );

  late FakeGitHub fake;
  late FakeGh gh;
  late DateTime now;
  late GitHubClient client;
  late String folder;
  late GitHubPictures pictures;

  /// The hosts the client asked, in order.
  late List<String> hosts;

  /// What GitHub's own hosts answer, by the address, in place of the network.
  late Map<String, http.Response> onGitHub;

  setUp(() async {
    now = DateTime.utc(2026, 12, 30, 9);
    fake = await FakeGitHub.start(token: 'gho_fake-1', login: 'sam')
      ..reset = DateTime.utc(2026, 12, 30, 9, 30);
    gh = await FakeGh.make(token: 'gho_fake-1');
    hosts = [];
    onGitHub = {};
    client = GitHubClient(
      api: fake.api,
      gh: gh.path,
      client: _HostsAsked(hosts, onGitHub),
      now: () => now,
    );
    addTearDown(client.close);
    folder = '${(await scratchFolder()).path}/github-pictures';
    pictures = GitHubPictures(
      directory: folder,
      github: client,
      now: () => now,
    );
  });

  /// GitHub draws issue #7's words as [html].
  void draws(String html) =>
      fake.put(issue, {'number': 7, 'body_html': html}, modified: now);

  /// The picture of issue #7's at [address]: its bytes, its key and whether it
  /// lasts.
  Future<({Uint8List bytes, String key, bool lasts})> read(
    String address,
  ) async {
    final (:path, :key, :lasts) = await pictures.read(words, address);
    return (bytes: await File(path).readAsBytes(), key: key, lasts: lasts);
  }

  /// What reading the picture at [address] is refused with.
  Future<AgentException> refused(String address) async {
    try {
      await pictures.read(words, address);
    } on AgentException catch (refusal) {
      return refusal;
    }
    throw StateError('it came');
  }

  group(
    'Given issue #7 whose words hold a chart and a map, both put up on GitHub, whose addresses open them for five minutes,',
    () {
      late Uri chartAt;
      late Uri mapAt;

      setUp(() {
        final until = now.add(const Duration(minutes: 5));
        chartAt = signedUntil(
          fake.putPicture('11-$chartId.png', chartBytes),
          until,
        );
        mapAt = signedUntil(fake.putPicture('12-$mapId.png', mapBytes), until);
        draws('${drawnPicture(chartAt)}${drawnPicture(mapAt)}');
      });

      test(
        'when a device shows the map, '
        'then it comes byte for byte, with its key, and lasts.',
        () async {
          final shown = await read(map);

          expect(shown.bytes, mapBytes);
          expect((shown.key, shown.lasts), (pictureKey(mapBytes), true));
        },
      );

      test(
        'when a device shows both at once, '
        'then one question to GitHub names them both.',
        () async {
          final both = await Future.wait([read(chart), read(map)]);

          expect(
            (
              fake.callsTo(issue),
              [for (final each in both) each.key].join(' '),
            ),
            (1, '${pictureKey(chartBytes)} ${pictureKey(mapBytes)}'),
          );
        },
      );

      test(
        'when two devices show the chart at once, '
        'then GitHub is asked for it once.',
        () async {
          await Future.wait([read(chart), read(chart)]);

          expect(fake.picturesAsked, hasLength(1));
        },
      );

      test(
        'when a device shows the chart, '
        'then GitHub\'s address of it gets no token.',
        () async {
          await read(chart);

          expect(
            fake.picturesAsked.single.headers.containsKey('authorization'),
            isFalse,
          );
        },
      );

      test(
        'when a device shows the chart again an hour later, '
        'then it comes from this computer, and GitHub is asked nothing.',
        () async {
          await read(chart);
          final asked = fake.requests.length;
          now = now.add(const Duration(hours: 1));

          final again = await read(chart);

          expect(again.bytes, chartBytes);
          expect(fake.requests, hasLength(asked));
        },
      );

      test(
        'when the words are edited so that a new picture stands before the map, six minutes after the chart was shown, '
        'then the map that a device shows is the map still.',
        () async {
          await read(chart);
          now = now.add(const Duration(minutes: 6));
          final sketch = fake.putPicture(
            '13-0005fbe8-9573-40c7-ae85-fccf0d7fcfc2.png',
            pngOf('a sketch', size: 900),
          );
          draws(
            '${drawnPicture(sketch)}${drawnPicture(chartAt)}'
            '${drawnPicture(mapAt)}',
          );

          expect((await read(map)).bytes, mapBytes);
        },
      );

      test(
        'when the words are edited to hold a sketch, once the chart was shown, and a device shows the sketch, '
        'then the words are read again, and it comes.',
        () async {
          await read(chart);
          const id = '0005fbe8-9573-40c7-ae85-fccf0d7fcfc2';
          final sketch = pngOf('a sketch', size: 900);
          draws(drawnPicture(fake.putPicture('13-$id.png', sketch)));

          final shown = await read(
            'https://github.com/user-attachments/assets/$id',
          );

          expect(shown.bytes, sketch);
        },
      );

      test(
        'when a device shows the map six minutes after the chart, '
        'then GitHub is asked for the words again, whose addresses were over.',
        () async {
          await read(chart);
          now = now.add(const Duration(minutes: 6));

          await read(map);

          expect(fake.callsTo(issue), 2);
        },
      );

      test(
        'when the map\'s address is over sooner than it said, once the chart was shown, and a device shows the map, '
        'then the words are asked for once more, and it comes.',
        () async {
          await read(chart);
          fake.spent.add(askedAs(mapAt));
          draws(
            drawnPicture(signedUntil(mapAt, now.add(const Duration(hours: 1)))),
          );

          expect((await read(map)).bytes, mapBytes);
        },
      );

      test(
        'when a device shows a picture that the words hold no more, '
        'then it\'s refused as not found, and says so.',
        () async {
          final refusal = await refused(
            'https://github.com/user-attachments/assets/'
            'f13d19e9-a21a-4d57-a1bd-5478ef460211',
          );

          expect(
            (refusal.kind, refusal.says),
            (
              AgentErrorKind.notFound,
              'This picture is no longer in these words.',
            ),
          );
        },
      );

      test(
        'when GitHub has the chart no more and a device shows it, '
        'then it\'s refused as gone, and says so.',
        () async {
          fake.spent.add(askedAs(chartAt));

          final refusal = await refused(chart);

          expect(
            (refusal.kind, refusal.says),
            (AgentErrorKind.gone, 'GitHub no longer has this picture.'),
          );
        },
      );

      test(
        'when there is no way to GitHub and a device shows the chart, '
        'then it\'s refused as unavailable.',
        () async {
          fake.loseNextAnswer(issue, taken: false);

          expect((await refused(chart)).kind, AgentErrorKind.unavailable);
        },
      );

      test(
        'when a device tries the chart again, which didn\'t come with no way to GitHub, '
        'then it comes.',
        () async {
          fake.loseNextAnswer(issue, taken: false);
          await refused(chart);

          expect((await read(chart)).bytes, chartBytes);
        },
      );

      test(
        'when this computer is signed out of GitHub and a device shows the chart, '
        'then it\'s refused as failed, and says to sign in.',
        () async {
          await gh.setToken(null);

          final refusal = await refused(chart);

          expect(refusal.kind, AgentErrorKind.failed);
          expect(refusal.says, contains('gh auth login'));
        },
      );

      test(
        'when GitHub\'s limit is spent until 9:30 and a device shows the chart, '
        'then it\'s refused as failed, with when it goes on.',
        () async {
          fake.remaining = 0;

          final refusal = await refused(chart);

          expect(
            (refusal.kind, refusal.at),
            (AgentErrorKind.failed, DateTime.utc(2026, 12, 30, 9, 30)),
          );
        },
      );

      test(
        'when the issue is gone from GitHub and a device shows the chart, '
        'then it\'s refused as not found, and says that the words are gone.',
        () async {
          fake.answerNext(HttpStatus.notFound, path: issue);

          final refusal = await refused(chart);

          expect(
            (refusal.kind, refusal.says),
            (AgentErrorKind.notFound, 'These words are no longer on GitHub.'),
          );
        },
      );

      test(
        'when nobody sees the chart for 31 days, the map seen on the 20th, '
        'then the chart goes from this computer, and the map stays.',
        () async {
          await read(chart);
          await read(map);
          now = now.add(const Duration(days: 20));
          await read(map);
          now = now.add(const Duration(days: 11));

          await pictures.dropUnshown();

          expect(
            filesUnder(folder).single.single,
            contains(pictureKey(mapBytes)),
          );
        },
      );
    },
  );

  group(
    'Given issue #7 whose words hold a badge of another site\'s, "passing", which GitHub draws from its own copy and says holds for 30 minutes,',
    () {
      late Uri copy;

      setUp(() {
        copy = fake.putPicture(
          'camo/badge',
          badgeOf('passing'),
          holds: const Duration(minutes: 30),
        );
        draws(drawnPicture(copy, said: badge));
      });

      /// GitHub's copy says [said] from now on.
      void saysNow(String said) => fake.putPicture(
        'camo/badge',
        badgeOf(said),
        holds: const Duration(minutes: 30),
      );

      test(
        'when a device shows it, '
        'then it comes as it is, an SVG, and doesn\'t last.',
        () async {
          final shown = await read(badge);

          expect(shown.bytes, badgeOf('passing'));
          expect(shown.lasts, isFalse);
        },
      );

      test(
        'when a device shows it, '
        'then its own site is never asked.',
        () async {
          await read(badge);

          expect(hosts.toSet(), {fake.api.host});
        },
      );

      test(
        'when it says "failing" 10 minutes later, and a device shows it again, '
        'then it comes from this computer, as GitHub said it holds.',
        () async {
          await read(badge);
          saysNow('failing');
          now = now.add(const Duration(minutes: 10));

          expect((await read(badge)).bytes, badgeOf('passing'));
        },
      );

      group(
        'when it says "failing" 31 minutes later, and a device shows it again,',
        () {
          late Uint8List shown;

          setUp(() async {
            await read(badge);
            saysNow('failing');
            now = now.add(const Duration(minutes: 31));
            shown = (await read(badge)).bytes;
          });

          test('then it says "failing".', () {
            expect(shown, badgeOf('failing'));
          });

          test('then this computer keeps that one alone.', () {
            expect(
              filesUnder(folder).single.single,
              contains(pictureKey(badgeOf('failing'))),
            );
          });
        },
      );

      test(
        'when a device shows it again 31 minutes later, with no way to GitHub, '
        'then it comes as it was.',
        () async {
          await read(badge);
          now = now.add(const Duration(minutes: 31));
          fake.loseNextAnswer(issue, taken: false);

          expect((await read(badge)).bytes, badgeOf('passing'));
        },
      );
    },
  );

  test(
    'Given issue #7 whose words hold a picture with one for the dark theme, '
    'when a device in the dark shows it, '
    'then the dark one comes.',
    () async {
      const light = 'https://example.com/light.png';
      const dark = 'https://example.com/dark.png';
      draws(
        drawnForBoth(
          light: fake.putPicture('camo/light', chartBytes),
          lightSaid: light,
          dark: fake.putPicture('camo/dark', mapBytes),
          darkSaid: dark,
        ),
      );

      expect((await read(dark)).bytes, mapBytes);
    },
  );

  test(
    'Given a comment on a PR\'s lines whose words hold a chart put up on GitHub, '
    'when a device shows it, '
    'then it comes from that comment\'s words.',
    () async {
      fake.put(
        '/repos/harbor-dev/harbor/pulls/comments/901',
        {
          'id': 901,
          'body_html': drawnPicture(
            fake.putPicture('11-$chartId.png', chartBytes),
          ),
        },
        modified: now,
      );

      final (:path, key: _, lasts: _) = await pictures.read(
        const GitHubWords.onLine('harbor-dev/harbor', 12, 901),
        chart,
      );

      expect(await File(path).readAsBytes(), chartBytes);
    },
  );

  test(
    'Given issue #7 whose words hold a file of a public repository, at its own page on GitHub, which sends on to where GitHub keeps it, '
    'when a device shows it, '
    'then it comes from there.',
    () async {
      const page = 'https://github.com/harbor-dev/harbor/raw/main/tide.png';
      const file =
          'https://raw.githubusercontent.com/harbor-dev/harbor/main/tide.png';
      onGitHub[page] = http.Response('', 302, headers: {'location': file});
      onGitHub[file] = http.Response.bytes(chartBytes, 200);
      draws(drawnPicture(Uri.parse(page)));

      expect((await read(page)).bytes, chartBytes);
    },
  );

  test(
    'Given issue #7 whose words hold a workflow\'s badge, at its own page on GitHub, '
    'when a device shows it, '
    'then it comes, and doesn\'t last.',
    () async {
      const page =
          'https://github.com/harbor-dev/harbor/actions/workflows/ci.yml/badge.svg';
      onGitHub[page] = http.Response.bytes(badgeOf('passing'), 200);
      draws(drawnPicture(Uri.parse(page)));

      final shown = await read(page);

      expect(shown.bytes, badgeOf('passing'));
      expect(shown.lasts, isFalse);
    },
  );

  test(
    'Given issue #7 whose words hold a file of a private repository, which GitHub says isn\'t there to one signed out, '
    'when a device shows it, '
    'then it\'s refused as failed, never as gone, and says that GitHub didn\'t send it.',
    () async {
      const page =
          'https://github.com/harbor-dev/harbor/blob/main/tide.png?raw=true';
      onGitHub[page] = http.Response('', 404);
      draws(drawnPicture(Uri.parse(page)));

      final refusal = await refused(page);

      expect(
        (refusal.kind, refusal.says),
        (AgentErrorKind.failed, 'GitHub didn\'t send this picture.'),
      );
    },
  );

  test(
    'Given issue #7 whose words hold as a picture another of GitHub\'s own pages, '
    'when a device shows it, '
    'then it\'s refused, and that page is never asked.',
    () async {
      const page = 'https://github.com/logout';
      draws(drawnPicture(Uri.parse(page)));

      await refused(page);

      expect(hosts.toSet(), {fake.api.host});
    },
  );

  test(
    'Given issue #7 whose words hold a picture that GitHub draws at another site\'s own address, '
    'when a device shows it, '
    'then it\'s refused, and that site is never asked.',
    () async {
      const said = 'https://example.com/tide.png';
      draws(drawnPicture(Uri.parse(said)));

      await refused(said);

      expect(hosts.toSet(), {fake.api.host});
    },
  );

  test(
    'Given issue #7 whose words hold a picture that GitHub sends on to another site, which has one there, '
    'when a device shows it, '
    'then it\'s refused, and nothing reaches that site.',
    () async {
      const said = 'https://example.com/tide.png';
      final site = await _Site.start(having: chartBytes);
      draws(
        drawnPicture(
          fake.putPicture('camo/tide', const [], sendsTo: site.address),
          said: said,
        ),
      );

      final refusal = await refused(said);

      expect(refusal.kind, AgentErrorKind.failed);
      expect(site.asked, isEmpty);
    },
  );

  test(
    'Given issue #7 whose words GitHub sends on to another site, '
    'when a device shows a chart of theirs, '
    'then it\'s refused, and nothing reaches that site.',
    () async {
      final site = await _Site.start(having: utf8.encode('{"body_html": ""}'));
      fake.sendOn(issue, site.address);

      final refusal = await refused(chart);

      expect(refusal.kind, AgentErrorKind.failed);
      expect(site.asked, isEmpty);
    },
  );

  test(
    'Given issue #7 of a repository that was renamed, whose words GitHub sends on to where its API has them now, '
    'when a device shows a chart of theirs, '
    'then it comes.',
    () async {
      const now7 = '/repositories/901/issues/7';
      fake
        ..sendOn(issue, fake.api.resolve(now7))
        ..put(now7, {
          'number': 7,
          'body_html': drawnPicture(
            fake.putPicture('11-$chartId.png', chartBytes),
          ),
        }, modified: now);

      expect((await read(chart)).bytes, chartBytes);
    },
  );

  test(
    'Given issue #7 whose words hold a picture that GitHub sends on to another place of its own, '
    'when a device shows it, '
    'then it comes from there.',
    () async {
      const said = 'https://example.com/tide.png';
      final there = fake.putPicture('kept/tide', chartBytes);
      draws(
        drawnPicture(
          fake.putPicture('camo/tide', const [], sendsTo: there),
          said: said,
        ),
      );

      expect((await read(said)).bytes, chartBytes);
    },
  );

  test(
    'Given issue #7 whose words hold a picture of 20 MB and a byte, '
    'when a device shows it, '
    'then it\'s refused for good, says why, and none of it is kept.',
    () async {
      const said = 'https://example.com/tide.png';
      final large = pngOf('the tide', size: largestPicture + 1);
      draws(drawnPicture(fake.putPicture('camo/tide', large), said: said));

      final refusal = await refused(said);

      expect(
        (refusal.kind, refusal.says, filesUnder(folder).length),
        (AgentErrorKind.invalid, 'This picture is over 20 MB.', 0),
      );
    },
  );

  test(
    'Given issue #7 whose words hold what they call a picture and is a web page, '
    'when a device shows it, '
    'then it\'s refused for good, says why, and none of it is kept.',
    () async {
      const said = 'https://example.com/tide.png';
      final page = utf8.encode('<!DOCTYPE html><html>Not here</html>');
      draws(drawnPicture(fake.putPicture('camo/tide', page), said: said));

      final refusal = await refused(said);

      expect(
        (refusal.kind, refusal.says, filesUnder(folder).length),
        (AgentErrorKind.invalid, 'This isn\'t a picture Ruddr can show.', 0),
      );
    },
  );
}

/// Another site, on an address of its own on this computer, so that whatever is
/// sent there arrives, whoever sends it on.
final class _Site {
  _Site._(this._server, List<int> having) {
    _server.listen((request) {
      asked.add('${request.uri}');
      request.response.add(having);
      unawaited(request.response.close());
    });
  }

  /// Starts one that answers whatever it's asked with [having], and ends with the
  /// test.
  static Future<_Site> start({required List<int> having}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    return _Site._(server, having);
  }

  final HttpServer _server;

  /// What reached it, in order.
  final asked = <String>[];

  /// Where it has its picture.
  Uri get address => Uri(
    scheme: 'http',
    host: _server.address.host,
    port: _server.port,
    path: '/tide.png',
  );
}

/// A client that notes the host of each request in [_hosts], and has it answered
/// by this machine's own server, or by [_onGitHub] for one elsewhere: none goes out.
final class _HostsAsked extends http.BaseClient {
  _HostsAsked(this._hosts, this._onGitHub);

  final List<String> _hosts;
  final Map<String, http.Response> _onGitHub;
  final _sends = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    _hosts.add(request.url.host);
    if (request.url.host == InternetAddress.loopbackIPv4.host) {
      return _sends.send(request);
    }
    final answer = _onGitHub['${request.url}'];
    if (answer == null) throw http.ClientException('no way there');
    return http.StreamedResponse(
      Stream.value(answer.bodyBytes),
      answer.statusCode,
      headers: answer.headers,
      isRedirect: answer.statusCode == HttpStatus.found,
    );
  }

  @override
  void close() => _sends.close();
}
