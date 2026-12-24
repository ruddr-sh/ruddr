@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/local_proxy.dart';
import 'package:test/test.dart';

import 'support/loopback_pages.dart';

/// A localhost link with an address opens on the phone as one with
/// `localhost` does (S406): a dev server that prints
/// `http://127.0.0.1:<port>/`, or binds `[::1]`, keeps its live reload's
/// WebSocket and its `https://` page through Ruddr's proxy, whose tunnels
/// read their target as `host:port` (SPEC §14).
void main() {
  group(
    'Given Ruddr\'s proxy for localhost links on a port it bound itself, which takes the key "paired-app-token" alone, '
    'and a page whose script is at /assets/app.js and which sends back each message of a WebSocket, served on 127.0.0.1, on [::1], and over https on 127.0.0.1 with a certificate made for the run,',
    () {
      const token = 'paired-app-token';
      const files = {
        '/': '<script src="/assets/app.js"></script>',
        '/assets/app.js': 'console.log("served");',
      };
      late int proxyPort;
      late LoopbackPage page;
      late LoopbackPage pageOnIPv6;
      late LoopbackPage securePage;
      late SecurityContext trusting;

      setUpAll(() async {
        final proxy = LocalProxy(isPaired: (key) async => key == token);
        addTearDown(proxy.close);
        proxyPort = (await proxy.start(0))!;
        page = await LoopbackPage.serve(
          files,
          at: InternetAddress.loopbackIPv4,
        );
        addTearDown(page.close);
        pageOnIPv6 = await LoopbackPage.serve(
          files,
          at: InternetAddress.loopbackIPv6,
        );
        addTearDown(pageOnIPv6.close);
        final certificate = await certificateFor('127.0.0.1');
        securePage = await LoopbackPage.serve(
          files,
          at: InternetAddress.loopbackIPv4,
          secure: SecurityContext()
            ..useCertificateChainBytes(certificate.chain)
            ..usePrivateKeyBytes(certificate.key),
        );
        addTearDown(securePage.close);
        trusting = SecurityContext(withTrustedRoots: false)
          ..setTrustedCertificatesBytes(certificate.chain);
      });

      test(
        'when your phone loads the page at http://127.0.0.1 through the proxy, answering its ask for a key with "paired-app-token", '
        'then it gets the page.',
        () async {
          final answer = await throughProxy(
            proxyPort,
            'http://127.0.0.1:${page.port}/',
            token: token,
          );

          expect(
            (answer.status, answer.body),
            (200, '<script src="/assets/app.js"></script>'),
          );
        },
      );

      test(
        'when your phone opens a tunnel to 127.0.0.1 at the page\'s port through the proxy with "paired-app-token", '
        'and opens a WebSocket at /live through it, as a live reload does, and sends "reload?", '
        'then the tunnel opens, the WebSocket opens, and "reload?" comes back through it.',
        () async {
          final exchanged = await webSocketThroughTunnel(
            proxyPort,
            '127.0.0.1:${page.port}',
            '/live',
            'reload?',
            token: token,
          );

          expect(
            (exchanged.tunnel, exchanged.handshake, exchanged.echoed),
            (
              'HTTP/1.1 200 Connection Established',
              'HTTP/1.1 101 Switching Protocols',
              'reload?',
            ),
          );
        },
      );

      test(
        'when your phone loads /assets/app.js from the https page at 127.0.0.1 through the proxy, its tunnel asked for with "paired-app-token", '
        'then the script comes back over TLS with the run\'s certificate.',
        () async {
          final answer = await httpsThroughProxy(
            proxyPort,
            'https://127.0.0.1:${securePage.port}/assets/app.js',
            token: token,
            trusting: trusting,
          );

          expect(
            (answer.status, answer.body),
            (200, 'console.log("served");'),
          );
        },
      );

      test(
        'when your phone opens a tunnel to [::1] at its page\'s port through the proxy with "paired-app-token", '
        'and opens a WebSocket at /live through it and sends "reload?", '
        'then the tunnel opens, the WebSocket opens, and "reload?" comes back through it.',
        () async {
          final exchanged = await webSocketThroughTunnel(
            proxyPort,
            '[::1]:${pageOnIPv6.port}',
            '/live',
            'reload?',
            token: token,
          );

          expect(
            (exchanged.tunnel, exchanged.handshake, exchanged.echoed),
            (
              'HTTP/1.1 200 Connection Established',
              'HTTP/1.1 101 Switching Protocols',
              'reload?',
            ),
          );
        },
      );

      test(
        'when your phone loads the page at http://[::1] through the proxy, answering its ask for a key with "paired-app-token", '
        'then it gets the page.',
        () async {
          final answer = await throughProxy(
            proxyPort,
            'http://[::1]:${pageOnIPv6.port}/',
            token: token,
          );

          expect(
            (answer.status, answer.body),
            (200, '<script src="/assets/app.js"></script>'),
          );
        },
      );

      test(
        'when your phone opens a tunnel to localhost at the port of the page served on 127.0.0.1 alone, through the proxy with "paired-app-token", as an iPhone opens one for each of its localhost links, '
        'and asks for the page through it, '
        'then the tunnel opens, and the page comes back through it (S552).',
        () async {
          final tunnelled = await throughTunnel(
            proxyPort,
            'localhost:${page.port}',
            '/',
            token: token,
          );

          expect(
            (tunnelled.tunnel, tunnelled.body),
            (
              'HTTP/1.1 200 Connection Established',
              '<script src="/assets/app.js"></script>',
            ),
          );
        },
      );

      test(
        'when your phone opens a tunnel to localhost at the port of the page served on [::1] alone, through the proxy with "paired-app-token", as an iPhone opens one for each of its localhost links, '
        'and asks for the page through it, '
        'then the tunnel opens, and the page comes back through it (S552).',
        () async {
          final tunnelled = await throughTunnel(
            proxyPort,
            'localhost:${pageOnIPv6.port}',
            '/',
            token: token,
          );

          expect(
            (tunnelled.tunnel, tunnelled.body),
            (
              'HTTP/1.1 200 Connection Established',
              '<script src="/assets/app.js"></script>',
            ),
          );
        },
      );

      test(
        'when your phone, on a connection that carried a request for the page at localhost, opens a tunnel to localhost at the page\'s port with "paired-app-token" and asks for /assets/app.js through it, '
        'then the tunnel opens, and the script comes back through it.',
        () async {
          final tunnelled = await tunnelAfterRequest(
            proxyPort,
            'http://localhost:${page.port}/',
            'localhost:${page.port}',
            '/assets/app.js',
            token: token,
          );

          expect(
            (tunnelled.tunnel, tunnelled.body),
            ('HTTP/1.1 200 Connection Established', 'console.log("served");'),
          );
        },
      );

      test(
        'when your phone asks the proxy for a tunnel to 127.0.0.1 at the page\'s port with no key, '
        'then it\'s refused with 407, which asks for Ruddr\'s key.',
        () async {
          final answer = await tunnelAnswer(
            proxyPort,
            '127.0.0.1:${page.port}',
          );

          expect(
            (answer.status, answer.challenge),
            (407, 'Basic realm="Ruddr"'),
          );
        },
      );

      test(
        'when your phone asks the proxy for a tunnel to 127.0.0.1 at the page\'s port with a key no app is paired with, '
        'then it\'s refused with 407, which asks for Ruddr\'s key.',
        () async {
          final answer = await tunnelAnswer(
            proxyPort,
            '127.0.0.1:${page.port}',
            key: proxyKey('no-app-holds-this'),
          );

          expect(
            (answer.status, answer.challenge),
            (407, 'Basic realm="Ruddr"'),
          );
        },
      );

      test(
        'when your phone asks the proxy for a tunnel to 192.0.2.1:80, an address off this machine, with "paired-app-token", '
        'then it\'s refused with 403, as this machine\'s alone.',
        () async {
          final answer = await tunnelAnswer(
            proxyPort,
            '192.0.2.1:80',
            key: proxyKey(token),
          );

          expect(
            (answer.status, answer.body),
            (
              403,
              'Ruddr\'s proxy reaches this machine\'s localhost alone, never '
                  '192.0.2.1',
            ),
          );
        },
      );

      test(
        'when your phone asks the proxy for a tunnel to [2001:db8::1]:443, an address off this machine, with "paired-app-token", '
        'then it\'s refused with 403, as this machine\'s alone.',
        () async {
          final answer = await tunnelAnswer(
            proxyPort,
            '[2001:db8::1]:443',
            key: proxyKey(token),
          );

          expect(
            (answer.status, answer.body),
            (
              403,
              'Ruddr\'s proxy reaches this machine\'s localhost alone, never '
                  '2001:db8::1',
            ),
          );
        },
      );

      test(
        'when your phone asks the proxy for a tunnel to 127.0.0.1:8741 with "paired-app-token", '
        'then it\'s refused with 403, as a port SPEC §14 keeps off the tailnet.',
        () async {
          final answer = await tunnelAnswer(
            proxyPort,
            '127.0.0.1:8741',
            key: proxyKey(token),
          );

          expect(
            (answer.status, answer.body),
            (
              403,
              'Ruddr\'s proxy reaches no port kept off the tailnet, as 8741',
            ),
          );
        },
      );

      test(
        'when your phone asks the proxy for a tunnel to [::1]:8742 with "paired-app-token", '
        'then it\'s refused with 403, as a port SPEC §14 keeps off the tailnet.',
        () async {
          final answer = await tunnelAnswer(
            proxyPort,
            '[::1]:8742',
            key: proxyKey(token),
          );

          expect(
            (answer.status, answer.body),
            (
              403,
              'Ruddr\'s proxy reaches no port kept off the tailnet, as 8742',
            ),
          );
        },
      );

      test(
        'when your phone asks the proxy for a tunnel to "127.0.0.1", with no port, with "paired-app-token", '
        'then it\'s refused with 400, as no host and port.',
        () async {
          final answer = await tunnelAnswer(
            proxyPort,
            '127.0.0.1',
            key: proxyKey(token),
          );

          expect(
            (answer.status, answer.body),
            (
              400,
              'Ruddr\'s proxy opens a tunnel to a host and its port, never to '
                  '"127.0.0.1"',
            ),
          );
        },
      );

      test(
        'when a client sends the proxy a CONNECT whose head runs past a mebibyte with no blank line, '
        'then the proxy ends the connection with no answer.',
        () async {
          final answer = await answerToHead(
            proxyPort,
            ascii.encode(
              'CONNECT 127.0.0.1:${page.port} HTTP/1.1\r\n'
              'X-Padding: ${'a' * (1024 * 1024)}',
            ),
          );

          expect(answer, isEmpty);
        },
      );
    },
  );
}
