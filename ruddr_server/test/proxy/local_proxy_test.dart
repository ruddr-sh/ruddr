@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import 'support/loopback_pages.dart';

/// A localhost link opens on the phone through Ruddr (S375; SPEC §14): the
/// compiled server's proxy for localhost links, which Tailscale forwards
/// on the tailnet, takes the phone's web view's requests for a page served
/// on 127.0.0.1, with the paired app's key alone.
void main() {
  group(
    'Given the development server with its proxy for localhost links on a port it bound itself, '
    'and a page served on 127.0.0.1 whose script is at the absolute path /assets/app.js, tagged "v1", '
    'and whose live reload\'s event "data: reloaded" is at /events, '
    'and which sends back what\'s posted to it and each message of a WebSocket,',
    () {
      late StartedServer server;
      late LoopbackPage page;
      late int proxyPort;

      setUpAll(() async {
        page = await LoopbackPage.serve(
          {
            '/': '<script src="/assets/app.js"></script>',
            '/assets/app.js': 'console.log("served");',
          },
          at: InternetAddress.loopbackIPv4,
          events: {'/events': 'data: reloaded\n\n'},
        );
        addTearDown(page.close);
        server = await StartedServer.start(
          listeners: 2,
          environment: {ThisMachine.proxyPortVariable: '0'},
        );
        addTearDown(server.stop);
        await until(
          () => server.proxyPort != null,
          what: 'the server to say where its proxy listens',
        );
        proxyPort = server.proxyPort!;
      });

      group(
        'when your phone loads the page through the proxy, answering its ask for a key with your paired app\'s token, '
        'and loads its script by its absolute path the same way,',
        () {
          late List<Answer> answers;

          setUpAll(() async {
            final token = await server.appToken;
            answers = [
              await throughProxy(
                proxyPort,
                'http://localhost:${page.port}/',
                token: token,
              ),
              await throughProxy(
                proxyPort,
                Uri.parse(
                  'http://localhost:${page.port}/',
                ).resolve('/assets/app.js').toString(),
                token: token,
              ),
            ];
          });

          test('then it gets the page, then its script.', () {
            expect(
              [for (final answer in answers) (answer.status, answer.body)],
              [
                (200, '<script src="/assets/app.js"></script>'),
                (200, 'console.log("served");'),
              ],
            );
          });
        },
      );

      group(
        'when the page is asked for through the proxy with no key to give,',
        () {
          late Answer answer;
          late List<String> asked;

          setUpAll(() async {
            final before = page.asked.length;
            answer = await throughProxy(
              proxyPort,
              'http://localhost:${page.port}/',
            );
            asked = page.asked.sublist(before);
          });

          test('then it\'s refused with 407, which asks for Ruddr\'s key.', () {
            expect(
              (answer.status, answer.challenge),
              (
                407,
                'Basic realm="Ruddr"',
              ),
            );
          });

          test('then the page is never asked.', () {
            expect(asked, isEmpty);
          });
        },
      );

      group(
        'when the page is asked for through the proxy with a key no app is paired with,',
        () {
          late Answer answer;
          late List<String> asked;

          setUpAll(() async {
            final before = page.asked.length;
            answer = await keyedThroughProxy(
              proxyPort,
              'http://localhost:${page.port}/',
              key: proxyKey('no-app-holds-this'),
            );
            asked = page.asked.sublist(before);
          });

          test('then it\'s refused with 407, which asks for Ruddr\'s key.', () {
            expect(
              (answer.status, answer.challenge),
              (
                407,
                'Basic realm="Ruddr"',
              ),
            );
          });

          test('then the page is never asked.', () {
            expect(asked, isEmpty);
          });
        },
      );

      group(
        'when your phone asks for /assets/app.js through the proxy with your app\'s token, naming the tag "v1" it holds,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await keyedThroughProxy(
              proxyPort,
              'http://localhost:${page.port}/assets/app.js',
              key: proxyKey(await server.appToken),
              headers: {HttpHeaders.ifNoneMatchHeader: '"v1"'},
            );
          });

          test('then it\'s answered 304, with no body.', () {
            expect((answer.status, answer.body), (304, ''));
          });
        },
      );

      group(
        'when your phone follows /events through the proxy with your app\'s token, as a live reload does,',
        () {
          late String first;

          setUpAll(() async {
            first = await firstPartThroughProxy(
              proxyPort,
              'http://localhost:${page.port}/events',
              token: await server.appToken,
            );
          });

          test(
            'then the event "data: reloaded" comes while the answer stays open.',
            () {
              expect(first, 'data: reloaded\n\n');
            },
          );
        },
      );

      group(
        'when your phone posts {"brakes":"soft"} to /api/notes through the proxy with your app\'s token,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await keyedThroughProxy(
              proxyPort,
              'http://localhost:${page.port}/api/notes',
              key: proxyKey(await server.appToken),
              method: 'POST',
              body: '{"brakes":"soft"}',
            );
          });

          test('then the page\'s answer brings it back.', () {
            expect((answer.status, answer.body), (200, '{"brakes":"soft"}'));
          });
        },
      );

      group('when a site open on your phone posts to the page,', () {
        late Answer answer;
        late List<String> asked;

        setUpAll(() async {
          final before = page.asked.length;
          answer = await keyedThroughProxy(
            proxyPort,
            'http://localhost:${page.port}/api/notes',
            key: proxyKey(await server.appToken),
            method: 'POST',
            body: '{"brakes":"none"}',
            headers: {
              'origin': 'https://news.example',
              'sec-fetch-site': 'cross-site',
              'sec-fetch-mode': 'no-cors',
              'sec-fetch-dest': 'empty',
            },
          );
          asked = page.asked.sublist(before);
        });

        test('then it\'s refused with 403, naming the site.', () {
          expect(
            (answer.status, answer.body),
            (
              403,
              'Ruddr\'s proxy serves this machine\'s localhost to its own '
                  'pages, never to a page of news.example',
            ),
          );
        });

        test('then the page is never asked.', () {
          expect(asked, isEmpty);
        });
      });

      test(
        'when a site open on your phone loads the page as a picture, naming no site, '
        'then it\'s refused with 403.',
        () async {
          final answer = await keyedThroughProxy(
            proxyPort,
            'http://localhost:${page.port}/',
            key: proxyKey(await server.appToken),
            headers: {
              'sec-fetch-site': 'cross-site',
              'sec-fetch-mode': 'no-cors',
              'sec-fetch-dest': 'image',
            },
          );

          expect(answer.status, 403);
        },
      );

      test(
        'when a site open on your phone shows the page in a frame of its own, '
        'then it\'s refused with 403.',
        () async {
          final answer = await keyedThroughProxy(
            proxyPort,
            'http://localhost:${page.port}/',
            key: proxyKey(await server.appToken),
            headers: {
              'referer': 'https://news.example/',
              'sec-fetch-site': 'cross-site',
              'sec-fetch-mode': 'navigate',
              'sec-fetch-dest': 'iframe',
            },
          );

          expect(answer.status, 403);
        },
      );

      test(
        'when you tap a link to the page on a site open on your phone, '
        'then the page opens.',
        () async {
          final answer = await keyedThroughProxy(
            proxyPort,
            'http://localhost:${page.port}/',
            key: proxyKey(await server.appToken),
            headers: {
              'referer': 'https://news.example/',
              'sec-fetch-site': 'cross-site',
              'sec-fetch-mode': 'navigate',
              'sec-fetch-dest': 'document',
            },
          );

          expect(
            (answer.status, answer.body),
            (200, '<script src="/assets/app.js"></script>'),
          );
        },
      );

      test(
        'when a page of another of your dev servers, on localhost:3000, posts to the page, '
        'then the page\'s answer brings it back.',
        () async {
          final answer = await keyedThroughProxy(
            proxyPort,
            'http://localhost:${page.port}/api/notes',
            key: proxyKey(await server.appToken),
            method: 'POST',
            body: '{"brakes":"soft"}',
            headers: {
              'origin': 'http://localhost:3000',
              'referer': 'http://localhost:3000/',
              'sec-fetch-site': 'same-site',
              'sec-fetch-mode': 'cors',
              'sec-fetch-dest': 'empty',
            },
          );

          expect((answer.status, answer.body), (200, '{"brakes":"soft"}'));
        },
      );

      test(
        'when a page your phone opened at 127.0.0.1 loads the page\'s script from localhost, '
        'then it gets the script.',
        () async {
          final answer = await keyedThroughProxy(
            proxyPort,
            'http://localhost:${page.port}/assets/app.js',
            key: proxyKey(await server.appToken),
            headers: {
              'referer': 'http://127.0.0.1:${page.port}/',
              'sec-fetch-site': 'cross-site',
              'sec-fetch-mode': 'no-cors',
              'sec-fetch-dest': 'script',
            },
          );

          expect(
            (answer.status, answer.body),
            (200, 'console.log("served");'),
          );
        },
      );

      group(
        'when your phone opens a tunnel to the page\'s port through the proxy with your app\'s token, '
        'and opens a WebSocket at /live through it, as a live reload does, and sends "reload?",',
        () {
          late ({String tunnel, String handshake, String echoed}) exchanged;

          setUpAll(() async {
            exchanged = await webSocketThroughTunnel(
              proxyPort,
              'localhost:${page.port}',
              '/live',
              'reload?',
              token: await server.appToken,
            );
          });

          test(
            'then the WebSocket opens, and "reload?" comes back through it.',
            () {
              expect(
                (exchanged.handshake, exchanged.echoed),
                ('HTTP/1.1 101 Switching Protocols', 'reload?'),
              );
            },
          );
        },
      );

      group(
        'when your phone opens a tunnel to the page\'s port through the proxy with your app\'s token, as a live reload\'s WebSocket does, '
        'and asks for /assets/app.js through it,',
        () {
          late ({String tunnel, int status, String body}) tunnelled;

          setUpAll(() async {
            tunnelled = await throughTunnel(
              proxyPort,
              'localhost:${page.port}',
              '/assets/app.js',
              token: await server.appToken,
            );
          });

          test(
            'then the tunnel opens, and the script comes back through it.',
            () {
              expect(
                (tunnelled.tunnel, tunnelled.body),
                (
                  'HTTP/1.1 200 Connection Established',
                  'console.log("served");',
                ),
              );
            },
          );
        },
      );

      group(
        'when a page of a site open on your phone asks for /assets/app.js through a tunnel to the page\'s port, as an iPhone sends all it asks for,',
        () {
          late ({String tunnel, int status, String body}) tunnelled;
          late List<String> asked;

          setUpAll(() async {
            final before = page.asked.length;
            tunnelled = await throughTunnel(
              proxyPort,
              'localhost:${page.port}',
              '/assets/app.js',
              token: await server.appToken,
              headers: {
                'Referer': 'https://news.example/',
                'Sec-Fetch-Site': 'cross-site',
                'Sec-Fetch-Mode': 'no-cors',
                'Sec-Fetch-Dest': 'script',
              },
            );
            asked = page.asked.sublist(before);
          });

          test('then it\'s refused with 403.', () {
            expect(tunnelled.status, 403);
          });

          test('then the page is never asked.', () {
            expect(asked, isEmpty);
          });
        },
      );

      test(
        'when a page of a site open on your phone asks for /assets/app.js through a tunnel to the page\'s port, its request\'s head in two pieces, '
        'then it\'s refused with 403.',
        () async {
          final tunnelled = await throughTunnel(
            proxyPort,
            'localhost:${page.port}',
            '/assets/app.js',
            token: await server.appToken,
            headers: {
              'Referer': 'https://news.example/',
              'Sec-Fetch-Site': 'cross-site',
              'Sec-Fetch-Mode': 'no-cors',
              'Sec-Fetch-Dest': 'script',
            },
            inTwo: true,
          );

          expect(tunnelled.status, 403);
        },
      );

      test(
        'when the page itself asks for /assets/app.js through a tunnel to its port, its request\'s head in two pieces, '
        'then it gets the script.',
        () async {
          final tunnelled = await throughTunnel(
            proxyPort,
            'localhost:${page.port}',
            '/assets/app.js',
            token: await server.appToken,
            headers: {
              'Referer': 'http://localhost:${page.port}/',
              'Sec-Fetch-Site': 'same-origin',
              'Sec-Fetch-Mode': 'no-cors',
              'Sec-Fetch-Dest': 'script',
            },
            inTwo: true,
          );

          expect(
            (tunnelled.status, tunnelled.body),
            (200, 'console.log("served");'),
          );
        },
      );

      test(
        'when a page of a site open on your phone opens a WebSocket at /live through a tunnel to the page\'s port, '
        'then it\'s refused with 403.',
        () async {
          final tunnelled = await throughTunnel(
            proxyPort,
            'localhost:${page.port}',
            '/live',
            token: await server.appToken,
            headers: {
              'Origin': 'https://news.example',
              'Upgrade': 'websocket',
              'Connection': 'Upgrade',
              'Sec-WebSocket-Key': 'BwcHBwcHBwcHBwcHBwcHBw==',
              'Sec-WebSocket-Version': '13',
            },
          );

          expect(tunnelled.status, 403);
        },
      );

      group(
        'when your phone loads the script down a tunnel to the page\'s port, and then a page of a site open on it posts down the same one,',
        () {
          late String script;
          late int posted;
          late List<String> asked;

          setUpAll(() async {
            final before = page.asked.length;
            final phone = await clientInTunnel(
              proxyPort,
              'localhost:${page.port}',
              token: await server.appToken,
            );
            addTearDown(() => phone.close(force: true));
            // Its post waits for that one connection, which it has back a
            // moment after the script came.
            phone.maxConnectionsPerHost = 1;
            final loading = await phone.get(
              'localhost',
              page.port,
              '/assets/app.js',
            );
            script = await utf8.decodeStream(await loading.close());
            final posting = await phone.post(
              'localhost',
              page.port,
              '/api/notes',
            );
            posting.headers.set('origin', 'https://news.example');
            final answer = await posting.close();
            await untilDone(answer.drain<void>(), 'the post\'s answer');
            posted = answer.statusCode;
            asked = page.asked.sublist(before);
          });

          test('then the script comes.', () {
            expect(script, 'console.log("served");');
          });

          test('then the post is refused with 403.', () {
            expect(posted, 403);
          });

          test('then the page is asked for the script alone.', () {
            expect(asked, ['/assets/app.js']);
          });
        },
      );

      test(
        'when your phone asks for the page through the proxy, as the browser Phone/1.0, '
        'then the page is asked by Phone/1.0, and nothing else.',
        () async {
          final before = page.browsers.length;

          await keyedThroughProxy(
            proxyPort,
            'http://localhost:${page.port}/',
            key: proxyKey(await server.appToken),
            headers: {HttpHeaders.userAgentHeader: 'Phone/1.0'},
          );

          expect(page.browsers.sublist(before), ['Phone/1.0']);
        },
      );

      group(
        'when your phone asks the proxy for localhost:8741 with your app\'s token,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await throughProxy(
              proxyPort,
              'http://localhost:8741/',
              token: await server.appToken,
            );
          });

          test(
            'then it\'s refused with 403, as a port SPEC §14 keeps off the tailnet.',
            () {
              expect(
                (answer.status, answer.body),
                (
                  403,
                  'Ruddr\'s proxy reaches no port kept off the tailnet, as 8741',
                ),
              );
            },
          );
        },
      );

      group(
        'when your phone asks the proxy for localhost:8742 with your app\'s token,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await throughProxy(
              proxyPort,
              'http://localhost:8742/',
              token: await server.appToken,
            );
          });

          test(
            'then it\'s refused with 403, as a port SPEC §14 keeps off the tailnet.',
            () {
              expect(
                (answer.status, answer.body),
                (
                  403,
                  'Ruddr\'s proxy reaches no port kept off the tailnet, as 8742',
                ),
              );
            },
          );
        },
      );

      group(
        'when your phone asks the proxy for localhost at the server\'s own port with your app\'s token,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await throughProxy(
              proxyPort,
              'http://localhost:${server.port}/',
              token: await server.appToken,
            );
          });

          test(
            'then it\'s refused with 403, as the server is reached through tailscale serve alone (S446).',
            () {
              expect(
                (answer.status, answer.body),
                (
                  403,
                  'Ruddr\'s proxy never reaches Ruddr\'s server, on '
                      '${server.port}: the tailnet reaches it through '
                      'tailscale serve',
                ),
              );
            },
          );
        },
      );

      group(
        'when your phone asks the proxy for a tunnel to the server\'s own port with your app\'s token,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await tunnelAnswer(
              proxyPort,
              '127.0.0.1:${server.port}',
              key: proxyKey(await server.appToken),
            );
          });

          test(
            'then it\'s refused with 403, as the server is reached through tailscale serve alone (S446).',
            () {
              expect(
                (answer.status, answer.body),
                (
                  403,
                  'Ruddr\'s proxy never reaches Ruddr\'s server, on '
                      '${server.port}: the tailnet reaches it through '
                      'tailscale serve',
                ),
              );
            },
          );
        },
      );

      group(
        'when your phone asks the proxy for an address off this machine with your app\'s token,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await throughProxy(
              proxyPort,
              'http://ruddr-test.invalid/',
              token: await server.appToken,
            );
          });

          test('then it\'s refused with 403, as this machine\'s alone.', () {
            expect(
              (answer.status, answer.body),
              (
                403,
                'Ruddr\'s proxy reaches this machine\'s localhost alone, never '
                    'ruddr-test.invalid',
              ),
            );
          });
        },
      );

      group(
        'when your app asks the proxy for itself with its token, as it sees that the tailnet reaches it,',
        () {
          late Answer answer;

          setUpAll(() async {
            answer = await askingTheProxy(
              proxyPort,
              token: await server.appToken,
            );
          });

          test('then it answers 200 with its name.', () {
            expect(
              (answer.status, answer.body),
              (
                200,
                'Ruddr\'s proxy for localhost links',
              ),
            );
          });
        },
      );

      group('when your app watches the machine,', () {
        late int? named;

        setUpAll(() async {
          final client = Client('http://127.0.0.1:${server.port}/')
            ..authKeyProvider = PairedKey(await server.appToken);
          addTearDown(client.close);
          final readings = <Machine>[];
          final watching = client.machine.watch().listen((event) {
            if (event.machine case final machine?) readings.add(machine);
          });
          addTearDown(watching.cancel);
          await until(
            () => readings.any((machine) => machine.proxyPort != null),
            what: 'a reading that names a proxy',
          );
          named = readings
              .lastWhere((each) => each.proxyPort != null)
              .proxyPort;
        });

        test('then its reading names the proxy\'s port.', () {
          expect(named, proxyPort);
        });
      });
    },
  );
}
